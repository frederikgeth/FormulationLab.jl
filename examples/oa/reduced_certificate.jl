# Certify an original network through a certifiable reduction (finding 45).
#
#   julia --project=test/integration examples/oa/reduced_certificate.jl ORIGINAL.json...
#
# Thin wrapper around `certify_global_optimality(...; reduction=:exact_circuit)`:
# Ipopt on the original (upper bound), relaxation-only reduction (circuit-exact
# series merges, intermediate bus bounds dropped), certificate on the reduced model.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
tight=merge(ivr_ipopt_options(max_cpu_time=1800.0),(tol=1e-10,constr_viol_tol=1e-10))
for path in ARGS
    net,sb,_,_=_oa_prepare(path)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    t=@elapsed pc=certify_global_optimality(net,Ipopt.Optimizer;options=ivr,solver_options=tight,reduction=Symbol(get(ENV,"REDUCTION","exact_circuit")))
    println(rpad(basename(path),28)," buses ",pc.reduction===nothing ? "-" : "$(pc.reduction.buses_before)→$(pc.reduction.buses_after)",
        " objective=",round(pc.objective;sigdigits=10)," W  lower bound (not verified)=",round(pc.lower_bound;sigdigits=10)," W  gap vs original candidate %=",round(pc.gap_percent;sigdigits=3),
        " | certificate ",round(pc.certificate.seconds;digits=1),"s, total ",round(t;digits=1),"s")
    flush(stdout)
end
