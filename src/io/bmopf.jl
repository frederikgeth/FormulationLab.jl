"""A BMOPF document read by PowerIO, with retained parser diagnostics and schema identity.

`network` is an independent SI snapshot in FormulationLab's internal field names
and sign conventions (the BMOPFTools draft dialect); `dialect` records every
translation `read_bmopf` applied to PowerIO's emission to get there. Retained-source
diagnostics are not claims of formulation support; every formulation must run its
own applicability check.
"""
struct BMOPFInput
    network::Dict{String,Any}
    diagnostics::Vector{PowerIO.Diagnostic}
    schema_version::Union{Nothing,String}
    source_sha256::String
    dialect::Dict{String,Any}
end

"""Read a BMOPF path, JSON string, IO, or PowerIO multiconductor module.

PowerIO owns exchange parsing. PowerIO 0.12 emits the dsopt-schema BMOPF 0.2.0
proposal; `read_bmopf` translates that emission into the internal dialect the
formulation builders read (see [`BMOPFInput`](@ref)). Programmatic dictionaries can
also be passed directly to formulation builders; they are not represented as
schema-validated inputs and are not translated.

With `strict=true` (the default) a field or record PowerIO dropped while writing
the document is an error rather than a warning: a dropped rating, bound or
element would silently change the optimization problem.

A PowerIO module read from an older BMOPF draft needs its source document,
`source` (JSON text), whenever it has a power factor or regulator ratio to
translate, because only the source shows whether the draft states a value (copied
unchanged by PowerIO) or PowerIO rebuilt it from retained source data (0.2.0
meaning). Paths, JSON strings and IO supply it themselves.
"""
function read_bmopf(input::Union{AbstractString,IO}; strict::Bool=true)
    if input isa IO
        text = read(input, String)
        return read_bmopf(PowerIO.parse(IOBuffer(text); format="bmopf-json"); strict, source=text)
    elseif startswith(lstrip(input), "{")
        return read_bmopf(PowerIO.parse(IOBuffer(input); format="bmopf-json"); strict, source=input)
    end
    module_value = PowerIO.parse(input; format="bmopf-json")
    read_bmopf(module_value; strict, source=_bmopf_is_legacy(module_value) ? read(input, String) : nothing)
end

_bmopf_is_legacy(m) = any(d -> d.code == "READ.BMOPF.SCHEMA_LEGACY", m.diagnostics)

function read_bmopf(input::PowerIO.PioModule{PowerIO.MulticonductorNetwork}; strict::Bool=true,
        source::Union{Nothing,AbstractString}=nothing)
    emitted = PowerIO.emit(input, "bmopf-json")
    raw = emitted.text
    raw === nothing && throw(ArgumentError("PowerIO did not emit a single BMOPF document"))
    strict && _refuse_dropped_bmopf_fields(emitted.diagnostics)
    net = JSON3.read(raw, Dict{String,Any})
    meta = get(net, "meta", Dict())
    version = get(meta, "schema_version", nothing)
    legacy = _bmopf_is_legacy(input)
    draft_stated = Set{String}()
    if legacy
        if source === nothing
            pending = _bmopf_translated_values(net)
            isempty(pending) || throw(ArgumentError(
                "PowerIO read an older BMOPF draft, and what " * join(pending, ", ") *
                " mean depends on whether the source states them or PowerIO rebuilt them from " *
                "retained source data; pass the document as a path, JSON string or IO, or pass source="))
        else
            draft_stated = _bmopf_draft_stated(JSON3.read(source, Dict{String,Any}))
        end
    end
    dialect = _bmopf_to_internal_dialect!(net; draft_stated)
    dialect["source_dialect"] = legacy ? "draft" : "0.2.0"
    BMOPFInput(net, vcat(input.diagnostics, emitted.diagnostics),
        version === nothing ? nothing : String(version), bytes2hex(SHA.sha256(raw)), dialect)
end

# Records of PowerIO's emission whose value translation depends on the source dialect.
function _bmopf_translated_values(net::AbstractDict)
    out = String[]
    for (id, profile) in _bmopf_records(net, "control_profile")
        law = profile isa AbstractDict ? get(profile, "power_factor", nothing) : nothing
        law isa AbstractDict && get(law, "pf", nothing) isa Real && push!(out, "control_profile/$id")
    end
    transformers = _bmopf_records(net, "transformer")
    for subtype in _BMOPF_REGULATOR_SUBTYPES, (id, tx) in _bmopf_records(transformers, subtype)
        tx isa AbstractDict && any(s -> haskey(tx, "voltage_ratio" * s), ("", "_min", "_max")) &&
            push!(out, "transformer/$subtype/$id")
    end
    sort!(out)
end

# Records an older-draft source states in the draft dialect: a top-level power
# factor, or a regulator `tap_ratio` field. PowerIO copies these values unchanged.
function _bmopf_draft_stated(source::AbstractDict)
    out = Set{String}()
    for (id, profile) in _bmopf_records(source, "control_profile")
        law = profile isa AbstractDict ? get(profile, "power_factor", nothing) : nothing
        law isa AbstractDict && get(law, "pf", nothing) isa Real && push!(out, "control_profile/$id")
    end
    transformers = _bmopf_records(source, "transformer")
    for subtype in _BMOPF_REGULATOR_SUBTYPES, (id, tx) in _bmopf_records(transformers, subtype)
        tx isa AbstractDict && any(s -> haskey(tx, "tap_ratio" * s), ("", "_min", "_max")) &&
            push!(out, "transformer/$subtype/$id")
    end
    out
end

# Fields PowerIO's BMOPF writer may drop without changing any constraint the
# formulations build: the 0.2.0 schema has no voltage-source configuration, and
# every formulation reads a source from its terminal map.
const _BMOPF_BENIGN_DROPPED_FIELDS = ("configuration",)

function _refuse_dropped_bmopf_fields(diagnostics)
    dropped = String[]
    for d in diagnostics
        d.code in ("EMIT.BMOPF.FIELD_DROPPED", "EMIT.BMOPF.RECORD_DROPPED") || continue
        field = d.code == "EMIT.BMOPF.FIELD_DROPPED" && d.details isa AbstractDict ?
            get(d.details, "field", nothing) : nothing
        field in _BMOPF_BENIGN_DROPPED_FIELDS && continue
        push!(dropped, d.message)
    end
    isempty(dropped) || throw(ArgumentError(
        "PowerIO dropped fields or records while writing the BMOPF document, which would change " *
        "the problem: " * join(dropped, "; ") * ". Pass strict=false to read it anyway."))
    nothing
end

const _BMOPF_REGULATOR_SUBTYPES = ("single_phase_autotransformer", "open_delta_regulator")
const _BMOPF_PRICED_FAMILIES = ("generator", "voltage_source", "ibr")

# Move `from` to `to` in `d`; a document stating both with different values is
# ambiguous and refused. Returns whether anything moved.
function _bmopf_rename!(d::AbstractDict, from::String, to::String, label::String)
    haskey(d, from) || return false
    value = pop!(d, from)
    haskey(d, to) && d[to] != value && throw(ArgumentError(
        "$label states both $from and $to with different values"))
    d[to] = value
    true
end

"""The per-phase price of a generator, voltage source or IBR under either spelling,
`cost` (draft) or `energy_cost_rate` (0.2.0); `nothing` when neither is stated."""
function _bmopf_price(component::AbstractDict, label::AbstractString)
    cost = get(component, "cost", nothing); rate = get(component, "energy_cost_rate", nothing)
    cost !== nothing && rate !== nothing && cost != rate && throw(ArgumentError(
        "$label states both cost and energy_cost_rate with different values"))
    something(cost, rate, Some(nothing))
end

_bmopf_inv_ratio(x) = x isa AbstractVector ? inv.(Float64.(x)) : inv(Float64(x))

_bmopf_records(net, family) = (t = get(net, family, nothing); t isa AbstractDict ? t : Dict{String,Any}())

"""Translate PowerIO's BMOPF 0.2.0 emission into the internal (draft) dialect in place.

- Prices: `energy_cost_rate` → `cost` on generators, voltage sources and IBRs (same
  meaning).
- Bus bounds: `vpg_min`/`vpg_max` → `v_min`/`v_max` and `vng_max` → `vn_max`. Per-phase
  arrays stay per phase; the formulations accept per-phase and per-terminal arrays.
- Regulators: `voltage_ratio[_min|_max]` → `tap_ratio[_min|_max]`. In 0.2.0 the ratio is
  regulated over source voltage for both arrangements; internally a type-A ratio is
  source over regulated, so a 0.2.0 type-A ratio is inverted (and its bounds swapped).
- `power_factor.pf`: 0.2.0 follows OpenDSS (`pf > 0` puts Q on the same side as P);
  internally `pf > 0` absorbs reactive power while exporting active power, so a 0.2.0
  power factor is negated.

A record in `draft_stated` (`"control_profile/<id>"` or
`"transformer/<subtype>/<id>"`) skips its value conversion: an older draft states it
in the draft dialect and PowerIO copies the value unchanged. Being a legacy document
is not enough, because PowerIO also rebuilds records from retained source data (a
file written by PowerIO 0.11 keeps OpenDSS inverters only as source extras), and
those come out in the 0.2.0 dialect.
"""
function _bmopf_to_internal_dialect!(net::AbstractDict; draft_stated::AbstractSet{<:AbstractString}=Set{String}())
    renamed = String[]; inverted = String[]; negated = String[]
    for (id, bus) in _bmopf_records(net, "bus")
        bus isa AbstractDict || continue
        for (from, to) in (("vpg_min", "v_min"), ("vpg_max", "v_max"), ("vng_max", "vn_max"))
            _bmopf_rename!(bus, from, to, "bus/$id") && push!(renamed, "bus.$id.$from")
        end
    end
    for family in _BMOPF_PRICED_FAMILIES, (id, record) in _bmopf_records(net, family)
        record isa AbstractDict || continue
        _bmopf_rename!(record, "energy_cost_rate", "cost", "$family/$id") &&
            push!(renamed, "$family.$id.energy_cost_rate")
    end
    transformers = _bmopf_records(net, "transformer")
    for subtype in _BMOPF_REGULATOR_SUBTYPES, (id, tx) in _bmopf_records(transformers, subtype)
        tx isa AbstractDict || continue
        label = "transformer/$subtype/$id"
        stated = [s for s in ("", "_min", "_max") if haskey(tx, "voltage_ratio" * s)]
        isempty(stated) && continue
        any(s -> haskey(tx, "tap_ratio" * s), ("", "_min", "_max")) && throw(ArgumentError(
            "$label states both voltage_ratio and tap_ratio fields, whose meanings differ"))
        type_a = uppercase(String(get(tx, "regulator_type", "B"))) == "A"
        if type_a && !("transformer/$subtype/$id" in draft_stated)
            haskey(tx, "voltage_ratio") && (tx["tap_ratio"] = _bmopf_inv_ratio(pop!(tx, "voltage_ratio")))
            # The inverse of an upper bound is a lower bound.
            haskey(tx, "voltage_ratio_max") && (tx["tap_ratio_min"] = _bmopf_inv_ratio(pop!(tx, "voltage_ratio_max")))
            haskey(tx, "voltage_ratio_min") && (tx["tap_ratio_max"] = _bmopf_inv_ratio(pop!(tx, "voltage_ratio_min")))
            push!(inverted, "transformer.$subtype.$id")
        else
            for s in stated
                tx["tap_ratio" * s] = pop!(tx, "voltage_ratio" * s)
            end
        end
        append!(renamed, ["transformer.$subtype.$id.voltage_ratio$s" for s in stated])
    end
    for (id, profile) in _bmopf_records(net, "control_profile")
        "control_profile/$id" in draft_stated && continue
        law = profile isa AbstractDict ? get(profile, "power_factor", nothing) : nothing
        law isa AbstractDict && get(law, "pf", nothing) isa Real || continue
        law["pf"] = -law["pf"]
        push!(negated, "control_profile.$id.power_factor.pf")
    end
    Dict{String,Any}("draft_stated_records" => sort!(collect(String, draft_stated)),
        "renamed_fields" => sort!(renamed),
        "inverted_regulator_ratios" => sort!(inverted),
        "negated_power_factors" => sort!(negated))
end

# Formulation builders use the 0.1 ordinary-transformer tap spelling internally.
# 0.2 names the same multiplier tap_ratio. Never silently prefer conflicting values.
function _normalize_bmopf_snapshot(input::AbstractDict)
    net = deepcopy(Dict{String,Any}(string(k) => v for (k,v) in input))
    for subtype in ("single_phase", "center_tap", "wye_delta", "delta_wye"),
        tx in values(get(get(net,"transformer",Dict()),subtype,Dict()))
        for (canonical, legacy) in (("tap_ratio","tap"), ("tap_ratio_min","tap_min"), ("tap_ratio_max","tap_max"))
            haskey(tx,canonical) || continue
            haskey(tx,legacy) && tx[canonical] != tx[legacy] &&
                throw(ArgumentError("Conflicting $canonical and $legacy on $subtype transformer"))
            tx[legacy] = deepcopy(tx[canonical])
        end
    end
    net
end
