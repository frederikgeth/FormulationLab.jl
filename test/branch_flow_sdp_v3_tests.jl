using Test, FormulationLab, Clarabel, Ipopt, LinearAlgebra
isdefined(@__MODULE__, :_L3F_FIXTURES_LOADED) || include("lindist3flow_fixtures.jl")

function _bfm_mesh_case(; second_source=false)
    buses = Dict(id => Dict{String,Any}(
        "terminal_names" => ["a"], "v_min" => [180.0], "v_max" => [250.0])
        for id in ("source", "middle", "load"))
    lines = Dict{String,Any}()
    for (id, from, to) in (("sm", "source", "middle"),
                           ("ml", "middle", "load"),
                           ("sl", "source", "load"))
        lines[id] = Dict{String,Any}(
            "bus_from" => from, "bus_to" => to,
            "terminal_map_from" => ["a"], "terminal_map_to" => ["a"],
            "linecode" => "lc")
    end
    sources = Dict("s1" => Dict{String,Any}(
        "bus" => "source", "terminal_map" => ["a"],
        "configuration" => "WYE", "v_magnitude" => [230.0],
        "v_angle" => [0.0], "cost" => [1.0]))
    second_source && (sources["s2"] = Dict{String,Any}(
        "bus" => "middle", "terminal_map" => ["a"],
        "configuration" => "WYE", "v_magnitude" => [229.0],
        "v_angle" => [0.002], "cost" => [1.0]))
    Dict{String,Any}(
        "bus" => buses,
        "linecode" => Dict("lc" => Dict{String,Any}(
            "R_series_1_1" => 0.1, "X_series_1_1" => 0.05,
            "G_from_1_1" => 1e-4, "B_from_1_1" => -2e-4,
            "G_to_1_1" => 2e-4, "B_to_1_1" => 1e-4)),
        "line" => lines, "voltage_source" => sources,
        "load" => Dict("load" => Dict{String,Any}(
            "bus" => "load", "terminal_map" => ["a"],
            "configuration" => "WYE", "model" => "constant_impedance",
            "v_nom" => [230.0], "p_nom" => [10_000.0], "q_nom" => [2_000.0])))
end

function _bfm_cycle_case(n=12)
    buses=Dict("b$k"=>Dict{String,Any}(
        "terminal_names"=>["a"],"v_min"=>[180.0],"v_max"=>[250.0])
        for k in 1:n)
    lines=Dict{String,Any}()
    for k in 1:n
        lines["l$k"]=Dict{String,Any}(
            "bus_from"=>"b$k","bus_to"=>"b$(k==n ? 1 : k+1)",
            "terminal_map_from"=>["a"],"terminal_map_to"=>["a"],
            "R_series_1_1"=>0.01,"X_series_1_1"=>0.005)
    end
    loads=Dict("d$k"=>Dict{String,Any}(
        "bus"=>"b$k","terminal_map"=>["a"],"configuration"=>"WYE",
        "model"=>"constant_impedance","v_nom"=>[230.0],
        "p_nom"=>[100.0],"q_nom"=>[20.0]) for k in 2:n)
    Dict{String,Any}(
        "bus"=>buses,"line"=>lines,"load"=>loads,
        "voltage_source"=>Dict("s"=>Dict{String,Any}(
            "bus"=>"b1","terminal_map"=>["a"],"configuration"=>"WYE",
            "v_magnitude"=>[230.0],"v_angle"=>[0.0],"cost"=>[1.0])))
end

function _bfm_paper_line(z, y; smax)
    Dict{String,Any}(
        "bus_from" => "i", "bus_to" => "j",
        "terminal_map_from" => ["a"], "terminal_map_to" => ["a"],
        "R_series_1_1" => real(z), "X_series_1_1" => imag(z),
        "B_from_1_1" => imag(y), "B_to_1_1" => imag(y),
        "s_max" => [smax])
end

function _bfm_parallel_paper_case()
    Dict{String,Any}(
        "bus" => Dict(
            "i" => Dict{String,Any}("terminal_names" => ["a"],
                "v_min" => [0.9], "v_max" => [1.1]),
            "j" => Dict{String,Any}("terminal_names" => ["a"],
                "v_min" => [0.9], "v_max" => [1.1])),
        "line" => Dict(
            "l" => _bfm_paper_line(0.065 + 0.62im, 0.225im; smax=90.0),
            "k" => _bfm_paper_line(0.025 - 0.75im, 0.35im; smax=0.5)),
        "voltage_source" => Dict("g1" => Dict{String,Any}(
            "bus" => "i", "terminal_map" => ["a"], "configuration" => "WYE",
            "v_magnitude" => [0.94], "v_angle" => [0.0],
            "p_min" => [0.0], "p_max" => [2.0],
            "q_min" => [-10.0], "q_max" => [10.0], "cost" => [1_000.0])),
        "generator" => Dict("g2" => Dict{String,Any}(
            "bus" => "j", "terminal_map" => ["a"], "configuration" => "WYE",
            "p_min" => [0.0], "p_max" => [2.0],
            "q_min" => [-10.0], "q_max" => [10.0], "cost" => [5_000.0])),
        "load" => Dict("d" => Dict{String,Any}(
            "bus" => "j", "terminal_map" => ["a"], "configuration" => "WYE",
            "model" => "constant_power", "p_nom" => [1.1], "q_nom" => [0.4])))
end

function _bfm_total_current_paper_case()
    net = Dict{String,Any}(
        "bus" => Dict(
            "i" => Dict{String,Any}("terminal_names" => ["a"],
                "v_min" => [0.94], "v_max" => [1.1]),
            "j" => Dict{String,Any}("terminal_names" => ["a"],
                "v_min" => [0.94], "v_max" => [1.1])),
        "line" => Dict("l" => _bfm_paper_line(
            0.065 + 0.62im, 0.9im; smax=0.8)),
        "voltage_source" => Dict("g1" => Dict{String,Any}(
            "bus" => "i", "terminal_map" => ["a"], "configuration" => "WYE",
            "v_magnitude" => [0.94], "v_angle" => [0.0],
            "p_min" => [0.0], "p_max" => [2.0],
            "q_min" => [-1.0], "q_max" => [1.0], "cost" => [20_000.0])),
        "generator" => Dict("g2" => Dict{String,Any}(
            "bus" => "j", "terminal_map" => ["a"], "configuration" => "WYE",
            "p_min" => [0.0], "p_max" => [2.0],
            "q_min" => [-1.0], "q_max" => [1.0], "cost" => [-10_000.0])),
        "load" => Dict(
            "di" => Dict{String,Any}(
                "bus" => "i", "terminal_map" => ["a"],
                "configuration" => "WYE", "model" => "constant_power",
                "p_nom" => [0.11], "q_nom" => [0.4]),
            "dj" => Dict{String,Any}(
                "bus" => "j", "terminal_map" => ["a"],
                "configuration" => "WYE", "model" => "constant_power",
                "p_nom" => [0.9], "q_nom" => [0.5])))
    net
end

function _bfm_nwinding_case()
    net = Dict{String,Any}(
        "bus" => Dict("b" => Dict{String,Any}(
            "terminal_names" => ["p", "n"],
            "perfectly_grounded_terminals" => ["n"])),
        "voltage_source" => Dict("s" => Dict{String,Any}(
            "bus" => "b", "terminal_map" => ["p", "n"],
            "configuration" => "WYE", "v_magnitude" => [230.0, 0.0],
            "v_angle" => [0.0, 0.0], "cost" => [1.0])))
    windings = Dict{String,Any}[]
    for (k, voltage) in enumerate((230.0, 115.0, 57.5))
        bus = k == 1 ? "b" : "b$k"
        net["bus"][bus] = Dict{String,Any}(
            "terminal_names" => ["p", "n"],
            "perfectly_grounded_terminals" => ["n"])
        push!(windings, Dict{String,Any}(
            "bus" => bus, "terminal_map" => ["p", "n"],
            "configuration" => "WYE", "v_nom" => voltage,
            "r_winding" => 0.01 * (voltage / 230)^2, "tap_ratio" => 1.0,
            "i_max" => [100.0], "s_max" => [20_000.0]))
    end
    net["transformer"] = Dict("n_winding" => Dict("t" => Dict{String,Any}(
        "windings" => windings,
        "x_sc" => Dict("1_2" => 0.04, "1_3" => 0.04, "2_3" => 0.04),
        "s_rating" => 10_000.0)))
    net["load"] = Dict(
        "l2" => Dict{String,Any}(
            "bus" => "b2", "terminal_map" => ["p", "n"],
            "configuration" => "WYE", "model" => "constant_impedance",
            "v_nom" => [115.0], "p_nom" => [1_000.0], "q_nom" => [200.0]),
        "l3" => Dict{String,Any}(
            "bus" => "b3", "terminal_map" => ["p", "n"],
            "configuration" => "WYE", "model" => "constant_impedance",
            "v_nom" => [57.5], "p_nom" => [300.0], "q_nom" => [50.0]))
    net
end

@testset "Branch-flow SDP meshes, sources and line endpoint shunts" begin
    for second_source in (false, true)
        net = _bfm_mesh_case(; second_source)
        report = check_branch_flow_sdp_applicability(net)
        @test is_branch_flow_sdp_applicable(report)
        build = build_branch_flow_sdp(net;
            options=BranchFlowSDPOptions(objective=:source_import,
                voltage_decomposition=:chordal,voltage_clique_size=3))
        @test build.numerical_diagnostics[:cycle_count] == 1
        @test build.numerical_diagnostics[:source_count] == (second_source ? 2 : 1)
        @test build.numerical_diagnostics[:global_voltage_closure]
        @test build.numerical_diagnostics[:voltage_decomposition] == :chordal
        result = solve_branch_flow_sdp(build; solver_options=(verbose=false,))
        reference = solve_sdp_opf(net;
            options=SDPOptions(objective=:source_import), solver_options=(verbose=false,))
        @test result.solve.optimal
        @test reference.solve.optimal
        @test result.objective ≈ reference.objective rtol=2e-5
        second_source && @test result.voltage_candidate[("middle", "a")] ≈
            229cis(0.002) atol=2e-6
        @test physical_residuals(net, ACPoint(
            voltage=result.voltage_candidate, currents=result.current_candidate);
            atol=(voltage=2e-3, current=2e-3, power=0.2)).passed
    end

    parallel = _bfm_parallel_paper_case()
    build = build_branch_flow_sdp(parallel; options=BranchFlowSDPOptions(
        s_base=1.0, objective=:cost))
    @test build.numerical_diagnostics[:cycle_count] == 1
    result = solve_branch_flow_sdp(build; solver_options=(verbose=false,))
    reference = solve_sdp_opf(parallel;
        options=SDPOptions(s_base=1.0, objective=:cost),
        solver_options=(verbose=false,))
    @test result.solve.optimal
    @test reference.solve.optimal
    @test result.objective ≈ reference.objective rtol=3e-5
    cross = Dict(edge.id => JuMP.value(
        build.voltage_moments[edge.parent][1, 1] -
        edge.S[1, 1] * conj(edge.Z[1, 1])) for edge in build.edge_records)
    @test cross["l"] ≈ cross["k"] atol=2e-7
end

@testset "Branch-flow global voltage closure uses chordal completion" begin
    net=_bfm_cycle_case()
    dense=build_branch_flow_sdp(net;options=BranchFlowSDPOptions(
        objective=:source_import,voltage_decomposition=:dense))
    sparse=build_branch_flow_sdp(net;options=BranchFlowSDPOptions(
        objective=:source_import,voltage_decomposition=:chordal,
        chordal_ordering=:minimum_fill,voltage_clique_size=3))
    diagnostics=sparse.numerical_diagnostics
    @test diagnostics[:voltage_decomposition]==:chordal
    @test diagnostics[:chordal_ordering]==:minimum_fill
    @test diagnostics[:cliques]>1
    @test maximum(diagnostics[:clique_orders])==3
    @test JuMP.num_variables(sparse.model)<JuMP.num_variables(dense.model)
    sparse_result=solve_branch_flow_sdp(sparse;solver_options=(verbose=false,))
    @test sparse_result.solve.optimal
    @test 1_050.0<sparse_result.objective<1_120.0
    @test physical_residuals(net,ACPoint(
        voltage=sparse_result.voltage_candidate,
        currents=sparse_result.current_candidate);
        atol=(voltage=2e-3,current=2e-3,power=0.2)).passed
    automatic=build_branch_flow_sdp(_bfm_cycle_case(33);
        options=BranchFlowSDPOptions(objective=:source_import,
            voltage_clique_size=3))
    @test automatic.numerical_diagnostics[:voltage_state_dimension]==33
    @test automatic.numerical_diagnostics[:voltage_decomposition]==:chordal
    @test_throws ArgumentError build_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(voltage_decomposition=:bad))
    @test_throws ArgumentError build_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(chordal_ordering=:bad))
    @test_throws ArgumentError build_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(voltage_clique_size=0))
end


@testset "Branch-flow SDP paper-derived total and series current bounds" begin
    net = _bfm_total_current_paper_case()
    strengthened = build_branch_flow_sdp(net; options=BranchFlowSDPOptions(
        s_base=1.0, objective=:cost, implied_current_limits=true))
    diagnostic = only(strengthened.numerical_diagnostics[:line_bound_diagnostics])
    @test diagnostic.derived_endpoint_current_parent[1] ≈ 0.8 / 0.94
    @test diagnostic.derived_endpoint_current_child[1] ≈ 0.8 / 0.94
    @test diagnostic.effective_endpoint_current_parent[1] ≈ 0.8 / 0.94
    @test diagnostic.implied_series_current[1] ≈ 0.8 / 0.94 + 0.9 * 0.94
    improved = solve_branch_flow_sdp(strengthened; solver_options=(verbose=false,))
    canonical = solve_branch_flow_sdp(net; options=BranchFlowSDPOptions(
        s_base=1.0, objective=:cost, implied_current_limits=false),
        solver_options=(verbose=false,))
    @test improved.solve.optimal
    @test canonical.solve.optimal
    @test improved.objective > canonical.objective + 1e-3

    lnc_build = build_branch_flow_sdp(net; options=BranchFlowSDPOptions(
        s_base=1.0, objective=:cost, lnc=:lines))
    @test any(d -> d.status == :applied, lnc_build.lnc_diagnostics)
    @test !lnc_build.numerical_diagnostics[:global_voltage_closure]
    no_lnc_build = build_branch_flow_sdp(net; options=BranchFlowSDPOptions(
        s_base=1.0, objective=:cost))
    @test JuMP.num_variables(lnc_build.model) == JuMP.num_variables(no_lnc_build.model)

    grounded = _l3f_case(explicit_neutral=true)
    delete!(grounded["bus"]["load"], "v_min")
    delete!(grounded["bus"]["load"], "v_max")
    merge!(grounded["bus"]["load"], Dict(
        "vpn_min" => [180.0], "vpn_max" => [250.0], "vn_max" => 0.0))
    grounded["line"]["line"]["s_max"] = [20_000.0]
    grounded_build = build_branch_flow_sdp(grounded)
    grounded_bounds = only(
        grounded_build.numerical_diagnostics[:line_bound_diagnostics])
    @test grounded_bounds.derived_endpoint_current_child[1] ≈ 20_000 / 180
    @test isinf(grounded_bounds.derived_endpoint_current_child[2])

    reversed = _l3f_case(explicit_neutral=true)
    delete!(reversed, "terminal_conventions")
    reversed["bus"]["source"]["neutral_terminal"] = "a"
    reversed["bus"]["load"]["neutral_terminal"] = "n"
    reversed_line = reversed["line"]["line"]
    reversed_line["bus_from"], reversed_line["bus_to"] = "load", "source"
    reversed_line["s_max"] = [20_000.0]
    @test is_branch_flow_sdp_applicable(
        check_branch_flow_sdp_applicability(reversed))
    reversed_build = build_branch_flow_sdp(reversed)
    @test only(reversed_build.edge_records).reversed
    reversed_bounds = only(
        reversed_build.numerical_diagnostics[:line_bound_diagnostics])
    @test reversed_bounds.derived_endpoint_current_parent[1] ≈ 20_000 / 230
    @test reversed_bounds.derived_endpoint_current_child[1] ≈ 20_000 / 180
    @test isinf(reversed_bounds.derived_endpoint_current_parent[2])
    @test isinf(reversed_bounds.derived_endpoint_current_child[2])
end

@testset "Branch-flow SDP device bounds and operational-box RLT cuts" begin
    dispatch = _l3f_case(generator=true)
    generator = dispatch["generator"]["pv"]
    generator["p_min"] = [12_000.0]; generator["p_max"] = [15_000.0]
    generator["q_min"] = [1_000.0]; generator["q_max"] = [2_000.0]
    generator["i_max"] = [100.0]
    with_cuts = build_branch_flow_sdp(dispatch; options=BranchFlowSDPOptions(
        port_rlt=true))
    without_cuts = build_branch_flow_sdp(dispatch; options=BranchFlowSDPOptions(
        port_rlt=false))
    @test any(d -> d.status == :applied && d.id == "generator/pv/1",
        with_cuts.numerical_diagnostics[:port_rlt_diagnostics])
    @test isempty(without_cuts.numerical_diagnostics[:port_rlt_diagnostics])
    @test num_constraints(with_cuts.model; count_variable_in_set_constraints=true) >
          num_constraints(without_cuts.model; count_variable_in_set_constraints=true)

    switched = _l3f_case()
    line = pop!(switched["line"], "line")
    switched["switch"] = Dict("sw" => Dict{String,Any}(
        key => line[key] for key in
        ("bus_from", "bus_to", "terminal_map_from", "terminal_map_to")))
    switched["switch"]["sw"]["open_switch"] = false
    switched["switch"]["sw"]["s_max"] = [20_000.0]
    switch_build = build_branch_flow_sdp(switched)
    switch_bounds = only(filter(d -> d.kind == :switch,
        switch_build.numerical_diagnostics[:device_bound_diagnostics]))
    @test switch_bounds.inferred_current[1] ≈ 20_000 / 230
    @test switch_bounds.effective_current == switch_bounds.inferred_current

    transformer = _bfm_nwinding_case()
    transformer_build = build_branch_flow_sdp(transformer)
    winding_bounds = only(filter(d -> d.kind == :transformer_winding &&
        d.id == "n_winding/t/1",
        transformer_build.numerical_diagnostics[:device_bound_diagnostics]))
    @test winding_bounds.inferred_current[1] ≈ 20_000 / 230
    @test winding_bounds.effective_current[1] ≈ 20_000 / 230
end

@testset "Branch-flow SDP switches, capacitors and delta generators" begin
    net = _l3f_case()
    line = pop!(net["line"], "line")
    net["switch"] = Dict("sw" => Dict{String,Any}(
        key => line[key] for key in ("bus_from", "bus_to",
            "terminal_map_from", "terminal_map_to")))
    net["switch"]["sw"]["open_switch"] = false
    net["capacitor"] = Dict("c" => Dict{String,Any}(
        "bus" => "load", "terminal_map" => ["a"],
        "configuration" => "SINGLE_PHASE", "q_rated" => [2_000.0],
        "v_nom" => 230.0))
    result = solve_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(objective=:source_import,
            voltage_decomposition=:chordal,voltage_clique_size=2),
        solver_options=(verbose=false,))
    @test result.solve.optimal
    @test result.numerical_diagnostics[:voltage_decomposition]==:chordal
    @test only(result.relaxed_powers[(:capacitor, "c")]) ≈ -2_000im atol=0.02
    @test physical_residuals(net, ACPoint(
        voltage=result.voltage_candidate, currents=result.current_candidate);
        atol=(voltage=1e-3, current=1e-3, power=0.1)).passed
    net["switch"]["sw"]["open_switch"] = true
    open_build = build_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(objective=:source_import))
    @test open_build.numerical_diagnostics[:source_free_components] == 1
    @test !solve_branch_flow_sdp(open_build;
        solver_options=(verbose=false,)).solve.optimal

    inert = _l3f_case()
    inert_line = inert["line"]["line"]
    inert["switch"] = Dict("open" => Dict{String,Any}(
        key => inert_line[key] for key in ("bus_from", "bus_to",
            "terminal_map_from", "terminal_map_to")))
    inert["switch"]["open"]["open_switch"] = true
    inert_build = build_branch_flow_sdp(inert;
        options=BranchFlowSDPOptions(objective=:source_import))
    @test !inert_build.numerical_diagnostics[:global_voltage_closure]
    delete!(inert, "switch")
    no_switch_build = build_branch_flow_sdp(inert;
        options=BranchFlowSDPOptions(objective=:source_import))
    @test JuMP.num_variables(inert_build.model) ==
          JuMP.num_variables(no_switch_build.model)

    phases = ["a", "b", "c"]
    delta_voltage = 230.0 .* cis.([0.0, -2pi / 3, 2pi / 3])
    delta_current = ComplexF64[0.7 + 0.2im, -0.3 + 0.1im, -0.4 - 0.3im]
    @test sum(delta_current) ≈ 0.0 + 0.0im atol=1e-14
    delta_power = delta_voltage .* conj.(delta_current)
    delta_map = ["b", "c", "a"]
    delta_positions = [2, 3, 1]
    ordered_power = delta_power[delta_positions]
    delta = Dict{String,Any}(
        "bus" => Dict("b" => Dict{String,Any}("terminal_names" => phases)),
        "terminal_conventions" => Dict("phase" => phases, "neutral" => String[]),
        "voltage_source" => Dict("s" => Dict{String,Any}(
            "bus" => "b", "terminal_map" => phases, "configuration" => "WYE",
            "v_magnitude" => fill(230.0, 3),
            "v_angle" => [0.0, -2pi / 3, 2pi / 3], "cost" => ones(3))),
        "generator" => Dict("g" => Dict{String,Any}(
            "bus" => "b", "terminal_map" => delta_map, "configuration" => "DELTA",
            "p_min" => real.(ordered_power), "p_max" => real.(ordered_power),
            "q_min" => imag.(ordered_power), "q_max" => imag.(ordered_power),
            "s_max" => abs.(ordered_power) .+ 1.0,
            "i_max" => abs.(delta_current[delta_positions]) .+ 0.01,
            "cost" => [7.0, 11.0, 13.0])))
    result = solve_branch_flow_sdp(delta;
        options=BranchFlowSDPOptions(objective=:source_import),
        solver_options=(verbose=false, tol_feas=1e-7, tol_gap_abs=1e-7))
    @test result.solve.optimal
    @test result.relaxed_powers[(:generator, "g")] ≈ ordered_power atol=2e-4
    for (k, terminal) in enumerate(delta_map)
        @test result.relaxed_powers[(:generator, "g")][k] ≈
              result.voltage_candidate[("b", terminal)] *
              conj(result.current_candidate[(:generator, "g")][k]) atol=1e-2
    end
    @test abs(sum(result.current_candidate[(:generator, "g")])) < 1e-8
    @test physical_residuals(delta, ACPoint(
        voltage=result.voltage_candidate, currents=result.current_candidate);
        atol=(voltage=1e-3, current=1e-3, power=0.1)).passed
end

@testset "Branch-flow SDP nonlinear loads, voltage maps and LNCs" begin
    for (law, gp, gq) in (("constant_current", 1.0, 1.0),
                          ("zip", 0.0, 0.0),
                          ("exponential", 3.0, -1.0))
        net = Dict{String,Any}(
            "bus" => Dict("b" => Dict{String,Any}(
                "terminal_names" => ["p", "n"],
                "perfectly_grounded_terminals" => ["n"],
                "vpn_min" => [220.0], "vpn_max" => [220.0], "vn_max" => 0.0)),
            "voltage_source" => Dict("s" => Dict{String,Any}(
                "bus" => "b", "terminal_map" => ["p", "n"],
                "configuration" => "WYE", "v_magnitude" => [220.0, 0.0],
                "v_angle" => [0.0, 0.0], "cost" => [1.0])),
            "load" => Dict{String,Any}())
        load = Dict{String,Any}(
            "bus" => "b", "terminal_map" => ["p", "n"],
            "configuration" => "WYE", "model" => law, "v_nom" => [230.0],
            "p_nom" => [1_000.0], "q_nom" => [200.0])
        if law == "zip"
            for prefix in ("alpha", "beta"), suffix in ("z", "i", "p")
                load[prefix * "_" * suffix] = 1 / 3
            end
        elseif law == "exponential"
            load["gamma_p"], load["gamma_q"] = gp, gq
        end
        net["load"]["l"] = load
        result = solve_branch_flow_sdp(net;
            options=BranchFlowSDPOptions(objective=:source_import),
            solver_options=(verbose=false,))
        ratio = 220 / 230
        expected = law == "zip" ? (1_000 + 200im) * (ratio^2 + ratio + 1) / 3 :
                   1_000ratio^gp + 200im * ratio^gq
        @test result.solve.optimal
        @test only(result.relaxed_powers[(:load, "l")]) ≈ expected rtol=3e-5
        @test result.load_envelopes == ["l"]
    end

    phases = ["a", "b", "c"]
    bus = Dict{String,Any}(
        "terminal_names" => phases,
        "v_min" => fill(229.0, 3), "v_max" => fill(231.0, 3),
        "vpn_min" => fill(229.0, 3), "vpn_max" => fill(231.0, 3),
        "vpp_min" => fill(390.0, 3), "vpp_max" => fill(410.0, 3),
        "vpos_min" => 229.0, "vpos_max" => 231.0,
        "vneg_max" => 0.1, "vzero_max" => 0.1)
    mapped = Dict{String,Any}(
        "bus" => Dict("b" => bus),
        "terminal_conventions" => Dict("phase" => phases, "neutral" => String[]),
        "voltage_source" => Dict("s" => Dict{String,Any}(
            "bus" => "b", "terminal_map" => phases, "configuration" => "WYE",
            "v_magnitude" => fill(230.0, 3),
            "v_angle" => [0.0, -2pi / 3, 2pi / 3], "cost" => ones(3))),
        "load" => Dict("l" => Dict{String,Any}(
            "bus" => "b", "terminal_map" => phases, "configuration" => "WYE",
            "model" => "constant_impedance", "v_nom" => fill(230.0, 3),
            "p_nom" => fill(100.0, 3), "q_nom" => fill(20.0, 3))))
    mapped_result = solve_branch_flow_sdp(mapped;
        options=BranchFlowSDPOptions(objective=:source_import),
        solver_options=(verbose=false,))
    @test mapped_result.solve.optimal
    scalar_bounds = deepcopy(mapped)
    scalar_bounds["bus"]["b"]["v_min"] = 229.0
    scalar_bounds["bus"]["b"]["v_max"] = 231.0
    @test is_branch_flow_sdp_applicable(
        check_branch_flow_sdp_applicability(scalar_bounds))
    scalar_result = solve_branch_flow_sdp(scalar_bounds;
        options=BranchFlowSDPOptions(objective=:source_import),
        solver_options=(verbose=false,))
    @test scalar_result.solve.optimal
    mapped["bus"]["b"]["vpos_max"] = 200.0
    @test !solve_branch_flow_sdp(mapped;
        options=BranchFlowSDPOptions(objective=:source_import),
        solver_options=(verbose=false,)).solve.optimal

    net = _l3f_case()
    net["line"]["line"]["i_max"] = [100.0]
    explicit = VoltageLNC("edge", VoltagePhasor("source", "a"),
        VoltagePhasor("load", "a"),
        LNCBounds((229.0, 231.0), (180.0, 250.0), (-0.3, 0.3));
        provenance="declared feeder operating sector")
    build = build_branch_flow_sdp(net; options=BranchFlowSDPOptions(
        objective=:source_import, lnc=:lines, voltage_lncs=[explicit]))
    @test any(d -> d.id == "edge" && d.status == :applied, build.lnc_diagnostics)
    @test any(d -> startswith(d.id, "line/line/") && d.status == :applied,
              build.lnc_diagnostics)
    result = solve_branch_flow_sdp(build; solver_options=(verbose=false,))
    @test result.solve.optimal
    @test length(solve_diagnostics(result).lnc_diagnostics) >= 2
end

@testset "Branch-flow SDP general multiwinding transformer" begin
    net = _bfm_nwinding_case()
    @test is_branch_flow_sdp_applicable(check_branch_flow_sdp_applicability(net))
    build = build_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(objective=:source_import,
            voltage_decomposition=:chordal,voltage_clique_size=3))
    @test haskey(build.transformer_blocks, "n_winding/t")
    @test build.numerical_diagnostics[:voltage_decomposition]==:chordal
    result = solve_branch_flow_sdp(build; solver_options=(verbose=false,))
    reference = solve_sdp_opf(net;
        options=SDPOptions(objective=:source_import), solver_options=(verbose=false,))
    @test result.solve.optimal
    @test reference.solve.optimal
    @test result.objective ≈ reference.objective rtol=2e-5
    for bus in ("b2", "b3")
        @test result.voltage_candidate[(bus, "p")] ≈
              reference.voltage_candidate[(bus, "p")] rtol=2e-4
    end
    @test all(haskey(result.current_candidate,
        (:transformer_winding, "n_winding/t/$k")) for k in 1:3)
    @test all(haskey(result.current_candidate,
        (:transformer_coil, "n_winding/t/$k")) for k in 1:3)

    mapped = _bfm_nwinding_case()
    mapped["bus"]["b2"]["terminal_names"] = ["x", "p", "n"]
    mapped["bus"]["b2"]["perfectly_grounded_terminals"] = ["x", "n"]
    mapped["transformer"]["n_winding"]["t"]["windings"][2]["terminal_map"] =
        ["n", "p"]
    mapped_result = solve_branch_flow_sdp(mapped;
        options=BranchFlowSDPOptions(objective=:source_import),
        solver_options=(verbose=false,))
    @test mapped_result.solve.optimal
    mapped_key = (:transformer_winding, "n_winding/t/2")
    @test length(mapped_result.current_candidate[mapped_key]) == 2
    @test length(mapped_result.relaxed_powers[mapped_key]) == 2
    @test physical_residuals(mapped, ACPoint(
        voltage=mapped_result.voltage_candidate,
        currents=mapped_result.current_candidate);
        atol=(voltage=3e-3, current=3e-3, power=0.2)).passed

    unsupported = _l3f_case()
    unsupported["ibr"] = Dict("pv" => Dict{String,Any}(
        "bus" => "load", "terminal_map" => ["a"],
        "topology" => "SINGLE_PHASE", "s_max" => [1_000.0]))
    @test !is_branch_flow_sdp_applicable(
        check_branch_flow_sdp_applicability(unsupported))
end

# A four-wire source whose neutral is not perfectly grounded. The downstream
# neutral is grounded, so unbalanced load current partly returns through earth.
# Ideal sources are per-terminal EMFs to ground: their terminal currents must
# not be forced to sum to zero.
function _bfm_earth_return_case(; grounded_source=false, neutral_volts=0.0)
    terms = ["a", "b", "c", "n"]
    source_bus = Dict{String,Any}("terminal_names" => terms)
    grounded_source && (source_bus["perfectly_grounded_terminals"] = ["n"])
    line = Dict{String,Any}("bus_from" => "s", "bus_to" => "l",
        "terminal_map_from" => terms, "terminal_map_to" => terms)
    for i in 1:4, j in 1:4
        line["R_series_$(i)_$(j)"] = i == j ? 0.20 : 0.05
        line["X_series_$(i)_$(j)"] = i == j ? 0.40 : 0.15
    end
    loads = Dict{String,Any}(
        "d$k" => Dict{String,Any}("bus" => "l", "terminal_map" => [phase, "n"],
            "configuration" => "WYE", "model" => "constant_impedance",
            "v_nom" => [230.0], "p_nom" => [p], "q_nom" => [0.2p])
        for (k, (phase, p)) in enumerate((("a", 9_000.0), ("b", 3_000.0), ("c", 1_000.0))))
    Dict{String,Any}(
        "bus" => Dict("s" => source_bus, "l" => Dict{String,Any}(
            "terminal_names" => terms, "perfectly_grounded_terminals" => ["n"])),
        "line" => Dict("l1" => line), "load" => loads,
        "voltage_source" => Dict("src" => Dict{String,Any}("bus" => "s",
            "terminal_map" => terms, "configuration" => "WYE",
            "v_magnitude" => [230.0, 230.0, 230.0, neutral_volts],
            "v_angle" => [0.0, -2pi/3, 2pi/3, 0.0])))
end

@testset "Branch-flow SDP sources are per-terminal EMFs with earth return" begin
    for kw in ((grounded_source=true,), (;), (neutral_volts=5.0,))
        net = _bfm_earth_return_case(; kw...)
        result = solve_branch_flow_sdp(net;
            options=BranchFlowSDPOptions(objective=:source_import),
            solver_options=(verbose=false,))
        reference = solve_sdp_opf(net; options=SDPOptions(objective=:source_import),
            solver_options=(verbose=false,))
        @test result.solve.optimal
        @test reference.solve.optimal
        @test result.objective ≈ reference.objective rtol=1e-5
        # Terminal powers, including the neutral terminal's U_n*conj(I_n).
        powers = result.relaxed_powers[(:voltage_source, "src")]
        @test length(powers) == 4
        @test powers ≈ reference.relaxed_powers[(:voltage_source, "src")] atol=0.05
        @test physical_residuals(net, ACPoint(
            voltage=result.voltage_candidate, currents=result.current_candidate);
            atol=(voltage=1e-3, current=1e-3, power=0.1)).passed
    end

    # A complete terminal-map current rating also rates the source neutral,
    # as the validator does; the earth-return case needs about 11 A there.
    net = _bfm_earth_return_case()
    net["voltage_source"]["src"]["i_max"] = [100.0, 100.0, 100.0, 1.0]
    result = solve_branch_flow_sdp(net;
        options=BranchFlowSDPOptions(objective=:source_import),
        solver_options=(verbose=false,))
    @test !result.solve.optimal
end

# A constant-current or ZIP wye load whose phase-neutral voltage has no
# declared bound of its own. Terminal-to-ground limits (incl. neutral) and
# exact source phasors still bound it; without those bounds the concave
# voltage-law envelope has no secant and the load is shed for free.
function _bfm_voltage_law_case(; at_source=false, law="constant_current")
    terms = ["a", "b", "c", "n"]
    line = Dict{String,Any}("bus_from" => "s", "bus_to" => "l",
        "terminal_map_from" => terms, "terminal_map_to" => terms)
    for i in 1:4, j in 1:4
        line["R_series_$(i)_$(j)"] = i == j ? 0.20 : 0.05
        line["X_series_$(i)_$(j)"] = i == j ? 0.40 : 0.15
    end
    load = Dict{String,Any}("bus" => at_source ? "s" : "l",
        "terminal_map" => ["a", "n"], "configuration" => "WYE", "model" => law,
        "v_nom" => [230.0], "p_nom" => [5_000.0], "q_nom" => [1_000.0])
    law == "zip" && for prefix in ("alpha", "beta")
        merge!(load, Dict(prefix * "_z" => [0.2], prefix * "_i" => [0.5],
                          prefix * "_p" => [0.3]))
    end
    Dict{String,Any}(
        "bus" => Dict(
            "s" => Dict{String,Any}("terminal_names" => terms,
                "perfectly_grounded_terminals" => ["n"]),
            "l" => Dict{String,Any}("terminal_names" => terms,
                "v_min" => [200.0, 200.0, 200.0, 0.0],
                "v_max" => [253.0, 253.0, 253.0, 10.0])),
        "line" => Dict("l1" => line), "load" => Dict("d" => load),
        "voltage_source" => Dict("src" => Dict{String,Any}("bus" => "s",
            "terminal_map" => terms, "configuration" => "WYE",
            "v_magnitude" => [230.0, 230.0, 230.0, 0.0],
            "v_angle" => [0.0, -2pi/3, 2pi/3, 0.0])))
end

@testset "Branch-flow SDP voltage-law envelopes use source and terminal bounds" begin
    options = BranchFlowSDPOptions(objective=:source_import)
    for at_source in (false, true), law in ("constant_current", "zip")
        net = _bfm_voltage_law_case(; at_source, law)
        result = solve_branch_flow_sdp(net; options, solver_options=(verbose=false,))
        reference = solve_sdp_opf(net; options=SDPOptions(objective=:source_import),
            solver_options=(verbose=false,))
        @test result.solve.optimal
        @test result.objective ≈ reference.objective rtol=1e-5
        load_power = real(only(result.relaxed_powers[(:load, "d")]))
        # Before the fix the load was shed: 0 W (I) or 2.5 kW (ZIP).
        @test load_power > 4_500
        # A fixed source phasor makes the voltage law exact.
        at_source && @test load_power ≈ 5_000 rtol=1e-6
    end

    # The derived bounds must not cut off the exact AC optimum. IVRNLP needs a
    # declared phase-neutral floor; 150 V is looser than the derived 190 V.
    for law in ("constant_current", "zip")
        net = _bfm_voltage_law_case(; law)
        net["bus"]["l"]["vpn_min"] = [150.0, 150.0, 150.0]
        bound = solve_branch_flow_sdp(net; options, solver_options=(verbose=false,))
        exact = solve_opf(net, IVRNLP(objective=:source_import);
            optimizer=Ipopt.Optimizer, solver_options=(print_level=0, tol=1e-10))
        @test bound.solve.optimal
        @test exact.solve.optimal
        @test bound.objective <= exact.objective + 1e-3
    end
end

# Wye and two-terminal generators with a complete terminal-map current
# rating. The return (neutral) terminal carries -ΣJ and must be rated too.
function _bfm_neutral_rating_case(neutral_imax; single_phase=false)
    terms = ["a", "b", "c", "n"]
    line = Dict{String,Any}("bus_from" => "s", "bus_to" => "g",
        "terminal_map_from" => terms, "terminal_map_to" => terms)
    for i in 1:4, j in 1:4
        line["R_series_$(i)_$(j)"] = i == j ? 0.20 : 0.05
        line["X_series_$(i)_$(j)"] = i == j ? 0.40 : 0.15
    end
    gen = single_phase ?
        Dict{String,Any}("bus" => "g", "terminal_map" => ["a", "n"],
            "configuration" => "SINGLE_PHASE",
            "p_min" => [4_000.0], "p_max" => [4_000.0],
            "q_min" => [0.0], "q_max" => [0.0], "i_max" => [100.0, neutral_imax]) :
        Dict{String,Any}("bus" => "g", "terminal_map" => terms, "configuration" => "WYE",
            "p_min" => [6_000.0, 1_000.0, 0.0], "p_max" => [6_000.0, 1_000.0, 0.0],
            "q_min" => zeros(3), "q_max" => zeros(3),
            "i_max" => [100.0, 100.0, 100.0, neutral_imax])
    grounded = Dict{String,Any}("terminal_names" => terms,
        "perfectly_grounded_terminals" => ["n"])
    Dict{String,Any}(
        "bus" => Dict("s" => grounded, "g" => copy(grounded)),
        "line" => Dict("l1" => line), "generator" => Dict("gen" => gen),
        "voltage_source" => Dict("src" => Dict{String,Any}("bus" => "s",
            "terminal_map" => terms, "configuration" => "WYE",
            "v_magnitude" => [230.0, 230.0, 230.0, 0.0],
            "v_angle" => [0.0, -2pi/3, 2pi/3, 0.0])))
end

@testset "Branch-flow SDP rates generator neutral terminals" begin
    options = BranchFlowSDPOptions(objective=:source_import)
    for single_phase in (false, true)
        # Neutral currents are about 23.5 A (wye) and 17.2 A (single phase).
        loose = _bfm_neutral_rating_case(100.0; single_phase)
        result = solve_branch_flow_sdp(loose; options, solver_options=(verbose=false,))
        reference = solve_sdp_opf(loose; options=SDPOptions(objective=:source_import),
            solver_options=(verbose=false,))
        @test result.solve.optimal
        @test result.objective ≈ reference.objective rtol=1e-6
        @test physical_residuals(loose, ACPoint(
            voltage=result.voltage_candidate, currents=result.current_candidate);
            atol=(voltage=1e-3, current=1e-3, power=0.1)).passed

        tight = _bfm_neutral_rating_case(5.0; single_phase)
        result = solve_branch_flow_sdp(tight; options, solver_options=(verbose=false,))
        @test !result.solve.optimal
        @test result.solve.termination_status == "INFEASIBLE"
    end
end

@testset "Skipped load-envelope secants are diagnosed in both SDP formulations" begin
    bounded = _bfm_voltage_law_case()
    unbounded = _bfm_voltage_law_case()
    for key in ("v_min", "v_max")
        delete!(unbounded["bus"]["l"], key)
    end
    for (net, expect_skip) in ((bounded, false), (unbounded, true))
        bfm = build_branch_flow_sdp(net)
        ivr = build_sdp_opf(net, nothing)
        for records in (bfm.numerical_diagnostics[:load_envelope_secant_diagnostics],
                        ivr.numerical_diagnostics[:load_envelope_secant_diagnostics])
            if expect_skip
                record = only(records)
                @test record.load == "d" && record.channel == 1
                @test record.exponent == 0.5
                @test record.consequence == :factor_can_drop_to_zero
                @test !isfinite(last(record.squared_voltage_range))
            else
                @test isempty(records)
            end
        end
    end
end
