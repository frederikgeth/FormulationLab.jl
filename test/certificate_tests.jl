using Test, FormulationLab, JuMP, Ipopt, Clarabel, LinearAlgebra
if !isdefined(@__MODULE__,:linivr_case)
    include("../examples/linivr_cases.jl")
end
include("lindist3flow_fixtures.jl")
const _FLCERT=FormulationLab
_cert_ivr(sb)=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)

@testset "IVRNLP multiplier lower bound" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_cert_ivr(sb))
        @test_throws ArgumentError nlp_multiplier_lower_bound(ex)          # not solved yet
        r=_FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        for method in (:dense,:sparse)
            c=nlp_multiplier_lower_bound(ex;method)
            @test c.unboxed==0 && !c.verified && !c.upper_bound_verified && isfinite(c.inverse_norm_bound)
            @test c.lower_bound<=c.objective+1e-9*abs(c.objective)      # a valid lower bound
            @test c.gap_percent<1e-3                                     # tight on these convex-on-affine cases
        end
        # Valid against an independent safe relaxation bound as well.
        sdp=solve_sdp_opf(build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import));
            solver_options=(verbose=false,)).numerical_diagnostics[:safe_bound]
        @test nlp_multiplier_lower_bound(ex).lower_bound<=r.objective+1e-6 && sdp.bound<=r.objective+1e-6
        pc=reduced_multiplier_lower_bound(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,reduction=:none)
        @test pc.lower_bound<=pc.objective+1e-9*abs(pc.objective) && pc.reduction===nothing
    end
    @test_throws ArgumentError nlp_multiplier_lower_bound(build_ivr_nlp_opf(linivr_case(),Ipopt.Optimizer;options=_cert_ivr(1e4));method=:bad)
end

@testset "IVRNLP verified upper bound" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_cert_ivr(sb))
        @test_throws ArgumentError verified_upper_bound(ex)               # not solved yet
        r=_FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        u=verified_upper_bound(ex;solver_options=tight)
        @test u.verified && u.status==:verified && u.min_slack>0 && u.radius<1e-9
        @test isapprox(u.upper_bound,u.candidate;rtol=1e-8)              # a feasible point next to the candidate
        c=nlp_multiplier_lower_bound(ex)
        @test c.lower_bound<=u.upper_bound                                # LB ≤ OPT ≤ UB
        @test verified_upper_bound(ex;max_dense=10,krawczyk=:dense).status==:too_large
        us=verified_upper_bound(ex;krawczyk=:sparse);ud=verified_upper_bound(ex;krawczyk=:dense)
        @test us.verified && us.krawczyk==:sparse && ud.verified && ud.krawczyk==:dense
        @test isapprox(us.upper_bound,ud.upper_bound;rtol=1e-10)         # sparse LU preconditioner, same point
        @test_throws ArgumentError verified_upper_bound(ex;krawczyk=:bad)
        # Inward-shift fallback path (re-solve with limits shifted, then restore exactly).
        uf=verified_upper_bound(ex;solver_options=tight,margins=(1e-7,))
        @test uf.verified && uf.margin==1e-7 && uf.upper_bound>=ud.upper_bound-1e-6*abs(ud.upper_bound)
        @test !JuMP.has_values(ex.model)                                  # model was modified and restored
    end
    # Negative tests.
    net,sb=linivr_case(segments=3),1e4
    ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_cert_ivr(sb))
    _FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight)
    allv=JuMP.all_variables(ex.model);xs=JuMP.value.(allv)
    dep=[!(JuMP.is_fixed(v) || JuMP.has_lower_bound(v) || JuMP.has_upper_bound(v)) for v in allv]
    @test count(dep)>0
    # (a) dependent variables shifted far from feasibility, no Newton, no fallback re-solve
    xp=copy(xs);xp[dep].+=1.0
    ua=Dict(k=>verified_upper_bound(ex;point=xp,newton_iterations=0,margins=(0.0,),krawczyk=k) for k in (:sparse,:dense))
    for u in values(ua);@test !u.verified && u.status==:krawczyk_failed && u.upper_bound==Inf;end
    @test ua[:sparse].status==ua[:dense].status                          # (c) sparse and dense agree
    @test_throws ArgumentError verified_upper_bound(ex;point=xs[1:end-1])
    # (b) an inequality made active (limit set to its value, re-solved) has no slack
    cs=[c for (Fn,S) in JuMP.list_of_constraint_types(ex.model) if Fn==JuMP.QuadExpr && S<:JuMP.MOI.LessThan for c in JuMP.all_constraints(ex.model,Fn,S)]
    c=argmax(c->JuMP.normalized_rhs(c)-JuMP.value(c),cs)                 # the slackest limit, made active
    JuMP.set_normalized_rhs(c,JuMP.value(c))
    @test _FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight).solve.optimal
    ub=verified_upper_bound(ex;margins=(0.0,))
    @test !ub.verified && ub.status==:inequality_violated
end

@testset "IVRNLP augmented-Lagrangian lower bound" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_cert_ivr(sb))
        @test_throws ArgumentError augmented_lagrangian_lower_bound(ex)               # not solved yet
        r=_FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        l=augmented_lagrangian_lower_bound(ex)
        @test !l.verified && l.certificate_found && isfinite(l.lower_bound) && l.unboxed==0 && l.eta>0   # box unverified
        u=verified_upper_bound(ex)
        @test l.lower_bound<=u.upper_bound                                # LB ≤ OPT ≤ UB
        @test 100*(u.upper_bound-l.lower_bound)/abs(u.upper_bound)<1e-3   # tight on these convex-on-affine cases
    end
    ex=build_ivr_nlp_opf(linivr_case(),Ipopt.Optimizer;options=_cert_ivr(1e4))
    _FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight)
    @test_throws ArgumentError augmented_lagrangian_lower_bound(ex;box=:bad)
    l0=augmented_lagrangian_lower_bound(ex;rho=Float64[])                            # no penalty tried: no certificate
    @test !l0.certificate_found && !l0.verified && l0.lower_bound==-Inf
end

@testset "IVRNLP global optimality bracket" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    net,sb=linivr_case(segments=2,delta=true,loading=1.5),1e4
    b=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,gap_tolerance=1e-3,lower_methods=(:augmented_lagrangian,))
    @test b.status==:closed && b.lower_source==:augmented_lagrangian && b.relaxation===nothing
    @test b.lower_bound<=b.upper_bound && b.gap_percent<=1e-3
    @test b.upper_evidence==:verified_model_relative && b.lower_evidence==:rounding_aware_box_unverified
    @test isempty(b.inconsistent_sources)
    @test !b.fully_verified && !isempty(b.unverified)
    bm=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight)   # default: both
    @test bm.lower_bound==max(bm.lower[:augmented_lagrangian].lower_bound,bm.lower[:multiplier].lower_bound)
    @test bm.lower_evidence==(bm.lower_source==:augmented_lagrangian ? :rounding_aware_box_unverified : :rounding_estimated)
    @test_throws ArgumentError global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),lower_methods=())
    # A negative tolerance never closes, which forces the conic lower bound.
    bc=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,
        relaxation_optimizer=Clarabel.Optimizer,gap_tolerance=-1.0,relaxation_methods=(:ivrsdp,:ivroa))
    @test bc.status==:open && bc.relaxation!==nothing && isfinite(bc.relaxation.bound)   # IVROA's (IVRSDP is −Inf here: unboxed)
    @test bc.lower_bound==max(maximum(v.lower_bound for v in values(bc.lower)),bc.relaxation.bound) && bc.lower_bound<=bc.upper_bound
    @test bc.relaxation.bound<=bc.upper_bound
    @test all(v.status!="refused" for v in values(bc.relaxation.results))   # these options are representable
    # Status: LB > UB (both rounded outward) is inconsistent, never closed; +Inf from
    # IVROA's infeasibility-by-bounds is inconsistent with a verified UB as well.
    @test _FLCERT._bracket_status(2.0,1.0,true,1e-4)==:inconsistent
    @test _FLCERT._bracket_status(1.0+1e-12,1.0,true,1e-4)==:inconsistent   # strict, no tolerance
    @test _FLCERT._bracket_status(Inf,1.0,true,1e-4)==:inconsistent
    @test _FLCERT._bracket_status(1.0,1.0,true,1e-4)==:closed
    @test _FLCERT._bracket_status(1.0-1e-7,1.0,true,1e-4)==:closed
    @test _FLCERT._bracket_status(0.9,1.0,true,1e-4)==:open
    @test _FLCERT._bracket_status(Inf,Inf,false,1e-4)==:no_upper_bound
    # A NaN lower bound counts as −Inf: it never wins or closes the bracket.
    @test _FLCERT._bracket_status(NaN,1.0,true,1e-4)==:open
    @test _FLCERT._bracket_best(Dict(:a=>NaN,:b=>1.0))==:b && _FLCERT._bracket_num(NaN)==-Inf
    # Floating-point eliminations make IVRSDP bound a different problem: refused.
    @test :linear_elimination in _FLCERT._bracket_sdp_mismatch(IVRNLPOptions(linear_elimination=:passive_blocks))
    # Problem-changing options: IVRSDP is refused, not run on a different problem.
    @test _FLCERT._bracket_sdp_mismatch(_cert_ivr(sb))==Symbol[]
    @test _FLCERT._bracket_sdp_mismatch(IVRNLPOptions(transformer_nameplate=:bmopftools))==[:transformer_nameplate]
    @test _FLCERT._bracket_ivroa_ivr(IVRNLPOptions(lifting=:off))[1].lifting==:powers
    po=IVRNLPOptions(lifting=:powers,s_base=sb,objective=:power,
        power_terms=[IVRPowerTerm(channels=[(:voltage_source,"source",1)],quadratic=1e-6)])
    bp=global_optimality_bracket(net,Ipopt.Optimizer;options=po,solver_options=tight,lower_methods=(:multiplier,),
        relaxation_optimizer=Clarabel.Optimizer,gap_tolerance=-1.0,relaxation_methods=(:ivrsdp,))
    @test bp.relaxation.results[:ivrsdp].status=="refused" && occursin("power_terms",bp.relaxation.results[:ivrsdp].error)
    @test bp.lower_source!=:ivrsdp && bp.relaxation.bound==-Inf
    @test_throws ArgumentError global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,
        relaxation_optimizer=Clarabel.Optimizer,gap_tolerance=-1.0,relaxation_methods=(:bad,))
    bo=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,lower_methods=(:multiplier,),
        relaxation_optimizer=Clarabel.Optimizer,gap_tolerance=-1.0,relaxation_methods=(:ivroa,),
        relaxation_kwargs=(oa_options=(objective_scale=1.0,),))
    @test bo.relaxation.results[:ivroa].status=="refused"               # IVR fields come from `options` only
end

@testset "Multiplier lower bound through a relaxation-only reduction" begin
    # Series chain with a feasible intermediate bound that :exact_circuit drops
    # (a relaxation, so the reduced lower bound is valid for the original).
    nf=_l3f_case()
    nf["bus"]["middle"]=Dict{String,Any}("terminal_names"=>["a"],"perfectly_grounded_terminals"=>String[],"v_min"=>[150.])
    l=nf["line"]["line"];l["bus_to"]="middle";l["length"]=0.4
    nf["line"]["second"]=merge(deepcopy(l),Dict("bus_from"=>"middle","bus_to"=>"load","length"=>0.6))
    o=IVRNLPOptions(lifting=:powers,s_base=1e4,objective=:source_import)
    pc=reduced_multiplier_lower_bound(nf,Ipopt.Optimizer;options=o,solver_options=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10))
    @test pc.reduction.buses_after<pc.reduction.buses_before
    @test pc.lower_bound<=pc.objective+1e-9*abs(pc.objective)
    @test pc.reduction.reduced_objective<=pc.objective+1e-7*abs(pc.objective)   # relaxation
    @test !pc.verified && !pc.upper_bound_verified && any(occursin("reduction transfer",u) for u in pc.unverified)
end

# A balanced 230 V source feeds a three-terminal delta generator that may export
# 1 kW on coil ab and nothing on the other coils (PR #24 review). IVRNLP applies
# the generator limits to coil powers, as does IVRSDP by default; the
# conductor convention defines a different OPF. Only coil dispatch bounds IVRNLP.
function _cert_delta_generator_case()
    t=["a","b","c"];lc=Dict{String,Any}("i_max"=>fill(20.0,3))
    for i in 1:3;lc["R_series_$(i)_$(i)"]=0.2;lc["X_series_$(i)_$(i)"]=0.1;end
    Dict{String,Any}(
        "terminal_conventions"=>Dict{String,Any}("phase"=>t,"neutral"=>String[]),
        "bus"=>Dict("source"=>Dict{String,Any}("terminal_names"=>copy(t),"perfectly_grounded_terminals"=>String[]),
                    "gen"=>Dict{String,Any}("terminal_names"=>copy(t),"perfectly_grounded_terminals"=>String[],
                        "v_min"=>fill(180.0,3),"v_max"=>fill(260.0,3))),
        "linecode"=>Dict("lc"=>lc),
        "line"=>Dict("line"=>Dict{String,Any}("bus_from"=>"source","bus_to"=>"gen","terminal_map_from"=>copy(t),
            "terminal_map_to"=>copy(t),"linecode"=>"lc")),
        "voltage_source"=>Dict("source"=>Dict{String,Any}("bus"=>"source","terminal_map"=>copy(t),"configuration"=>"WYE",
            "v_magnitude"=>fill(230.0,3),"v_angle"=>[0.0,-2pi/3,2pi/3],"cost"=>ones(3))),
        "load"=>Dict{String,Any}(),
        "generator"=>Dict("pv"=>Dict{String,Any}("bus"=>"gen","terminal_map"=>copy(t),"configuration"=>"DELTA",
            "p_min"=>zeros(3),"p_max"=>[1000.0,0.0,0.0],"q_min"=>zeros(3),"q_max"=>zeros(3),
            "i_max"=>fill(10.0,3),"cost"=>zeros(3))))
end

@testset "IVRSDP bounds IVRNLP with delta generators only under coil dispatch" begin
    net=_cert_delta_generator_case()
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    r=_FLCERT.solve_ivr_nlp_opf(build_opf(net,IVRNLP(objective=:source_import);optimizer=Ipopt.Optimizer);solver_options=tight)
    @test r.solve.optimal
    @test r.objective < -900                                  # the generator exports most of its 1 kW
    point=ACPoint(voltage=r.voltage_candidate,currents=r.current_candidate)
    # Coil dispatch contains the AC-feasible point and its safe bound lies below it.
    coil=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(objective=:source_import,audit=true))   # coil is the default
    @test coil.options.delta_dispatch==:coil
    c=containment_report(coil,point)
    @test c.state_residual_pu<1e-7 && c.max_bound_violation_pu<1e-7 && c.max_constraint_violation<1e-7
    s=solve_sdp_opf(coil;solver_options=oa_solver_options(:clarabel)).numerical_diagnostics[:safe_bound]
    @test s.finite && s.bound<=r.objective+1e-6*abs(r.objective)
    # The conductor convention excludes it: a different OPF, not a bound on IVRNLP.
    conductor=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(objective=:source_import,delta_dispatch=:conductor,audit=true))
    @test containment_report(conductor,point).max_constraint_violation>1e-5
    # The portfolio uses IVRNLP's conventions.
    p=safe_bound_portfolio(net,Clarabel.Optimizer;s_base=1e4,objective=:source_import,methods=(:ivrsdp,))
    @test isfinite(p.bound) && p.bound<=r.objective+1e-6*abs(r.objective)
    @test_throws ArgumentError build_sdp_opf(net;options=SDPOptions(delta_dispatch=:bad))
end

@testset "Validation, export and reconstruction read the recorded delta convention" begin
    # One solve under coil dispatch (PR #24 review): the recovered point is
    # physical under the coil convention, so every consumer must agree.
    net=_cert_delta_generator_case()
    b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(objective=:source_import))
    r=solve_sdp_opf(b;solver_options=oa_solver_options(:clarabel))
    @test r.numerical_diagnostics[:delta_dispatch]==:coil
    point=ACPoint(voltage=r.voltage_candidate,currents=r.current_candidate)
    # Read under the coil convention, the recovered currents satisfy every
    # current law; read as conductor currents they violate them by amperes.
    coil=physical_residuals(net,point;delta_dispatch=:coil)
    @test coil.maxima[:current]<1e-6
    @test physical_residuals(net,point;delta_dispatch=:conductor).maxima[:current]>1
    report=validate_relaxation_solution(b,r)
    @test report.physical!==nothing && report.physical.maxima==coil.maxima
    exported=result_dict(net,r)
    @test all(isfinite(c["cr"]) && isfinite(c["ci"]) for c in exported["_formulationlab"]["devices"]["generator"]["pv"]["coil_current"])
    @test all(isfinite(x["pg"]) && isfinite(x["qg"]) for x in values(exported["generator"]["pv"]))
    @test exported["generator"]["pv"]["a"]["pg"] ≈ 1000 rtol=1e-3
    full=reconstruct_solution(prepare_network(net;warn=false),r;build=b,warn=false)
    @test full.diagnostics["physical"].maxima[:current]<1e-6
end

# A three-leg inverter on a balanced 230 V bus injects 500 - j288.675,
# 500 + j288.675 and 0 VA on its conductors (PR #24 review): the source
# imports -1000 W. IVROA bounds the conductor-dispatch OPF that IVRNLP defines;
# an IVRSDP override to coil dispatch bounds another OPF, so the portfolio must
# refuse to take the larger of the two.
@testset "Portfolio refuses to combine bounds of different OPFs" begin
    tm=["a","b","c"];v=230cis.([0.,-2pi/3,2pi/3])
    J=1000/conj(v[1]-v[2]);coil=[J,0,0];terminal=[J,-J,0im];S=v.*conj.(terminal)
    net=Dict{String,Any}("bus"=>Dict("b"=>Dict{String,Any}("terminal_names"=>tm,"perfectly_grounded_terminals"=>String[],
            "v_min"=>fill(200.,3),"v_max"=>fill(260.,3))),
        "voltage_source"=>Dict("s"=>Dict{String,Any}("bus"=>"b","terminal_map"=>tm,"configuration"=>"WYE",
            "v_magnitude"=>abs.(v),"v_angle"=>angle.(v),"cost"=>ones(3))),
        "ibr"=>Dict("g"=>Dict{String,Any}("bus"=>"b","terminal_map"=>tm,"topology"=>"THREE_LEG","s_max"=>fill(1000.,3),
            "p_min"=>real.(S),"p_max"=>real.(S),"q_min"=>imag.(S),"q_max"=>imag.(S),"i_max"=>fill(10.,3))))
    p=ACPoint(voltage=Dict(("b",t)=>x for (t,x) in zip(tm,v)),
        currents=Dict((:ibr,"g")=>terminal,(:ibr_internal,"g")=>coil,(:voltage_source,"s")=>-terminal))
    @test physical_residuals(net,p;ibr_delta_dispatch=:conductor).passed
    feasible=sum(real.(v.*conj.(-terminal)))
    @test feasible ≈ -1000 rtol=1e-12
    both=safe_bound_portfolio(net,Clarabel.Optimizer;s_base=1e3,objective=:source_import,
        repair_optimizer=Clarabel.Optimizer)
    @test both.bound<=feasible+1e-6*abs(feasible)
    @test_throws ArgumentError safe_bound_portfolio(net,Clarabel.Optimizer;s_base=1e3,objective=:source_import,
        sdp_options=(ibr_delta_dispatch=:coil,))
end

@testset "Portfolio applies its own objective and s_base to every method" begin
    net=_cert_delta_generator_case()
    for (key,opts) in ((:sdp_options,(objective=:source_import,)),(:oa_options,(objective=:source_import,)),
                       (:sdp_options,(s_base=1.0,)),(:oa_options,(s_base=1.0,)))
        @test_throws ArgumentError safe_bound_portfolio(net,Clarabel.Optimizer;s_base=1e4,objective=:cost,
            NamedTuple{(key,)}((opts,))...)
    end
end

@testset "LinDist3Flow delta generators export their coil values" begin
    # PR #24 review: an L3F result records no convention and must keep the
    # exporter's coil reading of delta generators.
    net=_cert_delta_generator_case()
    net["load"]=Dict("d"=>Dict{String,Any}("bus"=>"gen","terminal_map"=>["a","b","c"],"configuration"=>"WYE",
        "model"=>"constant_power","p_nom"=>fill(2000.0,3),"q_nom"=>fill(500.0,3)))
    g=net["generator"]["pv"];g["p_min"]=fill(5000.0,3);g["p_max"]=fill(5000.0,3);g["q_min"]=zeros(3);g["q_max"]=zeros(3)
    delete!(g,"i_max");delete!(net["linecode"]["lc"],"i_max")   # 5 kW per coil exceeds the fixture ratings
    r=solve_opf(net,LinDist3Flow(objective=:source_import))
    @test r.solve.optimal
    @test r.generators["pv"]["pg"] ≈ fill(5000.0,3) rtol=1e-6
    exported=result_dict(net,r)["generator"]["pv"]
    @test sort([x["pg"] for x in values(exported)]) ≈ fill(5000.0,3) rtol=1e-6
    @test all(isfinite(x["qg"]) && isfinite(x["crg"]) && isfinite(x["cig"]) for x in values(exported))
end
