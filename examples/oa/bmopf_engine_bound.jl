# Is the IVRSDP safe bound a lower bound on what BMOPFTools' IVR engine finds?
# (docs/src/ivrsdp_method.md, Section 9.)
#
#   OA_EXACT_GROUNDS=0 [BENCH_*=...] julia --project=test/integration examples/oa/bmopf_engine_bound.jl MANIFEST OUTPUT.json [MAX_BUSES]
#
# Per case: the network is prepared as in run_oa_panel.jl (source cost 1 per
# phase, DER cost 0, reactive capability rule, BENCH_* stress knobs). Run with
# OA_EXACT_GROUNDS=0 so that neither model sees a modified network: stiff
# earthing shunts stay shunts. Then
#   - BMOPFTools' own OPF (build_opf_model, Ipopt with tol = constr_viol_tol =
#     1e-10), with its solution_check findings; its source import in W is the
#     engine's candidate objective (not verified feasible);
#   - FormulationLab's IVRNLP on the same network (same tolerance), as a cross-check;
#   - the IVRSDP safe bound (default options, oa_solver_options(:clarabel), LP
#     repair with Clarabel at threshold 2e-4).
# A valid lower bound must not exceed a feasible objective; a safe bound above
# the engine's objective would mean either an invalid bound or an infeasible
# engine candidate, and is recorded as such.
include(joinpath(@__DIR__,"run_oa_panel.jl"))

function bmopf_engine(net,sb)
    bt=@elapsed begin
        ctx=BMOPFTools.build_opf_model(net;optimizer=Ipopt.Optimizer,per_unit=true,s_base=sb)
        BMOPFTools.enforce_kcl!(ctx)
    end
    m=BMOPFTools.opf_model(ctx)
    for (k,v) in ("print_level"=>0,"tol"=>1e-10,"constr_viol_tol"=>1e-10,"bound_relax_factor"=>0.0,"max_iter"=>3000,"max_cpu_time"=>600.0)
        set_optimizer_attribute(m,k,v)
    end
    st=@elapsed optimize!(m)
    accepted=termination_status(m) in (MOI.LOCALLY_SOLVED,MOI.OPTIMAL)
    row=Dict{String,Any}("status"=>string(termination_status(m)),"build_seconds"=>bt,"solve_seconds"=>st,"variables"=>num_variables(m))
    if accepted
        r=BMOPFTools.extract_result(ctx)
        row["source_W"]=sum(sum(t["ps"] for t in values(s)) for s in values(r["voltage_source"]))
        row["max_model_residual"]=maximum(values(primal_feasibility_report(m));init=0.0)
        findings=BMOPFTools.Finding[];BMOPFTools.solution_check(net,r,findings)
        row["error_findings"]=[f.code for f in findings if string(f.severity) in ("ERROR","error","E")]
    end
    row
end

function engine_case(c,max_buses)
    row=Dict{String,Any}("name"=>c["name"])
    net,sb,changes,_=_oa_prepare(c["path"])
    row["buses"]=length(net["bus"]);row["changes"]=changes
    row["buses"]>max_buses && (row["skipped"]=true;return row)
    row["bmopftools"]=try bmopf_engine(deepcopy(net),sb) catch e;Dict("error"=>first(sprint(showerror,e),300)) end
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    r=FL.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);solver_options=_oa_nlp_options())
    row["ivrnlp"]=Dict("status"=>string(r.solve.termination_status),"objective_W"=>finite(r.objective))
    t=@elapsed p=safe_bound_portfolio(net,Clarabel.Optimizer;s_base=sb,objective=:source_import,methods=(:ivrsdp,),
        solver_options=oa_solver_options(:clarabel;time_limit=600.0),repair_optimizer=Clarabel.Optimizer)
    s=p.results[:ivrsdp]
    row["ivrsdp"]=Dict("safe_bound_W"=>finite(s.bound),"status"=>s.status,"error"=>s.error,"seconds"=>t)
    e=get(row["bmopftools"],"source_W",nothing)
    if e!==nothing && isfinite(s.bound)
        row["gap_to_engine_percent"]=100*(e-s.bound)/abs(e)
        row["bound_below_engine"]=s.bound<=e
    end
    row
end

if abspath(PROGRAM_FILE)==@__FILE__
    cases=oa_read_manifest(ARGS[1]);max_buses=length(ARGS)>=3 ? parse(Int,ARGS[3]) : 1000
    meta=Dict("exact_grounds"=>OA_EXACT_GROUNDS,"nlp_tol"=>OA_NLP_TOL,"bench_der_scale"=>get(ENV,"BENCH_DER_SCALE","1"),
        "bench_load_scale"=>get(ENV,"BENCH_LOAD_SCALE","1"),"bench_imax_scale"=>get(ENV,"BENCH_IMAX_SCALE","1"),
        "bench_q_pf"=>get(ENV,"BENCH_Q_PF","0.9"),
        "bmopftools_revision"=>readchomp(`git -C $(dirname(dirname(pathof(BMOPFTools)))) rev-parse HEAD`))
    rows=Any[]
    for c in cases
        row=try engine_case(c,max_buses) catch e;Dict{String,Any}("name"=>c["name"],"error"=>first(sprint(showerror,e),300)) end
        push!(rows,row)
        println(rpad(c["name"],40)," engine ",get(get(row,"bmopftools",Dict()),"source_W","-"),
            " IVRNLP ",get(get(row,"ivrnlp",Dict()),"objective_W","-")," safe ",get(get(row,"ivrsdp",Dict()),"safe_bound_W","-"),
            " gap% ",get(row,"gap_to_engine_percent","-")," below ",get(row,"bound_below_engine","-"));flush(stdout)
        open(io->JSON3.pretty(io,Dict("meta"=>meta,"cases"=>rows)),ARGS[2],"w")
    end
end
