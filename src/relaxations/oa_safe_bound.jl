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

_oa_proj_dual(y::Float64,::JuMP.MOI.GreaterThan)=max(y,0.0)
_oa_proj_dual(y::Float64,::JuMP.MOI.LessThan)=min(y,0.0)
_oa_proj_dual(y::Float64,::JuMP.MOI.EqualTo)=y
_oa_proj_dual(y::Float64,::JuMP.MOI.Interval)=y
_oa_set_offset(s::JuMP.MOI.GreaterThan)=s.lower
_oa_set_offset(s::JuMP.MOI.LessThan)=s.upper
_oa_set_offset(s::JuMP.MOI.EqualTo)=s.value
_oa_set_offset(s::JuMP.MOI.Interval,y)=y>0 ? s.lower : s.upper

"""Box of every model variable for the safe bound (lifted moments from factor boxes)."""
function _oa_safe_box(build)
    m=build.model;L=build.lift;B=build.bounds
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
    box
end

"""
    oa_safe_bound(build) -> (; bound, finite, unboxed, residual)

Certified lower bound of a solved `IVROABuild` (in the exact model's SI
objective units), valid for any solver status that returned duals. Conic
multipliers are projected onto their dual cones; linear-row multipliers onto
their sign constraints. Variable bounds are used as the box, not as rows.
`unboxed` counts variables whose infinite box side was needed (bound -Inf).
PSD rows, if any, are given zero multipliers (still valid, weaker).
"""
function oa_safe_bound(build)
    m=build.model
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("safe bound expects minimization"))
    JuMP.has_duals(m) || return (bound=-Inf,finite=false,unboxed=-1,residual=NaN)
    obj=JuMP.objective_function(m)
    r=Dict{JuMP.VariableRef,Float64}();c0=0.0
    if obj isa JuMP.VariableRef
        r[obj]=1.0
    else
        c0=obj.constant;for (v,a) in obj.terms;r[v]=get(r,v,0.0)+a;end
    end
    sub!(f::JuMP.AffExpr,w)=(for (v,a) in f.terms;r[v]=get(r,v,0.0)-w*a;end;c0-=w*f.constant)
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue  # handled by the box
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c)
            if F==JuMP.AffExpr
                y=_oa_proj_dual(JuMP.dual(c),o.set)
                b=o.set isa JuMP.MOI.Interval ? _oa_set_offset(o.set,y) : _oa_set_offset(o.set)
                sub!(o.func,y);c0+=y*b
            elseif S==JuMP.MOI.RotatedSecondOrderCone
                y=_oa_proj_rsoc(Float64.(JuMP.dual(c)))
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            elseif S==JuMP.MOI.SecondOrderCone
                d=Float64.(JuMP.dual(c));t,x=_oa_proj_soc(d[1],d[2:end]);y=[t;x]
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            end  # PSD and other cones: zero multiplier
        end
    end
    box=_oa_safe_box(build)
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
    unboxed>0 && (bound=-Inf)
    scale=_ivrn_objective_scale(build.options.ivr)
    (bound=bound*scale,finite=isfinite(bound),unboxed,residual=res)
end
