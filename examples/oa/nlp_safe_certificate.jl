# Global optimality certificate from a local IVRNLP solution (findings 42–44).
#
#   [LS=1.2] [DS=2] [METHOD=sparse|dense] julia --project=test/integration examples/oa/nlp_safe_certificate.jl CASE...
#
# Thin wrapper around `nlp_global_certificate` (src/certificates/nlp_certificate.jl).
include(joinpath(@__DIR__,"run_oa_panel.jl"))
ENV["BENCH_LOAD_SCALE"]=get(ENV,"LS","1");ENV["BENCH_DER_SCALE"]=get(ENV,"DS","1")
tight=merge(ivr_ipopt_options(max_cpu_time=1800.0),(tol=1e-10,constr_viol_tol=1e-10))
for case in ARGS
    path=isfile(case) ? case : joinpath(get(ENV,"ENWL_DIR",joinpath(homedir(),"Documents/GitHub/BMOPFDraftData/benchmarks/ENWLbenchmark/reduced")),case*".json")
    net,sb,_,_=_oa_prepare(path)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);FL.solve_ivr_nlp_opf(ex;solver_options=tight)
    c=nlp_global_certificate(ex;method=Symbol(get(ENV,"METHOD","sparse")))
    println(rpad(basename(case),24)," objective=",round(c.objective;sigdigits=10)," W  lower bound (rounding-aware, not verified)=",round(c.lower_bound;sigdigits=10),
        " W  gap to candidate %=",round(c.gap_percent;sigdigits=3)," λmin=",round(c.min_eigenvalue;sigdigits=3)," nullity=",c.nullity,
        " verified=",c.verified," ‖R11⁻¹‖≤",round(c.inverse_norm_bound;sigdigits=3)," t=",round(c.seconds;digits=1),"s | terms ",c.terms)
    flush(stdout)
end
