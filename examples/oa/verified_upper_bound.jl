# Verified upper bound plus multiplier lower bound from one local IVRNLP solution (finding 52).
#
#   [LS=1.2] [DS=2] [MAXD=12000] [KRAW=auto|sparse|dense] julia --project=test/integration examples/oa/verified_upper_bound.jl CASE...
#
# Thin wrapper around `verified_upper_bound` (src/certificates/verified_upper_bound.jl) and
# `nlp_global_certificate`. The upper bound is verified relative to the stored JuMP model
# (see its `assumptions`); the lower bound is rounding-aware but not fully verified (finding 48).
include(joinpath(@__DIR__,"run_oa_panel.jl"))
ENV["BENCH_LOAD_SCALE"]=get(ENV,"LS","1");ENV["BENCH_DER_SCALE"]=get(ENV,"DS","1")
tight=merge(ivr_ipopt_options(max_cpu_time=1800.0),(tol=1e-10,constr_viol_tol=1e-10))
for case in ARGS
    path=isfile(case) ? case : joinpath(get(ENV,"ENWL_DIR",joinpath(homedir(),"Documents/GitHub/BMOPFDraftData/benchmarks/ENWLbenchmark/reduced")),case*".json")
    net,sb,_,_=_oa_prepare(path)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);FL.solve_ivr_nlp_opf(ex;solver_options=tight)
    c=nlp_global_certificate(ex)
    u=verified_upper_bound(ex;solver_options=tight,max_dense=parse(Int,get(ENV,"MAXD","12000")),krawczyk=Symbol(get(ENV,"KRAW","auto")))
    gap=u.verified ? 100*(u.upper_bound-c.lower_bound)/abs(u.upper_bound) : NaN
    println(rpad(basename(case),24)," status=",u.status," UB=",round(u.upper_bound;sigdigits=12)," W  candidate=",round(u.candidate;sigdigits=12),
        " W  UB−cand rel=",round((u.upper_bound-u.candidate)/abs(u.candidate);sigdigits=3)," radius=",round(u.radius;sigdigits=3),
        " krawczyk=",u.krawczyk," min_slack=",round(u.min_slack;sigdigits=3)," margin=",u.margin," nD=",u.n_dependent," t_UB=",round(u.seconds;digits=1),
        "s | LB(multiplier)=",round(c.lower_bound;sigdigits=12)," W  [LB,UB] gap %=",round(gap;sigdigits=3)," λmin=",round(c.min_eigenvalue;sigdigits=3))
    flush(stdout)
end
