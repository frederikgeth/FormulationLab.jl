# Bound store and bound pipeline for the outer approximation.
#
# Bounds are keyed by stable identities (variable index, channel label), so a
# store survives rebuilding the model and can be reused across experiments.
# Every stage only intersects intervals: each is valid for every AC-feasible
# point of the exact model (OBBT with a cutoff is valid for every point whose
# objective does not exceed that cutoff).

const _OAINF=(-Inf,Inf)

# --------------------------------------------------------------------------
# Floating-point error model of the derived bounds (a-priori error terms)
#
# Every interval endpoint a stage derives by arithmetic is widened outward by an
# a-priori bound on its rounding error, so that it encloses the value the same
# formula has in exact arithmetic. With u = eps()/2 (round to nearest) and
# γ_k = k·u/(1 − k·u), the standard bounds are used:
# - a sum or dot product of k terms s_1..s_k: |error| ≤ γ_k·Σ|s_j|;
# - one +, −, ×, ÷ or sqrt: relative error ≤ u;
# - sin, cos, atan, hypot are ASSUMED to be accurate to 1 ulp (relative 2u);
#   Julia's implementations are designed to be, but this is not proven here;
# - gradual underflow adds at most nextfloat(0.0) per operation.
# Each error term is formed with a few extra units of slack (γ_{k+2} instead of
# γ_k), and the widened endpoint takes one more ulp step (prevfloat/nextfloat),
# which covers the rounding of the widening itself.
#
# Not covered: the network-to-model mapping (the exact JuMP model is taken as
# the problem; its coefficients are not checked against the network data);
# the channel forms (rotations e^{-jθ}u with rounded cos/sin coefficients) are
# treated as the stored affine forms, while the polar and magnitude arguments
# treat the stored rotation as orthogonal (an O(u) relative effect); matched
# magnitude rows are identified by coefficient ratios rounded to 10 significant
# digits (`_oa_quad_key`); OBBT bounds come from `_oa_safe_min` and the OBBT
# `margin`. Infinite endpoints are left unchanged.
# --------------------------------------------------------------------------

const _OA_U=eps(Float64)/2
const _OA_ETA=nextfloat(0.0)
_oa_γ(k)=k*_OA_U/(1-k*_OA_U)
"""`x` lowered by the error bound `e` (and one ulp); infinite `x` unchanged."""
_oa_dn(x::Real,e::Real=0.0)=(x=Float64(x);isfinite(x) ? prevfloat(x-e) : x)
"""`x` raised by the error bound `e` (and one ulp); infinite `x` unchanged."""
_oa_up(x::Real,e::Real=0.0)=(x=Float64(x);isfinite(x) ? nextfloat(x+e) : x)
# Endpoints of results of `k` correctly rounded (or 1-ulp) operations.
_oa_dnk(x::Real,k::Int)=_oa_dn(x,_oa_γ(k+2)*abs(x)+k*_OA_ETA)
_oa_upk(x::Real,k::Int)=_oa_up(x,_oa_γ(k+2)*abs(x)+k*_OA_ETA)
_oa_wk(x::NTuple{2,Float64},k::Int)=(_oa_dnk(x[1],k),_oa_upk(x[2],k))
_oa_wk(x::NTuple{4,Float64},k::Int)=(_oa_dnk(x[1],k),_oa_upk(x[2],k),_oa_dnk(x[3],k),_oa_upk(x[4],k))

"""
Rotated boxes and magnitude intervals of one channel's voltage and current.
`θu`, `θi` are the frame the boxes are expressed in (NaN until bound to a build).
"""
mutable struct _OAChannelBounds
    u::NTuple{4,Float64}   # (Re lo, Re hi, Im lo, Im hi) of e^{-jθu} u
    i::NTuple{4,Float64}   # same for e^{-jθi} i
    umag::NTuple{2,Float64}
    imag::NTuple{2,Float64}
    θu::Float64
    θi::Float64
end
_OAChannelBounds()=_OAChannelBounds((-Inf,Inf,-Inf,Inf),(-Inf,Inf,-Inf,Inf),(0.0,Inf),(0.0,Inf),NaN,NaN)

"""
    OABounds

Reusable bound store: free-variable intervals (by JuMP index) and per-channel
rotated boxes/magnitudes (by channel label). `log` records each stage.
`nominal` holds each variable's magnitude after the declared stage (equipment
ratings and voltage limits in per-unit); it never changes afterwards and sets
the moment scales of `moment_scaling=:nominal`. `selection` snapshots the
variable boxes before OBBT; structural choices that depend on the boxes (the
short-drop pairs of `minor_basis=:drop`) are made on it as well, so OBBT only
ever adds to the relaxation.

A store is bound to the first build that uses it: `signature` fingerprints the
exact model's variables and `ivr` options (the meaning of every index), and
each channel keeps the frame angles its boxes are expressed in. A later build
with another model or other frames is refused instead of reading the boxes in
the wrong coordinates. The network data itself is not fingerprinted: reuse a
store only for the same input. Bounds from OBBT with `obbt_cutoff` hold only
for points below that cutoff (logged per OBBT stage).
"""
mutable struct OABounds
    variables::Dict{Int,NTuple{2,Float64}}
    channels::Dict{String,_OAChannelBounds}
    log::Vector{NamedTuple}
    nominal::Dict{Int,Float64}
    selection::Union{Nothing,Dict{Int,NTuple{2,Float64}}}
    signature::Union{Nothing,UInt}
end
OABounds()=OABounds(Dict{Int,NTuple{2,Float64}}(),Dict{String,_OAChannelBounds}(),NamedTuple[],Dict{Int,Float64}(),nothing,nothing)

_oa_cb(B::OABounds,c::_OAChannel)=get!(_OAChannelBounds,B.channels,c.label)

_oa_sigval(x::Union{Number,Symbol,AbstractString,Nothing})=x
_oa_sigval(x::AbstractDict)=sort!([string(k)=>_oa_sigval(v) for (k,v) in x];by=first)
_oa_sigval(x)=repr(x)

"""
Bind a store to a build, or check that it belongs to it: same variables and
`ivr` options, and every stored channel box in the frame the build uses.
"""
function _oa_bind!(B::OABounds,exact,channels,options)
    o=options.ivr
    sig=hash((Any[_oa_sigval(getfield(o,f)) for f in fieldnames(typeof(o))],[JuMP.name(v) for v in JuMP.all_variables(exact.model)]))
    B.signature===nothing && (B.signature=sig)
    B.signature==sig || throw(ArgumentError("this OABounds store belongs to a different exact model (other variables or ivr options): its boxes do not apply here"))
    for c in channels
        cb=_oa_cb(B,c)
        isnan(cb.θu) && (cb.θu=c.θu;cb.θi=c.θi)
        (cb.θu==c.θu && cb.θi==c.θi) || throw(ArgumentError("OABounds channel $(c.label) was boxed in another frame (frames/frame_point changed): its rotated box does not apply here"))
    end
    B
end

"""Channels re-expressed in the frames of the store's boxes (presolve fixes must not move a frame)."""
function _oa_reframe(channels,B::OABounds)
    map(channels) do c
        cb=get(B.channels,c.label,nothing)
        (cb===nothing || isnan(cb.θu) || (cb.θu==c.θu && cb.θi==c.θi)) && return c
        _OAChannel(c.label,c.family,c.id,c.k,c.ur,c.ui,c.ir,c.ii,c.s_nom,c.s_box,c.vkey,cb.θu,cb.θi)
    end
end

"""
Number of stored intervals that are empty beyond round-off (`lo > hi`). A
positive count proves that no AC-feasible point exists (none below the OBBT
cutoff, if one was used).
"""
function _oa_empty(B::OABounds;tol=1e-9)
    e(lo,hi)=lo>hi+tol*(1+max(abs(lo),abs(hi)))
    n=count(x->e(x[1],x[2]),values(B.variables))
    for cb in values(B.channels)
        n+=e(cb.u[1],cb.u[2])+e(cb.u[3],cb.u[4])+e(cb.i[1],cb.i[2])+e(cb.i[3],cb.i[4])+e(cb.umag...)+e(cb.imag...)
    end
    n
end
_oa_meet(a::NTuple{2,Float64},b::NTuple{2,Float64})=(max(a[1],b[1]),min(a[2],b[2]))
_oa_meet(a::NTuple{4,Float64},b::NTuple{4,Float64})=(max(a[1],b[1]),min(a[2],b[2]),max(a[3],b[3]),min(a[4],b[4]))

function _oa_varbound(B::OABounds,v::JuMP.VariableRef)
    _oa_fixed(v) && return (_oa_fixval(v),_oa_fixval(v))
    get(B.variables,_oa_key(v),_OAINF)
end
function _oa_setvar!(B::OABounds,v::JuMP.VariableRef,lo,hi)
    _oa_fixed(v) && return false
    old=get(B.variables,_oa_key(v),_OAINF)
    new=(max(old[1],lo),min(old[2],hi))
    tol=1e-9
    better(n,o,dir)=isfinite(n) && (!isfinite(o) || dir*(n-o)>tol*(1+abs(o)))
    changed=better(new[1],old[1],1) || better(new[2],old[2],-1)
    changed && (B.variables[_oa_key(v)]=new)
    changed
end

"""Interval of a real affine form under the variable boxes."""
function _oa_interval(f::JuMP.AffExpr,B::OABounds)
    lo=hi=Float64(f.constant);alo=ahi=abs(lo);k=1
    for (v,c) in f.terms
        iszero(c) && continue
        l,u=_oa_varbound(B,v)
        a,b=c>0 ? (c*l,c*u) : (c*u,c*l)
        lo+=a;hi+=b;alo+=abs(a);ahi+=abs(b);k+=1
    end
    # k products and k−1 additions: |error| ≤ γ_k Σ|terms| (see the error model).
    (_oa_dn(lo,_oa_γ(k+2)*alo+k*_OA_ETA),_oa_up(hi,_oa_γ(k+2)*ahi+k*_OA_ETA))
end

"""Polar sector (mlo,mhi,αlo,αhi) of a rotated box intersected with a magnitude interval."""
function _oa_polar(box::NTuple{4,Float64},mag::NTuple{2,Float64})
    a,b,c,d=box
    (a>0 && isfinite(b) && isfinite(c) && isfinite(d)) || return nothing
    # atan and hypot: assumed accurate to 1 ulp (see the error model).
    αlo=_oa_dnk(atan(c,c<0 ? a : b),1);αhi=_oa_upk(atan(d,d>0 ? a : b),1)
    mlo=max(mag[1],_oa_dnk(hypot(a,min(abs(c),abs(d))*(c*d>0)),1))
    mhi=min(mag[2],_oa_upk(hypot(b,max(abs(c),abs(d))),1))
    mlo<=mhi || return nothing
    (mlo,mhi,αlo,αhi)
end

"""Bounding box of an annular sector with |α| < π/2 (endpoints widened for rounding)."""
function _oa_sector_box(mlo,mhi,αlo,αhi)
    # cos/sin (1 ulp) then one product: 2 operations per endpoint.
    rlo=_oa_dnk(mlo*min(cos(αlo),cos(αhi)),2)
    rhi=_oa_upk(mhi*(αlo<=0<=αhi ? 1.0 : max(cos(αlo),cos(αhi))),2)
    ilo=_oa_dnk(min(mlo*sin(αlo),mhi*sin(αlo)),2)
    ihi=_oa_upk(max(mlo*sin(αhi),mhi*sin(αhi)),2)
    (rlo,rhi,ilo,ihi)
end

# --------------------------------------------------------------------------
# Declared bounds
# --------------------------------------------------------------------------

function _oa_quadratic_constraints(model)
    out=Any[]
    for (F,S) in JuMP.list_of_constraint_types(model)
        F==JuMP.QuadExpr || continue
        for c in JuMP.all_constraints(model,F,S)
            push!(out,(c,JuMP.constraint_object(c)))
        end
    end
    out
end
_oa_set_bounds(s::JuMP.MOI.LessThan)=(-Inf,s.upper)
_oa_set_bounds(s::JuMP.MOI.GreaterThan)=(s.lower,Inf)
_oa_set_bounds(s::JuMP.MOI.EqualTo)=(s.value,s.value)
_oa_set_bounds(s::JuMP.MOI.Interval)=(s.lower,s.upper)

function _oa_magnitude_quad(re,im)
    q=JuMP.QuadExpr();fr=_oa_free(re);fi=_oa_free(im)
    (isempty(fr.terms) && isempty(fi.terms)) && return nothing
    # Only homogeneous forms match a declared |map|^2 row directly.
    (iszero(fr.constant) && iszero(fi.constant)) || return nothing
    for f in (fr,fi),(a,ca) in f.terms,(b,cb) in f.terms
        JuMP.add_to_expression!(q,ca*cb,a,b)
    end
    q
end

"""Model variable boxes, diagonal convex quadratics and matched magnitude rows."""
function _oa_declared!(B::OABounds,build::IVRNLPBuild,channels)
    model=build.model;n=0
    for v in JuMP.all_variables(model)
        _oa_fixed(v) && continue
        lo=JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf
        hi=JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf
        n+=_oa_setvar!(B,v,lo,hi)
    end
    magnitudes=Dict{Any,Vector{Tuple{NTuple{2,Float64},Float64}}}()
    for (_,obj) in _oa_quadratic_constraints(model)
        quad,aff=_oa_split_quad(obj.func)
        isempty(aff.terms) || continue
        lo,hi=_oa_set_bounds(obj.set);lo-=aff.constant;hi-=aff.constant
        key,lead=_oa_quad_key(quad)
        key===nothing && continue
        push!(get!(magnitudes,key,Tuple{NTuple{2,Float64},Float64}[]),((lo,hi),lead))
        # Diagonal positive quadratic with upper bound: per-variable box.
        if isfinite(hi) && all(p->p.a==p.b,keys(quad.terms)) && all(>(0),values(quad.terms))
            for (p,c) in quad.terms
                r=_oa_upk(sqrt(max(hi,0.0)/c),3);n+=_oa_setvar!(B,p.a,-r,r)  # −, ÷ and sqrt
            end
        end
    end
    matched=0
    for c in channels
        cb=_oa_cb(B,c)
        for (re,im,field) in ((c.ur,c.ui,:umag),(c.ir,c.ii,:imag))
            re===nothing && continue
            q=_oa_magnitude_quad(re,im);q===nothing && continue
            key,lead=_oa_quad_key(q)
            for ((lo,hi),lc) in get(magnitudes,key,())
                s=lead/lc;l,h=s>0 ? (lo*s,hi*s) : (hi*s,lo*s)
                # −, ÷, × and sqrt: 4 operations per endpoint.
                m=(_oa_dnk(sqrt(max(l,0.0)),4),h<0 ? 0.0 : _oa_upk(sqrt(h),4))
                setfield!(cb,field,_oa_meet(getfield(cb,field),m));matched+=1
            end
        end
    end
    # Nominal magnitudes: recorded once, from the first declared stage.
    if isempty(B.nominal)
        for (k,(lo,hi)) in B.variables
            m=max(abs(lo),abs(hi));isfinite(m) && (B.nominal[k]=m)
        end
    end
    push!(B.log,(;stage=:declared,variable_tightenings=n,matched_magnitudes=matched))
    B
end

# --------------------------------------------------------------------------
# Feasibility-based propagation: linear rows, channel boxes, device laws
# --------------------------------------------------------------------------

struct _OARow
    terms::Vector{Tuple{JuMP.VariableRef,Float64}}
    lo::Float64
    hi::Float64
end

function _oa_row(f::JuMP.AffExpr,lo,hi)
    g=_oa_free(f)
    _OARow([(v,c) for (v,c) in g.terms if !iszero(c)],lo-g.constant,hi-g.constant)
end

"""Affine model rows (equalities and inequalities) over original variables."""
function _oa_linear_rows(model)
    rows=_OARow[]
    for (F,S) in JuMP.list_of_constraint_types(model)
        F==JuMP.AffExpr || continue
        for c in JuMP.all_constraints(model,F,S)
            o=JuMP.constraint_object(c);lo,hi=_oa_set_bounds(o.set)
            r=_oa_row(o.func,lo,hi);isempty(r.terms) || push!(rows,r)
        end
    end
    rows
end

"""One FBBT sweep over `rows`; returns the number of tightened variable bounds."""
function _oa_fbbt_sweep!(B::OABounds,rows)
    count=0
    for r in rows
        smin=smax=0.0;amin=amax=0.0;ninf_min=ninf_max=0
        mins=Vector{Float64}(undef,length(r.terms));maxs=similar(mins)
        for (k,(v,a)) in enumerate(r.terms)
            l,u=_oa_varbound(B,v)
            mn,mx=a>0 ? (a*l,a*u) : (a*u,a*l)
            mins[k]=mn;maxs[k]=mx
            isfinite(mn) ? (smin+=mn;amin+=abs(mn)) : (ninf_min+=1)
            isfinite(mx) ? (smax+=mx;amax+=abs(mx)) : (ninf_max+=1)
        end
        (ninf_min>1 && ninf_max>1) && continue
        # A-priori rounding error (see the error model): r.lo − (Σ_{j≠k} max_j)
        # is n products and at most n+1 additions/subtractions over terms whose
        # magnitudes sum to |r.lo| + amax (likewise for the upper side), and the
        # division by a adds one relative rounding.
        n=length(r.terms);g=_oa_γ(2n+4)
        elo=g*(abs(r.lo)+amax)+(n+2)*_OA_ETA;ehi=g*(abs(r.hi)+amin)+(n+2)*_OA_ETA
        for (k,(v,a)) in enumerate(r.terms)
            # Bounds on the sum of all other terms.
            omin=isfinite(mins[k]) ? (ninf_min==0 ? smin-mins[k] : -Inf) : (ninf_min==1 ? smin : -Inf)
            omax=isfinite(maxs[k]) ? (ninf_max==0 ? smax-maxs[k] : Inf) : (ninf_max==1 ? smax : Inf)
            # a x in [lo - omax, hi - omin]
            tlo=r.lo-omax;thi=r.hi-omin
            lo,hi=a>0 ? (tlo/a,thi/a) : (thi/a,tlo/a)
            elo_x,ehi_x=a>0 ? (elo,ehi) : (ehi,elo)
            lo=_oa_dnk(_oa_dn(lo,elo_x/abs(a)),1);hi=_oa_upk(_oa_up(hi,ehi_x/abs(a)),1)
            (isfinite(lo) || isfinite(hi)) || continue
            count+=_oa_setvar!(B,v,lo,hi)
        end
    end
    count
end

"""Rows bounding each channel's rotated coordinates by its stored box."""
function _oa_channel_rows(B::OABounds,channels)
    rows=_OARow[]
    for c in channels
        cb=_oa_cb(B,c)
        forms=_oa_is_power(c) ? ((_oa_rotated_u(c),cb.u),(_oa_rotated_i(c),cb.i)) : ((_oa_rotated_u(c),cb.u),)
        for ((re,im),box) in forms
            isfinite(box[1]) || isfinite(box[2]) ? push!(rows,_oa_row(re,box[1],box[2])) : nothing
            isfinite(box[3]) || isfinite(box[4]) ? push!(rows,_oa_row(im,box[3],box[4])) : nothing
        end
    end
    filter(r->!isempty(r.terms),rows)
end

"""Intersect each channel's boxes with interval images and magnitude caps."""
function _oa_channel_intervals!(B::OABounds,channels)
    for c in channels
        cb=_oa_cb(B,c)
        re,im=_oa_rotated_u(c)
        cb.u=_oa_meet(cb.u,(_oa_interval(re,B)...,_oa_interval(im,B)...))
        # |rotated coordinate| ≤ |u|: the stored rotation has rounded cos/sin
        # coefficients, hence a few ulps of slack.
        m=_oa_upk(cb.umag[2],4);cb.u=_oa_meet(cb.u,(-m,m,-m,m))
        cb.u[1]>0 && (cb.umag=(max(cb.umag[1],cb.u[1]),cb.umag[2]))
        _oa_is_power(c) || continue
        re,im=_oa_rotated_i(c)
        cb.i=_oa_meet(cb.i,(_oa_interval(re,B)...,_oa_interval(im,B)...))
        m=_oa_upk(cb.imag[2],4);cb.i=_oa_meet(cb.i,(-m,m,-m,m))
    end
end

"""Share voltage boxes between channels with the same voltage map and frame."""
function _oa_unify!(B::OABounds,channels)
    groups=Dict{Any,Vector{_OAChannel}}()
    for c in channels;push!(get!(groups,(c.vkey,round(c.θu;digits=12)),_OAChannel[]),c);end
    for g in values(groups)
        length(g)>1 || continue
        u=(-Inf,Inf,-Inf,Inf);m=(0.0,Inf)
        for c in g;cb=_oa_cb(B,c);u=_oa_meet(u,cb.u);m=_oa_meet(m,cb.umag);end
        for c in g;cb=_oa_cb(B,c);cb.u=u;cb.umag=m;end
    end
end

"""Device laws: constant power fixes |i|=|s|/|u| and ∠i=∠u-∠s; boxes cap |i|."""
function _oa_device_laws!(B::OABounds,channels)
    n=0
    for c in channels
        _oa_is_power(c) || continue
        cb=_oa_cb(B,c)
        pol=_oa_polar(cb.u,cb.umag)
        if c.s_nom!==nothing && abs(c.s_nom)>0
            s=abs(c.s_nom)   # hypot: 1 ulp
            if pol!==nothing
                mlo,mhi,αlo,αhi=pol
                # θi = θu - ∠s, so the relative current angle equals the relative voltage angle.
                # δ: angle (1 ulp), two subtractions and rem2pi; absolute error bound eδ.
                δ=rem2pi(c.θu-angle(c.s_nom)-c.θi,RoundNearest)
                eδ=_oa_γ(6)*(abs(c.θu)+abs(angle(c.s_nom))+abs(c.θi)+abs(δ))
                βlo,βhi=_oa_dn(αlo+δ,eδ),_oa_up(αhi+δ,eδ)
                if -π/2<βlo && βhi<π/2
                    # Current magnitudes s/|u|: hypot and ÷ (2 operations).
                    cb.i=_oa_meet(cb.i,_oa_sector_box(_oa_dnk(s/mhi,2),_oa_upk(s/mlo,2),βlo,βhi))
                end
                cb.imag=_oa_meet(cb.imag,_oa_wk((s/mhi,s/mlo),2));n+=1
            elseif cb.umag[1]>0
                cb.imag=_oa_meet(cb.imag,_oa_wk((s/cb.umag[2],s/cb.umag[1]),2));n+=1
            end
        elseif c.s_nom!==nothing && cb.umag[1]>0
            # u·conj(i) = 0 with |u| > 0 forces i = 0. Without a positive voltage
            # floor, u = 0 with any current is feasible: nothing is implied.
            cb.i=(0.0,0.0,0.0,0.0);cb.imag=(0.0,0.0);n+=1
        elseif c.s_box!==nothing && cb.umag[1]>0
            p1,p2,q1,q2=c.s_box
            smax=hypot(max(abs(p1),abs(p2)),max(abs(q1),abs(q2)))
            isfinite(smax) && (cb.imag=_oa_meet(cb.imag,(0.0,_oa_upk(smax/cb.umag[1],2)));n+=1)
            # Rotated current box from the P/Q box and the voltage sector:
            # e^{-jθi} i = conj(s) e^{jβ}/|u|, β = α + θu − θi (α the voltage angle
            # in its rotated frame), so Re = (p cosβ + q sinβ)/|u| and
            # Im = (p sinβ − q cosβ)/|u|, enclosed by interval arithmetic.
            if pol!==nothing && all(isfinite,c.s_box)
                mlo,mhi,αlo,αhi=pol
                δ=rem2pi(c.θu-c.θi,RoundNearest);βlo,βhi=αlo+δ,αhi+δ
                if -π/2<βlo && βhi<π/2 && mlo>0
                    co=(min(cos(βlo),cos(βhi)),βlo<=0<=βhi ? 1.0 : max(cos(βlo),cos(βhi)))
                    si=(sin(βlo),sin(βhi))
                    re=_oa_iadd(_oa_imul((p1,p2),co),_oa_imul((q1,q2),si))
                    im=_oa_iadd(_oa_imul((p1,p2),si),_oa_imul((-q2,-q1),co))
                    re=_oa_imul(re,(1/mhi,1/mlo));im=_oa_imul(im,(1/mhi,1/mlo))
                    w(x)=(x[1]-1e-9*(1+abs(x[1])),x[2]+1e-9*(1+abs(x[2])))  # rounding
                    re,im=w(re),w(im)
                    cb.i=_oa_meet(cb.i,(re[1],re[2],im[1],im[2]))
                end
            end
        end
        m=_oa_upk(cb.imag[2],4);cb.i=_oa_meet(cb.i,(-m,m,-m,m))
    end
    n
end

_oa_imul(a::NTuple{2,Float64},b::NTuple{2,Float64})=extrema((a[1]*b[1],a[1]*b[2],a[2]*b[1],a[2]*b[2]))
_oa_iadd(a::NTuple{2,Float64},b::NTuple{2,Float64})=(a[1]+b[1],a[2]+b[2])

"""Single-variable term of an affine form, if it has exactly one and no constant."""
function _oa_single(f)
    f===nothing && return nothing
    g=_oa_free(f);t=[(v,c) for (v,c) in g.terms if !iszero(c)]
    (length(t)==1 && iszero(g.constant)) ? t[1] : nothing
end

"""
Magnitude caps on channels that are single complex coordinates: |u| ≤ m gives
|Re u|, |Im u| ≤ m directly. (A rotated box row has two unbounded terms, so FBBT
alone cannot transfer it to the raw coordinates.)
"""
function _oa_channel_coordinate_caps!(B::OABounds,channels)
    n=0
    for c in channels
        cb=_oa_cb(B,c)
        for (re,im,m) in ((c.ur,c.ui,cb.umag[2]),(c.ir,c.ii,cb.imag[2]))
            (re===nothing || !isfinite(m)) && continue
            for f in (re,im)
                t=_oa_single(f);t===nothing && continue
                v,a=t;w=_oa_upk(m/abs(a),1);n+=_oa_setvar!(B,v,-w,w)
            end
        end
    end
    n
end

"""Box generator dispatch variables by |p|, |q| ≤ |u||i| from channel magnitudes."""
function _oa_generator_caps!(B::OABounds,build::IVRNLPBuild,channels)
    n=0
    for c in channels
        c.family==:generator || continue
        cb=_oa_cb(B,c);smax=cb.umag[2]*cb.imag[2]
        isfinite(smax) || continue
        g=get(build.generator_variables,c.id,nothing);g===nothing && continue
        r=g.power_base/build.electrical.sb
        w=_oa_upk(smax/r,3)   # ×, ÷, ÷
        n+=_oa_setvar!(B,g.p[c.k],-w,w);n+=_oa_setvar!(B,g.q[c.k],-w,w)
    end
    n
end

"""Alternate channel images, device laws and FBBT for `passes` rounds."""
function _oa_propagate!(B::OABounds,build::IVRNLPBuild,channels;passes=3,sweeps=30)
    rows=_oa_linear_rows(build.model);total=0;laws=0
    for _ in 1:passes
        _oa_channel_intervals!(B,channels);_oa_unify!(B,channels)
        laws+=_oa_device_laws!(B,channels)
        caps=_oa_channel_coordinate_caps!(B,channels)
        all_rows=vcat(rows,_oa_channel_rows(B,channels))
        changed=0
        for _ in 1:sweeps
            k=_oa_fbbt_sweep!(B,all_rows);changed+=k
            k==0 && break
        end
        total+=changed+caps
        changed+caps==0 && break
    end
    _oa_channel_intervals!(B,channels);_oa_unify!(B,channels)
    total+=_oa_generator_caps!(B,build,channels)
    push!(B.log,(;stage=:propagate,variable_tightenings=total,law_updates=laws,rows=length(rows)))
    B
end

"""Summary widths of the channel boxes (diagnostic)."""
function oa_bound_summary(B::OABounds,channels)
    angle_widths=Float64[];current_widths=Float64[];voltage_widths=Float64[];unbounded=0
    for c in channels
        cb=_oa_cb(B,c);pol=_oa_polar(cb.u,cb.umag)
        if pol===nothing;unbounded+=1 else push!(angle_widths,rad2deg(pol[4]-pol[3]));push!(voltage_widths,pol[2]-pol[1]) end
        _oa_is_power(c) && push!(current_widths,max(cb.i[2]-cb.i[1],cb.i[4]-cb.i[3]))
    end
    med(x)=isempty(x) ? NaN : sort(x)[cld(length(x),2)]
    (;channels=length(channels),sectorless=unbounded,
      median_angle_width_deg=med(angle_widths),max_angle_width_deg=isempty(angle_widths) ? NaN : maximum(angle_widths),
      median_magnitude_width=med(voltage_widths),median_current_box_width=med(filter(isfinite,current_widths)),
      unbounded_current_boxes=count(!isfinite,current_widths))
end
