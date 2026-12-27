# Safe lower bounds from reusable multipliers.
#
# `oa_safe_bound.jl` keeps the solver's conic multipliers fixed: the residual
# r = c − Aᵀλ − Σ F_c*(Y_c) is charged entry by entry against the box, or
# reduced by an LP over λ. Here the residual is first absorbed by the conic
# multipliers. If the variable x_v is an entry of the block F_c(x) that no other
# variable shares (a "private" entry), then changing the matching entry of Y_c
# changes r_v and no other residual, so r_v can be set to zero exactly (up to
# rounding). For a model whose variables ARE the block entries this is the
# classical dual slack Y = C − Aᵀλ. What remains is Y_c's distance from the
# cone, charged against the diagonal of the block: |λmin|·Σ(diagonal bounds)
# instead of Σ|r_v|·(box width). The cost is one eigendecomposition per block.
#
# ANY input multipliers give a lower bound (from an early stopped solve, another
# solver form, or another load scenario): infeasibility is charged, not assumed
# away. The evaluation is ordinary binary64 arithmetic without rounding error
# terms, so this is a numerical bound, not a proof; `oa_model_safe_bound` has
# the a-priori rounding analysis. The box provenance and the network-to-model
# mapping are not verified by either.

"""One conic constraint `F(x) + g ∈ K` in MOI's row order. Column k of `Ft` holds row k."""
struct _SMCone
    kind::Symbol                       # :psd, :hermitian, :soc, :rsoc, :power, :other
    side::Int                          # matrix side for PSD kinds, else number of rows
    Ft::SparseMatrixCSC{Float64,Int}   # variables × rows
    g::Vector{Float64}
    weight::Vector{Float64}            # MOI scalar product: 2 on off-diagonal PSD rows
    exponent::Float64                  # power cone exponent
    set::Any
    private::Vector{Tuple{Int,Vector{Int},Vector{Float64}}}  # variable, rows, coefficients
end

"""
    SafeBoundProblem(model; box=nothing, scale=1.0)
    SafeBoundProblem(build)            # SDPBuild or BranchFlowSDPBuild

Array form of a conic minimisation `min cᵀx + c₀` over affine rows and conic
constraints, with a box for the variables, as needed by [`multiplier_bound`](@ref)
and [`dual_lower_bound`](@ref). Build it once and evaluate many multipliers.
`scale` converts the model's objective to the reported unit (W for a build).
"""
struct SafeBoundProblem
    variables::Vector{JuMP.VariableRef}
    c::Vector{Float64}
    c0::Float64
    At::SparseMatrixCSC{Float64,Int}   # variables × rows
    rhs::Vector{Tuple{Float64,Float64}}# row value lies in [lower, upper] (constant moved)
    cones::Vector{_SMCone}
    lo::Vector{Float64}
    hi::Vector{Float64}
    diagonal::Vector{Vector{Float64}}  # per cone: upper bounds of PSD diagonals / t, u rows
    scale::Float64                     # objective units per unit of the model's objective
end

"""
Multipliers of a [`SafeBoundProblem`](@ref): one number per affine row, one
vector per conic constraint (MOI dual convention). They need not be feasible.
"""
struct SafeMultipliers
    rows::Vector{Float64}
    cones::Vector{Vector{Float64}}
    row_keys::Vector{UInt}
    cone_keys::Vector{UInt}
    At::SparseMatrixCSC{Float64,Int}   # coefficients, to tell rows with equal keys apart
    scale::Float64
end

_sm_kind(::JuMP.MOI.PositiveSemidefiniteConeTriangle)=:psd
_sm_kind(::JuMP.MOI.HermitianPositiveSemidefiniteConeTriangle)=:hermitian
_sm_kind(::JuMP.MOI.SecondOrderCone)=:soc
_sm_kind(::JuMP.MOI.RotatedSecondOrderCone)=:rsoc
_sm_kind(::JuMP.MOI.PowerCone)=:power
_sm_kind(::JuMP.MOI.AbstractVectorSet)=:other
_sm_side(::Val{:psd},n)=round(Int,(sqrt(8n+1)-1)/2)
_sm_side(::Val{:hermitian},n)=isqrt(n)
_sm_side(::Val,n)=n
# Diagonal row of column j in the column-wise upper triangle.
_sm_diag(j)=j*(j+1)÷2
function _sm_weight(kind,side,n)
    w=ones(n)
    kind in (:psd,:hermitian) || return w
    fill!(w,2.0);for j in 1:side;w[_sm_diag(j)]=1.0;end
    w
end

_sm_terms(f::JuMP.VariableRef)=((f,1.0),)
_sm_terms(f::JuMP.AffExpr)=f.terms
_sm_terms(::Real)=()
_sm_const(f::JuMP.AffExpr)=f.constant
_sm_const(::JuMP.VariableRef)=0.0
_sm_const(f::Real)=Float64(f)

SafeBoundProblem(b::Union{SDPBuild,BranchFlowSDPBuild})=SafeBoundProblem(b.model;scale=b.objective_scale)
function SafeBoundProblem(m::JuMP.Model;box=nothing,scale=1.0)
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("safe bound expects minimization"))
    vars=JuMP.all_variables(m);n=length(vars)
    position=Dict(v=>i for (i,v) in enumerate(vars))
    objective=JuMP.objective_function(m)
    objective isa Union{JuMP.VariableRef,JuMP.AffExpr} || throw(ArgumentError("safe bound expects a linear objective"))
    # Repeated terms never occur: a JuMP AffExpr stores one coefficient per variable.
    c=zeros(n);for (v,a) in _sm_terms(objective);c[position[v]]=a;end
    I=Int[];J=Int[];V=Float64[];rhs=Tuple{Float64,Float64}[]
    raw=Any[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue                  # the box handles these
        for ref in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(ref)
            if S<:JuMP.MOI.AbstractScalarSet
                if F==JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef} && S<:JuMP.MOI.EqualTo
                    for part in (real,imag)              # one real row each
                        f=part(o.func);push!(rhs,(1,1).*(part(o.set.value)-f.constant))
                        for (v,a) in f.terms
                            iszero(a) || (push!(I,position[v]);push!(J,length(rhs));push!(V,a))
                        end
                    end
                    continue
                end
                F==JuMP.AffExpr || throw(ArgumentError("unsupported row type $F"))
                lower,upper=_oa_set_iv(o.set);push!(rhs,(lower-o.func.constant,upper-o.func.constant))
                for (v,a) in o.func.terms
                    iszero(a) || (push!(I,position[v]);push!(J,length(rhs));push!(V,a))
                end
            else
                push!(raw,(o.func,o.set))
            end
        end
    end
    owned=falses(n);cones=_SMCone[]
    # PSD blocks claim their entries before the small cones that use them.
    order=sortperm(raw;by=x->_sm_kind(x[2]) in (:psd,:hermitian) ? 0 : 1)
    for (f,set) in raw[order]
        kind=_sm_kind(set);k=length(f);side=_sm_side(Val(kind),k)
        i=Int[];j=Int[];v=Float64[]
        for (r,e) in enumerate(f),(x,a) in _sm_terms(e)
            iszero(a) || (push!(i,position[x]);push!(j,r);push!(v,a))
        end
        Ft=sparse(i,j,v,n,k);weight=_sm_weight(kind,side,k)
        single=[length(nzrange(Ft,r))==1 for r in 1:k]
        # rows of each variable; private if every one of them holds it alone
        rows=Dict{Int,Vector{Tuple{Int,Float64}}}()
        for r in 1:k,q in nzrange(Ft,r)
            push!(get!(rows,rowvals(Ft)[q],Tuple{Int,Float64}[]),(r,nonzeros(Ft)[q]))
        end
        private=Tuple{Int,Vector{Int},Vector{Float64}}[]
        kind==:other || for x in sort!(collect(keys(rows)))
            owned[x] && continue
            all(t->single[first(t)],rows[x]) || continue
            owned[x]=true;push!(private,(x,first.(rows[x]),last.(rows[x])))
        end
        push!(cones,_SMCone(kind,side,Ft,[_sm_const(e) for e in f],weight,
            set isa JuMP.MOI.PowerCone ? set.exponent : NaN,set,private))
    end
    A=sparse(I,J,V,n,length(rhs));used=c.!=0
    used[I].=true;for K in cones;used[rowvals(K.Ft)].=true;end
    b=box===nothing ? _sm_box(m,vars[used]) : box
    lo=[get(b,v,(-Inf,Inf))[1] for v in vars];hi=[get(b,v,(-Inf,Inf))[2] for v in vars]
    P=SafeBoundProblem(vars,c,objective isa JuMP.AffExpr ? objective.constant : 0.0,
        A,rhs,cones,lo,hi,Vector{Float64}[],scale)
    for K in cones
        rows=K.kind in (:psd,:hermitian) ? _sm_diag.(1:K.side) : K.kind in (:rsoc,:power) ? (1:2) : K.kind==:soc ? (1:1) : (1:0)
        push!(P.diagonal,[_sm_row_upper(P,K,r) for r in rows])
    end
    P
end

# Finite entry boxes recorded by the formulation make interval propagation
# unnecessary: with absorbed residuals only block diagonals are charged.
function _sm_box(m,used)
    entry=get(m.ext,:oa_entry_box,Dict{JuMP.VariableRef,NTuple{2,Float64}}())
    box=Dict{JuMP.VariableRef,NTuple{2,Float64}}()
    for v in used
        lo=JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf
        hi=JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf
        JuMP.is_fixed(v) && (lo=hi=JuMP.fix_value(v))
        e=get(entry,v,(-Inf,Inf));box[v]=(max(lo,e[1]),min(hi,e[2]))
        all(isfinite,box[v]) || return _oa_model_box(m)
    end
    box
end
# Upper bound of a row over the box (strength only: scales and choices).
function _sm_row_upper(P,K,r)
    s=K.g[r]
    for q in nzrange(K.Ft,r)
        x=rowvals(K.Ft)[q];a=nonzeros(K.Ft)[q];s+=a>0 ? a*P.hi[x] : a*P.lo[x]
    end
    max(s,0.0)
end

# Structural keys: the variables of a row and its sense, not its coefficients,
# so multipliers survive a change of loads, limits or prices. A wrong match
# weakens the bound and cannot invalidate it.
_sm_row_key(P,r)=hash((isfinite(P.rhs[r][1]),isfinite(P.rhs[r][2]),view(rowvals(P.At),nzrange(P.At,r))))
_sm_cone_key(K)=hash((K.kind,K.side,rowvals(K.Ft),K.Ft.colptr))
_sm_keys(P)=([_sm_row_key(P,r) for r in axes(P.At,2)],_sm_cone_key.(P.cones))
SafeMultipliers(P::SafeBoundProblem,rows,cones)=
    SafeMultipliers(collect(Float64,rows),[collect(Float64,y) for y in cones],_sm_keys(P)...,P.At,P.scale)

"""Read the solver's duals of `m` in the order of `SafeBoundProblem(m)`."""
function SafeMultipliers(P::SafeBoundProblem,m::JuMP.Model)
    JuMP.has_duals(m) || throw(ArgumentError("the model has no dual solution"))
    rows=Float64[];cones=Vector{Float64}[];psd=Vector{Float64}[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue
        for ref in JuMP.all_constraints(m,F,S)
            S<:JuMP.MOI.AbstractScalarSet ? (d=JuMP.dual(ref);d isa Complex ? push!(rows,real(d),imag(d)) : push!(rows,d)) :
                push!(S<:Union{JuMP.MOI.PositiveSemidefiniteConeTriangle,JuMP.MOI.HermitianPositiveSemidefiniteConeTriangle} ? psd : cones,_oa_conic_dual(m,ref,S))
        end
    end
    SafeMultipliers(P,rows,[psd;cones])
end

# Multipliers of `y` rearranged for the problem `P` (unmatched parts are zero,
# which is always valid). Returns the multipliers and the number unmatched.
function _sm_match(P,y::SafeMultipliers)
    rk,ck=_sm_keys(P)
    (P.At==y.At && ck==y.cone_keys) && return y.rows,y.cones,0
    take(keys)=begin
        d=Dict{UInt,Vector{Int}}();for (k,key) in enumerate(keys);push!(get!(d,key,Int[]),k);end
        foreach(reverse!,values(d));d
    end
    rd=take(y.row_keys);cd=take(y.cone_keys);missed=0
    # Rows of parallel devices share variables and sense, and their order may
    # change between scenarios: take the row with the closest coefficients.
    distance(r,s)=begin
        a=view(nonzeros(P.At),nzrange(P.At,r));b=view(nonzeros(y.At),nzrange(y.At,s))
        na=norm(a);nb=norm(b);iszero(na*nb) ? 0.0 : sum(abs2(a[i]/na-b[i]/nb) for i in eachindex(a))
    end
    rows=zeros(length(rk));wanted=Dict{UInt,Vector{Int}}()
    for (r,k) in enumerate(rk);push!(get!(wanted,k,Int[]),r);end
    for (k,need) in wanted
        q=get(rd,k,Int[])
        if length(q)<=1 && length(need)==1
            isempty(q) ? (missed+=1) : (rows[need[1]]=y.rows[q[1]])
            continue
        end
        reverse!(q)
        pairs=sort!([(distance(r,s),i,j) for (i,r) in enumerate(need) for (j,s) in enumerate(q)])
        doner=falses(length(need));dones=falses(length(q))
        for (_,i,j) in pairs
            (doner[i] || dones[j]) && continue
            rows[need[i]]=y.rows[q[j]];doner[i]=dones[j]=true
        end
        missed+=count(!,doner)
    end
    cones=map(eachindex(ck)) do k
        q=get(cd,ck[k],Int[]);isempty(q) ? (missed+=1;zeros(length(P.cones[k].g))) : y.cones[pop!(q)]
    end
    rows,cones,missed
end

_sm_sign(y,(lower,upper))=!isfinite(y) ? 0.0 : (!isfinite(lower) && y>0) || (!isfinite(upper) && y<0) ? 0.0 : y

# ---- Charges: upper bounds of −⟨y, F(x)+g⟩ over F(x)+g ∈ K with bounded diagonal ----

# X ⪰ 0 with X_ii ≤ u_i. With X' = D⁻¹XD⁻¹, D = diag(√u), and S = DYD:
# ⟨Y,X⟩ = ⟨S,X'⟩ ≥ −n|λmin(S)|, and ≥ Σ_{λ<0} λᵢ(Σⱼ|vᵢⱼ|)² since |X'_jk| ≤ 1.
function _sm_psd_charge(S)
    E=eigen!(Hermitian(S));λ=E.values
    λ[1]>=0 && return 0.0
    clipped=0.0
    for i in eachindex(λ);λ[i]<0 || break;clipped-=λ[i]*sum(abs,view(E.vectors,:,i))^2;end
    min(-λ[1]*length(λ),clipped)
end
function _sm_matrix(K,y,d)
    n=K.side
    S=zeros(K.kind==:hermitian ? ComplexF64 : Float64,n,n);k=0
    for j in 1:n,i in 1:j;k+=1;S[i,j]=y[k]*d[i]*d[j];end
    K.kind==:hermitian && for j in 1:n,i in 1:j-1;k+=1;S[i,j]+=im*(y[k]*d[i]*d[j]);end
    S                                                     # upper triangle
end
# min over 0 ≤ t ≤ T, 0 ≤ u ≤ U of a·t + b·u − 2γ√(tu) (homogeneous: a negative
# minimum lies on t = T or u = U).
function _sm_rsoc_charge(a,b,γ,T,U)
    face(a,b,T,U)=(r=b>0 ? min(γ*sqrt(T)/b,sqrt(U)) : sqrt(U);a*T+b*r^2-2γ*sqrt(T)*r)
    max(0.0,-face(a,b,T,U),-face(b,a,U,T))
end
# The same for a·u + b·v − c·u^α·v^(1−α).
function _sm_power_charge(a,b,c,α,U,V)
    f(u,v)=a*u+b*v-c*u^α*v^(1-α)
    v=b>0 ? min((c*(1-α)/b)^(1/α)*U,V) : V
    u=a>0 ? min((c*α/a)^(1/(1-α))*V,U) : U
    max(0.0,-f(U,v),-f(u,V))
end

function _sm_charge(K::_SMCone,y,u)
    K.kind in (:psd,:hermitian) && return _sm_psd_charge(_sm_matrix(K,y,sqrt.(u)))
    K.kind==:soc && return max(0.0,norm(view(y,2:length(y)))-y[1])*u[1]
    K.kind==:rsoc && return _sm_rsoc_charge(y[1],y[2],norm(view(y,3:length(y)))/sqrt(2),u[1],u[2])
    _sm_power_charge(y[1],y[2],abs(y[3]),K.exponent,u[1],u[2])
end

# Without a bounded diagonal the multiplier itself must be in the dual cone.
function _sm_project(K::_SMCone,y)
    if K.kind in (:psd,:hermitian)
        E=eigen!(Hermitian(_sm_matrix(K,y,ones(K.side))));E.values[1]>=0 && return y
        R=E.vectors*Diagonal(max.(E.values,0.0))*E.vectors';n=K.side
        re=[real(R[i,j]) for j in 1:n for i in 1:j]
        return K.kind==:psd ? re : [re;[imag(R[i,j]) for j in 1:n for i in 1:j-1]]
    end
    K.kind==:soc && return (z=_oa_proj_soc(y[1],y[2:end]);[z[1];z[2]])
    K.kind==:rsoc && return _oa_proj_rsoc(y)
    a,b=max(y[1],0.0),max(y[2],0.0);α=K.exponent;cap=(a/α)^α*(b/(1-α))^(1-α)
    [a,b,clamp(y[3],-cap,cap)]
end

"""
    multiplier_bound(problem, multipliers)
        -> (; bound, finite, unboxed, residual, charge, unmatched)

Lower bound of `problem` from any [`SafeMultipliers`](@ref): from its own solve,
an unfinished solve, another solver, or another scenario of the same network.
Dual residuals are absorbed by the conic multipliers where the model allows it;
the violation of the dual cones that remains is charged against the block
diagonals (`charge`, in the units of `bound`) and any leftover residual against
the box. No feasibility of the multipliers is assumed.

The cost is one eigendecomposition per PSD block; no optimisation problem is
solved. `residual` is the largest residual left for the box, `unboxed` the
number of variables or cones with an unbounded charge, and `unmatched` the
number of rows and cones that found no multiplier. Ordinary floating-point
arithmetic: use `oa_model_safe_bound` where rounding errors must be bounded.
"""
function multiplier_bound(P::SafeBoundProblem,y::SafeMultipliers)
    rows,cones,unmatched=_sm_match(P,y);scale=P.scale
    if y.scale!=scale;f=y.scale/scale;rows=rows.*f;cones=[z.*f for z in cones];end
    b=_sm_evaluate(P,rows,cones)
    (bound=b.bound*scale,finite=isfinite(b.bound),unboxed=b.unboxed,
        residual=b.residual,charge=b.charge*scale,unmatched)
end

function _sm_evaluate(P::SafeBoundProblem,rows0,cones0)
    rows=[_sm_sign(y,s) for (y,s) in zip(rows0,P.rhs)]
    cones=[K.kind!=:other && all(isfinite,y) ? copy(y) : zeros(length(y)) for (K,y) in zip(P.cones,cones0)]
    base=P.c-P.At*rows;r=copy(base)
    for (K,y) in zip(P.cones,cones);mul!(r,K.Ft,K.weight.*y,-1.0,1.0);end
    for (K,y) in zip(P.cones,cones), (x,ks,fs) in K.private
        s=sum(K.weight[k]*f^2 for (k,f) in zip(ks,fs))
        for (k,f) in zip(ks,fs);y[k]+=r[x]*f/s;end
    end
    # Residuals are recomputed from the final multipliers, never assumed zero.
    r=base;bound=P.c0;charge=0.0;unboxed=0
    for (w,(lower,upper)) in zip(rows,P.rhs);iszero(w) || (bound+=w*(w>0 ? lower : upper));end
    for (K,y,u) in zip(P.cones,cones,P.diagonal)
        K.kind==:other && continue
        if all(isfinite,u);charge+=_sm_charge(K,y,u) else;y=_sm_project(K,y);end
        w=K.weight.*y;mul!(r,K.Ft,w,-1.0,1.0);bound-=dot(w,K.g)
    end
    for (x,a) in enumerate(r)
        iszero(a) && continue
        side=a>0 ? P.lo[x] : P.hi[x]
        isfinite(side) ? (bound+=a*side) : (unboxed+=1)
    end
    residual=maximum(abs,r;init=0.0)
    bound=unboxed>0 || isnan(bound-charge) ? -Inf : bound-charge
    (;bound,unboxed,residual,charge)
end

# ---- Explicit dual ----

"""
    dual_model(problem, optimizer) -> (; model, rows, cones)

The conic dual of `problem` (its box is not used) as a JuMP model: one equality
per primal variable, so a primal whose blocks share few variables gives a small
linear system in solvers that take matrix variables (Mosek).
"""
function dual_model(P::SafeBoundProblem,optimizer)
    D=JuMP.Model(optimizer);JuMP.set_silent(D);n=length(P.c)
    y=JuMP.@variable(D,[1:length(P.rhs)])
    e=[JuMP.AffExpr(c) for c in P.c];objective=JuMP.AffExpr(P.c0)
    for (k,(lower,upper)) in enumerate(P.rhs)
        if lower==upper
            JuMP.add_to_expression!(objective,lower,y[k])
        elseif !isfinite(upper);JuMP.set_lower_bound(y[k],0);JuMP.add_to_expression!(objective,lower,y[k])
        elseif !isfinite(lower);JuMP.set_upper_bound(y[k],0);JuMP.add_to_expression!(objective,upper,y[k])
        else throw(ArgumentError("interval rows are not supported in the explicit dual"))
        end
        for q in nzrange(P.At,k);JuMP.add_to_expression!(e[rowvals(P.At)[q]],-nonzeros(P.At)[q],y[k]);end
    end
    cones=map(P.cones) do K
        k=length(K.g)
        z=if K.kind==:psd
            Y=JuMP.@variable(D,[1:K.side,1:K.side],PSD);[Y[i,j] for j in 1:K.side for i in 1:j]
        elseif K.kind==:other
            throw(ArgumentError("no dual available for a constraint in $(typeof(K.set))"))
        else
            v=JuMP.@variable(D,[1:k])
            # (u,v,w) is in the dual power cone iff (u/α, v/(1−α), w) is in the power cone.
            K.kind==:power ? JuMP.@constraint(D,[v[1]/K.exponent,v[2]/(1-K.exponent),v[3]] in K.set) :
                JuMP.@constraint(D,v in JuMP.MOI.dual_set(K.set))
            v
        end
        for r in 1:k
            iszero(K.g[r]) || JuMP.add_to_expression!(objective,-K.weight[r]*K.g[r],z[r])
            for q in nzrange(K.Ft,r)
                JuMP.add_to_expression!(e[rowvals(K.Ft)[q]],-K.weight[r]*nonzeros(K.Ft)[q],z[r])
            end
        end
        z
    end
    for f in e;isempty(f.terms) && iszero(f.constant) || JuMP.@constraint(D,f==0);end
    JuMP.@objective(D,Max,objective)
    (model=D,rows=y,cones=cones)
end

"""
    dual_lower_bound(problem, optimizer; solver_options=())
        -> (; bound, multipliers, status, solver_bound, build_seconds, solve_seconds, bound_seconds, evaluation)

Solve the explicit dual of `problem` and evaluate [`multiplier_bound`](@ref) at
the result. The bound holds for any solver status that returns a point;
`solver_bound` is the solver's own objective, which can exceed the optimum.
"""
function dual_lower_bound(P::SafeBoundProblem,optimizer;solver_options=())
    build=@elapsed D=dual_model(P,optimizer)
    _set_solver_options!(D.model,solver_options)
    solve=@elapsed JuMP.optimize!(D.model)
    status=JuMP.termination_status(D.model)
    if !JuMP.has_values(D.model)
        return (bound=-Inf,multipliers=nothing,status,solver_bound=NaN,build_seconds=build,
            solve_seconds=solve,bound_seconds=0.0,evaluation=nothing)
    end
    check=@elapsed begin
        y=SafeMultipliers(P,JuMP.value.(D.rows),[JuMP.value.(z) for z in D.cones])
        s=multiplier_bound(P,y)
    end
    (bound=s.bound,multipliers=y,status,solver_bound=JuMP.objective_value(D.model)*P.scale,
        build_seconds=build,solve_seconds=solve,bound_seconds=check,evaluation=s)
end

# ---- One call ----

"""
    sdp_bound_solver_options(solver; tol=1e-10, threads=nothing)

Solver options of `sdp_lower_bound`: interior-point tolerances for `:mosek`; for
`:clarabel`, `oa_solver_options` with static regularization `1e-5`, which gave
tighter bounds on ENWL feeders than `1e-7`.
"""
sdp_bound_solver_options(solver::Symbol;tol=1e-10,threads=nothing)=
    solver==:mosek ? (;(Symbol("MSK_DPAR_INTPNT_CO_TOL_",k)=>tol for k in (:REL_GAP,:PFEAS,:DFEAS,:MU_RED))...,
        (threads===nothing ? (;) : (;MSK_IPAR_NUM_THREADS=threads))...) :
    solver==:clarabel ? merge(oa_solver_options(:clarabel),(static_regularization_constant=1e-5,)) :
    throw(ArgumentError("no bound profile for :$solver"))

"""
    sdp_lower_bound(input, optimizer; options=(;), solver_options=nothing, form=:auto,
                    dispatch_secants=(true,))
        -> (; bound, best, runs, problem, multipliers, build, missing_limits)

Lower bound (W) of the OPF from IVRSDP, without a primal recovery. Every run is
evaluated by [`multiplier_bound`](@ref), so an unfinished or slightly infeasible
dual still gives a bound.

- `form=:dual` builds the cliques with shared entries
  (`consistency=:substituted`) and solves the explicit dual. This suits solvers
  with matrix variables; `:auto` takes it for Mosek.
- `form=:primal` solves the model with linked cliques (`consistency=:local`) as
  built; `:auto` takes it for every other solver, such as Clarabel.

`solver_options=nothing` applies `sdp_bound_solver_options` for Mosek and
Clarabel. `options` are `SDPOptions` keywords.

`dispatch_secants` lists the variants to solve; the largest bound is returned.
The cuts are on by default; `(false, true)` also solves without them, which can
pay where the relaxation is already exact and only solver accuracy matters.

`problem` and `multipliers` belong to the best run. For another scenario of the
same network, `multiplier_bound(SafeBoundProblem(build2), multipliers)` gives a
bound without a solve, if `build2` uses the same options.

`missing_limits` is empty when the network data bound every voltage and current.
Otherwise each entry names coordinates that no limit bounds; the bound is then
usually `-Inf`, and a warning repeats the entries.
"""
function sdp_lower_bound(input,optimizer;options=(;),solver_options=nothing,form::Symbol=:auto,dispatch_secants=(true,))
    form in (:auto,:dual,:primal) || throw(ArgumentError("form must be :auto, :dual or :primal"))
    isempty(dispatch_secants) && throw(ArgumentError("dispatch_secants must list at least one variant"))
    haskey(options,:dispatch_secants) && throw(ArgumentError("pass dispatch_secants to sdp_lower_bound, not in options"))
    solver=JuMP.MOI.get(JuMP.MOI.instantiate(optimizer),JuMP.MOI.SolverName())
    dual=form==:dual || (form==:auto && solver=="Mosek")
    solver_options===nothing && (solver_options=solver=="Mosek" ? sdp_bound_solver_options(:mosek) :
        solver=="Clarabel" ? sdp_bound_solver_options(:clarabel) : ())
    runs=NamedTuple[];best=nothing
    for secants in dispatch_secants
        build_seconds=@elapsed build=build_sdp_opf(input,nothing;
            options=SDPOptions(;consistency=dual ? :substituted : :local,options...,dispatch_secants=secants))
        secants && build.numerical_diagnostics[:dispatch_secants]==0 && !isempty(runs) && continue
        problem_seconds=@elapsed P=SafeBoundProblem(build)
        if dual
            r=dual_lower_bound(P,optimizer;solver_options)
        else
            JuMP.set_optimizer(build.model,optimizer);JuMP.set_silent(build.model)
            _set_solver_options!(build.model,solver_options)
            solve=@elapsed JuMP.optimize!(build.model)
            y=JuMP.has_duals(build.model) ? SafeMultipliers(P,build.model) : nothing
            check=@elapsed s=y===nothing ? nothing : multiplier_bound(P,y)
            r=(bound=s===nothing ? -Inf : s.bound,multipliers=y,status=JuMP.termination_status(build.model),
                solver_bound=y===nothing ? NaN : JuMP.dual_objective_value(build.model)*P.scale,build_seconds=0.0,
                solve_seconds=solve,bound_seconds=check,evaluation=s)
        end
        run=(dispatch_secants=secants,form=dual ? :dual : :primal,bound=r.bound,status=string(r.status),
            solver_bound=r.solver_bound,build_seconds=build_seconds+problem_seconds+r.build_seconds,
            solve_seconds=r.solve_seconds,bound_seconds=r.bound_seconds)
        push!(runs,run)
        if best===nothing || r.bound>best.run.bound
            best=(;run,problem=P,multipliers=r.multipliers,build)
        end
    end
    missing_limits=best.build.numerical_diagnostics[:missing_limits]
    best.run.bound==-Inf && !isempty(missing_limits) &&
        @warn "The lower bound is -Inf because the network data leave part of the state unbounded: "*join(missing_limits,"; ")
    (bound=best.run.bound,best=best.run,runs,problem=best.problem,multipliers=best.multipliers,build=best.build,missing_limits)
end
