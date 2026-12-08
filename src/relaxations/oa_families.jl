# Valid-inequality families for the lifted model.
#
# Each family only adds constraints that hold at every point (x, X = x x')
# with x inside the current bound store. Families are independent switches so
# experiments can measure each one's marginal strength and cost.

"""Families understood by `OAOptions(families=...)`, in application order."""
const OA_FAMILIES=(:network_rlt,:rlt,:power_cone,:cp_secant,:sector,:complex_minor,:minor,:local_psd,:mccormick)

mutable struct _OAContext
    model::JuMP.Model
    exact::Any
    lift::_OALift
    bounds::OABounds
    channels::Vector{_OAChannel}
    conic::Bool
    margin::Float64
    counts::Dict{Symbol,Int}
    settings::Dict{Symbol,Any}
    cones::Symbol
    smoothing::Float64
end

_oa_count!(ctx,family,n=1)=(ctx.counts[family]=get(ctx.counts,family,0)+n)
_oa_widen(ctx,lo,hi)=(lo-ctx.margin*(1+abs(lo)),hi+ctx.margin*(1+abs(hi)))
_oa_finite(lo,hi)=isfinite(lo) && isfinite(hi)

"""McCormick envelope of X = f g on [lf,uf]×[lg,ug] (squares when `square`)."""
function _oa_mccormick!(ctx,X,f,g,bf,bg,family;square=false,owner=nothing)
    m=ctx.model
    own(c)=(owner===nothing || (push!(get!(Vector{String},get!(Dict{JuMP.ConstraintRef,Vector{String}},m.ext,:oa_row_owners),c),owner...));c)
    if square
        lf,uf=_oa_widen(ctx,bf...)
        _oa_sqle!(ctx,[_oa_free(f)],X,family;label="square")
        _oa_finite(lf,uf) || return
        uf-lf<=1e-6*(1+max(abs(lf),abs(uf))) && (_oa_count!(ctx,:mccormick_skipped_degenerate);return)
        own(JuMP.@constraint(m,X<=(lf+uf)*f-lf*uf));_oa_count!(ctx,family)
        return
    end
    lf,uf=_oa_widen(ctx,bf...);lg,ug=_oa_widen(ctx,bg...)
    _oa_finite(lf,uf) && _oa_finite(lg,ug) || return
    # A (nearly) collapsed factor box turns the envelope into a pair of almost
    # opposite rows, an implicit near-equality that made Mosek return
    # "OPTIMAL" points violating rows by O(1). Skipping it is valid (weaker).
    degenerate(l,u)=u-l<=1e-6*(1+max(abs(l),abs(u)))
    (degenerate(lf,uf) || degenerate(lg,ug)) && (_oa_count!(ctx,:mccormick_skipped_degenerate);return)
    own(JuMP.@constraint(m,X>=lf*g+lg*f-lf*lg))
    own(JuMP.@constraint(m,X>=uf*g+ug*f-uf*ug))
    own(JuMP.@constraint(m,X<=uf*g+lg*f-uf*lg))
    own(JuMP.@constraint(m,X<=lf*g+ug*f-lf*ug))
    _oa_count!(ctx,family,4)
end

"""Emit Σ t_k² ≤ r (r affine) as a cone or a convex quadratic row."""
function _oa_sqle!(ctx,terms,r,family;label="")
    m=ctx.model
    if ctx.conic
        _oa_emit_rsoc!(ctx.lift,JuMP.AffExpr(0.5),r,terms,family,label;sa=0.0)
    else
        JuMP.@constraint(m,sum(t^2 for t in terms)<=r)
    end
    _oa_count!(ctx,family)
end

"""
Emit Σ t_k² ≤ w l (w, l ≥ 0).

`:conic` uses a rotated cone. `:quadratic` uses the row Σt² - wl ≤ 0, whose
gradient vanishes at the apex. `:smooth` (NLP default) uses the convex row
`sqrt(Σt² + ((w-l)/2)² + ε²) ≤ (w+l)/2 + ε`, which is implied by the cone, so it
is a slightly weaker but still valid outer approximation with no degenerate
point.
"""
function _oa_rsoc!(ctx,w,l,terms,family;label="")
    m=ctx.model
    if ctx.conic
        _oa_emit_rsoc!(ctx.lift,0.5*w,l,terms,family,label)
    elseif ctx.cones==:quadratic
        JuMP.@constraint(m,w>=0);JuMP.@constraint(m,l>=0)
        JuMP.@constraint(m,sum(t^2 for t in terms)-w*l<=0)
    else
        ε=ctx.smoothing;d=0.5*(w-l)
        JuMP.@constraint(m,w>=0);JuMP.@constraint(m,l>=0)
        JuMP.@constraint(m,sqrt(sum(t^2 for t in terms)+d^2+ε^2)-0.5*(w+l)<=ε)
    end
    _oa_count!(ctx,family)
end

_oa_wbox(cb::NTuple{4,Float64})=((cb[1],cb[2]),(cb[3],cb[4]))

function _oa_family_rlt!(ctx)
    L=ctx.lift
    for c in ctx.channels
        cb=_oa_cb(ctx.bounds,c)
        a,b=_oa_rotated_u(c);(ba,bb)=_oa_wbox(cb.u)
        ou=[c.label*"/u"];oi=[c.label*"/i"]
        _oa_mccormick!(ctx,_oa_moment!(L,a,a),a,a,ba,ba,:rlt;square=true,owner=ou)
        _oa_mccormick!(ctx,_oa_moment!(L,b,b),b,b,bb,bb,:rlt;square=true,owner=ou)
        _oa_is_power(c) || continue
        r,s=_oa_rotated_i(c);(br,bs)=_oa_wbox(cb.i)
        _oa_mccormick!(ctx,_oa_moment!(L,r,r),r,r,br,br,:rlt;square=true,owner=oi)
        _oa_mccormick!(ctx,_oa_moment!(L,s,s),s,s,bs,bs,:rlt;square=true,owner=oi)
        for (f,bf) in ((a,ba),(b,bb)),(g,bg) in ((r,br),(s,bs))
            _oa_mccormick!(ctx,_oa_moment!(L,f,g),f,g,bf,bg,:rlt;owner=[ou;oi])
        end
    end
end

_oa_w(L,c)=_oa_moment!(L,c.ur,c.ur)+_oa_moment!(L,c.ui,c.ui)
_oa_l(L,c)=_oa_moment!(L,c.ir,c.ir)+_oa_moment!(L,c.ii,c.ii)
_oa_p(L,c)=_oa_moment!(L,c.ur,c.ir)+_oa_moment!(L,c.ui,c.ii)
_oa_q(L,c)=_oa_moment!(L,c.ui,c.ir)-_oa_moment!(L,c.ur,c.ii)

"""Per-channel |s|² ≤ |u|²|i|² in lifted moments, plus |u|² ≥ ..., |i|² ≥ ... ."""
function _oa_family_power_cone!(ctx)
    L=ctx.lift;m=ctx.model
    for c in ctx.channels
        _oa_is_power(c) || continue
        w=_oa_w(L,c);l=_oa_l(L,c)
        _oa_rsoc!(ctx,w,l,[_oa_p(L,c),_oa_q(L,c)],:power_cone;label=c.label)
        # Optional x–X coupling rows w ≥ |u(x)|², l ≥ |i(x)|²: valid, but they mix the raw
        # coordinate scale with the lifted-moment scale and degraded dual quality in panels.
        if get(ctx.settings,:power_cone_xlink,false)
            _oa_sqle!(ctx,[_oa_free(c.ur),_oa_free(c.ui)],w,:power_cone;label=c.label*"/w")
            _oa_sqle!(ctx,[_oa_free(c.ir),_oa_free(c.ii)],l,:power_cone;label=c.label*"/l")
        end
    end
end

"""Constant-power chord: l ≤ |s|²/w is convex in w, so its secant bounds l above."""
function _oa_family_cp_secant!(ctx)
    L=ctx.lift;m=ctx.model
    for c in ctx.channels
        (_oa_is_power(c) && c.s_nom!==nothing) || continue
        cb=_oa_cb(ctx.bounds,c);a,b=cb.umag
        lo,hi=_oa_widen(ctx,a^2,b^2);lo=max(lo,0.0)
        (lo>0 && isfinite(hi)) || continue
        s2=abs2(c.s_nom)*(1+ctx.margin)
        JuMP.@constraint(m,_oa_l(L,c)+s2/(lo*hi)*_oa_w(L,c)<=s2/lo+s2/hi)
        _oa_count!(ctx,:cp_secant)
    end
end

"""Annular-sector hull cuts on u (and i): chord, wedge and lifted magnitude secant."""
function _oa_sector_cuts!(ctx,re,im,box,mag,w)
    pol=_oa_polar(box,mag);pol===nothing && return
    mlo,mhi,αlo,αhi=pol;m=ctx.model
    (αhi-αlo<π-1e-6 && mhi>0) || return
    αlo-=ctx.margin;αhi+=ctx.margin;mlo=max(0.0,mlo*(1-ctx.margin));mhi*=1+ctx.margin
    μ=(αlo+αhi)/2;h=(αhi-αlo)/2
    rμ,_=_oa_rotate(re,im,μ)
    _,ilo=_oa_rotate(re,im,αlo);_,ihi=_oa_rotate(re,im,αhi)
    JuMP.@constraint(m,ilo>=0);JuMP.@constraint(m,ihi<=0)
    _oa_count!(ctx,:sector,2)
    if mlo>0
        JuMP.@constraint(m,rμ>=mlo*cos(h));_oa_count!(ctx,:sector)
    end
    if w!==nothing && isfinite(mhi)
        JuMP.@constraint(m,w<=(mlo+mhi)/cos(h)*rμ-mlo*mhi);_oa_count!(ctx,:sector)
    end
end

function _oa_family_sector!(ctx)
    L=ctx.lift
    for c in ctx.channels
        cb=_oa_cb(ctx.bounds,c)
        a,b=_oa_rotated_u(c)
        _oa_sector_cuts!(ctx,a,b,cb.u,cb.umag,_oa_w(L,c))
        _oa_is_power(c) || continue
        r,s=_oa_rotated_i(c)
        _oa_sector_cuts!(ctx,r,s,cb.i,cb.imag,_oa_l(L,c))
    end
end

"""
Pairwise 2×2 minors X_ab² ≤ X_aa X_bb over the lifted products present now.

With `minor_basis=:drop`, a pair whose difference `a − b` is a short drop
(`|a − b| ≤ δ` by a circuit row and the boxes, `δ` well below `|a|`) gets the
minor of `(a, d)` instead, with `d = (a − b)/δ` written through the row's
other terms (`d = −(Σ cₖ xₖ + c₀)/(c δ)`, e.g. the line's Z·I). At every exact
point both minors are rank-one identities, so validity is unchanged. The plain
minor of two nearly equal voltages is within O(δ²) of singular at every
feasible point, which leaves interior-point solvers without a usable interior;
forming `X_aa − 2X_ab + X_bb` instead would cancel catastrophically.
"""
function _oa_family_minor!(ctx)
    L=ctx.lift
    drops=get(ctx.settings,:minor_basis,:plain)==:drop ? _oa_drops(ctx) : Dict{Tuple{Int,Int},Any}()
    for (a,b,_) in copy(L.pairs)
        a==b && continue
        d=get(drops,minmax(_oa_key(a),_oa_key(b)),nothing)
        if d!==nothing
            _oa_rsoc!(ctx,_oa_X!(L,a,a),_oa_moment!(L,d.expr,d.expr),[_oa_moment!(L,a,d.expr)],:minor;
                label="$(JuMP.name(a))*$(JuMP.name(b))/drop")
            _oa_count!(ctx,:minor_drop)
        else
            X=_oa_X!(L,a,b)
            _oa_rsoc!(ctx,_oa_X!(L,a,a),_oa_X!(L,b,b),[X],:minor;label="$(JuMP.name(a))*$(JuMP.name(b))")
        end
    end
end

"""
Short-drop pairs of the model, computed once per assembly. Pairs (with δ and
row) chosen on the pre-OBBT boxes (`OABounds.selection`) take precedence;
pairs that only become short after tightening are added.
"""
_oa_drops(ctx)=get!(ctx.settings,:drops) do
    drops=_oa_short_drops(ctx)
    S=ctx.bounds.selection
    S===nothing || merge!(drops,_oa_short_drops(ctx;boxes=S))
    drops
end

"""
Short drops between coordinate pairs, from the retained circuit rows: a row
`c·a − c·b + Σ cₖ xₖ + c₀ = 0` gives `a − b = −(Σ cₖ xₖ + c₀)/c` with
`|a − b| ≤ δ = (Σ |cₖ| maxₖ + |c₀|)/|c|` over `boxes` (default: the current ones). Pairs with
`δ ≥ ratio · min(max|a|, max|b|)` are not short and are left out. Returns
`Dict(minmax(key_a, key_b) => (δ, expr))` with `expr = (a − b)/δ` written
through the other terms (tightest row per pair).
"""
function _oa_short_drops(ctx;ratio=0.25,boxes=ctx.bounds.variables)
    B=boxes;drops=Dict{Tuple{Int,Int},Any}()
    mag(v)=(x=get(B,_oa_key(v),(-Inf,Inf));max(abs(x[1]),abs(x[2])))
    for (_,info) in get(ctx.model.ext,:ivr_circuit_rows,Dict()),c in info.constraints
        JuMP.is_valid(ctx.model,c) || continue
        f=JuMP.constraint_object(c).func
        ts=[(v,a) for (v,a) in f.terms if !iszero(a) && !_oa_fixed(v)]
        c0=f.constant+sum((a*_oa_fixval(v) for (v,a) in f.terms if _oa_fixed(v));init=0.0)
        total=sum((abs(a)*mag(v) for (v,a) in ts);init=0.0)+abs(c0)
        isfinite(total) || continue
        for i in eachindex(ts),j in i+1:length(ts)
            (va,ca),(vb,cb)=ts[i],ts[j]
            abs(ca+cb)<=1e-9*max(abs(ca),abs(cb)) || continue
            δ=(total-abs(ca)*mag(va)-abs(cb)*mag(vb))/abs(ca)
            (δ>0 && δ<ratio*min(mag(va),mag(vb))) || continue
            k=minmax(_oa_key(va),_oa_key(vb))
            haskey(drops,k) && drops[k].δ<=δ && continue
            # ca·a − ca·b + rest = 0  ⇒  (a − b)/δ = −rest/(ca·δ); orient to (first, second) of k.
            sgn=_oa_key(va)==k[1] ? 1.0 : -1.0
            e=JuMP.AffExpr(-sgn*c0/(ca*δ))
            for (n,(v,a)) in enumerate(ts);(n==i || n==j) || JuMP.add_to_expression!(e,-sgn*a/(ca*δ),v);end
            drops[k]=(;δ,expr=e,row=c)
        end
    end
    drops
end

"""
Complex 2×2 minors |W_kl|² ≤ W_kk W_ll over complex state coordinates.

Pairs are the complex coordinates (z_k, z_l) touched by any lifted real
product present now. This is the sparse analogue of IVRSOC's coordinate
minors: it ties Re/Im moments jointly and is stronger than the four real
minors of the same pair.
"""
function _oa_family_complex_minor!(ctx)
    L=ctx.lift;z=ctx.exact.state
    owner=Dict{Int,Int}();groups=Dict{Any,Int}()
    for (k,zk) in enumerate(z)
        re,im=_oa_canon(L,real(zk)),_oa_canon(L,imag(zk))
        sig=(sort!([_oa_key(v) for (v,c) in re.terms if !iszero(c)]),sort!([_oa_key(v) for (v,c) in im.terms if !iszero(c)]))
        (isempty(sig[1]) && isempty(sig[2])) && continue
        rep=get!(groups,sig,k) # proportional duplicates would give tight minors
        for part in (re,im),(v,c) in part.terms
            iszero(c) || (owner[_oa_key(v)]=rep)
        end
    end
    pairs=Set{Tuple{Int,Int}}()
    for (a,b,_) in L.pairs
        k,l=get(owner,_oa_key(a),0),get(owner,_oa_key(b),0)
        (k==0 || l==0 || k==l) && continue
        push!(pairs,minmax(k,l))
    end
    W=Dict{Int,JuMP.AffExpr}()
    w(k)=get!(()->_oa_moment!(L,real(z[k]),real(z[k]))+_oa_moment!(L,imag(z[k]),imag(z[k])),W,k)
    for (k,l) in sort!(collect(pairs))
        fr,fi,gr,gi=real(z[k]),imag(z[k]),real(z[l]),imag(z[l])
        re=_oa_moment!(L,fr,gr)+_oa_moment!(L,fi,gi)
        im=_oa_moment!(L,fi,gr)-_oa_moment!(L,fr,gi)
        _oa_rsoc!(ctx,w(k),w(l),[re,im],:complex_minor;label="z$k*z$l")
    end
end

"""Local 5×5 moment PSD on [1, u_r, u_i, i_r, i_i] per power channel (conic only)."""
function _oa_family_local_psd!(ctx)
    # Without a conic (SDP) optimizer the blocks cannot be posed: skip (valid, weaker).
    ctx.conic || (_oa_count!(ctx,:local_psd_skipped_nonconic);return)
    L=ctx.lift
    fams=get(ctx.settings,:psd_channels,nothing)
    for c in ctx.channels
        _oa_is_power(c) || continue
        (fams===nothing || c.family in fams) || continue
        # A collapsed current box (e.g. a zero-power load) pins a row of the
        # block: the PSD cone then has no interior and IPMs stall. The block
        # adds nothing there, so it is skipped (valid: only weaker).
        cb=_oa_cb(ctx.bounds,c)
        if max(cb.i[2]-cb.i[1],cb.i[4]-cb.i[3])<=1e-9 || cb.imag[2]<=1e-9
            _oa_count!(ctx,:local_psd_skipped);continue
        end
        f=[c.ur,c.ui,c.ir,c.ii]
        # Congruence D M D with D = diag(1, 1/su, 1/su, 1/si, 1/si) (same cone):
        # su, si are the channel's voltage and current magnitude caps, so every
        # entry is O(1) even where currents are tiny (lightly loaded feeders).
        su=isfinite(cb.umag[2]) && cb.umag[2]>0 ? cb.umag[2] : 1.0
        si=isfinite(cb.imag[2]) && cb.imag[2]>0 ? cb.imag[2] : 1.0
        d=[1/su,1/su,1/si,1/si]
        M=Matrix{JuMP.AffExpr}(undef,5,5)
        M[1,1]=JuMP.AffExpr(1.0)
        for j in 1:4;M[1,j+1]=M[j+1,1]=d[j]*_oa_free(f[j]);end
        for j in 1:4,k in j:4;M[j+1,k+1]=M[k+1,j+1]=(d[j]*d[k])*_oa_moment!(L,f[j],f[k]);end
        JuMP.@constraint(ctx.model,LinearAlgebra.Symmetric(M) in JuMP.PSDCone())
        _oa_count!(ctx,:local_psd)
    end
end

"""Monomial McCormick on every lifted product, from the variable boxes."""
function _oa_family_mccormick!(ctx)
    L=ctx.lift
    for (a,b,_) in copy(L.pairs)
        X=_oa_X!(L,a,b)
        ba=_oa_varbound(ctx.bounds,a);bb=_oa_varbound(ctx.bounds,b)
        _oa_mccormick!(ctx,X,_oa_free(a),_oa_free(b),ba,bb,:mccormick;square=a==b)
    end
end

"""
Lifted network consistency (RLT of the exact linear circuit).

Each retained KCL row at terminal (b,t) is multiplied by the voltage
coordinates of bus b (`kcl_multipliers=:bus`) or of terminal t only
(`:terminal`); every other circuit row is multiplied by all coordinates in its
own support (`row_multipliers=:support`) or only its current coordinates
(`:currents`). Voltage multipliers on Ohm rows give the lifted voltage-drop
law that carries W from bus to bus. In lifted moments this gives per-terminal
power balance and the lifted Ohm law `U_i Iᴴ - U_j Iᴴ = Z I Iᴴ`, i.e. a sparse
lifted branch-flow model. Without it, device moments are not tied to the
network and energy conservation (Tellegen) is lost in the relaxation.
"""
function _oa_family_network_rlt!(ctx)
    exact=ctx.exact;e=exact.electrical;z=exact.state;L=ctx.lift
    voltage=Set(k for (_,k) in e.voltage if k!=0)
    bus=Dict{String,Vector{Int}}()
    for ((b,_),k) in e.voltage;k==0 || push!(get!(bus,b,Int[]),k);end
    policy=get(ctx.settings,:kcl_multipliers,:bus)
    lifted=JuMP.AffExpr[];index=Dict{Tuple{JuMP.ConstraintRef,Int},Int}();rowexpr=Dict{JuMP.ConstraintRef,JuMP.AffExpr}()
    for (identity,rec) in exact.model.ext[:ivr_circuit_rows]
        rec.status==:retained || continue
        coords=if identity[1]==:kcl
            policy==:terminal ? [e.voltage[identity[2]]] : bus[identity[2][1]]
        elseif get(ctx.settings,:row_multipliers,:support)==:support
            collect(keys(rec.row))
        else
            [k for k in keys(rec.row) if !(k in voltage)]
        end
        isempty(coords) && continue
        for c in rec.constraints
            o=JuMP.constraint_object(c);lo,hi=_oa_set_bounds(o.set)
            lo==hi || continue
            g0=_oa_free(o.func-lo);s0=maximum(abs,values(g0.terms);init=0.0)
            g=_oa_clean(_oa_canon(L,g0),1e-12s0)
            # A row used by the elimination cancels identically: nothing to lift.
            (isempty(g.terms) && abs(g.constant)<=1e-12max(s0,1.0)) && continue
            rowexpr[c]=g
            for k in coords,f in (real(z[k]),imag(z[k]))
                _oa_isconst(L,f) && continue
                push!(lifted,_oa_moment!(L,g,f))
                fk=_oa_single_key(f);fk===nothing || (index[(c,fk)]=length(lifted))
            end
        end
    end
    get(ctx.settings,:rlt_basis,:plain)==:combine && _oa_combine_short_rlt!(ctx,lifted,index,rowexpr)
    kept=get(ctx.settings,:rlt_presolve,:qr)==:qr ? _oa_independent_rows(lifted) : eachindex(lifted)
    ctx.counts[:network_rlt_dependent]=length(lifted)-length(kept)
    for k in kept
        r=lifted[k];s=maximum(abs,values(r.terms);init=0.0)
        s>1e-14 || continue
        JuMP.@constraint(ctx.model,r/s==0);_oa_count!(ctx,:network_rlt)
    end
end

_oa_single_key(f)=f isa JuMP.VariableRef ? _oa_key(f) :
    (f isa JuMP.AffExpr && iszero(f.constant) && length(f.terms)==1 && isone(first(values(f.terms)))) ? _oa_key(first(keys(f.terms))) : nothing

"""
Re-basis nearly dependent network RLT rows on lines (`rlt_basis=:combine`).

For two circuit rows `g₁` (drop over the pair `p₁`, two coordinates with
opposite equal coefficients) and `g₂` (pair `p₂`),
each multiplied by both coordinates of the other's pair, the four products
`g₁·p₂[1], g₁·p₂[2], g₂·p₁[1], g₂·p₁[2]` cancel in their leading
voltage–voltage moments (`(Δ₁)(Δ₂)` appears in both `g₁·Δ₂` and `g₂·Δ₁`):
only the small Z·I terms keep them independent, so their multipliers become
huge and tiny violations move the objective. The row `g₁·p₂[2]` is replaced
by the cancelled combination `g₁·Δ₂ ± g₂·Δ₁` (scaled by the caller): the row
space, and so the relaxation, is unchanged.
"""
function _oa_combine_short_rlt!(ctx,lifted,index,rowexpr;lead=0.1)
    # Leading part D_g of every circuit row: its coordinates with coefficients
    # within `lead` of the largest (on a line, the end voltages; a fixed end,
    # e.g. the source or a grounded neutral, is a constant). The product g·D_h
    # of a row with another row's leading part is a combination of network RLT
    # rows (a fixed coordinate contributes value × g, an exact row).
    fixv=Dict{Int,Float64}()
    leadof=Dict{JuMP.ConstraintRef,Vector{Tuple{Int,Float64}}}()
    for (id,info) in get(ctx.model.ext,:ivr_circuit_rows,Dict())
        id[1]==:kcl && continue
        for c in info.constraints
            (JuMP.is_valid(ctx.model,c) && haskey(rowexpr,c)) || continue
            ts=Tuple{Int,Float64}[]
            for (v,a) in JuMP.constraint_object(c).func.terms
                iszero(a) && continue
                k=_oa_key(v);_oa_fixed(v) && (fixv[k]=_oa_fixval(v));push!(ts,(k,a))
            end
            isempty(ts) && continue
            m=maximum(abs(a) for (_,a) in ts)
            D=[(k,a) for (k,a) in ts if abs(a)>=lead*m]
            any(!haskey(fixv,k) for (k,_) in D) && (leadof[c]=D)
        end
    end
    mul(g,k)=haskey(index,(g,k)) ? lifted[index[(g,k)]] : haskey(fixv,k) ? fixv[k]*rowexpr[g] : nothing
    prod(g,D)=begin
        e=JuMP.AffExpr(0.0)
        for (k,a) in D;x=mul(g,k);x===nothing && return nothing;JuMP.add_to_expression!(e,a,x);end
        e
    end
    bykey=Dict{Int,Vector{JuMP.ConstraintRef}}()
    for (g,k) in keys(index);push!(get!(bykey,k,JuMP.ConstraintRef[]),g);end
    mx(e)=maximum(abs,values(e.terms);init=0.0)
    n=0;done=Set{Int}()
    # Deterministic order (row indices), so the same model is built every run.
    ord(c)=JuMP.index(c).value
    for g1 in sort!(collect(keys(leadof));by=ord)
        D1=leadof[g1]
        free1=[k for (k,_) in D1 if !haskey(fixv,k)]
        cand=sort!(reduce(intersect,[get(bykey,k,JuMP.ConstraintRef[]) for k in free1]);by=ord)
        for g2 in cand
            (g2==g1 || !haskey(leadof,g2)) && continue
            D2=leadof[g2]
            a=prod(g1,D2);b=prod(g2,D1)
            (a===nothing || b===nothing) && continue
            # The row to replace: a lifted product g1·k (k in D2) not replaced before.
            r=[(index[(g1,k)],c) for (k,c) in D2 if haskey(index,(g1,k)) && !(index[(g1,k)] in done)]
            isempty(r) && continue
            v=nothing;av=0.0
            for (u,c) in a.terms;(abs(c)>abs(av) && haskey(b.terms,u)) && (v=u;av=c);end
            v===nothing && continue
            best=_oa_clean(a-(av/b.terms[v])*b,1e-12*mx(a));bm=mx(best)
            # Only re-basis when the combination really cancels.
            (bm<0.1*mx(a) && bm>0) || continue
            # best = c·lifted[r] + (other rows), c ≠ 0: an elementary row operation.
            lifted[r[1][1]]=best;push!(done,r[1][1]);n+=1
        end
    end
    ctx.counts[:network_rlt_combined]=n
    n
end

"""Drop coefficients at or below `tol` (cancellation round-off)."""
function _oa_clean(f::JuMP.AffExpr,tol)
    g=JuMP.AffExpr(abs(f.constant)<=tol ? 0.0 : f.constant)
    for (v,c) in f.terms;abs(c)>tol && JuMP.add_to_expression!(g,c,v);end
    g
end

"""Indices of a maximal linearly independent subset of affine rows (sparse QR)."""
function _oa_independent_rows(rows::Vector{JuMP.AffExpr};tol=1e-9)
    isempty(rows) && return Int[]
    col=Dict{JuMP.VariableRef,Int}();I=Int[];J=Int[];V=Float64[];b=Float64[]
    for (k,r) in enumerate(rows)
        s=maximum(abs,values(r.terms);init=0.0);s>0 || continue
        for (v,c) in r.terms
            iszero(c) && continue
            push!(I,get!(col,v,length(col)+1));push!(J,k);push!(V,c/s)
        end
    end
    isempty(col) && return Int[]
    At=sparse(I,J,V,length(col),length(rows))  # columns = rows of the system
    F=qr(At;tol)
    sort!(F.pcol[1:rank(F)])
end

const _OA_FAMILY_FUNCTIONS=Dict(:network_rlt=>_oa_family_network_rlt!,:complex_minor=>_oa_family_complex_minor!,:rlt=>_oa_family_rlt!,:power_cone=>_oa_family_power_cone!,
    :cp_secant=>_oa_family_cp_secant!,:sector=>_oa_family_sector!,:minor=>_oa_family_minor!,
    :local_psd=>_oa_family_local_psd!,:mccormick=>_oa_family_mccormick!)
