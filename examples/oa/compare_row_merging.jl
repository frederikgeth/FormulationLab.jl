include(joinpath(@__DIR__,"run_oa_panel.jl"))
# Duplicate-row merging vs. none, Mosek primal (form 1) and dual (form 2) forms:
# status, raw objective, certified gap, primal row violations, containment.
#   julia --project=test/integration examples/oa/compare_row_merging.jl CASE1,CASE2   (ENWL reduced names)
for case in split(ARGS[1],",")
path="/Users/uqfgeth/Documents/GitHub/BMOPFDraftData/benchmarks/ENWLbenchmark/reduced/$case.json"
net,sb,_,_=_oa_prepare(path)
ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr)
ub=FL.solve_ivr_nlp_opf(ex;solver_options=ivr_ipopt_options(max_cpu_time=120.0)).objective
point=oa_point(ex.model)
g(x)=round(100*(ub-x)/abs(ub);digits=3)
for cfg in ("default/mosek","default+linecone/mosek"), md in (false,true), form in (1,2)
    c=OA_CONFIGS[cfg]
    o=OAOptions(;ivr,families=c.families,bounds=[:declared,:propagate],c.extra...,merge_duplicate_rows=md)
    b=build_ivr_oa_opf(net,Mosek.Optimizer;options=o)
    nc=length(oa_containment_report(b,point;atol=1e-6))
    t=@elapsed res=solve_ivr_oa_opf(b;solver_options=(QUIET=true,MSK_IPAR_NUM_THREADS=1,MSK_IPAR_INTPNT_SOLVE_FORM=form,MSK_DPAR_OPTIMIZER_MAX_TIME=120.0))
    rep=JuMP.has_values(b.model) ? primal_feasibility_report(b.model;atol=1e-6) : Dict()
    d=res.diagnostics
    println(rpad(case,20)," ",rpad(cfg,23)," merge=",rpad(md,5)," form=",form," ",rpad(string(res.solve.termination_status),14)," raw%=",g(something(d[:raw_objective],NaN)),
      " safe%=",g(d[:safe_bound].bound)," viol=",length(rep),"/",round(isempty(rep) ? 0 : maximum(values(rep));sigdigits=2),
      " dup=",b.diagnostics[:duplicate_rows]," contain=",nc," t=",round(t;digits=1));flush(stdout)
end
end
