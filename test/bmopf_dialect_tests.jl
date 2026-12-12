using Test, FormulationLab, JSON3, PowerIO, Clarabel
include("lindist3flow_fixtures.jl")

# One 3-phase 4-wire feeder with a type-A regulator and a fixed power factor
# inverter, written once in the BMOPFTools draft dialect and once in the
# dsopt-schema BMOPF 0.2.0 dialect PowerIO 0.12 emits. The two documents state
# the same physics, so `read_bmopf` must give the same internal values.
const _DIALECT_DRAFT_URI = "https://raw.githubusercontent.com/frederikgeth/bmopf-report/main/" *
    "draft_schema_and_networks/draft_bmopf_schema.json"

function _dialect_case(dialect::Symbol)
    T = ["a", "b", "c", "n"]
    lc = Dict{String,Any}()
    for i in 1:4, j in i:4
        lc["R_series_$(i)_$(j)"] = i == j ? 0.2 : 0.05
        lc["X_series_$(i)_$(j)"] = i == j ? 0.1 : 0.03
    end
    draft = dialect == :draft
    ld = Dict{String,Any}("terminal_names" => T)
    if draft
        ld["v_min"] = [200.0, 201.0, 202.0]; ld["v_max"] = [250.0, 251.0, 252.0]; ld["vn_max"] = 9.0
    else
        ld["vpg_min"] = [200.0, 201.0, 202.0]; ld["vpg_max"] = [250.0, 251.0, 252.0]; ld["vng_max"] = 9.0
    end
    # Draft type A: tap_ratio is source over regulated voltage. 0.2.0:
    # voltage_ratio is regulated over source voltage for both arrangements.
    # The range only boosts, so reading it the wrong way round is infeasible.
    reg = Dict{String,Any}("bus_from" => "ld", "bus_to" => "rg",
        "terminal_map_from" => ["a", "n"], "terminal_map_to" => ["a", "n"],
        "regulator_type" => "A", "r_series_from" => 0.01, "x_series_from" => 0.02,
        "r_series_to" => 0.01, "x_series_to" => 0.02, "s_rating" => 5e4)
    if draft
        reg["tap_ratio"] = 1 / 1.05; reg["tap_ratio_min"] = 1 / 1.1; reg["tap_ratio_max"] = 1.0
    else
        reg["voltage_ratio"] = 1.05; reg["voltage_ratio_min"] = 1.0; reg["voltage_ratio_max"] = 1.1
    end
    Dict{String,Any}(
        "meta" => draft ? Dict("\$schema" => _DIALECT_DRAFT_URI, "frequency" => 50.0) :
                          Dict("schema_version" => "0.2.0", "frequency" => 50.0),
        "terminal_conventions" => Dict("phase" => ["a", "b", "c"], "neutral" => ["n"]),
        "bus" => Dict(
            "src" => Dict{String,Any}("terminal_names" => T, "perfectly_grounded_terminals" => ["n"]),
            "ld" => ld,
            # Above the source voltage: only a boosting regulator reaches it.
            "rg" => Dict{String,Any}("terminal_names" => ["a", "n"], "perfectly_grounded_terminals" => ["n"],
                (draft ? "v_min" : "vpg_min") => [236.0])),
        "linecode" => Dict("lc" => lc),
        "line" => Dict("l1" => Dict{String,Any}("bus_from" => "src", "bus_to" => "ld",
            "terminal_map_from" => T, "terminal_map_to" => T, "linecode" => "lc", "length" => 1.0)),
        "voltage_source" => Dict("s" => Dict{String,Any}("bus" => "src", "terminal_map" => T,
            "v_magnitude" => [230.0, 230.0, 230.0, 0.0], "v_angle" => [0.0, -2.0944, 2.0944, 0.0],
            (draft ? "cost" : "energy_cost_rate") => [1.0, 1.0, 1.0])),
        "load" => Dict("ld" => Dict{String,Any}("bus" => "ld", "terminal_map" => T,
            "configuration" => "WYE", "model" => "CONSTANT_POWER",
            "p_nom" => [1e4, 1e4, 1e4], "q_nom" => [2e3, 2e3, 2e3])),
        # Draft: pf > 0 absorbs Q while exporting P. 0.2.0 (OpenDSS): pf > 0
        # injects Q while exporting P. Both documents ask for absorption.
        "control_profile" => Dict("fixed" => Dict("power_factor" => Dict("pf" => draft ? 0.9 : -0.9))),
        "ibr" => Dict("pv" => Dict{String,Any}("bus" => "ld", "terminal_map" => T, "topology" => "FOUR_LEG",
            "p_min" => zeros(3), "p_max" => fill(5e3, 3), "q_min" => fill(-5e3, 3), "q_max" => fill(5e3, 3),
            "s_max" => fill(6e3, 3), "control_profile" => "fixed")),
        "transformer" => Dict("single_phase_autotransformer" => Dict("reg" => reg)))
end

@testset "PowerIO 0.12 BMOPF dialect translation" begin
    draft = read_bmopf(JSON3.write(_dialect_case(:draft)))
    current = read_bmopf(JSON3.write(_dialect_case(:schema_020)))
    @test draft.dialect["source_dialect"] == "draft"
    @test current.dialect["source_dialect"] == "0.2.0"
    @test current.schema_version == "0.2.0"

    for input in (draft, current)
        net = input.network
        bus = net["bus"]["ld"]
        @test bus["v_min"] == [200.0, 201.0, 202.0]
        @test bus["v_max"] == [250.0, 251.0, 252.0]
        @test bus["vn_max"] == 9.0
        @test !any(haskey(bus, k) for k in ("vpg_min", "vpg_max", "vng_max"))
        reg = net["transformer"]["single_phase_autotransformer"]["reg"]
        @test reg["tap_ratio"] ≈ 1 / 1.05
        @test reg["tap_ratio_min"] ≈ 1 / 1.1
        @test reg["tap_ratio_max"] ≈ 1.0
        @test !any(startswith(k, "voltage_ratio") for k in keys(reg))
        @test net["control_profile"]["fixed"]["power_factor"]["pf"] ≈ 0.9
    end
    # Only a 0.2.0 source has its values converted.
    @test draft.dialect["draft_stated_records"] ==
        ["control_profile/fixed", "transformer/single_phase_autotransformer/reg"]
    @test current.dialect["draft_stated_records"] == String[]
    @test draft.dialect["inverted_regulator_ratios"] == String[]
    @test draft.dialect["negated_power_factors"] == String[]
    @test current.dialect["inverted_regulator_ratios"] == ["transformer.single_phase_autotransformer.reg"]
    @test current.dialect["negated_power_factors"] == ["control_profile.fixed.power_factor.pf"]
    @test "bus.ld.vng_max" in current.dialect["renamed_fields"]
    @test current.network["voltage_source"]["s"]["cost"] == [1.0, 1.0, 1.0]
    @test !haskey(current.network["voltage_source"]["s"], "energy_cost_rate")

    # A type-B 0.2.0 ratio means the same as the draft ratio: renamed, not inverted.
    b = _dialect_case(:schema_020)
    b["transformer"]["single_phase_autotransformer"]["reg"]["regulator_type"] = "B"
    rb = read_bmopf(JSON3.write(b)).network["transformer"]["single_phase_autotransformer"]["reg"]
    @test rb["tap_ratio"] == 1.05 && rb["tap_ratio_min"] == 1.0 && rb["tap_ratio_max"] == 1.1

    # Ambiguous documents are refused, never resolved by preference.
    conflict = Dict{String,Any}("bus" => Dict("b" => Dict{String,Any}("v_min" => [1.0], "vpg_min" => [2.0])))
    @test_throws ArgumentError FormulationLab._bmopf_to_internal_dialect!(conflict)
    mixed = Dict{String,Any}("transformer" => Dict("single_phase_autotransformer" => Dict(
        "r" => Dict{String,Any}("voltage_ratio" => 1.0, "tap_ratio_max" => 1.1))))
    @test_throws ArgumentError FormulationLab._bmopf_to_internal_dialect!(mixed)

    # PowerIO reads a draft per-phase line rating on a 4-wire line per conductor,
    # with the neutral unbounded, then cannot write the unbounded entry and drops
    # the whole rating. Strict reading refuses that silent change of problem.
    rated = _dialect_case(:draft)
    rated["line"]["l1"]["s_max"] = [1e5, 1.1e5, 1.2e5]
    @test_throws ArgumentError read_bmopf(JSON3.write(rated))
    loose = read_bmopf(JSON3.write(rated); strict=false)
    @test !haskey(loose.network["line"]["l1"], "s_max")
    @test any(d -> d.code == "EMIT.BMOPF.FIELD_DROPPED", loose.diagnostics)
    # A whole dropped record (an element missing from the network) is refused too;
    # only a dropped voltage-source configuration field is benign.
    diag(code, field) = (; code, message="$code $field", details=Dict{String,Any}("field" => field))
    refuse = FormulationLab._refuse_dropped_bmopf_fields
    @test refuse([diag("EMIT.BMOPF.FIELD_DROPPED", "configuration")]) === nothing
    @test_throws ArgumentError refuse([diag("EMIT.BMOPF.RECORD_DROPPED", "configuration")])
    @test_throws ArgumentError refuse([diag("EMIT.BMOPF.FIELD_DROPPED", "s_max")])
end

@testset "A legacy file PowerIO 0.11 wrote keeps the OpenDSS power factor sign" begin
    # PowerIO 0.11 wrote `bmopf-json@0.1.0` from fixtures/pv_pf.dss (PVSystem pf=0.9,
    # which OpenDSS solves to +4.84 kvar injected). The inverter sits only in
    # `extras`; PowerIO 0.12 reads the file as a legacy draft and rebuilds the
    # inverter with the 0.2.0 (OpenDSS) sign, so it must be negated like any 0.2.0 value.
    path = joinpath(@__DIR__, "fixtures", "pv_pf_powerio_0_11.json")
    text = read(path, String)
    for input in (read_bmopf(path), read_bmopf(text), read_bmopf(IOBuffer(text)))
        @test input.dialect["source_dialect"] == "draft"
        @test input.dialect["draft_stated_records"] == String[]
        @test input.dialect["negated_power_factors"] == ["control_profile.pv_pf.power_factor.pf"]
        # Internal dialect: pf < 0 injects reactive power while exporting active power.
        @test input.network["control_profile"]["pv_pf"]["power_factor"]["pf"] == -0.9
    end
    # A module without its source can't be told apart from a BMOPFTools draft, whose
    # top-level power factor keeps the draft sign; it is refused, not guessed.
    module_value = PowerIO.parse(path; format="bmopf-json")
    @test_throws ArgumentError read_bmopf(module_value)
    @test read_bmopf(module_value; source=text).network["control_profile"]["pv_pf"]["power_factor"]["pf"] == -0.9
    # The same refusal for a BMOPFTools draft module; with its source the draft's
    # top-level power factor and type-A ratio keep their draft meaning.
    draft_text = JSON3.write(_dialect_case(:draft))
    draft_module = PowerIO.parse(IOBuffer(draft_text); format="bmopf-json")
    @test_throws ArgumentError read_bmopf(draft_module)
    kept = read_bmopf(draft_module; source=draft_text).network
    @test kept["control_profile"]["fixed"]["power_factor"]["pf"] == 0.9
    @test kept["transformer"]["single_phase_autotransformer"]["reg"]["tap_ratio"] ≈ 1 / 1.05
end

@testset "Both BMOPF dialects state the same optimization problem" begin
    solve(net) = solve_sdp_opf(read_bmopf(JSON3.write(net)), Clarabel.Optimizer)
    draft = solve(_dialect_case(:draft))
    current = solve(_dialect_case(:schema_020))
    @test draft.solve.optimal && current.solve.optimal
    @test current.objective ≈ draft.objective rtol=1e-8
    # The type-A inversion is load-bearing: read as a type-B ratio, the
    # boost-only range would only buck and miss the 236 V minimum.
    buck = _dialect_case(:schema_020)
    buck["transformer"]["single_phase_autotransformer"]["reg"]["regulator_type"] = "B"
    reg = buck["transformer"]["single_phase_autotransformer"]["reg"]
    reg["voltage_ratio"], reg["voltage_ratio_min"], reg["voltage_ratio_max"] = 1 / 1.05, 1 / 1.1, 1.0
    @test !solve(buck).solve.optimal
end

@testset "A 0.2.0 power factor keeps its OpenDSS sign through LinDist3Flow" begin
    # The SDP relaxation omits power-factor laws, so check the sign where the
    # law is enforced. The inverter exports 3.2 kW at |pf| = 0.8; which way
    # its 2.4 kvar flows is what the sign convention decides.
    function pf_document(dialect, pf)
        net = _l3f_controls_case(ibr=Dict{String,Any}("bus" => "load", "terminal_map" => ["a"],
            "topology" => "SINGLE_PHASE", "s_max" => [4_000.0], "control_profile" => "fixed"))
        net["control_profile"] = Dict("fixed" => Dict("power_factor" => Dict("pf" => pf)))
        net["load"]["load"]["model"] = "CONSTANT_POWER"
        net["line"]["line"]["length"] = 1.0  # PowerIO requires a stated length
        if dialect == :draft
            net["meta"] = Dict("\$schema" => _DIALECT_DRAFT_URI, "frequency" => 50.0)
        else
            net["meta"] = Dict("schema_version" => "0.2.0", "frequency" => 50.0)
            bus = net["bus"]["load"]
            bus["vpg_min"] = pop!(bus, "v_min"); bus["vpg_max"] = pop!(bus, "v_max")
            vs = net["voltage_source"]["source"]
            vs["energy_cost_rate"] = pop!(vs, "cost"); delete!(vs, "configuration")
        end
        JSON3.write(net)
    end
    qg(doc) = begin
        r = solve_l3f_opf(read_bmopf(doc), Clarabel.Optimizer;
            options=L3FOptions(unsupported=:lower, objective=:source_import),
            solver_options=("verbose" => false,))
        @test r.solve.optimal
        @test r.generators["pv"]["pg"][1] ≈ 3_200.0 atol=2e-3
        r.generators["pv"]["qg"][1]
    end
    # Draft pf = 0.8 and 0.2.0 pf = -0.8 both mean: absorb while exporting.
    @test qg(pf_document(:draft, 0.8)) ≈ -2_400.0 atol=2e-3
    @test qg(pf_document(:schema_020, -0.8)) ≈ -2_400.0 atol=2e-3
    # An OpenDSS-style pf = 0.8 injects.
    @test qg(pf_document(:schema_020, 0.8)) ≈ 2_400.0 atol=2e-3
end

@testset "LinDist3Flow prices a hand-built energy_cost_rate" begin
    priced = _l3f_case(); priced["line"]["line"]["length"] = 1.0
    renamed = deepcopy(priced)
    renamed["voltage_source"]["source"]["energy_cost_rate"] = pop!(renamed["voltage_source"]["source"], "cost")
    solve(net) = solve_l3f_opf(net, Clarabel.Optimizer; solver_options=("verbose" => false,)).objective
    @test solve(renamed) ≈ solve(priced) rtol=1e-8
    @test solve(priced) > 0
    conflict = deepcopy(priced); conflict["voltage_source"]["source"]["energy_cost_rate"] = [2.0]
    @test_throws ArgumentError solve(conflict)
end
