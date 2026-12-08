# Chordal IVRSDP comparison panel (finding 37).
#
#   julia --project=test/integration examples/oa/run_sdp_panel.jl MANIFEST OUTPUT.json [MAX_BUSES]
#
# Same case preparation as run_oa_panel.jl (pf 0.9 DER limits, BENCH_* stress
# knobs). Reports the local IVRNLP objective, IVRSDP primal and dual objectives
# (the dual objective is the solver's), the certified bound (oa_model_safe_bound), status and times.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
# LP dual repair of the certified bound (finding 41): SDP_REPAIR=mosek (default), clarabel, or 0.
const SDP_REPAIR=get(ENV,"SDP_REPAIR","mosek")
function run_sdp_panel(manifest,out;max_buses=1000)
    cases=JSON3.read(read(manifest,String),Vector{Dict{String,Any}})
    data=Dict{String,Any}("cases"=>Any[],"bench_q_pf"=>get(ENV,"BENCH_Q_PF","0.9"),
        "bench_load_scale"=>get(ENV,"BENCH_LOAD_SCALE","1"),"bench_der_scale"=>get(ENV,"BENCH_DER_SCALE","1"),
        "bench_imax_scale"=>get(ENV,"BENCH_IMAX_SCALE","1"),"nlp_tol"=>OA_NLP_TOL,"sdp_repair"=>SDP_REPAIR,"kcl_split_size"=>SDPOptions().kcl_split_size,"solver_options"=>string(oa_solver_options(:clarabel)))
    for c in cases
        row=Dict{String,Any}("name"=>c["name"])
        try
            net,sb,_,_=_oa_prepare(c["path"])
            ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
            r=FL.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);solver_options=_oa_nlp_options())
            row["nlp"]=Dict("status"=>string(r.solve.termination_status),"objective_W"=>finite(r.objective))
            ub=r.solve.optimal ? r.objective : NaN
            bt=@elapsed b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import))
            FL._set_solver_options!(b.model,oa_solver_options(:clarabel;time_limit=max(600.0,OA_TIME_LIMIT)))
            st=@elapsed JuMP.optimize!(b.model)
            d=try JuMP.dual_objective_value(b.model)*b.objective_scale catch;NaN end
            p=try JuMP.objective_value(b.model)*b.objective_scale catch;NaN end
            rep=SDP_REPAIR=="0" ? (;) : (repair_optimizer=SDP_REPAIR=="clarabel" ? Clarabel.Optimizer : MosekTools.Optimizer,
                repair_solver_options=SDP_REPAIR=="clarabel" ? (verbose=false,) : (QUIET=true,MSK_IPAR_NUM_THREADS=4),repair_threshold=2e-4)
            sbd=try oa_model_safe_bound(b.model;scale=b.objective_scale,rep...) catch;(bound=NaN,unboxed=-1,repaired=false,repair_seconds=0.0,solver_bound=NaN) end
            row["sdp"]=Dict("status"=>string(JuMP.termination_status(b.model)),"build_seconds"=>bt,"solve_seconds"=>st,
                "dual_objective_W"=>finite(d),"primal_objective_W"=>finite(p),
                "dual_gap_percent"=>finite(100*(ub-d)/abs(ub)),"primal_gap_percent"=>finite(100*(ub-p)/abs(ub)),
                "safe_bound_W"=>finite(sbd.bound),"safe_unboxed"=>sbd.unboxed,"safe_gap_percent"=>finite(100*(ub-sbd.bound)/abs(ub)),
                "safe_repaired"=>sbd.repaired,"repair_seconds"=>sbd.repair_seconds,"solver_safe_gap_percent"=>finite(100*(ub-sbd.solver_bound)/abs(ub)),
                "magnitude_bounded"=>get(b.numerical_diagnostics,:magnitude_bounded,nothing),"state_dimension"=>get(b.numerical_diagnostics,:state_dimension,nothing))
            println(rpad(c["name"],40)," NLP ",round(ub;digits=1)," SDP ",row["sdp"]["status"]," dual gap% ",something(row["sdp"]["dual_gap_percent"],NaN)," certified gap% ",something(row["sdp"]["safe_gap_percent"],NaN)," t=",round(bt+st));flush(stdout)
        catch e
            row["error"]=sprint(showerror,e)[1:min(end,300)];println(c["name"]," error ",row["error"])
        end
        push!(data["cases"],row);open(out,"w") do io;JSON3.pretty(io,data);end
    end
end
if abspath(PROGRAM_FILE)==@__FILE__
    run_sdp_panel(ARGS[1],ARGS[2];max_buses=length(ARGS)>=3 ? parse(Int,ARGS[3]) : 1000)
end
