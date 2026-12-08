# Bracket the IVRNLP global optimum, LB ≤ OPT ≤ UB, from one local solve (finding 53).
#
#   [LS=1.2] [DS=2] [TOL=1e-4] [METHODS=ivrsdp,ivroa] [LOWER=augmented_lagrangian,multiplier] julia --project=test/integration examples/oa/global_bracket.jl CASE...
#
# Thin wrapper around `global_optimality_bracket` (src/certificates/bracket.jl).
# Evidence levels: the UB is verified relative to the stored JuMP model (mapping
# from the network not verified); the multiplier LB has partly estimated error
# terms, not verified; the augmented-Lagrangian LB (LOWER=augmented_lagrangian) is rounding-aware,
# its box not verified; the conic LB (IVRSDP by default, Clarabel), computed only when the
# bracket is wider than TOL percent, is a safe bound with a-priori rounding error
# terms, box provenance and mapping not verified. Nothing here is fully verified.
#
# CASE is a file path or a reduced ENWL feeder name, looked up in ENWL_DIR
# (default ${BMOPF_DATA}/benchmarks/ENWLbenchmark/reduced). Scenario knobs:
# LS / DS are shorthands that set BENCH_LOAD_SCALE / BENCH_DER_SCALE when given;
# otherwise the BENCH_* variables (and BENCH_Q_PF, BENCH_IMAX_SCALE) apply as set.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
using Clarabel
haskey(ENV,"LS") && (ENV["BENCH_LOAD_SCALE"]=ENV["LS"])
haskey(ENV,"DS") && (ENV["BENCH_DER_SCALE"]=ENV["DS"])
println("scenario: load x",get(ENV,"BENCH_LOAD_SCALE","1"),", DER x",get(ENV,"BENCH_DER_SCALE","1"),
    ", i_max x",get(ENV,"BENCH_IMAX_SCALE","1"),", DER Q pf ",get(ENV,"BENCH_Q_PF","0.9")," (0 = unlimited Q)")
tight=merge(ivr_ipopt_options(max_cpu_time=1800.0),(tol=1e-10,constr_viol_tol=1e-10))
methods=Tuple(Symbol.(split(get(ENV,"METHODS","ivrsdp"),",")))
lower=Tuple(Symbol.(split(get(ENV,"LOWER","augmented_lagrangian,multiplier"),",")))
_r(x;k...)=x isa Real && isfinite(x) ? round(x;k...) : x
for case in ARGS
    path=isfile(case) ? case : joinpath(oa_enwl_dir(),case*".json")
    net,sb,_,_=_oa_prepare(path)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    b=global_optimality_bracket(net,Ipopt.Optimizer;options=ivr,solver_options=tight,relaxation_optimizer=Clarabel.Optimizer,
        relaxation_methods=methods,lower_methods=lower,gap_tolerance=parse(Float64,get(ENV,"TOL","1e-4")))
    # Any status is printed as is (:closed, :open, :no_upper_bound, :solve_failed, ...);
    # parts that were not computed (e.g. after a failed solve) print as "-".
    f(k)=get(b,k,nothing)
    rel=f(:relaxation);low=f(:lower);up=f(:upper)
    rt=rel===nothing ? "-" : string(round(maximum(v.seconds for v in values(rel.results));digits=1))*"s"
    lg=low===nothing || isempty(low) ? "-" :
        join(["$k=$(_r(100*(b.upper_bound-v.lower_bound)/abs(b.upper_bound);sigdigits=3)) ($(round(v.seconds;digits=1))s)" for (k,v) in low],", ")
    tu=up===nothing ? "-" : string(round(up.seconds;digits=1))*"s"
    println(rpad(basename(case),24)," status=",b.status," [LB,UB]=[",_r(b.lower_bound;sigdigits=12),", ",_r(b.upper_bound;sigdigits=12),"] W  gap %=",
        _r(b.gap_percent;sigdigits=3)," LB from ",something(f(:lower_source),"-")," (",something(f(:lower_evidence),"-"),") UB ",something(f(:upper_evidence),"-"),
        " | post-solve LB gaps %: ",lg," t_UB=",tu," t_relax=",rt," total=",round(b.seconds;digits=1),"s")
    flush(stdout)
end
