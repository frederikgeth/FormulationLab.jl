# Implicit-equality probe (roadmap 2b): which inequality rows of an IVROA
# configuration are tight at every feasible point, and from which family.
#
#   julia --project=test/integration examples/oa/facial_probe.jl CASE.json [CONFIG,...] [cones]
#
# Uses Mosek (interior point) for the slack LPs; `cones` keeps the conic rows.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
path=ARGS[1]
configs=String.(split(get(ARGS,2,"default+linecone/floor1/mosek"),","))
cones=get(ARGS,3,"")=="cones"
net,sb,_,_=_oa_prepare(path)
ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
for name in configs
    cfg=OA_CONFIGS[name]
    o=OAOptions(;ivr,families=cfg.families,bounds=cfg.bounds,cfg.extra...)
    b=build_ivr_oa_opf(net,Mosek.Optimizer;options=o)
    for tol in (1e-6,1e-8)
        r=oa_implicit_equalities(b;optimizer=Mosek.Optimizer,solver_options=(QUIET=true,MSK_IPAR_NUM_THREADS=1),tol,cones)
        println(name," tol=",tol," cones=",cones," candidates=",r.candidates," implicit=",length(r.implicit),
            " rounds=",r.rounds," status=",r.status," t=",round(r.seconds;digits=1))
        println("   by tag: ",sort(collect(r.by_tag);by=last,rev=true))
        flush(stdout)
    end
end
