# Does the choice of clique coordinates change what the solver returns?
# (docs/src/ivrsdp_method.md, Section 3: the relaxation is the same for every
# choice in exact arithmetic, so differences here are numerical.)
#
#   julia --project=test/integration examples/oa/clique_coordinate_experiment.jl MANIFEST OUTPUT.json [MAX_BUSES]
#
# For each case and each `clique_coordinates` policy (:pivoted, :voltages_first,
# :currents_first) the chordal IVRSDP is built and solved with
# oa_solver_options(:clarabel). Recorded: status, barrier iterations, times, the
# solver's primal and dual objectives, the safe bound without LP repair, the
# share of voltage coordinates among the selected ones, the largest
# coefficient of the clique maps, the relative residual with which the selected
# coordinates reproduce each clique (before the solve), and how many cliques
# fell back to the pivoted selection because that residual exceeded 1e-10. Gaps are against a local IVRNLP solution
# (Ipopt, tolerance 1e-10; not verified). Scenario knobs as in run_oa_panel.jl.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
const POLICIES=(:pivoted,:voltages_first,:currents_first)

function coordinate_case(c,max_buses)
    row=Dict{String,Any}("name"=>c["name"])
    net,sb,_,_=_oa_prepare(c["path"])
    row["buses"]=length(net["bus"])
    row["buses"]>max_buses && (row["skipped"]=true;return row)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    r=FL.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);solver_options=_oa_nlp_options())
    ub=r.solve.optimal ? r.objective : NaN;row["nlp_objective_W"]=finite(ub)
    for policy in POLICIES
        d=Dict{String,Any}()
        try
            bt=@elapsed b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import,clique_coordinates=policy))
            FL._set_solver_options!(b.model,oa_solver_options(:clarabel;time_limit=max(600.0,OA_TIME_LIMIT)))
            st=@elapsed JuMP.optimize!(b.model)
            p=try JuMP.objective_value(b.model)*b.objective_scale catch;NaN end
            du=try JuMP.dual_objective_value(b.model)*b.objective_scale catch;NaN end
            s=try oa_model_safe_bound(b.model;scale=b.objective_scale) catch;(bound=NaN,) end
            d=Dict{String,Any}("status"=>string(JuMP.termination_status(b.model)),"build_seconds"=>bt,"solve_seconds"=>st,
                "iterations"=>(try JuMP.barrier_iterations(b.model) catch;nothing end),
                "primal_gap_percent"=>finite(100*(ub-p)/abs(ub)),"dual_gap_percent"=>finite(100*(ub-du)/abs(ub)),
                "safe_gap_percent"=>finite(100*(ub-s.bound)/abs(ub)),
                "voltage_fraction"=>get(b.numerical_diagnostics,:clique_voltage_fraction,nothing),
                "clique_map_max"=>get(b.numerical_diagnostics,:clique_map_max,nothing),
                "selection_residual"=>get(b.numerical_diagnostics,:clique_selection_residual,nothing),
                "selection_fallbacks"=>get(b.numerical_diagnostics,:clique_selection_fallbacks,nothing),
                "clique_basis_residual"=>get(b.numerical_diagnostics,:clique_basis_residual,nothing),
                "decomposition"=>string(get(b.numerical_diagnostics,:decomposition,"")))
        catch e
            d["error"]=first(sprint(showerror,e),300)
        end
        row[string(policy)]=d
        println(rpad(c["name"],32),rpad(policy,16),get(d,"status",get(d,"error","")),"  it ",get(d,"iterations","-"),"  solve s ",round(get(d,"solve_seconds",NaN);digits=1),
            "  dual gap% ",get(d,"dual_gap_percent","-"),"  safe gap% ",get(d,"safe_gap_percent","-"),"  V share ",get(d,"voltage_fraction","-"),"  max coef ",get(d,"clique_map_max","-"),
            "  selection residual ",get(d,"selection_residual","-"),"  fallbacks ",get(d,"selection_fallbacks","-"),"  clique basis residual ",get(d,"clique_basis_residual","-"))
        flush(stdout)
    end
    row
end

if abspath(PROGRAM_FILE)==@__FILE__
    cases=oa_read_manifest(ARGS[1]);max_buses=length(ARGS)>=3 ? parse(Int,ARGS[3]) : 1000
    rows=Any[]
    for c in cases
        push!(rows,coordinate_case(c,max_buses))
        open(io->JSON3.pretty(io,Dict("cases"=>rows,"bench_der_scale"=>get(ENV,"BENCH_DER_SCALE","1"),"nlp_tol"=>OA_NLP_TOL)),ARGS[2],"w")
    end
end
