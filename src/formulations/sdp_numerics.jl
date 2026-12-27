# Numerical voltage regions are connected by lines and switches, not by
# transformers. Hints choose coordinates only: they NEVER create a bound or
# replace a declared voltage, tap, winding map, or finite grounding impedance.
function _sdp_state_scales(net,voltage,devices,limits,n,vb,mode;ib=1.0)
    d=ones(n)
    mode==:global && return d,(mode=:global,minimum=1.0,maximum=1.0,regions=0,fallback_regions=0)
    buses=sort!(collect(keys(net["bus"])));parent=Dict(b=>b for b in buses)
    function root(b)
        while parent[b]!=b
            parent[b]=parent[parent[b]];b=parent[b]
        end
        b
    end
    for family in ("line","switch"), e in values(get(net,family,Dict()))
        family=="switch" && e["open_switch"] && continue
        a=root(e["bus_from"]);b=root(e["bus_to"]);parent[b]=a
    end
    hints=Dict{String,Vector{Tuple{Int,Float64}}}()
    function hint(bus,raw,priority)
        xs=raw isa Number ? (raw,) : raw
        positive=[Float64(x) for x in xs if isfinite(x) && x>0]
        isempty(positive) || push!(get!(hints,root(bus),Tuple{Int,Float64}[]),(priority,maximum(positive)))
    end
    for s in values(net["voltage_source"]);hint(s["bus"],s["v_magnitude"],3);end
    for (kind,table) in get(net,"transformer",Dict()), t in values(table)
        if kind=="n_winding"
            for w in t["windings"];hint(w["bus"],w["v_nom"],2);end
        else
            for side in ("from","to")
                haskey(t,"v_nom_"*side) && hint(t["bus_"*side],t["v_nom_"*side],2)
            end
        end
    end
    for (b,bus) in net["bus"], key in ("v_max","vpn_max","v_min","vpn_min")
        haskey(bus,key) && hint(b,bus[key],1)
    end
    for l in values(get(net,"load",Dict()))
        haskey(l,"v_nom") && hint(l["bus"],l["v_nom"],1)
    end
    # Powers of two avoid introducing another source of coefficient rounding.
    bounded_scale(x)=exp2(clamp(round(log2(x)),-40,40))
    region=Dict{String,Float64}();fallback=0
    for b in buses
        r=root(b);haskey(region,r) && continue
        hs=get(hints,r,Tuple{Int,Float64}[])
        if isempty(hs)
            region[r]=1.0;fallback+=1
        else
            priority=maximum(first,hs)
            logs=sort!([log2(x/vb) for (p,x) in hs if p==priority])
            region[r]=exp2(clamp(round(sum(logs)/length(logs)),-40,40))
        end
    end
    voltage_set=Set(filter(!iszero,collect(values(voltage))))
    for ((bus,_),i) in voltage;i==0 || (d[i]=region[root(bus)]);end
    channels=vcat([(v,i) for (_,_,v,i,_) in devices],[(v,i) for (v,i,_) in limits])
    # Internal voltage coordinates (e.g. inverter filter EMFs) must not be
    # mistaken for currents merely because an admittance map contains them.
    for (vs,_) in channels, v in vs;union!(voltage_set,keys(v));end
    zone_current=mode==:ampacity ? _sdp_zone_currents(net,Dict(b=>region[root(b)]*vb for b in buses)) :
        Dict{String,Float64}()
    # Current unit (relative to ib) of each voltage coordinate's bus.
    current_unit=Dict{Int,Float64}(i=>haskey(zone_current,bus) ? zone_current[bus]/ib : inv(d[i])
        for ((bus,_),i) in voltage if i!=0)
    current_hints=Dict{Int,Tuple{Int,Float64}}()
    for (vs,is) in channels, (v,i) in zip(vs,is)
        # Use the voltage REGION, not the norm of a delta/neutral incidence row.
        # On a uniform-voltage feeder this leaves all state scales equal to one.
        vscale=maximum((d[k] for k in keys(v));init=0.0)
        vscale>0 || continue
        unit=minimum((current_unit[k] for k in keys(v) if haskey(current_unit,k));init=inv(vscale))
        direct=length(i)==1 && abs(only(values(i)))==1
        for (k,c) in i
            k in voltage_set && continue
            iszero(c) && continue
            hint=(direct ? 1 : 0,bounded_scale(unit))
            current_hints[k]=max(get(current_hints,k,(-1,0.0)),hint)
        end
    end
    for (k,(_,s)) in current_hints;d[k]=s;end
    d,(mode=mode,minimum=minimum(d;init=1.0),maximum=maximum(d;init=1.0),
        regions=length(region),fallback_regions=fallback,(mode==:ampacity ?
            (ampacity_buses=length(zone_current),ampacity_A=extrema(values(zone_current);init=(Inf,0.0))) : (;))...)
end

# Current unit in A of each bus in a low-voltage zone behind an isolating
# transformer: the largest line or switch rating of the zone (a power rating is
# divided by the zone voltage), else the largest rated winding current. Zones
# join buses across lines, closed switches and autotransformers. Zones with a
# voltage source, above 1 kV, without an isolating transformer or without any
# rating are left out and keep the unit s_base/V. A unit is never a limit.
# This follows the zonal ampacity rule of BMOPFTools.
const _SDP_LV_LIMIT=1000.0
function _sdp_zone_currents(net,vnom)
    parent=Dict(b=>b for b in keys(net["bus"]))
    function root(b)
        while parent[b]!=b
            parent[b]=parent[parent[b]];b=parent[b]
        end
        b
    end
    join!(a,b)=(parent[root(a)]=root(b);nothing)
    closed=[(f,e) for f in ("line","switch") for e in values(get(net,f,Dict())) if !(f=="switch" && e["open_switch"])]
    for (_,e) in closed;join!(e["bus_from"],e["bus_to"]);end
    galvanic=("single_phase_autotransformer","open_delta_regulator")
    for kind in galvanic, t in values(get(get(net,"transformer",Dict()),kind,Dict()));join!(t["bus_from"],t["bus_to"]);end
    largest(x)=x===nothing ? 0.0 : maximum((Float64(v) for v in (x isa Number ? (x,) : x) if isfinite(v) && v>0);init=0.0)
    zone_v=Dict{String,Float64}()
    for b in keys(parent);zone_v[root(b)]=max(get(zone_v,root(b),0.0),vnom[b]);end
    fixed=Set(root(s["bus"]) for s in values(net["voltage_source"]))
    rated=Dict{String,Float64}();winding=Dict{String,Float64}()
    raise!(table,z,x)=(table[z]=max(get(table,z,0.0),x);nothing)
    codes=get(net,"linecode",Dict())
    for (family,e) in closed
        code=family=="line" && haskey(e,"linecode") ? codes[e["linecode"]] : Dict()
        field(k)=largest(haskey(e,k) ? e[k] : get(code,k,nothing))
        i=field("i_max");z=root(e["bus_from"])
        raise!(rated,z,i>0 ? i : field("s_max")/vnom[e["bus_from"]])
    end
    for (kind,table) in get(net,"transformer",Dict()), t in values(table)
        kind in galvanic && continue
        ends=kind=="n_winding" ? [(w["bus"],get(w,"i_max",nothing),w["terminal_map"]) for w in t["windings"]] :
            [(t["bus_$s"],get(t,"i_max_$s",nothing),t["terminal_map_$s"]) for s in ("from","to")]
        for (bus,imax,terminals) in ends
            i=largest(imax)
            phases=length(terminals)>=3 ? 3 : 1
            raise!(winding,root(bus),i>0 ? i : largest(get(t,"s_rating",nothing))/(phases*vnom[bus]))
        end
    end
    out=Dict{String,Float64}()
    for b in keys(parent)
        z=root(b)
        (z in fixed || !haskey(winding,z) || zone_v[z]>_SDP_LV_LIMIT) && continue
        unit=get(rated,z,0.0)>0 ? rated[z] : winding[z]
        unit>0 && (out[b]=unit)
    end
    out
end

# z=D*x, (A*D)*x=0, then z=(D*Nx)*y. All downstream expressions,
# containment audits, and recovery continue to use the original state units.
function _sdp_scaled_basis(A,kind,scales;diagnostics=nothing)
    all(==(1.0),scales) && return _sdp_basis(A,kind;diagnostics)
    reference=_sdp_basis(A,kind)
    B=A*Diagonal(scales)
    for r in axes(B,1)
        s=norm(B[r,:]);iszero(s) || (B[r,:]./=s)
    end
    N=Diagonal(scales)*_sdp_basis(B,kind;diagnostics)
    residual=norm(A*N,Inf)/max(1.0,norm(A,Inf)*norm(N,Inf))
    fallback=size(N,2)!=size(reference,2) || !isfinite(residual) || residual>1e-10
    if diagnostics!==nothing
        diagnostics[:scaling_basis_fallback]=fallback
        diagnostics[:scaling_basis_residual]=residual
    end
    fallback ? reference : N
end

# Magnitude bounds are indexed by physical voltage maps, including their scale.
# No nominal phase angles or sampled power-flow voltages enter these bounds.
function _sdp_map_key(row)
    isempty(row) && return (),0.0
    entries=sort!(collect(row);by=first)
    c=last(first(entries))
    Tuple((i,a/c) for (i,a) in entries),abs(c)
end

function _sdp_voltage_ranges(net,terminal_rows,fixed)
    ranges=Dict{Tuple,Tuple{Float64,Float64}}()
    neutral_map=_kr_neutral_map(net) # once, not per bus: the map is network-wide
    for (bus,d) in net["bus"]
        for (prefix,rows) in _sdp_voltage_maps(net,bus,terminal_rows;neutral=get(neutral_map,bus,nothing))
            fields=startswith(prefix,"v_") ? (prefix,) : (prefix*"_min",prefix*"_max")
            for field in fields
                haskey(d,field) || continue
                bounds=_sdp_vector(d,field,length(rows))
                for (row,bound) in zip(rows,bounds)
                    bound>=0 || _sdp_refuse("bus/$bus negative voltage bound")
                    key,scale=_sdp_map_key(row)
                    iszero(scale) && continue
                    lo,hi=get(ranges,key,(0.0,Inf))
                    ranges[key]=endswith(field,"min") ? (max(lo,bound/scale),hi) : (lo,min(hi,bound/scale))
                end
            end
        end
    end
    function range(row)
        if all(haskey(fixed,k) for k in keys(row))
            v=abs(sum((a*fixed[k] for (k,a) in row);init=0im))
            return v,v
        end
        key,scale=_sdp_map_key(row)
        lo,hi=get(ranges,key,(0.0,Inf))
        lo*scale,hi*scale
    end
    range
end

# A physical power bound and a positive bound on the SAME coil voltage imply
# an upper current bound. This strengthens, rather than merely rewrites, SDP.
function _sdp_current_bounds(devices,limits,voltage_range)
    bounds=[]
    function add(v,i,smax,label)
        lo,_=voltage_range(v)
        isfinite(smax) && smax>=0 && lo>0 || return
        # Upper bound of the quotient: the a-priori bound (smax from hypot,
        # ≤ 2 roundings; rounding model above) is ~1e-15 relative, so the
        # historical 1e-12 padding dominates and the model stays as it was
        # (Clarabel solves are sensitive to it). Zero power gives exactly zero
        # current, so that face is still eliminated. `lo` comes from the bound
        # profile, whose stored-and-rescaled floor can differ from the declared
        # one by an ulp (covered by the padding in practice; not verified).
        imax=smax==0 ? 0.0 : max(smax/lo*(1+1e-12),_sdp_up(_sdp_up(smax,2)/lo,1))
        isfinite(imax) && push!(bounds,(i,imax,label))
    end
    for (family,id,v,i,d) in devices
        n=length(v)
        if family==:load && lowercase(get(d,"model","constant_power"))=="constant_power"
            for k in 1:n
                add(v[k],i[k],hypot(d["p_nom"][k],d["q_nom"][k]),"load/$id/$k")
            end
        elseif family in (:generator,:voltage_source,:ibr)
            names=("p_min","p_max","q_min","q_max")
            if all(haskey(d,key) for key in names)
                values=[family==:voltage_source ? d[key] : _sdp_vector(d,key,n) for key in names]
                for k in 1:n
                    p=max(abs(values[1][k]),abs(values[2][k]))
                    q=max(abs(values[3][k]),abs(values[4][k]))
                    add(v[k],i[k],hypot(p,q),"$family/$id/$k")
                end
            end
        end
    end
    for (index,(v,i,d)) in enumerate(limits)
        haskey(d,"s_max") || continue
        smax=_sdp_vector(d,"s_max",length(v))
        existing=_sdp_vector(d,"i_max",length(v);default=fill(Inf,length(v)))
        for k in eachindex(v)
            lo,_=voltage_range(v[k])
            lo>0 && smax[k]/lo<existing[k] && add(v[k],i[k],smax[k],"rating/$index/$k")
        end
    end
    bounds
end

# Power-of-two row scaling is exact in ordinary binary floating-point range.
# Small rows are never amplified: nullspace roundoff in an implied equality
# must not become a unit-sized artificial restriction.
# Merge only identical scaled coefficient vectors, never approximately parallel
# rows. Opposing equal bounds become one equality; conflicting bounds survive.
function _sdp_split_complex_equalities!(model)
    F = JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef}
    S = JuMP.MOI.EqualTo{ComplexF64}
    refs = JuMP.all_constraints(model, F, S)
    for ref in refs
        object = JuMP.constraint_object(ref)
        residual = object.func - object.set.value
        JuMP.delete(model, ref)
        @constraint(model, real(residual) == 0)
        @constraint(model, imag(residual) == 0)
    end
    length(refs)
end

function _sdp_preprocess_affine!(model; split_complex=false)
    split = split_complex ? _sdp_split_complex_equalities!(model) : 0
    model.ext[:split_complex_equalities] = split
    groups=Dict{Any,Any}()
    count_before=0
    for (F,S) in JuMP.list_of_constraint_types(model)
        F==JuMP.AffExpr || continue
        S in (JuMP.MOI.EqualTo{Float64},JuMP.MOI.LessThan{Float64},JuMP.MOI.GreaterThan{Float64}) || continue
        for ref in JuMP.all_constraints(model,F,S)
            object=JuMP.constraint_object(ref);f=object.func;s=object.set
            terms=sort!([(JuMP.index(v).value,c) for (v,c) in f.terms if !iszero(c)];by=first)
            isempty(terms) && continue
            magnitude=maximum(abs(last(t)) for t in terms)
            scale=copysign(exp2(clamp(floor(log2(magnitude)),0,500)),last(first(terms)))
            key=[(v,c/scale) for (v,c) in terms]
            low=s isa JuMP.MOI.LessThan ? -Inf : (s isa JuMP.MOI.EqualTo ? s.value : s.lower)-f.constant
            high=s isa JuMP.MOI.GreaterThan ? Inf : (s isa JuMP.MOI.EqualTo ? s.value : s.upper)-f.constant
            low,high=scale>0 ? (low/scale,high/scale) : (high/scale,low/scale)
            if haskey(groups,key)
                g=groups[key];g[2]=max(g[2],low);g[3]=min(g[3],high);push!(g[4],ref)
            else
                g=Any[(f-f.constant)/scale,low,high,Any[ref]];groups[key]=g
            end
            count_before+=1
        end
    end
    count_after=0
    for (f,low,high,refs) in values(groups)
        for ref in refs;JuMP.delete(model,ref);end
        if low==high
            @constraint(model,f==low);count_after+=1
        else
            if isfinite(low);@constraint(model,f>=low);count_after+=1;end
            if isfinite(high);@constraint(model,f<=high);count_after+=1;end
        end
    end
    count_before-count_after
end

# --------------------------------------------------------------------------
# Entry box for the safe bound (`oa_model_safe_bound`): magnitude bounds of
# AC-feasible states and of their PSD-block entries.
#
# Rounding: every computed bound carries an a-priori error bound for IEEE
# binary64 round-to-nearest (the model of certificates/verified_upper_bound.jl,
# later in the PR stack):
# a sum of k products (any order, FMA included) has |fl(Σ) − Σ| ≤ γ_k Σ|terms|,
# γ_k = k·u/(1 − k·u), u = eps()/2 (Higham 2002, §3.1); complex inner products
# of length n are taken with γ_{n+4} ≥ the γ̃ of Higham §3.6; `abs` of a complex
# number (hypot) is assumed accurate to 1 ulp (≤ 2 roundings). Underflow adds
# at most u·floatmin per operation, absorbed by a floatmin term. BLAS matrix
# products are assumed to satisfy the classical γ_n bound (no Strassen). No
# directed rounding is used.
#
# Not verified (mapping): that the magnitude rows (voltage limits, current
# limits, derived current bounds, fixed source phasors, electrical equations
# with M = 0) are correct consequences of the network data, that every
# AC-feasible state lies in the range of the floating-point nullspace basis N,
# and the voltage/current ranges produced by `_sdp_bound_profile`. Only the
# arithmetic performed on these inputs is bounded.
# --------------------------------------------------------------------------
const _SDP_U=eps()/2
_sdp_γ(k)=k*_SDP_U/(1-k*_SDP_U)
# Upper bound of the exact value of a non-negative quantity whose computed value
# v̂ has relative error ≤ γ_k (and ≤ k·u·floatmin from underflow): exact ≤
# (v̂ + floatmin)/(1 − γ_k). With g = γ_{k+2} ≥ 3u, fl(1 + 4ĝ) ≥ 1 + 3g even with
# the rounding of ĝ itself, and fl(fl(v̂ + floatmin)·fl(1 + 4ĝ)) ≥
# (v̂ + floatmin)(1 − u)²(1 + 3g) ≥ (v̂ + floatmin)(1 + 2g) ≥ (v̂ + floatmin)/(1 − γ_k).
_sdp_up(v,k)=(v+floatmin())*(1+4_sdp_γ(k+2))
# Lower bound of |c| from the computed hypot ĉ (≥ |c|(1 − 2u)): fl(ĉ(1 − 4u)) ≤
# ĉ(1 − 4u)(1 + u) ≤ |c|(1 + 2u)(1 − 3u) ≤ |c|. Not used below 1e-300 (underflow).
_sdp_abs_lo(c)=(a=abs(c);a<1e-300 ? 0.0 : a*(1-4_SDP_U))

"""
Per-coordinate magnitude bounds `m` (|zₖ| ≤ mₖ for every AC-feasible state z,
per unit) by triangle-inequality propagation over rows |Σ cₖ zₖ| ≤ M:
mₖ ≤ (M + Σ_{j≠k} |cⱼ| mⱼ)/|cₖ|. `rows` holds (Dict coordinate=>coefficient, M);
electrical equations have M = 0; fixed coordinates start at their magnitude.
Every computed bound is an upper bound of the exact real value for the given
(floating-point) rows: a-priori rounding error bounds, see the section header.
Used only for the safe bound's entry box.
"""
function _sdp_magnitude_bounds(n::Int,rows,fixed;passes::Int=50)
    m=fill(Inf,n)
    for (k,v) in fixed;k<=n && (m[k]=_sdp_up(abs(v),2));end
    # Worklist propagation: a row is revisited only when one of its coordinates
    # tightened (long unreduced chains need many hops; full sweeps were slow).
    # `passes` caps the work at passes × (number of rows) row visits.
    users=[Int[] for _ in 1:n]
    for (r,(row,M)) in enumerate(rows)
        isfinite(M) || continue
        for (k,c) in row;(k<=n && !iszero(c)) && push!(users[k],r);end
    end
    queue=collect(eachindex(rows));queued=trues(length(rows));head=1;visits=0
    while head<=length(queue) && visits<passes*length(rows)
        r=queue[head];head+=1;queued[r]=false;visits+=1
        row,M=rows[r];isfinite(M) || continue
        tot=0.0;ninf=0;kinf=0;nt=0
        for (j,cj) in row
            iszero(cj) && continue
            isfinite(m[j]) ? (tot+=abs(cj)*m[j];nt+=1) : (ninf+=1;kinf=j)
        end
        ninf>1 && continue
        # Ŝₖ = fl(M + tot − |cₖ|mₖ) is a sum of nt+1 terms, each a product with
        # ≤ 3 roundings (hypot, multiply), so |Ŝₖ − Sₖ| ≤ γ_K (M + Σ|terms|),
        # K = nt + 4, independently of k; Σ|terms| ≤ up(M + tot).
        K=nt+4;E=_sdp_up(_sdp_γ(K)*_sdp_up(M+tot,K),1)
        for (k,ck) in row
            alo=_sdp_abs_lo(ck);alo>0 || continue
            ninf==1 && k!=kinf && continue
            rest=M+tot-(isfinite(m[k]) ? abs(ck)*m[k] : 0.0)
            cand=_sdp_up(_sdp_up(max(rest,0.0)+E,1)/alo,1)
            if cand<m[k]*(1-1e-9)          # skip negligible progress (validity unaffected)
                m[k]=cand
                for r2 in users[k];queued[r2] || (push!(queue,r2);queued[r2]=true);end
            end
        end
        head>4length(rows) && (queue=queue[head:end];head=1)   # bound memory
    end
    m
end

"""
Record a safe-bound box for the variables of a PSD block whose entries, at the
lift of any AC-feasible state, satisfy |H_ab| ≤ M_a M_b (not imposed on the
model): `M` bounds the block's coordinates. Diagonal real parts get [0, M_a²].
For the real embedding X (2m×2m) of H the lift is X = wwᵀ + w′w′ᵀ with
w = [u; v], w′ = [−v; u], y = u + iv, so |X_pq| ≤ |y_a||y_b| and X_pp ≥ 0.
`M === nothing` or a non-finite `M` records nothing and counts the block in
`model.ext[:sdp_unboxed_blocks]`.
"""
function _sdp_record_block_box!(model,H,M)
    if M===nothing || any(!isfinite,M)
        model.ext[:sdp_unboxed_blocks]=get(model.ext,:sdp_unboxed_blocks,0)+1
        return
    end
    box=get!(()->Dict{JuMP.VariableRef,NTuple{2,Float64}}(),model.ext,:oa_entry_box)
    put!(v,lo,hi)=(old=get(box,v,(-Inf,Inf));box[v]=(max(old[1],lo),min(old[2],hi)))
    if H isa AbstractMatrix{<:JuMP.VariableRef}       # real embedding X (2m×2m)
        mm=length(M)
        for p in axes(H,1),q in axes(H,2)
            a=(p-1)%mm+1;b=(q-1)%mm+1;r=_sdp_up(M[a]*M[b],1)
            p==q ? put!(H[p,q],0.0,r) : put!(H[p,q],-r,r)
        end
    else                                # small blocks / HermitianPSDCone / Hermitian matrix space
        for a in axes(H,1),b in axes(H,2)
            r=_sdp_up(M[a]*M[b],1);e=H[a,b]
            e isa Number && continue
            # Identify the real part of a diagonal entry by position: it is ≥ 0.
            for (part,isreal) in ((real(e),true),(imag(e),false))
                f=part isa JuMP.AffExpr ? part : JuMP.AffExpr(0.0)
                length(f.terms)==1 && iszero(f.constant) || continue
                (v,c),=f.terms;iszero(c) && continue
                bd=_sdp_up(r/abs(c),1)
                a==b && isreal ? put!(v,0.0,bd) : put!(v,-bd,bd)
            end
        end
    end
end
