# Certify an original network through a certifiable reduction (finding 45).
#
#   [POLICY=exact_circuit] julia --project=test/integration examples/oa/reduced_certificate.jl ORIGINAL.json...
#
# 1. Solve IVRNLP on the original network (upper bound f*).
# 2. Reduce with series_merge_policy=:exact_circuit, allow_drop_bus_constraints=true:
#    circuit-exact series merges, intermediate bus bounds dropped. reduction_report
#    reports relaxation_only=true, so the reduced feasible set contains the
#    projection of the original one and OPT(reduced) ≤ OPT(original).
# 3. Solve the reduced IVRNLP (reference point and multipliers) and compute the
#    rounding-aware certificate on it: LB ≤ OPT(reduced) ≤ OPT(original) ≤ f*.
include(joinpath(@__DIR__,"nlp_safe_certificate.jl"))
tight=merge(ivr_ipopt_options(max_cpu_time=1800.0),(tol=1e-10,constr_viol_tol=1e-10))
rep_ok(rep)=get(rep,"relaxation_only",false) || error("reduction is not relaxation-only: a certificate on it would not be valid for the original")
for path in ARGS
    net,sb,_,_=_oa_prepare(path)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    scale=FL._ivrn_objective_scale(ivr)
    t_o=@elapsed begin ex_o=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);r_o=FL.solve_ivr_nlp_opf(ex_o;solver_options=tight) end
    fo=JuMP.objective_value(ex_o.model)
    t_p=@elapsed p=prepare_network(net;reduction=ReductionOptions(series_merge_policy=Symbol(get(ENV,"POLICY","exact_circuit")),allow_drop_bus_constraints=true),warn=false)
    rep=reduction_report(p);rep_ok(rep)
    codes=Dict{String,Int}();for e in p.plan.events;codes[e["code"]]=get(codes,e["code"],0)+1;end
    t_r=@elapsed begin ex_r=build_ivr_nlp_opf(p.network,Ipopt.Optimizer;options=ivr);r_r=FL.solve_ivr_nlp_opf(ex_r;solver_options=tight) end
    fr=JuMP.objective_value(ex_r.model)
    t_c=@elapsed c=nlp_safe_certificate(ex_r,ivr,p.network)
    println(basename(path)," buses ",rep["buses_before"],"→",rep["buses_after"]," approximate=",rep["approximate"]," relaxation_only=",get(rep,"relaxation_only",missing)," events=",codes)
    println("   Ipopt orig ",round(t_o;digits=1),"s obj=",fo,"  | reduced Ipopt ",round(t_r;digits=1),"s obj=",fr," (reduced−orig = ",round(100*(fr-fo)/abs(fo);sigdigits=3),"%)")
    println("   certificate on reduced: ",round(t_c;digits=1),"s  LB=",c.lb,"  gap vs ORIGINAL optimum=",round(100*(fo-c.lb)/abs(fo);sigdigits=3),"%  (vars ",length([v for v in JuMP.all_variables(ex_r.model) if !JuMP.is_fixed(v)])," vs ",length([v for v in JuMP.all_variables(ex_o.model) if !JuMP.is_fixed(v)]),", nullity ",c.nullity,", λmin ",round(c.λmin;sigdigits=3),")")
    flush(stdout)
end
