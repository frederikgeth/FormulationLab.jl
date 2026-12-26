# IVROA ablation panel.
#
#   julia --project=test/integration examples/oa/run_oa_panel.jl MANIFEST OUTPUT.json [CONFIGS] [MAX_BUSES] [SOC]
#
# MANIFEST is a JSON list of {"name","path"} (e.g. examples/oa/manifest_enwl_small.json).
# Paths may contain ${BMOPF_DATA} (default ~/Documents/GitHub/BMOPFDraftData) and
# ${DTC_DATA} (default ~/Documents/GitHub/DistributionTestCases.jl/src/data), or any
# other ${VAR} set in the environment; they are expanded when the manifest is read.
# CONFIGS is a comma-separated list of names from oa_configs.jl (default
# OA_DEFAULT_PANEL, the ablation panel of findings 1–6; OA_CURRENT_DEFAULT names
# the current default configuration). MAX_BUSES skips larger cases (default
# 600; recorded as "skipped" in the output). SOC="soc" adds an IVRSOC/Clarabel baseline.
# The local IVRNLP solution (Ipopt, unverified) is the reference upper bound;
# gaps are (UB - LB)/|UB|. Results are checkpointed after every case.
# MosekTools is loaded only when a Mosek configuration (or repair) is requested.
include(joinpath(@__DIR__,"..","benchmark_nlp_soc.jl"))
include(joinpath(@__DIR__,"oa_configs.jl"))
const FL=FormulationLab

const OA_DATA_DEFAULTS=Dict("BMOPF_DATA"=>joinpath(homedir(),"Documents","GitHub","BMOPFDraftData"),
    "DTC_DATA"=>joinpath(homedir(),"Documents","GitHub","DistributionTestCases.jl","src","data"))
"Expand `\${VAR}` in a manifest path from ENV (BMOPF_DATA and DTC_DATA have defaults)."
oa_expand_path(p::AbstractString)=replace(p,r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}"=>m->begin
        k=m[3:end-1];v=get(ENV,k,get(OA_DATA_DEFAULTS,k,nothing))
        v===nothing && error("manifest path $p uses \${$k}, which is not set");v
    end)
"Read a manifest (JSON list of {name, path, ...}) with expanded paths."
function oa_read_manifest(manifest)
    cases=JSON3.read(read(manifest,String),Vector{Dict{String,Any}})
    for c in cases;c["path"]=oa_expand_path(c["path"]);end
    cases
end
oa_data_path(parts...)=joinpath(get(ENV,"BMOPF_DATA",OA_DATA_DEFAULTS["BMOPF_DATA"]),parts...)
oa_enwl_dir()=get(ENV,"ENWL_DIR",oa_data_path("benchmarks","ENWLbenchmark","reduced"))

# Mosek is optional. Call `oa_require_mosek()` at top level (not inside a function
# that then uses Mosek: the new methods are only visible to later top-level calls).
oa_mosek_loaded()=isdefined(Main,:MosekTools)
function oa_require_mosek()
    oa_mosek_loaded() && return true
    try
        Core.eval(Main,:(using MosekTools));true
    catch e
        error("this run needs Mosek (a /mosek configuration or Mosek repair), but MosekTools could not be loaded: "*sprint(showerror,e))
    end
end
function _oa_mosek_optimizer()
    oa_mosek_loaded() || error("Mosek requested but MosekTools is not loaded; call oa_require_mosek() at top level first")
    getglobal(Main,:MosekTools).Optimizer
end
"Does running `configs` need Mosek (Mosek solver, or LP dual repair of a Mosek configuration)?"
oa_needs_mosek(configs)=any(OA_CONFIGS[n].solver==:mosek for n in configs)

const OA_TIME_LIMIT=parse(Float64,get(ENV,"OA_TIME_LIMIT","120"))
# Upper bounds from Ipopt with tight tolerances (finding 40): default tolerances
# left objectives optimistic by up to ~1e-5 relative, so safe bounds could
# appear above them. OA_NLP_TOL=default restores Ipopt's defaults.
const OA_NLP_TOL=get(ENV,"OA_NLP_TOL","1e-10")
_oa_nlp_options()=OA_NLP_TOL=="default" ? ivr_ipopt_options(max_cpu_time=OA_TIME_LIMIT) :
    merge(ivr_ipopt_options(max_cpu_time=OA_TIME_LIMIT),(tol=parse(Float64,OA_NLP_TOL),constr_viol_tol=parse(Float64,OA_NLP_TOL),
        bound_relax_factor=0.0))  # Ipopt's default relaxes the limits by 1e-8: enough for tiny negative gaps
_oa_optimizer(s)=s in (:clarabel,:clarabel_reg) ? Clarabel.Optimizer : s==:mosek ? _oa_mosek_optimizer() : Ipopt.Optimizer
# Mosek solve form tried first (the other is the fallback). Form 1 (primal)
# was the default until 2026-12-06: before `rlt_basis=:combine`, the dual
# form stalled on near-dependent network RLT rows. With re-based rows form 2
# is better on every panel feeder and 2-6x faster (docs/src/oa.md, finding 22).
const OA_MOSEK_FORM=parse(Int,get(ENV,"OA_MOSEK_FORM","2"))
_oa_solver_options(s)=s==:clarabel ? (verbose=false,time_limit=OA_TIME_LIMIT) :
    # Tighter regularisation and iterative refinement: far more consistent duals (finding 28).
    s==:clarabel_reg ? (verbose=false,time_limit=OA_TIME_LIMIT,static_regularization_constant=1e-7,
        iterative_refinement_reltol=1e-14,iterative_refinement_max_iter=50,equilibrate_max_iter=50) :
    s==:mosek ? (QUIET=true,MSK_DPAR_OPTIMIZER_MAX_TIME=OA_TIME_LIMIT,MSK_IPAR_NUM_THREADS=1,MSK_IPAR_INTPNT_SOLVE_FORM=OA_MOSEK_FORM) :
    ivr_ipopt_options(max_cpu_time=OA_TIME_LIMIT,max_iter=3000)
_oa_obbt_options(s)=s==:clarabel ? (verbose=false,time_limit=30.0) : s==:clarabel_reg ? oa_solver_options(:clarabel;time_limit=30.0) :
    s==:mosek ? (QUIET=true,MSK_IPAR_NUM_THREADS=1,MSK_IPAR_INTPNT_SOLVE_FORM=parse(Int,get(ENV,"OA_OBBT_FORM",string(OA_MOSEK_FORM)))) : ivr_ipopt_options(max_cpu_time=30.0)
# Besides the safe bound (`safe_bound_W`, valid for any solver status), a
# numerical bound is reported from the conic dual objective when the solver
# stopped near-optimal; only OPTIMAL (conic) / LOCALLY_SOLVED (NLP estimate) are "clean".
const OA_NEAR=("OPTIMAL","ALMOST_OPTIMAL","SLOW_PROGRESS","LOCALLY_SOLVED","ALMOST_LOCALLY_SOLVED")

# Exact grounding of near-ideal earthing shunts (OA_EXACT_GROUNDS=0 disables).
# The exact reference and every relaxation are built from the same network.
const OA_EXACT_GROUNDS=get(ENV,"OA_EXACT_GROUNDS","1")=="1"
# LP dual repair before the safe bound. OA_REPAIR=1: always; OA_REPAIR=auto
# (default): only when the safe bound trails the dual objective by more
# than 0.02% of it, with a 60 s LP limit (docs/src/oa.md, findings 12, 22, 24);
# OA_REPAIR=0: never.
const OA_REPAIR=get(ENV,"OA_REPAIR","auto")
# Repair uses Mosek as the LP solver, so only Mosek configurations get it (portability runs stay Mosek-free).
_oa_repair(s)=OA_REPAIR=="0" || s!=:mosek ? (;) : (repair_optimizer=_oa_mosek_optimizer(),
    repair_solver_options=(QUIET=true,MSK_IPAR_NUM_THREADS=1,MSK_DPAR_OPTIMIZER_MAX_TIME=OA_REPAIR=="1" ? OA_TIME_LIMIT : 60.0),
    repair_threshold=OA_REPAIR=="1" ? 0.0 : 2e-4)
function _oa_prepare(path)
    net,sb,changes,prov=prepare_case(path)
    if OA_EXACT_GROUNDS
        net,rep=oa_exact_grounds(net)
        for r in rep;push!(changes,"exact ground: shunt $(r.shunt) at $(r.bus)/$(r.terminal) ($(r.admittance_S) S)");end
    end
    net,sb,changes,prov
end

function oa_case(net,sb,configs;soc=false,containment_limit=20_000)
    row=Dict{String,Any}()
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    scale=FL._ivrn_objective_scale(ivr)
    t=@elapsed ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr)
    r=FL.solve_ivr_nlp_opf(ex;solver_options=_oa_nlp_options())
    row["nlp"]=Dict("status"=>r.solve.termination_status,"objective_W"=>finite(r.objective),"build_seconds"=>t,
        "variables"=>num_variables(ex.model),"optimal"=>r.solve.optimal)
    ub=r.solve.optimal ? r.objective : NaN
    point=r.solve.optimal && num_variables(ex.model)<=containment_limit ? oa_point(ex.model) : nothing
    # Containment of the local optimum is checked only when the NLP solved and is small enough.
    row["containment_checked"]=point!==nothing
    row["oa"]=Dict{String,Any}()
    for name in configs
        c=OA_CONFIGS[name];entry=Dict{String,Any}("config"=>name)
        row["oa"][name]=entry
        try
            extra=Dict{Symbol,Any}(pairs(c.extra))
            if get(extra,:obbt_cutoff,nothing)==:nlp
                isfinite(ub) || error("no NLP cutoff available")
                extra[:obbt_cutoff]=ub/scale+1e-6*abs(ub/scale)
            end
            :obbt in c.bounds && (extra[:obbt_solver_options]=_oa_obbt_options(c.solver))
            get(extra,:obbt_rank,:width)==:dual && (extra[:obbt_rank_solver_options]=_oa_solver_options(c.solver))
            o=OAOptions(;ivr,families=c.families,bounds=c.bounds,extra...)
            bt=@elapsed b=build_ivr_oa_opf(net,_oa_optimizer(c.solver);options=o)
            entry["build_seconds"]=bt
            for k in (:timings,:families,:lifting,:lifted_products,:variables,:constraints,:channels,:bound_summary,:conic)
                v=b.diagnostics[k];entry[string(k)]=v isa NamedTuple ? Dict(string(a)=>finite(x) for (a,x) in pairs(v)) : v
            end
            ob=filter(x->x.stage==:obbt,b.bounds.log)
            isempty(ob) || (entry["obbt"]=[Dict(string(k)=>v for (k,v) in pairs(x)) for x in ob])
            rk=filter(x->x.stage==:rank,b.bounds.log)
            isempty(rk) || (entry["rank"]=[Dict("bound_W"=>finite(x.bound*scale),"seconds"=>x.seconds,"status"=>x.status,"owners"=>x.owners) for x in rk])
            if point!==nothing
                rep=oa_containment_report(b,point;atol=1e-6)
                entry["containment_violations"]=length(rep)
                isempty(rep) || (entry["containment_example"]=string(first(rep)))
            end
            res=solve_ivr_oa_opf(b;solver_options=_oa_solver_options(c.solver),
                fallback_solver_options=c.solver==:mosek ? (MSK_IPAR_INTPNT_SOLVE_FORM=3-OA_MOSEK_FORM,) : nothing,_oa_repair(c.solver)...)
            entry["attempts"]=[Dict("status"=>a.status,"seconds"=>a.seconds,"safe_bound_W"=>finite(something(a.safe_bound,NaN)),
                "solver_safe_bound_W"=>finite(something(a.solver_safe_bound,NaN)),"relative_gap"=>finite(a.relative_gap)) for a in res.diagnostics[:attempts]]
            entry["status"]=res.solve.termination_status
            entry["objective_W"]=finite(res.objective)
            entry["dual_objective_W"]=finite(something(res.diagnostics[:dual_objective],NaN))
            entry["solve_seconds"]=res.diagnostics[:solve_seconds]
            entry["raw_objective_W"]=finite(something(res.diagnostics[:raw_objective],NaN))
            sb_=res.diagnostics[:safe_bound]
            if sb_!==nothing
                entry["safe_bound_W"]=finite(sb_.bound);entry["safe_unboxed"]=sb_.unboxed
                entry["safe_gap_percent"]=finite(100*(ub-sb_.bound)/abs(ub))
                entry["solver_safe_gap_percent"]=finite(100*(ub-sb_.solver_bound)/abs(ub))
                entry["safe_repaired"]=sb_.repaired;entry["repair_seconds"]=sb_.repair_seconds
            end
            entry["gap_percent"]=finite(100*(ub-res.objective)/abs(ub))
            # Near-optimal bound: conic dual objective if available, else the raw primal objective.
            dual=something(res.diagnostics[:dual_objective],NaN);raw=something(res.diagnostics[:raw_objective],NaN)
            bound=c.solver==:ipopt ? raw : dual
            if entry["status"] in OA_NEAR && isfinite(bound)
                entry["bound_W"]=bound;entry["bound_gap_percent"]=finite(100*(ub-bound)/abs(ub))
                entry["clean"]=entry["status"] in ("OPTIMAL","LOCALLY_SOLVED")
            end
        catch e
            entry["error"]=sprint(showerror,e)[1:min(end,600)]
        end
        println("  ",rpad(name,26)," ",get(entry,"status",get(entry,"error","?"))[1:min(end,60)],
            " gap%=",get(entry,"bound_gap_percent","—")," safe%=",get(entry,"safe_gap_percent","—"),
            " unrepaired%=",get(entry,"solver_safe_gap_percent","—")," build=",round(get(entry,"build_seconds",NaN);digits=2),
            " solve=",round(get(entry,"solve_seconds",NaN);digits=3));flush(stdout)
        GC.gc()
    end
    if soc
        try
            bt=@elapsed b=build_opf(net,IVRSOC(s_base=sb,objective=:source_import))
            set_time_limit_sec(b.model,OA_TIME_LIMIT)
            st=@elapsed s=solve_soc_opf(b;solver_options=(verbose=false,))
            row["soc"]=Dict("status"=>s.solve.termination_status,"objective_W"=>finite(s.objective),
                "build_seconds"=>bt,"solve_seconds"=>st,"gap_percent"=>finite(100*(ub-s.objective)/abs(ub)))
        catch e
            row["soc"]=Dict("error"=>sprint(showerror,e)[1:min(end,600)])
        end
        println("  ",rpad("IVRSOC/clarabel",24)," ",get(row["soc"],"status","error")," gap%=",get(row["soc"],"gap_percent","—"))
    end
    row
end

function run_oa_panel(manifest,output;configs=OA_DEFAULT_PANEL,max_buses=600,soc=false)
    oa_needs_mosek(configs) && !oa_mosek_loaded() && error("configs need Mosek: call oa_require_mosek() at top level before run_oa_panel")
    cases=oa_read_manifest(manifest)
    data=Dict("julia"=>string(VERSION),"ipopt"=>string(pkgversion(Ipopt)),"clarabel"=>string(pkgversion(Clarabel)),
        "formulationlab_revision"=>readchomp(`git rev-parse HEAD`),"time_limit_seconds"=>OA_TIME_LIMIT,"max_buses"=>max_buses,
        "exact_grounds"=>OA_EXACT_GROUNDS,"nlp_tol"=>OA_NLP_TOL,"bench_q_pf"=>get(ENV,"BENCH_Q_PF","0.9"),"bench_load_scale"=>get(ENV,"BENCH_LOAD_SCALE","1"),"bench_der_scale"=>get(ENV,"BENCH_DER_SCALE","1"),"bench_imax_scale"=>get(ENV,"BENCH_IMAX_SCALE","1"),"dual_repair"=>OA_REPAIR,"mosek_form"=>OA_MOSEK_FORM,
        "configs"=>Dict(n=>Dict("families"=>OA_CONFIGS[n].families,"bounds"=>OA_CONFIGS[n].bounds,
            "solver"=>OA_CONFIGS[n].solver,"extra"=>Dict(string(k)=>string(v) for (k,v) in pairs(OA_CONFIGS[n].extra))) for n in configs),
        "cases"=>Any[])
    save()=open(io->JSON3.write(io,finite(data)),output,"w")
    # Warm up compilation on the first case (list the smallest first), so the
    # timings of the first reported case exclude compilation.
    try
        warm,sb,_,_=_oa_prepare(first(cases)["path"]);oa_case(warm,sb,configs)
    catch e
        @warn "warm-up failed; the first case's times include compilation" exception=e
    end
    for c in cases
        net,sb,changes,_=try _oa_prepare(c["path"]) catch e
            push!(data["cases"],merge(c,Dict("input_error"=>sprint(showerror,e)[1:min(end,300)])));save();continue
        end
        if length(net["bus"])>max_buses
            push!(data["cases"],merge(c,Dict{String,Any}("buses"=>length(net["bus"]),"skipped"=>"more than max_buses=$max_buses buses")))
            save();continue
        end
        println("CASE ",c["name"]," buses=",length(net["bus"]));flush(stdout)
        row=merge(copy(c),Dict{String,Any}("buses"=>length(net["bus"]),"s_base_VA"=>sb,"changes"=>changes))
        push!(data["cases"],row)
        try merge!(row,oa_case(net,sb,configs;soc)) catch e;row["error"]=sprint(showerror,e)[1:min(end,600)] end
        save()
    end
    data
end

if abspath(PROGRAM_FILE)==(@__FILE__)
    configs=length(ARGS)>=3 && !isempty(ARGS[3]) ? String.(split(ARGS[3],",")) : OA_DEFAULT_PANEL
    max_buses=length(ARGS)>=4 ? parse(Int,ARGS[4]) : 600
    soc=length(ARGS)>=5 && ARGS[5]=="soc"
    oa_needs_mosek(configs) && oa_require_mosek()
    # invokelatest: MosekTools may have been loaded inside this same top-level block.
    Base.invokelatest(run_oa_panel,ARGS[1],ARGS[2];configs,max_buses,soc)
end
