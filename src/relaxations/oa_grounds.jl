# Exact grounding of near-ideal earthing shunts.

"""
    oa_exact_grounds(net; threshold=1e6) -> (net′, report)

Return a copy of `net` in which every single-terminal shunt whose admittance
magnitude is at least `threshold` siemens is replaced by a perfect ground: the
terminal joins its bus's `perfectly_grounded_terminals` and the shunt is
removed. `report` lists the converted shunts.

**This is a model change, not a relaxation.** In `net` the terminal voltage is
`Vn = I/Y`; in `net′` it is `Vn = 0`, and the shunt's loss `|I|²·Re(1/Y)` is
gone. The two problems have different feasible sets and optima, so a bound
computed on `net′` is a bound for `net′` only, not for `net`. Build both the
exact reference and the relaxation from `net′` when comparing them.

Why use it: a shunt of, e.g., B = −1e10 S leaves the terminal voltage at
I/Y ≈ 1e-11 per unit. That is physically zero, but it couples the voltage to
the current with a factor ~1e10, which makes lifted relaxations ill-posed (no
Slater point, multipliers ~1e11, false solver optima). The perfect ground
removes the coordinate and its KCL row instead.

Scope: only shunts with exactly one terminal (`terminal_map` of length 1) are
considered; the threshold applies to `|G_1_1 + j·B_1_1|` in siemens (absolute,
not relative to the network's impedance base). Multi-terminal shunts are left
unchanged. The shunt schema has no status flag: every listed shunt is in
service.
"""
function oa_exact_grounds(net::AbstractDict;threshold::Real=1e6)
    out=deepcopy(net);report=NamedTuple[]
    shunts=get(out,"shunt",Dict{String,Any}())
    for id in collect(keys(shunts))
        d=shunts[id];tm=get(d,"terminal_map",String[])
        length(tm)==1 || continue
        # Read through the shared parser: it rejects entries outside the terminal map.
        y=abs(only(_l3f_shunt_matrix(d,1)))
        y>=threshold || continue
        bus=out["bus"][d["bus"]]
        grounded=get!(bus,"perfectly_grounded_terminals",String[])
        tm[1] in grounded || push!(grounded,tm[1])
        delete!(shunts,id)
        push!(report,(;shunt=id,bus=d["bus"],terminal=tm[1],admittance_S=y))
    end
    out,report
end
