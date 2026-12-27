# Magnitudes behind the safe bound's entry box when propagation alone stalls.
using Test,FormulationLab,JuMP,Clarabel,Ipopt,LinearAlgebra
include("mvlv_fixtures.jl")
isdefined(@__MODULE__,:linivr_case) || include("../examples/linivr_cases.jl")

const _MAG_NLP=(print_level=0,tol=1e-8,constr_viol_tol=1e-9,bound_relax_factor=0.0,max_iter=300)
_mag_nlp(net)=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=IVRNLPOptions(s_base=1e5,objective=:source_import))
_mag_point(r)=ACPoint(voltage=r.voltage_candidate,currents=r.current_candidate)
# The optimum, and points with other active limits from linear objectives.
function _mag_points(net;extra=2)
    r=solve_ivr_nlp_opf(_mag_nlp(net);solver_options=_MAG_NLP)
    @test r.solve.optimal
    points=[_mag_point(r)]
    for t in 1:extra
        ex=_mag_nlp(net);obj=JuMP.AffExpr(0.0)
        for (k,z) in enumerate(ex.state)
            z isa Number || JuMP.add_to_expression!(obj,real(conj(cis(2.399963*(k+7t)))*z))
        end
        @objective(ex.model,Min,obj)
        q=solve_ivr_nlp_opf(ex;solver_options=_MAG_NLP);q.solve.optimal && push!(points,_mag_point(q))
    end
    @test length(points)>=2
    r.objective,points
end
_mag_in(x,(lo,hi))=lo-1e-7*(1+abs(lo))<=x<=hi+1e-7*(1+abs(hi))
function _mag_contains(b,point)
    c=containment_report(b,point);box=b.model.ext[:oa_entry_box];m=b.model.ext[:sdp_magnitudes]
    @test c.max_constraint_violation<1e-6
    @test all(abs.(c.state).<=m.*(1+1e-7).+1e-9)
    @test all(v->_mag_in(c.values[v],box[v]),filter(v->haskey(c.values,v),collect(keys(box))))
end
const _MAG_OPTIONS=(s_base=4e5,objective=:source_import,state_scaling=:ampacity)

@testset "Line charging: magnitudes from all limits together" begin
    for earthing in (:multiple,:star,:isolated)
        net=_mvlv_case(8;device_every=2,section_m=5.0,charging_S=1e-9,earthing)
        b=build_sdp_opf(net,nothing;options=SDPOptions(;_MAG_OPTIONS...,audit=true,decomposition=:chordal,consistency=:local))
        d=b.numerical_diagnostics
        @test d[:magnitude_method]==:limit_inverse && isempty(d[:missing_limits])
        @test d[:magnitude_bounded]==d[:state_dimension] && d[:safe_bound_box]==:recorded
        objective,points=_mag_points(net)
        for p in points;_mag_contains(b,p);end
        r=sdp_lower_bound(net,Clarabel.Optimizer;options=_MAG_OPTIONS)
        @test objective*(1-1e-3)<=r.bound<=objective*(1+1e-7)
        @test isempty(r.missing_limits)
    end
end

@testset "Isolated neutral without charging: the reference is pinned" begin
    net=_mvlv_case(8;device_every=2,section_m=5.0,earthing=:isolated)
    options=SDPOptions(;_MAG_OPTIONS...,audit=true,decomposition=:chordal,consistency=:local)
    original=deepcopy(net);b=build_sdp_opf(net,nothing;options);d=b.numerical_diagnostics
    @test net==original
    @test d[:pinned_references]==[("b0","n")] && isempty(d[:missing_limits])
    @test d[:magnitude_bounded]==d[:state_dimension] && d[:safe_bound_box]==:recorded
    # The exact model refuses a zone without a reference, so earth one terminal
    # there; no current flows to earth through a single point. Points with any
    # other neutral voltage must be contained as well.
    earthed=deepcopy(net);earthed["bus"]["b0"]["perfectly_grounded_terminals"]=["n"]
    objective,points=_mag_points(earthed)
    for p in points, shift in (0,350cis(1.0))
        moved=ACPoint(voltage=Dict(k=>v+(startswith(k[1],"b") ? shift : 0) for (k,v) in p.voltage),currents=p.currents)
        _mag_contains(b,moved)
    end
    r=sdp_lower_bound(net,Clarabel.Optimizer;options=_MAG_OPTIONS)
    @test objective*(1-1e-4)<=r.bound<=objective*(1+1e-7)
    # A cut on a voltage to ground cannot be added afterwards.
    domain(id,u,v)=VoltageLNC(id,u,v,LNCBounds((200.0,260.0),(200.0,260.0),(pi/2,5pi/6));provenance="test")
    to_ground=domain("ground",VoltagePhasor("b1","1"),VoltagePhasor("b1","2"))
    @test_throws ArgumentError add_voltage_lnc!(b,to_ground)
    # Declared before building, it stops the pinning.
    d=build_sdp_opf(net,nothing;options=SDPOptions(;_MAG_OPTIONS...,voltage_lncs=[to_ground])).numerical_diagnostics
    @test isempty(d[:pinned_references])
end

@testset "A zone is pinned only if nothing sees its voltage to ground" begin
    pins(net)=build_sdp_opf(net,nothing;options=SDPOptions(;_MAG_OPTIONS...)).numerical_diagnostics[:pinned_references]
    case(;kw...)=_mvlv_case(2;device_every=2,section_m=5.0,earthing=:isolated,kw...)
    @test pins(case())==[("b0","n")]
    @test isempty(pins(case(charging_S=1e-9))) && isempty(pins(case(earthing=:star)))
    seen(change!)=(net=case();change!(net);pins(net))
    @test isempty(seen(n->n["bus"]["b1"]["vn_max"]=50.0))
    @test isempty(seen(n->n["bus"]["b1"]["v_max"]=fill(400.0,3)))
    @test isempty(seen(n->n["bus"]["b1"]["v_min"]=fill(100.0,3)))
    @test isempty(seen(n->n["line"]["l1"]["s_max"]=fill(60e3,3)))                 # power to ground
    @test isempty(seen(n->n["bus"]["b1"]["perfectly_grounded_terminals"]=["n"]))
    # Limits between conductors do not see it.
    @test seen(n->n["bus"]["b1"]["vpp_max"]=fill(440.0,3))==[("b0","n")]
    @test seen(n->n["shunt"]["y"]=Dict{String,Any}("bus"=>"b1","terminal_map"=>["1","n"],
        "G_1_1"=>1e-3,"G_1_2"=>-1e-3,"G_2_1"=>-1e-3,"G_2_2"=>1e-3,"B_1_1"=>0.0))==[("b0","n")]
    # A phase-to-ground load: its power depends on the reference.
    @test isempty(seen(n->n["load"]["g"]=Dict{String,Any}("bus"=>"b1","terminal_map"=>["1"],"configuration"=>"SINGLE_PHASE",
        "model"=>"CONSTANT_POWER","v_nom"=>[230.0],"p_nom"=>[100.0],"q_nom"=>[0.0])))
    # A closed switch joins zones, an open one separates them.
    for (open,expected) in ((false,[("b0","n")]),(true,[("b0","n"),("b2","n")]))
        net=case();l=pop!(net["line"],"l2")
        net["switch"]=Dict("sw"=>Dict{String,Any}("bus_from"=>"b1","bus_to"=>"b2","open_switch"=>open,
            "terminal_map_from"=>l["terminal_map_from"],"terminal_map_to"=>l["terminal_map_to"]))
        @test pins(net)==expected
    end
end

@testset "Limits that leave a direction free are named" begin
    # The power rating of a line sees the voltage to ground but does not bound it.
    net=_mvlv_case(4;device_every=2,section_m=5.0,earthing=:isolated);net["line"]["l1"]["s_max"]=fill(60e3,3)
    options=SDPOptions(;_MAG_OPTIONS...)
    d=build_sdp_opf(net,nothing;options).numerical_diagnostics
    @test d[:magnitude_method]==:free && d[:safe_bound_box]==:missing && isempty(d[:pinned_references])
    @test length(d[:missing_limits])==1 && occursin("voltages at bus b0",only(d[:missing_limits])) && occursin("vn_max",only(d[:missing_limits]))
    # The bound is -Inf unless rounding makes the residuals of the free voltages
    # exactly zero; it is then finite. The warning comes with -Inf only. Earthing
    # one terminal adds a restriction, so that optimum is above any valid bound.
    logs,r=Test.collect_test_logs() do
        sdp_lower_bound(net,Clarabel.Optimizer;options=_MAG_OPTIONS)
    end
    @test r.missing_limits==d[:missing_limits]
    @test any(l->l.level==Base.CoreLogging.Warn && occursin(r"unbounded.*vn_max",l.message),logs)==(r.bound==-Inf)
    earthed=deepcopy(net);earthed["bus"]["b0"]["perfectly_grounded_terminals"]=["n"]
    exact=solve_ivr_nlp_opf(_mag_nlp(earthed);solver_options=_MAG_NLP)
    @test exact.solve.optimal && r.bound<=exact.objective*(1+1e-7)
    # One such limit is enough.
    net["bus"]["b2"]["vn_max"]=50.0
    d=build_sdp_opf(net,nothing;options).numerical_diagnostics
    @test d[:magnitude_bounded]==d[:state_dimension] && isempty(d[:missing_limits])
end

@testset "Bounds from all limits together" begin
    F=FormulationLab;row(p...)=Dict{Int,ComplexF64}(p...)
    # z3 = z1 + z2 and z4 = z1 − z2: each limit has two unknowns, so propagation stalls.
    rows=Any[(row(1=>1,2=>1),1.0),(row(1=>1,2=>-1),2.0)]
    @test all(isinf,F._sdp_magnitude_bounds(2,rows,Dict{Int,ComplexF64}()))
    s=F._sdp_state_magnitudes(2,rows,Dict{Int,ComplexF64}())
    @test s.method==:limit_inverse && all(1.5 .<=s.magnitudes.<=1.5*(1+1e-9))      # exact value 3/2
    # Without the second limit the difference is free.
    s=F._sdp_state_magnitudes(2,rows[1:1],Dict{Int,ComplexF64}())
    @test s.method==:free && s.directions==[[1,2]]
    # Two separate free parts are reported separately.
    s=F._sdp_state_magnitudes(4,Any[(row(1=>1,2=>-1),0.0),(row(3=>1,4=>-1),0.0)],Dict{Int,ComplexF64}())
    @test sort(s.directions)==[[1,2],[3,4]]
    # The computed sum of balanced fixed phasors is rounding error, not a limit:
    # used as one, it made these bounds too small.
    a=cis(2pi/3);fixed=Dict{Int,ComplexF64}(1=>1,2=>a,3=>a^2)
    rows=Any[(row(1=>1,2=>1,3=>1),1e-16),(row(4=>1,5=>1,1=>-1),1.0),(row(4=>1,5=>-1),1.0)]
    s=F._sdp_state_magnitudes(5,rows,fixed)
    @test s.method==:limit_inverse && all(1.5-1e-12 .<=s.magnitudes[4:5].<=1.5*(1+1e-6))
    # Sampled states within the limits stay within the bounds.
    ok=true
    for t in 1:500
        u=2cis(5.1t)*abs(sin(3.3t))/2+1;v=cis(1.7t)*abs(cos(2.9t))         # |u−1| ≤ 1, |v| ≤ 1
        z=[1,a,a^2,(u+v)/2,(u-v)/2];ok&=all(abs.(z).<=s.magnitudes.*(1+1e-12))
    end
    @test ok
end
