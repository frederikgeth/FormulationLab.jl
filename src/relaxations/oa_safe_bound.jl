# Certified lower bounds from approximate duals (Neumaier–Shcherbina style).
#
# For min cᵀx + c₀ s.t. fᵢ(x) ∈ Cᵢ with x in a box, and any yᵢ ∈ Cᵢ*,
#   L(x, y) = cᵀx + c₀ − Σᵢ ⟨yᵢ, fᵢ(x)⟩ ≤ cᵀx + c₀   for every feasible x,
# so min_{x ∈ box} L(x, y) is a valid lower bound. The solver's multipliers are
# only projected onto Cᵢ*; nothing depends on its termination status. A
# variable with a nonzero reduced coefficient and an infinite box side makes
# the bound -Inf (reported, never hidden).

"""Project onto the second-order cone {(t, x) : ‖x‖ ≤ t}."""
function _oa_proj_soc(t::Float64,x::AbstractVector{Float64})
    n=norm(x)
    n<=t && return (t,collect(x))
    n<=-t && return (0.0,zero(x))
    a=(t+n)/2
    (a,(a/n).*x)
end
"""Project onto the rotated cone {(t, u, x) : 2tu ≥ ‖x‖², t, u ≥ 0}."""
function _oa_proj_rsoc(v::AbstractVector{Float64})
    t,u=v[1],v[2];x=v[3:end]
    s,r=_oa_proj_soc((t+u)/sqrt(2),[(t-u)/sqrt(2);x])
    [(s+r[1])/sqrt(2);(s-r[1])/sqrt(2);r[2:end]]
end

"""
Multipliers for the rows of a `PositiveSemidefiniteConeTriangle` constraint
(upper triangle, column by column) from its MOI dual. MOI's set scalar product
doubles off-diagonal entries, so the dual vector read as a symmetric matrix Ŷ
must be PSD. Ŷ's negative eigenvalues are clipped, and the returned weights
(Ŷᵢᵢ on diagonal rows, 2Ŷᵢⱼ on off-diagonal rows) give Σₖ wₖ fₖ = ⟨Ŷ, M⟩ ≥ 0
for every PSD M: valid whatever the solver returned.
"""
function _oa_proj_psd_triangle(y::AbstractVector{Float64})
    n=round(Int,(sqrt(8length(y)+1)-1)/2);Y=zeros(n,n);k=0
    for j in 1:n,i in 1:j;k+=1;Y[i,j]=Y[j,i]=y[k];end
    E=LinearAlgebra.eigen(LinearAlgebra.Symmetric(Y))
    P=E.vectors*LinearAlgebra.Diagonal(max.(E.values,0.0))*E.vectors'
    out=similar(y);k=0
    for j in 1:n,i in 1:j;k+=1;out[k]=i==j ? P[i,i] : P[i,j]+P[j,i];end
    out
end

_oa_proj_dual(y::Float64,::JuMP.MOI.GreaterThan)=max(y,0.0)
_oa_proj_dual(y::Float64,::JuMP.MOI.LessThan)=min(y,0.0)
_oa_proj_dual(y::Float64,::JuMP.MOI.EqualTo)=y
_oa_proj_dual(y::Float64,::JuMP.MOI.Interval)=y
_oa_set_offset(s::JuMP.MOI.GreaterThan)=s.lower
_oa_set_offset(s::JuMP.MOI.LessThan)=s.upper
_oa_set_offset(s::JuMP.MOI.EqualTo)=s.value
_oa_set_offset(s::JuMP.MOI.Interval,y)=y>0 ? s.lower : s.upper

"""Box of every model variable for the safe bound (lifted moments from factor boxes)."""
_oa_safe_box(build)=_oa_safe_box(build.model,build.lift,build.bounds)
function _oa_safe_box(m::JuMP.Model,L,B)
    vb(v)=begin
        _oa_fixed(v) && return (_oa_fixval(v),_oa_fixval(v))
        lo=JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf
        hi=JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf
        s=get(B.variables,_oa_key(v),(-Inf,Inf))
        (max(lo,s[1]),min(hi,s[2]))
    end
    box=Dict{JuMP.VariableRef,NTuple{2,Float64}}()
    for v in JuMP.all_variables(m);box[v]=vb(v);end
    for (a,b,Y) in L.pairs
        (la,ha),(lb,hb)=vb(a),vb(b)
        σ=_oa_scale(L,a)*_oa_scale(L,b)
        prods=[p for p in (la*lb,la*hb,ha*lb,ha*hb) if !isnan(p)]
        lo,hi=(isempty(prods) || !(all(isfinite,(la,ha,lb,hb)))) ? (-Inf,Inf) : extrema(prods)
        a==b && (lo=max(lo,0.0);(la<=0<=ha) && (lo=0.0))
        y=box[Y];box[Y]=(max(y[1],lo/σ),min(y[2],hi/σ))
    end
    _oa_close_box!(box,m)
    box
end

# Variables without a declared box (e.g. a DER's reactive power, defined only
# by q = Im(u ī) in lifted moments) get one from equality rows whose other
# terms are boxed: x_j = (b − Σ_{k≠j} a_k x_k)/a_j by interval arithmetic,
# widened for rounding. Every feasible point satisfies the row, so the box
# stays valid for the safe bound; without it, a residual of 1e-10 on such a
# variable makes the bound -Inf.
function _oa_close_box!(box,m::JuMP.Model;passes::Int=3)
    for _ in 1:passes
        changed=false
        for cr in JuMP.all_constraints(m,JuMP.AffExpr,JuMP.MOI.EqualTo{Float64})
            o=JuMP.constraint_object(cr);f=o.func
            open=0;j=nothing
            for (v,a) in f.terms
                iszero(a) && continue
                lo,hi=get(box,v,(-Inf,Inf))
                (isfinite(lo) && isfinite(hi)) && continue
                open+=1;j=v;open>1 && break
            end
            open==1 || continue
            aj=f.terms[j];rlo=rhi=o.set.value-f.constant;mag=abs(rlo)
            for (v,a) in f.terms
                (v==j || iszero(a)) && continue
                lo,hi=box[v];t1,t2=a*lo,a*hi
                rlo-=max(t1,t2);rhi-=min(t1,t2);mag+=max(abs(t1),abs(t2))
            end
            lo,hi=minmax(rlo/aj,rhi/aj);w=(1e-9*mag+1e-12)/abs(aj)
            old=get(box,j,(-Inf,Inf));new=(max(old[1],lo-w),min(old[2],hi+w))
            new!=old && (box[j]=new;changed=true)
        end
        changed || break
    end
    box
end

# Objective and conic terms of the Lagrangian (with projected conic multipliers),
# and the linear rows with the solver's multipliers, kept apart so the linear
# multipliers can be repaired.
_oa_safe_parts(build)=_oa_safe_parts(build.model)
function _oa_safe_parts(m::JuMP.Model)
    obj=JuMP.objective_function(m)
    r=Dict{JuMP.VariableRef,Float64}();c0=0.0
    if obj isa JuMP.VariableRef
        r[obj]=1.0
    else
        c0=obj.constant;for (v,a) in obj.terms;r[v]=get(r,v,0.0)+a;end
    end
    sub!(f::JuMP.AffExpr,w)=(for (v,a) in f.terms;r[v]=get(r,v,0.0)-w*a;end;c0-=w*f.constant)
    sub!(v::JuMP.VariableRef,w)=(r[v]=get(r,v,0.0)-w)
    rows=Tuple{JuMP.AffExpr,Any,Float64}[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue  # handled by the box
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c)
            if F==JuMP.AffExpr
                push!(rows,(o.func,o.set,Float64(JuMP.dual(c))))
            elseif S==JuMP.MOI.RotatedSecondOrderCone
                y=_oa_proj_rsoc(Float64.(JuMP.dual(c)))
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            elseif S==JuMP.MOI.SecondOrderCone
                d=Float64.(JuMP.dual(c));t,x=_oa_proj_soc(d[1],d[2:end]);y=[t;x]
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            elseif S==JuMP.MOI.PositiveSemidefiniteConeTriangle
                raw=Float64.(JuMP.MOI.get(JuMP.backend(m),JuMP.MOI.ConstraintDual(),JuMP.index(c)))
                y=_oa_proj_psd_triangle(raw)
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            end  # other cones: zero multiplier
        end
    end
    r,c0,rows
end

# min over the box of the Lagrangian for linear multipliers ys (projected here).
function _oa_safe_eval(r0,c0,rows,ys,box)
    r=copy(r0)
    for ((f,set,_),y0) in zip(rows,ys)
        y=_oa_proj_dual(y0,set)
        y==0 && continue
        b=set isa JuMP.MOI.Interval ? _oa_set_offset(set,y) : _oa_set_offset(set)
        for (v,a) in f.terms;r[v]=get(r,v,0.0)-y*a;end
        c0+=y*(b-f.constant)
    end
    bound=c0;unboxed=0;res=0.0
    for (v,a) in r
        abs(a)<=1e-14 && continue
        lo,hi=box[v]
        if lo==hi
            bound+=a*lo
        else
            res=max(res,abs(a))
            side=a>0 ? lo : hi
            isfinite(side) ? (bound+=a*side) : (unboxed+=1)
        end
    end
    (unboxed>0 ? -Inf : bound),unboxed,res
end

# Dual repair: with the conic multipliers fixed, the best linear multipliers
# solve an LP (min of the conic Lagrangian over the linear rows and the box).
# Its duals are evaluated like any other multipliers, so LP accuracy only
# affects strength, never validity. Returns nothing if the LP gives no duals.
function _oa_repair_duals(r0,c0,rows,box,optimizer,solver_options)
    lp=JuMP.Model(optimizer);JuMP.set_silent(lp)
    _set_solver_options!(lp,solver_options)
    x=Dict{JuMP.VariableRef,JuMP.VariableRef}()
    var(v)=get!(x,v) do
        lo,hi=box[v];w=JuMP.@variable(lp)
        lo==hi ? JuMP.fix(w,lo) : (isfinite(lo) && JuMP.set_lower_bound(w,lo);isfinite(hi) && JuMP.set_upper_bound(w,hi))
        w
    end
    map(f)=begin
        g=JuMP.AffExpr(f.constant)
        for (v,a) in f.terms;JuMP.add_to_expression!(g,a,var(v));end
        g
    end
    cons=[JuMP.@constraint(lp,map(f) in set) for (f,set,_) in rows]
    obj=JuMP.AffExpr(c0)
    for (v,a) in r0;abs(a)>1e-14 && JuMP.add_to_expression!(obj,a,var(v));end
    JuMP.@objective(lp,Min,obj)
    JuMP.optimize!(lp)
    JuMP.has_duals(lp) || return nothing
    [Float64(JuMP.dual(c)) for c in cons]
end

"""
    oa_safe_bound(build; repair_optimizer=nothing, repair_solver_options=())
        -> (; bound, finite, unboxed, residual, solver_bound, repaired, repair_seconds)

Certified lower bound of a solved `IVROABuild` (in the exact model's SI
objective units), valid for any solver status that returned duals. Conic
multipliers are projected onto their dual cones; linear-row multipliers onto
their sign constraints. Variable bounds are used as the box, not as rows.
`unboxed` counts variables whose infinite box side was needed (bound -Inf).
PSD rows get their duals projected onto the PSD cone (eigenvalue clipping).

With `repair_optimizer` (an LP solver), the linear multipliers are repaired:
the conic multipliers stay fixed and the best linear multipliers come from an
LP over the same rows and box. The solver's own multipliers are feasible for
that LP, so the repaired bound is never worse; `bound` is the larger of the
two, and `solver_bound` the unrepaired one.
"""
function oa_safe_bound(build;repair_optimizer=nothing,repair_solver_options=())
    m=build.model
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("safe bound expects minimization"))
    JuMP.has_duals(m) || return (bound=-Inf,finite=false,unboxed=-1,residual=NaN,solver_bound=-Inf,repaired=false,repair_seconds=0.0)
    r0,c0,rows=_oa_safe_parts(build)
    box=_oa_safe_box(build)
    scale=_ivrn_objective_scale(build.options.ivr)
    b,unboxed,res=_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],box)
    solver_bound=b*scale;repaired=false;tr=0.0
    if repair_optimizer!==nothing
        tr=@elapsed ys=try _oa_repair_duals(r0,c0,rows,box,repair_optimizer,repair_solver_options) catch;nothing end
        if ys!==nothing
            b2,u2,res2=_oa_safe_eval(r0,c0,rows,ys,box)
            b2>b && ((b,unboxed,res)=(b2,u2,res2);repaired=true)
        end
    end
    (bound=b*scale,finite=isfinite(b),unboxed,residual=res,solver_bound,repaired,repair_seconds=tr)
end

# Certified lower bound (model units) of a solved minimization relaxation, e.g.
# one OBBT subproblem: no dependence on the solver status, -Inf without duals.
function _oa_safe_min(m::JuMP.Model,L,B)
    JuMP.has_duals(m) || return -Inf
    r0,c0,rows=_oa_safe_parts(m)
    first(_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],_oa_safe_box(m,L,B)))
end

# --------------------------------------------------------------------------
# Certified bound of a generic conic JuMP model (e.g. IVRSDP)
# --------------------------------------------------------------------------

_oa_aff(f)=f isa JuMP.VariableRef ? 1.0*f : f
_oa_iv(f::JuMP.AffExpr,box)=begin
    lo=hi=f.constant
    for (v,a) in f.terms
        iszero(a) && continue
        l,u=get(box,v,(-Inf,Inf))
        if a>0;lo+=a*l;hi+=a*u else lo+=a*u;hi+=a*l end
    end
    (lo,hi)
end
_oa_set_iv(s::JuMP.MOI.EqualTo)=(s.value,s.value)
_oa_set_iv(s::JuMP.MOI.LessThan)=(-Inf,s.upper)
_oa_set_iv(s::JuMP.MOI.GreaterThan)=(s.lower,Inf)
_oa_set_iv(s::JuMP.MOI.Interval)=(s.lower,s.upper)

"""
Valid box of every variable of a conic JuMP model, from its own constraints:
variable bounds, interval propagation (FBBT) over the affine rows, and PSD
structure (diagonal ≥ 0, |Xᵢⱼ| ≤ √(XᵢᵢXⱼⱼ)) for PSD rows whose entries are
single variables or affine forms. Derived sides are widened for rounding.
Every feasible point lies in the box, so it is valid for the safe bound.
"""
function _oa_model_box(m::JuMP.Model;passes::Int=20)
    box=Dict{JuMP.VariableRef,NTuple{2,Float64}}()
    for v in JuMP.all_variables(m)
        box[v]=JuMP.is_fixed(v) ? (JuMP.fix_value(v),JuMP.fix_value(v)) :
            (JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf,JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf)
    end
    # A formulation may record a box valid for every AC-feasible lift (not
    # imposed on the model), e.g. IVRSDP's PSD block entries from coordinate
    # magnitude bounds: the safe bound then bounds the AC optimum.
    for (v,(lo,hi)) in get(m.ext,:oa_entry_box,Dict{JuMP.VariableRef,NTuple{2,Float64}}())
        haskey(box,v) || continue
        old=box[v];box[v]=(max(old[1],lo),min(old[2],hi))
    end
    rows=Tuple{JuMP.AffExpr,NTuple{2,Float64}}[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F in (JuMP.AffExpr,JuMP.VariableRef) || continue
        S<:Union{JuMP.MOI.EqualTo,JuMP.MOI.LessThan,JuMP.MOI.GreaterThan,JuMP.MOI.Interval} || continue
        F==JuMP.VariableRef && continue
        for c in JuMP.all_constraints(m,F,S);o=JuMP.constraint_object(c);push!(rows,(_oa_aff(o.func),_oa_set_iv(o.set)));end
    end
    psd=Vector{Vector{JuMP.AffExpr}}()
    for (F,S) in JuMP.list_of_constraint_types(m)
        S==JuMP.MOI.PositiveSemidefiniteConeTriangle || continue
        for c in JuMP.all_constraints(m,F,S);push!(psd,[_oa_aff(f) for f in JuMP.constraint_object(c).func]);end
    end
    widen(x,lo)=lo ? x-1e-9*(1+abs(x)) : x+1e-9*(1+abs(x))
    tighten!(v,lo,hi)=begin
        old=box[v];new=(max(old[1],lo),min(old[2],hi))
        better(n,o,dir)=isfinite(n) && (!isfinite(o) || dir*(n-o)>1e-12*(1+abs(o)))
        ch=better(new[1],old[1],1) || better(new[2],old[2],-1)
        ch && (box[v]=new);ch
    end
    # rows bounding an affine form f ∈ [lo,hi]: propagate to each variable
    function prop!(f,lo,hi)
        ch=false
        for (v,a) in f.terms
            iszero(a) && continue
            rlo=f.constant;rhi=f.constant
            for (w,b) in f.terms
                (w==v || iszero(b)) && continue
                l,u=box[w];t1,t2=b*l,b*u
                rlo+=min(t1,t2);rhi+=max(t1,t2)
            end
            # a·v ∈ [lo − rhi, hi − rlo]
            vl,vh=(lo-rhi)/a,(hi-rlo)/a;a<0 && ((vl,vh)=(vh,vl))
            (isnan(vl) || isnan(vh)) && continue
            ch|=tighten!(v,isfinite(vl) ? widen(vl,true) : -Inf,isfinite(vh) ? widen(vh,false) : Inf)
        end
        ch
    end
    for _ in 1:passes
        changed=false
        for (f,(lo,hi)) in rows;changed|=prop!(f,lo,hi);end
        for M in psd
            n=round(Int,(sqrt(8length(M)+1)-1)/2);k=0;dg=zeros(n);idx=Dict{Tuple{Int,Int},Int}()
            for j in 1:n,i in 1:j;k+=1;idx[(i,j)]=k;end
            for i in 1:n
                f=M[idx[(i,i)]];changed|=prop!(f,0.0,Inf);dg[i]=_oa_iv(f,box)[2]
            end
            for j in 1:n,i in 1:j-1
                (isfinite(dg[i]) && isfinite(dg[j])) || continue
                r=sqrt(max(dg[i],0.0)*max(dg[j],0.0));changed|=prop!(M[idx[(i,j)]],-r,r)
            end
        end
        changed || break
    end
    box
end

"""
    oa_model_safe_bound(model; scale=1.0) -> (; bound, finite, unboxed, residual)

Certified lower bound of a solved minimisation over affine rows, second-order,
rotated second-order and PSD cones (any JuMP model of that form, e.g. an
`IVRSDP` build), valid for any solver status that returned duals: conic
multipliers are projected onto their dual cones and the Lagrangian is
minimised over a box derived from the model's own constraints
(`_oa_model_box`). `scale` converts the objective to reporting units.
With `repair_optimizer` (an LP solver) the linear multipliers are repaired as
in `oa_safe_bound` (conic multipliers fixed; never worse); with
`repair_threshold > 0` only when the certified bound trails the dual objective
by more than that fraction of it.
"""
function oa_model_safe_bound(m::JuMP.Model;scale=1.0,repair_optimizer=nothing,repair_solver_options=(),repair_threshold=0.0)
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("safe bound expects minimization"))
    JuMP.has_duals(m) || return (bound=-Inf,finite=false,unboxed=-1,residual=NaN,solver_bound=-Inf,repaired=false,repair_seconds=0.0)
    r0,c0,rows=_oa_safe_parts(m);box=_oa_model_box(m)
    b,unboxed,res=_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],box)
    solver_bound=b*scale;repaired=false;tr=0.0
    if repair_optimizer!==nothing
        dual=try JuMP.dual_objective_value(m) catch;NaN end
        want=repair_threshold<=0 || (isfinite(dual) && (dual-b)>repair_threshold*max(abs(dual),eps()))
        if want
            tr=@elapsed ys=try _oa_repair_duals(r0,c0,rows,box,repair_optimizer,repair_solver_options) catch;nothing end
            if ys!==nothing
                b2,u2,res2=_oa_safe_eval(r0,c0,rows,ys,box)
                b2>b && ((b,unboxed,res)=(b2,u2,res2);repaired=true)
            end
        end
    end
    (bound=b*scale,finite=isfinite(b),unboxed,residual=res,solver_bound,repaired,repair_seconds=tr)
end

