using Test, FormulationLab, LinearAlgebra, Ipopt, Clarabel
isdefined(@__MODULE__,:_sdp_tx_case) || include("sdp_transformer_fixtures.jl")
isdefined(@__MODULE__,:_nwinding_limit_case) || include("ivr_nwinding_limit_fixtures.jl")

# A two-terminal transformer coil is oriented by terminal order, as in
# BMOPFTools since 682248582: ["n","a"] is a coil dotted at the neutral. The
# expected voltages below come from the ideal turns ratio, not from a
# formulation's own winding plan.
const _CP=FormulationLab
_cp_ivr(net)=solve_ivr_nlp_opf(build_opf(net,IVRNLP();optimizer=Ipopt.Optimizer);
    solver_options=(print_level=0,tol=1e-10,constr_viol_tol=1e-10,acceptable_iter=0,max_iter=600))
_cp_point(r)=ACPoint(voltage=r.voltage_candidate,currents=r.current_candidate)

@testset "n-winding two-terminal WYE coils follow terminal order" begin
    net,_=_nwinding_limit_case(phases=1,rating=nothing)
    ws=net["transformer"]["n_winding"]["tx"]["windings"]
    ws[2]["terminal_map"]=["n","a"]
    p=_CP._sdp_nwinding_plan(net,"tx",net["transformer"]["n_winding"]["tx"])
    @test p.Ds[1]==[1.0 -1.0]  # ["a","n"]: V_a - V_n
    @test p.Ds[2]==[1.0 -1.0]  # ["n","a"]: V_n - V_a
    # Loads and generators keep phase minus neutral for the same map.
    @test _CP._sdp_connection(net,"b2",["n","a"],"WYE",1;neutral="n")==[-1.0 1.0]

    # Ideal lossless unit: the coil voltage of winding 2 is half of winding 1.
    for reversed in (false,true)
        case,_=_nwinding_limit_case(phases=1,rating=nothing)
        w=case["transformer"]["n_winding"]["tx"]["windings"]
        reversed && (w[2]["terminal_map"]=["n","a"])
        r=_cp_ivr(case)
        @test r.solve.optimal
        @test r.voltage_candidate[("b2","a")]≈(reversed ? -115.0 : 115.0) rtol=1e-6
        @test physical_residuals(case,_cp_point(r)).passed
    end

    # r/x_neutral grounds the winding's return terminal, the phase end of a
    # reversed coil, as OpenDSS rneut does.
    for reversed in (false,true)
        case,_=_nwinding_limit_case(phases=1,rating=nothing)
        w3=case["transformer"]["n_winding"]["tx"]["windings"][3]
        case["bus"]["b3"]["perfectly_grounded_terminals"]=String[]
        reversed && (w3["terminal_map"]=["n","a"])
        w3["r_neutral"]=0.0;w3["x_neutral"]=0.0
        r=_cp_ivr(case)
        @test r.solve.optimal
        grounded,floating=reversed ? ("a","n") : ("n","a")
        @test abs(r.voltage_candidate[("b3",grounded)])<1e-6
        @test abs(r.voltage_candidate[("b3",floating)])≈57.5 rtol=1e-6
        @test physical_residuals(case,_cp_point(r)).passed
        sdp=solve_sdp_opf(case;options=SDPOptions(objective=:source_import),solver_options=(verbose=false,))
        @test abs(sdp.voltage_candidate[("b3",grounded)])<1e-3
    end
end

@testset "single_phase r/x_neutral grounds a reversed coil's phase end" begin
    for reversed in (false,true),z in (0.0,0.05)
        net=_sdp_tx_case("single_phase")
        net["bus"]["t"]["perfectly_grounded_terminals"]=String[]
        tx=net["transformer"]["single_phase"]["tx"]
        reversed && (tx["terminal_map_to"]=["n","p"])
        tx["r_neutral_to"]=z;tx["x_neutral_to"]=0.0
        _sdp_zload!(net,"l",["p","n"],0.08-0.02im)
        r=_cp_ivr(net)
        @test r.solve.optimal
        V(t)=r.voltage_candidate[("t",t)]
        grounded=reversed ? "p" : "n"
        # The load sees the reversed coil voltage V_n - V_p = 115 V.
        @test V("p")-V("n")≈(reversed ? -115.0 : 115.0) rtol=1e-6
        # The secondary is isolated, so the earth branch carries no current and
        # pins the terminal it is stamped at to 0 V, ideal or finite.
        @test abs(V(grounded))<1e-6
        @test abs(V(reversed ? "n" : "p"))≈115.0 rtol=1e-6
        @test physical_residuals(net,_cp_point(r)).passed
        sdp=solve_sdp_opf(net;options=SDPOptions(objective=:source_import),solver_options=(verbose=false,))
        @test sdp.voltage_candidate[("t",grounded)]≈V(grounded) atol=1e-3
        bfm=solve_branch_flow_sdp(net;options=BranchFlowSDPOptions(objective=:source_import),solver_options=(verbose=false,))
        @test bfm.voltage_candidate[("t",grounded)]≈V(grounded) atol=1e-3
    end
end

@testset "Reversed single-phase regulator coils are refused" begin
    forward=_sdp_tx_case("single_phase_autotransformer";tap=1.04)
    _sdp_zload!(forward,"l",["p","n"],0.08-0.02im)
    r=_cp_ivr(forward)
    @test r.solve.optimal
    for side in ("from","to")
        net=deepcopy(forward)
        net["transformer"]["single_phase_autotransformer"]["tx"]["terminal_map_$side"]=["n","p"]
        err=try build_opf(net,IVRNLP());nothing catch e;e end
        @test err isa IVRNLPInapplicableError && occursin("polarity-reversed",sprint(showerror,err))
        @test_throws SDPInapplicableError build_sdp_opf(net)
        @test_throws LinIVRInapplicableError build_opf(net,LinIVR();optimizer=nothing)
        @test !is_branch_flow_sdp_applicable(check_branch_flow_sdp_applicability(net))
        report=physical_residuals(net,_cp_point(r))
        @test !report.passed
        @test any(x->occursin("reversed regulator coil",x),report.unassessed)
    end
end
