# Reference of a floating zone, for example a low-voltage network with an isolated
# neutral (IT) and no line charging. Adding one constant to all its voltages
# changes no equation, so without a limit to ground the zone's voltages have no
# finite bound. If no constraint or cost sees the constant either, every feasible
# state has an equivalent one with a chosen terminal at zero. That equation is
# added to the circuit equations: the feasible powers, the currents and the
# optimal value are unchanged.

# Whether the shift changes the value of `row`, beyond the rounding of its sum.
function _sdp_sees_shift(row,zone)
    total=0.0im;size=0.0;count=0
    for (k,c) in row
        k in zone && (total+=c;size+=abs(c);count+=1)
    end
    abs(total)>4count*eps()*size
end

# Buses joined by conductors: lines, closed switches and regulators.
function _sdp_conductive_zones(net)
    parent=Dict(b=>b for b in keys(net["bus"]))
    root(b)=(while parent[b]!=b;b=parent[b];end;b)
    join!(d)=(parent[root(d["bus_from"])]=root(d["bus_to"]))
    foreach(join!,values(get(net,"line",Dict())))
    foreach(d->d["open_switch"] || join!(d),values(get(net,"switch",Dict())))
    for kind in ("single_phase_autotransformer","open_delta_regulator")
        foreach(join!,values(get(get(net,"transformer",Dict()),kind,Dict())))
    end
    zones=Dict{String,Vector{String}}()
    for b in sort!(collect(keys(parent)));push!(get!(zones,root(b),String[]),b);end
    sort!(collect(values(zones)))
end

"""
Zones whose voltages to ground only have meaning up to a common constant, with
the terminal chosen as reference (a neutral if there is one):
`(; reference, coordinate, terminals)` each. `limited(row)` tells whether the data
declare a limit on that voltage. A zone is left alone if the constant is seen by
- any circuit equation or current balance (earthing, line charging);
- a declared voltage limit, or a voltage in `voltage_rows` (explicit cuts);
- the port of a load, generator, inverter or source, whose power, limits and cost
  would change;
- a current with a rating, or a voltage to ground in an apparent-power rating.
"""
function _sdp_floating_zones(net,voltage,neutral_map,equations,devices,limits,voltage_maps,limited,fixed,voltage_rows)
    out=NamedTuple[]
    for buses in _sdp_conductive_zones(net)
        terminals=[(b,t) for b in buses for t in net["bus"][b]["terminal_names"]]
        zone=Set(voltage[key] for key in terminals)
        (0 in zone || any(k->haskey(fixed,k),zone)) && continue
        sees(row)=_sdp_sees_shift(row,zone)
        any(sees,equations) && continue
        any(row->sees(row) && limited(row),(row for b in buses for rows in values(voltage_maps(b)) for row in rows)) && continue
        any(sees,voltage_rows) && continue
        any(d->d[1] in (:load,:generator,:ibr,:ibr_internal,:voltage_source) && (any(sees,d[3]) || any(sees,d[4])),devices) && continue
        any(((v,i,d),)->(haskey(d,"i_max") || haskey(d,"s_max")) && any(sees,i) || haskey(d,"s_max") && any(sees,v),limits) && continue
        at=findfirst(((b,t),)->t==get(neutral_map,b,nothing),terminals)
        reference=terminals[something(at,1)]
        push!(out,(;reference,coordinate=voltage[reference],terminals))
    end
    out
end

# The equivalent state with each pinned reference at zero.
function _sdp_pinned_voltages(pins,values)
    isempty(pins) && return values
    out=copy(values)
    for pin in pins
        haskey(values,pin.reference) || continue
        shift=values[pin.reference]
        for key in pin.terminals;haskey(out,key) && (out[key]-=shift);end
    end
    out
end
