# Certified OBBT probe: tighten voltage boxes with a cheap relaxation, then solve
# the line-cone configuration with and without the tightened boxes.
#
#   CUT=0 julia -t 8 --project=test/integration examples/oa/obbt_probe.jl CASE.json [TARGETS] [TIME_LIMIT] [OBBT_FAMILIES]
#
# CUT=1 adds the local IVRNLP objective as an OBBT cutoff (with Mosek its duals
# were too inaccurate to certify any tightening on ENWL). BOUNDS_OUT=path saves
# the tightened OABounds (Serialization) for further experiments.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
using Serialization
path=ARGS[1];targets=Symbol(get(ARGS,2,"voltage"));tl=parse(Float64,get(ARGS,3,"2400"))
ofam=Symbol.(split(get(ARGS,4,"network_rlt,minor"),","))
net,sb,_,_=_oa_prepare(path)
ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
scale=FL._ivrn_objective_scale(ivr)
ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr)
ub=FL.solve_ivr_nlp_opf(ex;solver_options=ivr_ipopt_options(max_cpu_time=120.0)).objective
point=oa_point(ex.model)
println("UB=",ub)
lc=OA_CONFIGS["default+linecone/mosek"]
function run(B,label)
    o=OAOptions(;ivr,families=lc.families,bounds=[:declared,:propagate],lc.extra...)
    b=build_ivr_oa_opf(net,Mosek.Optimizer;options=o,bounds=B===nothing ? nothing : deepcopy(B))
    nviol=length(oa_containment_report(b,point;atol=1e-6))
    t=@elapsed res=solve_ivr_oa_opf(b;solver_options=_oa_solver_options(:mosek),fallback_solver_options=(MSK_IPAR_INTPNT_SOLVE_FORM=2,))
    s=res.diagnostics[:safe_bound]
    println(label," status=",res.solve.termination_status," certified%=",100*(ub-s.bound)/abs(ub)," t=",round(t;digits=1)," containment_violations=",nviol)
    flush(stdout)
end
run(nothing,"linecone")
o=OAOptions(;ivr,families=ofam,bounds=[:declared,:propagate,:obbt],obbt_targets=targets,obbt_time_limit=tl,
    obbt_cutoff=get(ENV,"CUT","0")=="1" ? ub/scale*(1+1e-6) : nothing,obbt_solver_options=_oa_obbt_options(:mosek),
    obbt_threads=parse(Int,get(ENV,"OBBT_THREADS",string(Threads.nthreads()))))
bt=@elapsed b=build_ivr_oa_opf(net,Mosek.Optimizer;options=o)
println("OBBT ",ofam," ",targets,": ",filter(x->x.stage==:obbt,b.bounds.log)," seconds=",round(bt;digits=1))
println("containment violations after OBBT: ",length(oa_containment_report(b,point;atol=1e-6)))
haskey(ENV,"BOUNDS_OUT") && serialize(ENV["BOUNDS_OUT"],b.bounds)
run(b.bounds,"linecone + OBBT($targets)")
