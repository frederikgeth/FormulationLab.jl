# Panel for `sdp_lower_bound` (finding 56): gap to a tight local solution,
# build/solve/evaluation time, and reuse of one scenario's multipliers.
#
#   ENWL_DIR=<path to ENWLbenchmark/reduced> \
#   julia --project=test/integration examples/oa/sdp_lower_bound_panel.jl \
#         mosek|clarabel out.json network_13_Feeder_1 [more feeders]
#
# Gaps are in percent of the local objective, which can be close to zero; reuse
# is also given in W. Machine load affects the times.
ENV["OA_NLP_TOL"]="1e-10"
include("run_oa_panel.jl")
import JSON3
if ARGS[1]=="mosek";oa_require_mosek();end

const _PANEL_SCENARIOS=(("base",1,1,1),("der2",2,1,1),("der2_imax08",2,1,0.8),("load12",1,1.2,1))
const _PANEL_REUSE=(0.8,0.95,1.05,1.2)
function _panel_case(name;der=1,load=1,imax=1)
    ENV["BENCH_DER_SCALE"]=string(der);ENV["BENCH_LOAD_SCALE"]=string(load);ENV["BENCH_IMAX_SCALE"]=string(imax)
    net,sb,_,_=_oa_prepare(joinpath(oa_enwl_dir(),name*".json"))
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    r=FL.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);solver_options=_oa_nlp_options())
    net,sb,r.solve.optimal ? r.objective : NaN
end
_panel_gap(ub,lb)=isfinite(ub) && isfinite(lb) ? 100*(ub-lb)/abs(ub) : nothing

function sdp_lower_bound_panel(solver,out,names)
    optimizer=solver=="mosek" ? _oa_mosek_optimizer() : Clarabel.Optimizer
    solver_options=solver=="mosek" ? sdp_bound_solver_options(:mosek;threads=4) : sdp_bound_solver_options(:clarabel)
    bound(net,sb)=sdp_lower_bound(net,optimizer;options=(s_base=sb,objective=:source_import),solver_options)
    bound(_panel_case(first(names))[1:2]...)                              # compilation
    rows=Any[]
    for name in names, (scenario,der,load,imax) in _PANEL_SCENARIOS
        net,sb,ub=_panel_case(name;der,load,imax);r=bound(net,sb);q=r.best
        row=Dict{String,Any}("name"=>name,"scenario"=>scenario,"solver"=>solver,"form"=>string(q.form),"status"=>q.status,
            "nlp_W"=>finite(ub),"bound_W"=>finite(q.bound),"gap_percent"=>_panel_gap(ub,q.bound),
            "solver_gap_percent"=>_panel_gap(ub,q.solver_bound),"build_seconds"=>q.build_seconds,
            "solve_seconds"=>q.solve_seconds,"bound_seconds"=>q.bound_seconds)
        if scenario in ("base","der2")
            row["reuse"]=map(_PANEL_REUSE) do f
                net2,sb2,ub2=_panel_case(name;der,load=f*load,imax)
                t=@elapsed P=SafeBoundProblem(build_sdp_opf(net2,nothing;options=r.build.options))
                te=@elapsed s=multiplier_bound(P,r.multipliers)
                Dict("load"=>f,"gap_W"=>finite(ub2-s.bound),"gap_percent"=>_panel_gap(ub2,s.bound),"unmatched"=>s.unmatched,"build_seconds"=>t,"bound_seconds"=>te)
            end
        end
        push!(rows,row);println(JSON3.write(row));flush(stdout)
        open(io->JSON3.pretty(io,rows),out,"w")
    end
end
sdp_lower_bound_panel(ARGS[1],ARGS[2],ARGS[3:end])
