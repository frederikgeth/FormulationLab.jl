# Verified upper bound on the IVRNLP optimum from a local solution (finding 52).
#
# A lower bound alone does not bracket the global optimum: that also needs a
# feasible point whose objective is known, LB ≤ OPT ≤ UB. Ipopt's candidate is
# feasible only within its tolerance. This file proves that an exactly feasible
# point exists next to it and bounds its objective:
#
#  1. Controls: fixed variables and variables with explicit bounds (DER set
#     points etc.) are fixed at the candidate, clamped exactly into their bounds.
#     The remaining "dependent" variables must match the equality count.
#  2. Newton-refine the dependent variables on the equalities (sparse LU).
#  3. Krawczyk test on X = x̃_D ± r: with C ≈ J_D(x̃)⁻¹,
#     K(X) = x̃ − C F(x̃) + (I − C J(X))(X − x̃) ⊂ int X  ⇒  F has a unique zero in X.
#     F is quadratic, so J(X) is enclosed by J(x̃) plus Σ|aᵢⱼ| rⱼ per entry.
#     C is the dense inverse; for large models a norm-based contraction test
#     (verified σmin from a sparse Cholesky of J̃ᵀJ̃) replaces it.
#  4. Every quadratic inequality and the objective are bounded over X by
#     f(x̃) + |∇f(x̃)|ᵀr + Σ|aᵢⱼ| rᵢ rⱼ, which is exact for quadratics.
#  5. If an inequality fails (an active limit with no slack), the inequalities
#     are shifted inward by δ, the NLP is re-solved warm, the limits restored,
#     and steps 1–4 repeated with the original limits.
#
# Rounding: every floating-point quantity carries an a-priori error bound for
# IEEE round-to-nearest (|fl(Σ) − Σ| ≤ γ_k Σ|terms|, γ_k = ku/(1−ku), any
# summation order and FMA; dense products via γ_n|C||J|), plus floatmin terms
# against underflow. No directed rounding is used.
#
# Evidence level (see frederikgeth/BMOPFTools.jl#590): the existence proof and
# the objective bound are relative to the model *as stored in JuMP*: the
# coefficients JuMP holds after building and normalising the constraints. Not
# verified: the mapping from network data to those coefficients, the
# conversion to SI units, BLAS conformance to the classical error bound (no
# Strassen-type algorithms), and the implementation itself (not independently
# audited). `verified=true` means "verified under these stated assumptions".

struct _VRow
    qi::Vector{Int};qj::Vector{Int};qa::Vector{Float64}   # Σ a·x_i·x_j (i == j allowed)
    li::Vector{Int};la::Vector{Float64}                    # Σ l·x_i
    c::Float64;rhs::Float64                                # f(x) = quad + lin + c − rhs
    sense::Int8                                            # 0: = 0, 1: ≤ 0, −1: ≥ 0
    ref::Any
end

const _VU=eps()/2
_vγ(k)=k*_VU/(1-k*_VU)
_vup(v,k)=v*(1+2_vγ(k))+2floatmin()           # upper bound of a computed sum of k non-negative terms
_vroundup(s,scale)=s+abs(s)*4_VU+scale*4_VU+floatmin()   # absorb the rounding of the final additions

function _vrow(f,rhs,sense,ref,idx)
    qi=Int[];qj=Int[];qa=Float64[];li=Int[];la=Float64[]
    aff=f isa JuMP.QuadExpr ? f.aff : (f isa JuMP.VariableRef ? 1.0*f : f)
    for (v,a) in aff.terms;push!(li,idx[v]);push!(la,a);end
    if f isa JuMP.QuadExpr
        for (p,a) in f.terms;push!(qi,idx[p.a]);push!(qj,idx[p.b]);push!(qa,a);end
    end
    _VRow(qi,qj,qa,li,la,aff.constant,rhs,Int8(sense),ref)
end
_vterms(r)=length(r.qa)+length(r.la)+4

# value at float x and error radius
function _vvalue(r,x)
    s=r.c-r.rhs;a=abs(r.c)+abs(r.rhs)
    @inbounds for t in eachindex(r.qa);xi=x[r.qi[t]];xj=x[r.qj[t]];s+=r.qa[t]*xi*xj;a+=abs(r.qa[t])*abs(xi)*abs(xj);end
    @inbounds for t in eachindex(r.la);s+=r.la[t]*x[r.li[t]];a+=abs(r.la[t])*abs(x[r.li[t]]);end
    k=_vterms(r);s,_vup(_vγ(k)*_vup(a,k),k)
end

# gradient entries (col => (value, abs-sum)) of row r at x
function _vgrad(r,x)
    g=Dict{Int,Tuple{Float64,Float64}}()
    add!(i,v)=(o=get(g,i,(0.0,0.0));g[i]=(o[1]+v,o[2]+abs(v)))
    @inbounds for t in eachindex(r.qa)
        i,j,a=r.qi[t],r.qj[t],r.qa[t]
        i==j ? add!(i,2a*x[i]) : (add!(i,a*x[j]);add!(j,a*x[i]))
    end
    @inbounds for t in eachindex(r.la);add!(r.li[t],r.la[t]);end
    g
end

# Σ |a| r_i r_j over the quadratic terms (r = 0 off the box)
_vquadrad(r,rad)=(s=0.0;@inbounds(for t in eachindex(r.qa);s+=abs(r.qa[t])*rad[r.qi[t]]*rad[r.qj[t]];end);_vup(s,length(r.qa)+1))

# sup over x + [−rad, rad] of the row function (sign-adjusted so that ≤ 0 is feasible)
function _vsup(r,x,rad;sgn=1.0)
    v,e=_vvalue(r,x);k=_vterms(r)
    t=0.0;gr=_vgrad(r,x)
    for (i,(gv,ga)) in gr
        rad[i]==0 && continue
        t+=(abs(gv)+_vup(_vγ(k)*ga,k))*rad[i]
    end
    # length(gr) terms, each with one addition and one product: γ_{length(gr)+2}
    t=_vup(t,length(gr)+2)+_vquadrad(r,rad)
    _vroundup(sgn*v+e+t,abs(v))
end

"""
    verified_upper_bound(build::IVRNLPBuild; solver_options=(), margins=(0.0,1e-9,1e-8,1e-7,1e-6),
                         max_dense=12000, newton_iterations=10, krawczyk=:auto, point=nothing) -> NamedTuple

Prove that an exactly feasible point of the stored IVRNLP model exists next to
the current (solved) candidate, and return an upper bound on its objective,
hence on the global optimum of that model. The bound is verified relative to the
JuMP model as stored, under the listed `assumptions` (network-to-model mapping,
SI scale factor and BLAS conformance are not verified). Combined with a lower
bound this gives LB ≤ OPT ≤ UB.

Method: fix the controls (fixed and explicitly bounded variables) at the
candidate, clamped into their bounds; Newton-refine the dependent variables;
run a Krawczyk existence test with a-priori rounding-error bounds; bound every
quadratic inequality and the objective over the resulting box. If an inequality
has no slack, re-solve with the inequalities shifted inward by each `margins`
value δ (relative to max(1,|rhs|)) and retry.

`krawczyk=:sparse` uses a norm-based contraction test: a verified lower bound
on σmin of the (power-of-two scaled) Jacobian from a sparse Cholesky of J̃ᵀJ̃, and
the Lipschitz constant of the quadratic Jacobian (no dense matrix);
`:dense` uses an explicit inverse (O(n³), limited to `max_dense` dependent
variables); `:auto` (default) tries sparse, then dense if it fails and fits.
The result's `krawczyk` field says which one succeeded.

`point` (default: the current primal values) replaces the candidate by a vector
of values in `JuMP.all_variables` order, e.g. to test a perturbed point; the
model must still have been solved (the `candidate` field is its objective).

Fields: `verified` (true only if every step succeeded), `status`
(`:verified`, `:not_square`, `:too_large`, `:krawczyk_failed`,
`:inequality_violated`, `:solve_failed`), `upper_bound` (W, rounded upward),
`upper_bound_model`, `candidate` (W, the solver objective at entry),
`radius` (max Krawczyk radius), `min_slack` (model units, over all
inequalities and the box), `margin` (δ used), `newton_residual`,
`n_dependent`, `assumptions`, `seconds`.

`verified=true` is relative to the JuMP model as stored (see `assumptions`):
the network-to-model mapping is not verified. If the inward-shift fallback runs,
the build's model is modified and restored, so its solution is dropped:
re-solve it before reading values or duals.
"""
function verified_upper_bound(build::IVRNLPBuild;solver_options=(),margins=(0.0,1e-9,1e-8,1e-7,1e-6),
        max_dense::Int=12000,newton_iterations::Int=10,krawczyk::Symbol=:auto,point=nothing)
    krawczyk in (:auto,:sparse,:dense) || throw(ArgumentError("krawczyk must be :auto, :sparse or :dense"))
    t0=time();m=build.model
    JuMP.has_values(m) || throw(ArgumentError("solve the IVRNLP build first"))
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("expected a minimisation objective"))
    scale=_ivrn_objective_scale(build.options);cand=JuMP.objective_value(m)*scale
    allv=JuMP.all_variables(m);N=length(allv);idx=Dict(v=>i for (i,v) in enumerate(allv))
    eqs=_VRow[];ineqs=_VRow[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue
        F in (JuMP.AffExpr,JuMP.QuadExpr) || throw(ArgumentError("unsupported constraint function $F"))
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c);s=o.set
            if s isa JuMP.MOI.EqualTo;push!(eqs,_vrow(o.func,s.value,0,c,idx))
            elseif s isa JuMP.MOI.LessThan;push!(ineqs,_vrow(o.func,s.upper,1,c,idx))
            elseif s isa JuMP.MOI.GreaterThan;push!(ineqs,_vrow(o.func,s.lower,-1,c,idx))
            elseif s isa JuMP.MOI.Interval;push!(ineqs,_vrow(o.func,s.upper,1,c,idx));push!(ineqs,_vrow(o.func,s.lower,-1,c,idx))
            else throw(ArgumentError("unsupported constraint set $(typeof(s))")) end
        end
    end
    obj=_vrow(JuMP.objective_function(m),0.0,0,nothing,idx)
    ctrl=[i for i in 1:N if JuMP.is_fixed(allv[i]) || JuMP.has_lower_bound(allv[i]) || JuMP.has_upper_bound(allv[i])]
    D=setdiff(1:N,ctrl);nD=length(D);posD=zeros(Int,N);posD[D]=1:nD
    assumptions=["existence and bounds are relative to the JuMP model as stored (network→model mapping not verified)",
                 "SI conversion of the objective (×$(scale)) rounded upward but the scale itself is not verified",
                 "a-priori IEEE round-to-nearest error bounds; BLAS assumed to satisfy the classical γ_n bound",
                 "implementation not independently audited"]
    base=(candidate=cand,n_dependent=nD,assumptions)
    fail(st;kw...)=merge(base,(verified=false,status=st,upper_bound=Inf,upper_bound_model=Inf,radius=NaN,min_slack=NaN,
        margin=NaN,newton_residual=NaN,krawczyk=:none,seconds=time()-t0),(;kw...))
    nD==length(eqs) || return fail(:not_square)
    krawczyk==:dense && nD>max_dense && return fail(:too_large)
    point===nothing || length(point)==N || throw(ArgumentError("point must have one value per model variable"))
    last=fail(:solve_failed);xs=point===nothing ? [JuMP.value(v) for v in allv] : Float64.(collect(point))
    for δ in margins
        if δ>0
            for r in ineqs
                JuMP.constraint_object(r.ref).set isa JuMP.MOI.Interval && continue
                JuMP.set_normalized_rhs(r.ref,r.rhs-r.sense*δ*max(1.0,abs(r.rhs)))
            end
            for (i,v) in enumerate(allv);JuMP.is_fixed(v) || JuMP.set_start_value(v,xs[i]);end   # warm start from the last solution read
            ok=try solve_ivr_nlp_opf(build;solver_options).solve.optimal catch;false end
            ok && (xs=[JuMP.value(v) for v in allv])   # read before restoring: modifying the model drops its solution
            for r in ineqs   # restore the original limits exactly
                JuMP.constraint_object(r.ref).set isa JuMP.MOI.Interval || JuMP.set_normalized_rhs(r.ref,r.rhs)
            end
            ok || continue
        end
        res=_vub_attempt(xs,allv,ctrl,D,posD,eqs,ineqs,obj,newton_iterations,krawczyk,max_dense)
        last=merge(base,res,(margin=δ,upper_bound=res.verified ? _vroundup(res.upper_bound_model*scale,0.0) : Inf,seconds=time()-t0))
        last.verified && return last
    end
    last
end

function _vub_attempt(xs,allv,ctrl,D,posD,eqs,ineqs,obj,iters,krawczyk,max_dense)
    N=length(allv);nD=length(D)
    x=copy(xs)
    for i in ctrl
        v=allv[i]
        if JuMP.is_fixed(v);x[i]=JuMP.fix_value(v);continue;end
        JuMP.has_lower_bound(v) && (x[i]=max(x[i],JuMP.lower_bound(v)))
        JuMP.has_upper_bound(v) && (x[i]=min(x[i],JuMP.upper_bound(v)))
    end
    function jac(x)
        I=Int[];J=Int[];V=Float64[];A=Float64[]
        for (k,r) in enumerate(eqs), (i,(gv,ga)) in _vgrad(r,x)
            posD[i]==0 && continue
            push!(I,k);push!(J,posD[i]);push!(V,gv);push!(A,_vγ(_vterms(r))*ga)
        end
        SparseArrays.sparse(I,J,V,nD,nD),SparseArrays.sparse(I,J,A,nD,nD)
    end
    Fv=[_vvalue(r,x)[1] for r in eqs];best=norm(Fv,Inf)
    for _ in 1:iters
        Jm,_=jac(x);Fl=lu(Jm;check=false);issuccess(Fl) || break
        xn=copy(x);xn[D].-=Fl\Fv
        Fn=[_vvalue(r,xn)[1] for r in eqs];nn=norm(Fn,Inf)
        nn<best || break
        x,Fv,best=xn,Fn,nn
    end
    Fe=[_vvalue(r,x)[2] for r in eqs]
    Js,Jerr=jac(x);Jerr=_vup.(Jerr,8)
    rad=zeros(N)
    jvar(r)=(rad[D]=r;[2*_vquadrad(e,rad) for e in eqs])   # Σ_j |J(X) − J(x̃)|_kj r_j
    ok,r,used=false,fill(NaN,nD),:none
    if krawczyk in (:sparse,:auto)
        ok,r=_vub_krawczyk_sparse(Js,Jerr,Fv,Fe,eqs,posD);used=:sparse
    end
    if !ok && (krawczyk==:dense || (krawczyk==:auto && nD<=max_dense))
        ok,r=_vub_krawczyk_dense(Js,Jerr,Fv,Fe,jvar);used=:dense
    end
    ok || return (verified=false,status=:krawczyk_failed,upper_bound_model=Inf,radius=maximum(r),min_slack=NaN,newton_residual=best,krawczyk=used)
    rad.=0;rad[D]=r
    worst=-Inf
    for e in ineqs;worst=max(worst,_vsup(e,x,rad;sgn=Float64(e.sense)));end
    # D-variable bounds: none by construction (bounded variables are controls).
    ub=_vsup(obj,x,rad)
    worst<=0 || return (verified=false,status=:inequality_violated,upper_bound_model=Inf,radius=maximum(r),min_slack=-worst,newton_residual=best)
    (verified=true,status=:verified,upper_bound_model=ub,radius=maximum(r),min_slack=-worst,newton_residual=best,krawczyk=used)
end

# Krawczyk iteration: find r with CF + R(r) < r componentwise (ε-inflation).
function _vub_krawczyk_iterate(CF,R)
    r=10 .*CF.+floatmin()
    for _ in 1:20
        s=_vup.(CF.+R(r),2)   # the final addition, rounded up
        all(isfinite,s) || return false,s
        all(s.<r) && return true,r
        r=2 .*s.+1e-300
    end
    false,r
end

# Dense: C = fl(J⁻¹), |I − CJ| via γ_n|C||J|.
function _vub_krawczyk_dense(Js,Jerr,Fv,Fe,jvar)
    nD=size(Js,1);Jm=Matrix(Js)
    C=try inv(Jm) catch;return false,fill(Inf,nD) end
    aC=abs.(C)
    B=I-C*Jm;Bub=abs.(B).+_vγ(nD+2).*(aC*abs.(Jm));for i in 1:nD;Bub[i,i]+=_vγ(nD+2);end
    Bub=_vup.(Bub,nD+4)
    CF=_vup.(abs.(C*Fv).+_vγ(nD+2).*(aC*abs.(Fv)).+aC*Fe,2nD+4)
    R(r)=_vup.(Bub*r.+aC*_vup.(Jerr*r.+jvar(r),nD+4),2nD+4)
    _vub_krawczyk_iterate(CF,R)
end

# Sparse: norm-based contraction (Newton–Kantorovich type) without forming any inverse.
# Scale exactly by powers of two, z = Dc⁻¹x_D, F̃ = Dr·F, J̃ = Dr·J·Dc. With β ≥ ‖J̃(x̃)⁻¹‖₂
# and L ≥ the Lipschitz constant of J̃ (F quadratic: J̃(z) − J̃(z') = [Dr_k Dc Q_k Dc (z − z')]_k,
# so L = √Σ_k Dr_k²‖Dc Q_k Dc‖_F²), the map z ↦ z − J̃(z̃)⁻¹F̃(z) sends the ball B(z̃, ρ)
# into itself and contracts if β‖F̃(z̃)‖ + βLρ² < ρ (Banach fixed point): F has a unique
# zero with |x_i − x̃_i| ≤ Dc_i ρ. β comes from a verified lower bound on λmin(J̃ᵀJ̃):
# a floating-point Cholesky of fl(J̃ᵀJ̃) − cI that succeeds gives
# λmin ≥ c − γ_{k+1}‖L‖_F² − (error of forming J̃ᵀJ̃) − (shift rounding)
# (Demmel's backward error bound; cf. Rump, BIT 46 (2006) 433–452), and
# σmin(J̃ exact) ≥ σmin(J̃ float) − ‖J̃err‖₂.
# ‖M‖₂ ≤ √(‖M‖₁‖M‖∞). ‖M‖₁ is a sum of at most (max nnz per column) absolute values,
# ‖M‖∞ of at most (max nnz per row); (1+4u) covers the product and the square root.
_vmaxnnz(M)=max(maximum(diff(SparseArrays.getcolptr(M));init=0),1)   # max nnz per column
function _vnorm2ub(M)
    M=SparseArrays.sparse(M)
    kc=_vmaxnnz(M);kr=_vmaxnnz(SparseArrays.sparse(transpose(M)))
    sqrt(_vup(opnorm(M,1),kc)*_vup(opnorm(M,Inf),kr))*(1+4_VU)
end
function _vub_krawczyk_sparse(Js,Jerr,Fv,Fe,eqs,posD)
    nD=size(Js,1);bad=(false,fill(Inf,nD))
    rowmax=zeros(nD);for (i,j,v) in zip(SparseArrays.findnz(Js)...);rowmax[i]=max(rowmax[i],abs(v));end
    any(iszero,rowmax) && return bad
    dr=[exp2(-exponent(v)) for v in rowmax]
    Jr=SparseArrays.Diagonal(dr)*Js
    colmax=zeros(nD);for (i,j,v) in zip(SparseArrays.findnz(Jr)...);colmax[j]=max(colmax[j],abs(v));end
    any(iszero,colmax) && return bad
    dc=[exp2(-exponent(v)) for v in colmax]
    Jt=Jr*SparseArrays.Diagonal(dc);Jte=SparseArrays.Diagonal(dr)*Jerr*SparseArrays.Diagonal(dc)   # exact (powers of two)
    # λmin estimate of J̃ᵀJ̃ by inverse iteration with the sparse LU
    Fl=try lu(Jt;check=false) catch;return bad end
    issuccess(Fl) || return bad
    v=ones(nD)./sqrt(nD);μ=0.0
    for _ in 1:30
        w=Fl\(transpose(Fl)\v);nw=norm(w);nw>0 && isfinite(nw) || return bad
        μ=1/nw;v=w./nw
    end
    A=SparseArrays.sparse(transpose(Jt)*Jt)
    aJ=abs.(Jt)
    # entries of fl(|J̃|ᵀ|J̃|) are sums of at most (max nnz per column of J̃) products:
    # the computed values understate the exact ones by at most that γ factor
    errA=_vγ(nD+2)*_vup(_vnorm2ub(SparseArrays.sparse(transpose(aJ)*aJ)),_vmaxnnz(aJ)+1)
    dmax=maximum(abs,SparseArrays.diag(A))
    c=0.5*μ;λlb=-Inf
    for _ in 1:12
        As=A-c*I
        C=try cholesky(Symmetric(As);check=false) catch;nothing end
        if C!==nothing && issuccess(C)
            Lf=SparseArrays.sparse(C.L);k=maximum(diff(SparseArrays.getcolptr(SparseArrays.sparse(transpose(Lf)))))
            fro2=_vup(sum(abs2,SparseArrays.nonzeros(Lf)),SparseArrays.nnz(Lf)+1)
            λlb=c-_vup(_vγ(k+1)*fro2+errA+4_VU*(dmax+c),4)
            λlb>0 && break
        end
        c/=4
    end
    λlb>0 || return bad
    σ=sqrt(λlb)*(1-4_VU)-_vnorm2ub(Jte)
    σ>0 || return bad
    β=(1/σ)*(1+4_VU)
    nF=sqrt(_vup(sum(abs2,dr.*_vup.(abs.(Fv).+Fe,2)),nD+1))*(1+4_VU)
    L2=0.0
    for (k,e) in enumerate(eqs)
        s2=0.0
        for t in eachindex(e.qa)
            i,j=posD[e.qi[t]],posD[e.qj[t]];(i==0 || j==0) && continue
            a=e.qa[t]*dc[i]*dc[j]
            s2+=i==j ? 4a^2 : 2a^2
        end
        L2+=dr[k]^2*s2
    end
    Lc=sqrt(_vup(L2,sum(e->length(e.qa),eqs)+2))*(1+4_VU)   # one square per term plus the summation
    ρ=2*β*nF*(1+4_VU)
    lhs=_vup(β*nF+β*Lc*ρ^2,5)   # four products and one addition
    lhs<ρ || return bad
    true,_vup.(dc.*ρ,1)
end
