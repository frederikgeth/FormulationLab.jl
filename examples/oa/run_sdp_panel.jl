# Chordal IVRSDP comparison panel (finding 37).
#
#   [SDP_REPAIR=0|clarabel|mosek] julia --project=test/integration examples/oa/run_sdp_panel.jl MANIFEST OUTPUT.json [MAX_BUSES]
#
# Same case preparation as run_oa_panel.jl (pf 0.9 DER limits, BENCH_* stress
# knobs, ${BMOPF_DATA} paths in the manifest). Reports the local IVRNLP objective
# (Ipopt, tight tolerances; not verified), the IVRSDP primal and dual objectives
# (the dual objective is the solver's, a numerical bound), the safe bound
# (oa_model_safe_bound: a-priori rounding error terms; box provenance and
# mapping not verified), status and times. Cases with more than MAX_BUSES buses
# (default 1000) are recorded as "skipped". The first case is solved once
# before the timed loop so its times exclude compilation.
#
# LP dual repair of the safe bound (finding 41): SDP_REPAIR=0 (default, no
# repair), clarabel, or mosek (needs a Mosek licence; the setting of finding 41).
include(joinpath(@__DIR__,"run_oa_panel.jl"))
const SDP_REPAIR=get(ENV,"SDP_REPAIR","0")
SDP_REPAIR in ("0","clarabel","mosek") || error("SDP_REPAIR must be 0, clarabel or mosek, got $SDP_REPAIR")

function sdp_case(c)
    row=Dict{String,Any}("name"=>c["name"])
    net,sb,_,_=_oa_prepare(c["path"])
    row["buses"]=length(net["bus"])
    row["buses"]>c["max_buses"] && (row["skipped"]="more than max_buses=$(c["max_buses"]) buses";return row)
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    r=FL.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);solver_options=_oa_nlp_options())
    row["nlp"]=Dict("status"=>string(r.solve.termination_status),"objective_W"=>finite(r.objective),"optimal"=>r.solve.optimal)
    ub=r.solve.optimal ? r.objective : NaN
    bt=@elapsed b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import))
    FL._set_solver_options!(b.model,oa_solver_options(:clarabel;time_limit=max(600.0,OA_TIME_LIMIT)))
    st=@elapsed JuMP.optimize!(b.model)
    d=try JuMP.dual_objective_value(b.model)*b.objective_scale catch;NaN end
    p=try JuMP.objective_value(b.model)*b.objective_scale catch;NaN end
    rep=SDP_REPAIR=="0" ? (;) : (repair_optimizer=SDP_REPAIR=="clarabel" ? Clarabel.Optimizer : _oa_mosek_optimizer(),
        repair_solver_options=SDP_REPAIR=="clarabel" ? (verbose=false,) : (QUIET=true,MSK_IPAR_NUM_THREADS=4),repair_threshold=2e-4)
    sbd=try oa_model_safe_bound(b.model;scale=b.objective_scale,rep...) catch;(bound=NaN,unboxed=-1,repaired=false,repair_seconds=0.0,solver_bound=NaN) end
    row["sdp"]=Dict("status"=>string(JuMP.termination_status(b.model)),"build_seconds"=>bt,"solve_seconds"=>st,
        "dual_objective_W"=>finite(d),"primal_objective_W"=>finite(p),
        "dual_gap_percent"=>finite(100*(ub-d)/abs(ub)),"primal_gap_percent"=>finite(100*(ub-p)/abs(ub)),
        "safe_bound_W"=>finite(sbd.bound),"safe_unboxed"=>sbd.unboxed,"safe_gap_percent"=>finite(100*(ub-sbd.bound)/abs(ub)),
        "safe_repaired"=>sbd.repaired,"repair_seconds"=>sbd.repair_seconds,"solver_safe_gap_percent"=>finite(100*(ub-sbd.solver_bound)/abs(ub)),
        "magnitude_bounded"=>get(b.numerical_diagnostics,:magnitude_bounded,nothing),"state_dimension"=>get(b.numerical_diagnostics,:state_dimension,nothing))
    row
end

function run_sdp_panel(manifest,out;max_buses=1000)
    SDP_REPAIR=="mosek" && !oa_mosek_loaded() && error("SDP_REPAIR=mosek: call oa_require_mosek() at top level before run_sdp_panel")
    cases=oa_read_manifest(manifest)
    data=Dict{String,Any}("cases"=>Any[],"bench_q_pf"=>get(ENV,"BENCH_Q_PF","0.9"),
        "bench_load_scale"=>get(ENV,"BENCH_LOAD_SCALE","1"),"bench_der_scale"=>get(ENV,"BENCH_DER_SCALE","1"),
        "bench_imax_scale"=>get(ENV,"BENCH_IMAX_SCALE","1"),"nlp_tol"=>OA_NLP_TOL,"sdp_repair"=>SDP_REPAIR,"max_buses"=>max_buses,
        "kcl_split_size"=>SDPOptions().kcl_split_size,"solver_options"=>string(oa_solver_options(:clarabel)))
    # Warm-up (compilation) on the first case; list the smallest case first.
    if !isempty(cases)
        try sdp_case(merge(first(cases),Dict{String,Any}("max_buses"=>max_buses))) catch e
            @warn "warm-up failed; the first case's times include compilation" exception=e
        end
    end
    for c in cases
        row=Dict{String,Any}("name"=>c["name"])
        try
            row=sdp_case(merge(c,Dict{String,Any}("max_buses"=>max_buses)))
            if haskey(row,"skipped")
                println(rpad(c["name"],40)," skipped (",row["buses"]," buses)")
            else
                s=row["sdp"]
                println(rpad(c["name"],40)," NLP ",round(something(row["nlp"]["objective_W"],NaN);digits=1)," SDP ",s["status"],
                    " dual gap% ",something(s["dual_gap_percent"],NaN)," safe-bound gap% ",something(s["safe_gap_percent"],NaN),
                    " t=",round(s["build_seconds"]+s["solve_seconds"]))
            end
        catch e
            row["error"]=sprint(showerror,e)[1:min(end,300)];println(c["name"]," error ",row["error"])
        end
        flush(stdout)
        push!(data["cases"],row);open(out,"w") do io;JSON3.pretty(io,data);end
    end
    data
end
if abspath(PROGRAM_FILE)==@__FILE__
    SDP_REPAIR=="mosek" && oa_require_mosek()
    Base.invokelatest(run_sdp_panel,ARGS[1],ARGS[2];max_buses=length(ARGS)>=3 ? parse(Int,ARGS[3]) : 1000)
end
