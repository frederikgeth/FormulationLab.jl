using Test, FormulationLab, JuMP, Ipopt, Clarabel, LinearAlgebra
if !isdefined(@__MODULE__,:linivr_case)
    include("../examples/linivr_cases.jl")
end
include("lindist3flow_fixtures.jl")
const _FLCERT=FormulationLab
_cert_ivr(sb)=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)

@testset "IVRNLP global optimality certificate" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_cert_ivr(sb))
        @test_throws ArgumentError nlp_global_certificate(ex)          # not solved yet
        r=_FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        for method in (:dense,:sparse)
            c=nlp_global_certificate(ex;method)
            @test c.unboxed==0 && !c.verified && !c.upper_bound_verified && isfinite(c.inverse_norm_bound)
            @test c.lower_bound<=c.objective+1e-9*abs(c.objective)      # a valid lower bound
            @test c.gap_percent<1e-3                                     # tight on these convex-on-affine cases
        end
        # Valid against an independent certified relaxation bound as well.
        sdp=solve_sdp_opf(build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import));
            solver_options=(verbose=false,)).numerical_diagnostics[:safe_bound]
        @test nlp_global_certificate(ex).lower_bound<=r.objective+1e-6 && sdp.bound<=r.objective+1e-6
        pc=certify_global_optimality(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,reduction=:none)
        @test pc.lower_bound<=pc.objective+1e-9*abs(pc.objective) && pc.reduction===nothing
    end
    @test_throws ArgumentError nlp_global_certificate(build_ivr_nlp_opf(linivr_case(),Ipopt.Optimizer;options=_cert_ivr(1e4));method=:bad)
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
        c=nlp_global_certificate(ex)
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
end

@testset "IVRNLP verified lower bound" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_cert_ivr(sb))
        @test_throws ArgumentError verified_lower_bound(ex)               # not solved yet
        r=_FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        l=verified_lower_bound(ex)
        @test l.verified && isfinite(l.lower_bound) && l.unboxed==0 && l.eta>0
        u=verified_upper_bound(ex)
        @test l.lower_bound<=u.upper_bound                                # LB ≤ OPT ≤ UB
        @test 100*(u.upper_bound-l.lower_bound)/abs(u.upper_bound)<1e-3   # tight on these convex-on-affine cases
    end
    ex=build_ivr_nlp_opf(linivr_case(),Ipopt.Optimizer;options=_cert_ivr(1e4))
    _FLCERT.solve_ivr_nlp_opf(ex;solver_options=tight)
    @test_throws ArgumentError verified_lower_bound(ex;box=:bad)
    @test !verified_lower_bound(ex;rho=Float64[]).verified                # no penalty tried: no certificate
end

@testset "IVRNLP global optimality bracket" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    net,sb=linivr_case(segments=2,delta=true,loading=1.5),1e4
    b=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,gap_tolerance=1e-3,lower_methods=(:verified,))
    @test b.status==:closed && b.lower_source==:verified && b.relaxation===nothing
    @test b.lower_bound<=b.upper_bound && b.gap_percent<=1e-3
    @test b.upper_evidence==:verified_model_relative && b.lower_evidence==:verified_model_relative
    @test !b.fully_verified && !isempty(b.unverified)
    bm=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight)   # default: both
    @test bm.lower_bound==max(bm.lower[:verified].lower_bound,bm.lower[:multiplier].lower_bound)
    @test bm.lower_evidence==(bm.lower_source==:verified ? :verified_model_relative : :rounding_aware)
    @test_throws ArgumentError global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),lower_methods=())
    # A negative tolerance never closes, which forces the conic lower bound.
    bc=global_optimality_bracket(net,Ipopt.Optimizer;options=_cert_ivr(sb),solver_options=tight,
        relaxation_optimizer=Clarabel.Optimizer,gap_tolerance=-1.0,relaxation_methods=(:ivrsdp,:ivroa))
    @test bc.status==:open && bc.relaxation!==nothing && isfinite(bc.relaxation.bound)   # IVROA's (IVRSDP is −Inf here: unboxed)
    @test bc.lower_bound==max(maximum(v.lower_bound for v in values(bc.lower)),bc.relaxation.bound) && bc.lower_bound<=bc.upper_bound
    @test bc.relaxation.bound<=bc.upper_bound
end

@testset "Certificate through a relaxation-only reduction" begin
    # Series chain with a feasible intermediate bound that :exact_circuit drops
    # (a relaxation, so the reduced lower bound is valid for the original).
    nf=_l3f_case()
    nf["bus"]["middle"]=Dict{String,Any}("terminal_names"=>["a"],"perfectly_grounded_terminals"=>String[],"v_min"=>[150.])
    l=nf["line"]["line"];l["bus_to"]="middle";l["length"]=0.4
    nf["line"]["second"]=merge(deepcopy(l),Dict("bus_from"=>"middle","bus_to"=>"load","length"=>0.6))
    o=IVRNLPOptions(lifting=:powers,s_base=1e4,objective=:source_import)
    pc=certify_global_optimality(nf,Ipopt.Optimizer;options=o,solver_options=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10))
    @test pc.reduction.buses_after<pc.reduction.buses_before
    @test pc.lower_bound<=pc.objective+1e-9*abs(pc.objective)
    @test pc.reduction.reduced_objective<=pc.objective+1e-7*abs(pc.objective)   # relaxation
end
