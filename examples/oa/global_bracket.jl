# Bracket the IVRNLP global optimum, LB ≤ OPT ≤ UB, from one local solve (finding 53).
#
#   [LS=1.2] [DS=2] [TOL=1e-4] [METHODS=ivrsdp,ivroa] [LOWER=verified,multiplier] julia --project=test/integration examples/oa/global_bracket.jl CASE...
#
# Thin wrapper around `global_optimality_bracket` (src/certificates/bracket.jl): verified UB, multiplier LB,
# and the safe conic LB (IVRSDP by default, Clarabel) only when the bracket is wider than TOL percent.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
using Clarabel
ENV["BENCH_LOAD_SCALE"]=get(ENV,"LS","1");ENV["BENCH_DER_SCALE"]=get(ENV,"DS","1")
tight=merge(ivr_ipopt_options(max_cpu_time=1800.0),(tol=1e-10,constr_viol_tol=1e-10))
methods=Tuple(Symbol.(split(get(ENV,"METHODS","ivrsdp"),",")))
lower=Tuple(Symbol.(split(get(ENV,"LOWER","verified,multiplier"),",")))
for case in ARGS
    path=isfile(case) ? case : joinpath(get(ENV,"ENWL_DIR",joinpath(homedir(),"Documents/GitHub/BMOPFDraftData/benchmarks/ENWLbenchmark/reduced")),case*".json")
    net,sb,_,_=_oa_prepare(path)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    b=global_optimality_bracket(net,Ipopt.Optimizer;options=ivr,solver_options=tight,relaxation_optimizer=Clarabel.Optimizer,
        relaxation_methods=methods,lower_methods=lower,gap_tolerance=parse(Float64,get(ENV,"TOL","1e-4")))
    rt=b.relaxation===nothing ? "-" : string(round(maximum(v.seconds for v in values(b.relaxation.results));digits=1))*"s"
    println(rpad(basename(case),24)," status=",b.status," [LB,UB]=[",round(b.lower_bound;sigdigits=12),", ",round(b.upper_bound;sigdigits=12),"] W  gap %=",
        round(b.gap_percent;sigdigits=3)," LB from ",b.lower_source," (",b.lower_evidence,") UB ",b.upper_evidence,
        " | post-solve LB gaps %: ",join(["$k=$(round(100*(b.upper_bound-v.lower_bound)/abs(b.upper_bound);sigdigits=3)) ($(round(v.seconds;digits=1))s)" for (k,v) in b.lower],", "),
        " t_UB=",round(b.upper.seconds;digits=1),"s t_relax=",rt," total=",round(b.seconds;digits=1),"s")
    flush(stdout)
end
