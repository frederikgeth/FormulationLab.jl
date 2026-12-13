_sdp_entries(x) = x isa Real ? (x,) : x

function _sdp_is_impedance_load(d)
    law=lowercase(String(get(d,"model","constant_power")))
    law=="constant_impedance" && return true
    if law=="exponential"
        return all(k->haskey(d,k) && all(==(2),_sdp_entries(d[k])),
                   ("gamma_p","gamma_q"))
    elseif law=="zip"
        return all(k->haskey(d,k)&&all(==(1),_sdp_entries(d[k])),
                   ("alpha_z","beta_z")) &&
            all(k->haskey(d,k)&&all(iszero,_sdp_entries(d[k])),
                ("alpha_i","alpha_p","beta_i","beta_p"))
    end
    false
end
function _sdp_has_load_envelope(d)
    law=lowercase(String(get(d,"model","constant_power")))
    law=="constant_current" && return true
    law=="zip" && return any(k->any(!iszero,_sdp_entries(get(d,k,()))),
                             ("alpha_i","beta_i"))
    law=="exponential" && return any(k->any(x->x ∉ (0,2),
        _sdp_entries(get(d,k,()))),("gamma_p","gamma_q"))
    false
end

# Static AC components and physical voltage maps. No controls are evaluated.
function _sdp_scalar(d,k,default=0.0)
    x=get(d,k,default)
    x isa Real && isfinite(x) || _sdp_refuse("$k must be a finite scalar")
    Float64(x)
end
function _sdp_vector(d,k,n;default=nothing)
    haskey(d,k) || return default
    raw=d[k];v=raw isa Real ? fill(Float64(raw),n) : Float64.(raw)
    length(v)==n && all(isfinite,v) || _sdp_refuse("$k requires $n finite values")
    v
end

function _sdp_connection(net,bus,tm,cfg,n;roll=1,neutral=get(_kr_neutral_map(net),bus,nothing))
    if cfg=="WYE"
        phases=findall(t->t!=neutral,tm)
        length(phases)==n || _sdp_refuse("$bus wye phase/neutral map mismatch")
        q=findfirst(==(neutral),tm)
        return [Float64(j==phases[k])-Float64(q!==nothing && j==q) for k in 1:n,j in eachindex(tm)]
    elseif cfg=="DELTA" && length(tm)==3 && n==3
        roll in (-1,1) || _sdp_refuse("delta_roll must be -1 or 1")
        return [Float64(j==k)-Float64(j==mod1(k+roll,3)) for k in 1:3,j in 1:3]
    end
    _l3f_connection_incidence(cfg,length(tm),n)
end

# Two-terminal transformer coils are oriented by terminal order, as in
# BMOPFTools since 682248582: the coil runs from the first terminal to the
# second, so ["n","a"] is a polarity-reversed coil dotted at the neutral, as
# OpenDSS reads `bus.4.1`. Loads and generators keep the phase-minus-neutral
# reading of `_sdp_connection`; only transformer windings use these helpers.
_sdp_reversed_coil(tm,neutral)=neutral!==nothing && length(tm)==2 && tm[1]==neutral && tm[2]!=neutral

# Position of a winding's return terminal, where r/x_neutral grounds it: the
# second terminal of a two-terminal map that holds the bus neutral (the phase
# end of a reversed coil, where OpenDSS puts `rneut`), the neutral otherwise.
function _sdp_coil_return_index(tm,neutral)
    ni=neutral===nothing ? nothing : findfirst(==(neutral),tm)
    ni!==nothing && length(tm)==2 ? 2 : ni
end

# A single-phase regulator's series and common windings share the coil's
# return terminal, which the model bonds across the unit. A reversed coil puts
# the neutral at the dotted end, so it has no regulator reading; BMOPFTools
# refuses it in the Ybus primitive and the OPF alike (e36e39dea).
function _sdp_check_regulator_coil(subtype,d,label,neutral_from,neutral_to)
    subtype=="single_phase_autotransformer" || return nothing
    for (side,nt) in (("from",neutral_from),("to",neutral_to))
        tm=get(d,"terminal_map_$side",String[])
        _sdp_reversed_coil(tm,nt) && _sdp_refuse("$label $side coil $(collect(tm)) is dotted at the neutral '$nt' "*
            "(a polarity-reversed coil); a single-phase regulator needs its coils oriented phase then neutral")
    end
    nothing
end
function _sdp_check_regulator_coil(net,subtype,d,label;neutral_map=nothing)
    subtype=="single_phase_autotransformer" || return nothing
    neutral_map===nothing && (neutral_map=_kr_neutral_map(net))
    _sdp_check_regulator_coil(subtype,d,label,get(neutral_map,d["bus_from"],nothing),get(neutral_map,d["bus_to"],nothing))
end

# Scalar ratings follow the pinned schema's whole-bank / line-line convention.
# Arrays retain the explicit per-coil dictionary contract, including coil volts.
# Do not broadcast a scalar bank rating to every coil.
function _sdp_capacitor_plan(net,d,label;neutral_map=nothing)
    _sdp_fields(d,("bus","terminal_map","configuration","q_rated","v_nom"),label)
    all(haskey(d,k) for k in ("bus","terminal_map","configuration","q_rated","v_nom")) ||
        _sdp_refuse("$label requires bus, terminal_map, configuration, q_rated and v_nom")
    d["configuration"] isa AbstractString || _sdp_refuse("$label requires a named configuration")
    tm=d["terminal_map"];cfg=uppercase(d["configuration"])
    cfg in ("SINGLE_PHASE","WYE","DELTA") || _sdp_refuse("$label unknown configuration")
    nt=get(neutral_map===nothing ? _kr_neutral_map(net) : neutral_map,d["bus"],nothing)
    n=cfg=="SINGLE_PHASE" || cfg=="DELTA" && length(tm)==2 ? 1 :
        cfg=="DELTA" ? 3 : count(!=(nt),tm)
    n>0 || _sdp_refuse("$label requires a capacitor connection")
    D=_sdp_connection(net,d["bus"],tm,cfg,n;neutral=nt)
    raw=d["q_rated"];volts=d["v_nom"]
    valid(x)=x isa Real && !(x isa Bool) && isfinite(x)
    if raw isa Real
        valid(raw) && raw>=0 || _sdp_refuse("$label invalid bank rating")
        valid(volts) && volts>0 || _sdp_refuse("$label bank rating requires positive scalar v_nom")
        cfg=="SINGLE_PHASE" || n==3 || _sdp_refuse("$label scalar WYE/DELTA rating requires three coils")
        q=fill(Float64(raw)/n,n)
        vn=fill(Float64(volts)/(cfg=="WYE" ? sqrt(3) : 1),n)
    else
        raw isa AbstractVector && length(raw)==n && all(x->valid(x)&&x>=0,raw) ||
            _sdp_refuse("$label q_rated requires $n nonnegative coil ratings")
        v=volts isa Real ? fill(volts,n) : volts
        v isa AbstractVector && length(v)==n && all(x->valid(x)&&x>0,v) ||
            _sdp_refuse("$label v_nom requires positive coil voltages")
        q=Float64.(raw);vn=Float64.(v)
    end
    b=q./vn.^2
    all(isfinite,b) || _sdp_refuse("$label nonfinite susceptance")
    (;D,b)
end

# Stamps an internal neutral-earth branch, including an exact ideal ground.
# Return its current separately so winding and terminal ratings are distinguishable.
function _sdp_ground!(d,rkey,xkey,neutral_index,v,newvar,equations,zb;equation_metadata=nothing,label="ground")
    result=[_SDPRow() for _ in v]
    haskey(d,rkey) || haskey(d,xkey) || return result
    neutral_index===nothing && _sdp_refuse("$rkey/$xkey require an explicit winding neutral")
    z=complex(_sdp_scalar(d,rkey),_sdp_scalar(d,xkey))
    real(z)>=0 && imag(z)>=0 || _sdp_refuse("negative grounding impedance")
    if iszero(z)
        push!(equations,copy(v[neutral_index]))
        _sdp_record_equation!(equation_metadata,equations,label,:V)
        result[neutral_index]=_sdp_e(newvar())
    else
        _sdp_add!(result[neutral_index],v[neutral_index],zb/z)
    end
    result
end

function _sdp_stamp_static!(net,newvar,terminal_rows,matrows,inject,equations,devices,limits,zb;neutral_map=nothing,equation_metadata=nothing,limit_metadata=nothing)
    for (id,d) in get(net,"switch",Dict())
        _sdp_fields(d,("bus_from","bus_to","terminal_map_from","terminal_map_to","open_switch","i_max","s_max"),"switch/$id")
        get(d,"open_switch",nothing) isa Bool || _sdp_refuse("switch/$id needs a fixed Boolean open_switch")
        vf=terminal_rows(d["bus_from"],d["terminal_map_from"]);vt=terminal_rows(d["bus_to"],d["terminal_map_to"])
        length(vf)==length(vt) || _sdp_refuse("switch/$id map arity mismatch")
        cf=d["open_switch"] ? [_SDPRow() for _ in vf] : [_sdp_e(newvar()) for _ in vf]
        if !d["open_switch"]
            for k in eachindex(vf)
                push!(equations,_sdp_add!(copy(vf[k]),vt[k],-1))
                _sdp_record_equation!(equation_metadata,equations,"switch/$id/drop/$k",:V)
            end
        end
        ct=[_sdp_add!(_SDPRow(),i,-1) for i in cf]
        inject(d["bus_from"],d["terminal_map_from"],cf);inject(d["bus_to"],d["terminal_map_to"],ct)
        for (side,v,i) in ((:from,vf,cf),(:to,vt,ct))
            push!(devices,(Symbol("switch_",side),id,v,i,Dict()));push!(limits,(v,i,d))
            _sdp_record_limit!(limit_metadata,limits;label="switch/$id/$side",family=:switch,id,side,
                voltage_basis=:terminal_to_ground,current_basis=:terminal,
                sources=Dict(k=>_sdp_limit_source(("switch",id,k),d[k]) for k in ("i_max","s_max") if haskey(d,k)))
        end
    end
    for (id,d) in get(net,"capacitor",Dict())
        neutral_map===nothing && (neutral_map=_kr_neutral_map(net))
        p=_sdp_capacitor_plan(net,d,"capacitor/$id";neutral_map)
        tm=d["terminal_map"];v=terminal_rows(d["bus"],tm)
        u=matrows(p.D,v);i=[_sdp_add!(_SDPRow(),u[k],im*p.b[k]*zb) for k in eachindex(u)]
        inject(d["bus"],tm,matrows(transpose(p.D),i))
        push!(devices,(:capacitor,id,u,i,d))
    end
end

# All magnitude constraints are affine in the same global moment matrix.
function _sdp_voltage_maps(net,b,terminal_rows;neutral=get(_kr_neutral_map(net),b,nothing))
    d=net["bus"][b];tm=d["terminal_names"];v=terminal_rows(b,tm)
    nt=neutral;ni=findfirst(==(nt),tm)
    ph=findall(t->t!=nt,tm);vp=v[ph]
    pn=[ni===nothing ? copy(r) : _sdp_add!(copy(r),v[ni],-1) for r in vp]
    pairs=length(vp)==3 ? [(1,2),(2,3),(3,1)] : [(i,j) for i in eachindex(vp) for j in i+1:length(vp)]
    pp=[_sdp_add!(copy(vp[i]),vp[j],-1) for (i,j) in pairs]
    maps=Dict("vpn"=>pn,"vpp"=>pp)
    if ni!==nothing;maps["vn"]=[v[ni]];end
    if length(ph)==3
        a=cis(2pi/3)
        declared=get(get(net,"terminal_conventions",Dict()),"phase",["a","b","c"])
        if !(length(declared)==3 && allunique(declared) && all(t->t in tm[ph],declared));declared=["a","b","c"];end
        seq=length(declared)==3 && all(t->t in tm[ph],declared) ? [findfirst(==(t),tm[ph]) for t in declared] : collect(1:3)
        for (name,coef) in (("vpos",[1,a,a^2]),("vneg",[1,a^2,a]),("vzero",[1,1,1]))
            r=_SDPRow();for k in 1:3;_sdp_add!(r,pn[seq[k]],coef[k]/3);end
            maps[name]=[r]
        end
    end
    # Legacy full-terminal arrays and schema per-phase arrays are both explicit.
    for key in ("v_min","v_max")
        if haskey(d,key)
            n=d[key] isa Real ? 1 : length(d[key])
            maps[key]=n==length(tm) ? v : n==length(ph) ? vp :
                _sdp_refuse("bus/$b $key must match phases or all terminals")
        end
    end
    maps
end
function _sdp_bus_limits!(model,net,terminal_rows,lift,vb;fixed=Dict())
    neutral_map=_kr_neutral_map(net)
    for (b,d) in net["bus"]
        maps=_sdp_voltage_maps(net,b,terminal_rows;neutral=get(neutral_map,b,nothing))
        if haskey(model.ext,:soc_policy) && model.ext[:soc_policy].physical
            for rows in values(maps), r in rows
                @constraint(model,real(lift(r,r))>=0)
            end
        end
        for key in ("v_min","v_max","vpn_min","vpn_max","vpp_min","vpp_max","vn_max","vpos_min","vpos_max","vneg_max","vzero_max")
            haskey(d,key) || continue
            prefix=startswith(key,"v_") ? key : first(split(key,"_"))
            haskey(maps,prefix) || _sdp_refuse("bus/$b $key requires the corresponding terminals")
            rows=maps[prefix];bound=_sdp_vector(d,key,length(rows))
            for (r,value) in zip(rows,bound)
                value>=0 || _sdp_refuse("bus/$b negative voltage bound")
                # Source maps are known before the floating-point nullspace.
                # Remove only satisfied fixed bounds; retain contradictions as
                # explicit constant constraints, so infeasibility is preserved.
                if all(haskey(fixed,k) for k in keys(r))
                    known=abs(sum((c*fixed[k] for (k,c) in r);init=0im))
                    satisfied=endswith(key,"min") ? known>=value : known<=value
                    satisfied && continue
                    w=JuMP.AffExpr((known/vb)^2)
                else
                    endswith(key,"min") && iszero(value) && continue
                    # Zero upper voltage maps have been eliminated before lifting.
                    endswith(key,"max") && iszero(value) && continue
                    w=real(lift(r,r))
                end
                lim=(value/vb)^2
                endswith(key,"min") ? @constraint(model,w>=lim) : @constraint(model,w<=lim)
            end
        end
    end
end

# Outer convex envelope of t=x^a. Chords are used only with finite engineering
# bounds; the global epigraph/hypograph remains valid without an upper bound.
#
# `on_skip(a,lo,hi)` is called when the chord cannot be added. For 0<a<1 the
# missing chord is the LOWER side of t, so a minimizing objective can reduce
# the voltage-law factor (shed load) down to zero.
function _sdp_power_envelope!(model,x,a,lo,hi;on_skip=nothing)
    a==0 && return 1.0
    a==1 && return x
    t=@variable(model,lower_bound=0)
    haskey(model.ext,:ac_audit) && push!(model.ext[:ac_audit].envelopes,(x,t,a))
    if 0<a<1
        @constraint(model,[x,1.0,t] in JuMP.MOI.PowerCone(a))
    elseif a>1
        @constraint(model,[t,1.0,x] in JuMP.MOI.PowerCone(1/a))
    else
        @constraint(model,[t,x,1.0] in JuMP.MOI.PowerCone(1/(1-a)))
    end
    if isfinite(hi) && (a>=0 || lo>0)
        if lo==hi
            @constraint(model,t==lo^a)
        else
            chord=lo^a+(hi^a-lo^a)/(hi-lo)*(x-lo)
            0<a<1 ? @constraint(model,t>=chord) : @constraint(model,t<=chord)
        end
    elseif on_skip!==nothing
        on_skip(a,lo,hi)
    end
    t
end

# One diagnostic record per load channel and exponent whose envelope secant
# was skipped. `consequence` names the unbounded side of the voltage law.
function _sdp_envelope_skip_record(id,k,a,lo,hi)
    (;load=String(id),channel=k,exponent=a,squared_voltage_range=(lo,hi),
      consequence=0<a<1 ? :factor_can_drop_to_zero : :factor_unbounded_above,
      reason=isfinite(hi) ? "zero lower voltage bound with negative exponent" :
          "no finite upper voltage bound")
end
function _sdp_load_range(net,b,u,terminal_rows,vb)
    lo=0.0;hi=Inf
    d=net["bus"][b];maps=_sdp_voltage_maps(net,b,terminal_rows)
    for (prefix,rows) in maps
        keys=startswith(prefix,"v_") ? (prefix,) : (prefix*"_min",prefix*"_max")
        for key in keys
            haskey(d,key) || continue
            bounds=_sdp_vector(d,key,length(rows))
            for (r,value) in zip(rows,bounds)
                if r==u || r==_sdp_add!(_SDPRow(),u,-1)
                    endswith(key,"min") ? (lo=max(lo,(value/vb)^2)) : (hi=min(hi,(value/vb)^2))
                end
            end
        end
    end
    lo<=hi || _sdp_refuse("inconsistent load voltage bounds")
    lo,hi
end
function _sdp_load_law!(model,net,id,d,v,s,lift,terminal_rows,vb,sb;voltage_range=nothing,
                        skipped_secants=nothing)
    n=length(v);p=_sdp_vector(d,"p_nom",n);q=_sdp_vector(d,"q_nom",n)
    law=lowercase(get(d,"model","constant_power"))
    _sdp_is_impedance_load(d) && return # already enforced as a linear current law
    vn=law=="constant_power" ? ones(n) : _sdp_vector(d,"v_nom",n)
    vn!==nothing && all(>(0),vn) || _sdp_refuse("load/$id requires positive v_nom")
    if law=="zip"
        for names in (("alpha_z","alpha_i","alpha_p"),("beta_z","beta_i","beta_p"))
            vals=[_sdp_vector(d,k,n) for k in names]
            all(x->x!==nothing,vals) || _sdp_refuse("load/$id requires all ZIP fractions")
            all(x->all(>=(0),x),vals) && all(isapprox.(sum(vals),1;atol=1e-10)) || _sdp_refuse("load/$id invalid ZIP fractions")
        end
    end
    for k in 1:n
        x=real(lift(v[k],v[k]))*(vb/vn[k])^2
        low,high=_sdp_load_range(net,d["bus"],v[k],terminal_rows,vb)
        if voltage_range!==nothing
            lo,hi=voltage_range(v[k]);low=max(low,(lo/vb)^2);high=min(high,(hi/vb)^2)
        end
        low*=(vb/vn[k])^2;high*=(vb/vn[k])^2
        cache=Dict{Float64,Any}()
        skip=skipped_secants===nothing ? nothing :
            (a,lo,hi)->push!(skipped_secants,_sdp_envelope_skip_record(id,k,a,lo,hi))
        power(a)=get!(cache,Float64(a)) do;_sdp_power_envelope!(model,x,Float64(a),low,high;on_skip=skip);end
        rhs = if law=="constant_power"
            (1.0,1.0)
        elseif law=="constant_current"
            (power(0.5),power(0.5))
        elseif law=="zip"
            tuple((sum(_sdp_vector(d,prefix*suffix,n)[k]*power(a) for (suffix,a) in (("_z",1),("_i",0.5),("_p",0))) for prefix in ("alpha","beta"))...)
        elseif law=="exponential"
            gp=_sdp_vector(d,"gamma_p",n);gq=_sdp_vector(d,"gamma_q",n)
            gp!==nothing && gq!==nothing || _sdp_refuse("load/$id requires both exponents")
            (power(gp[k]/2),power(gq[k]/2))
        else
            _sdp_refuse("load/$id unknown voltage law")
        end
        @constraint(model,real(s[k])==p[k]/sb*rhs[1]);@constraint(model,imag(s[k])==q[k]/sb*rhs[2])
    end
end
