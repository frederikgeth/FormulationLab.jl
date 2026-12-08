# Optional environment: julia --project=test/integration examples/benchmark_nlp_soc.jl MANIFEST OUTPUT
using FormulationLab, BMOPFTools, JuMP, Ipopt, Clarabel, JSON3, LinearAlgebra, SHA
include("benchmark_soc.jl")
BLAS.set_num_threads(1)
finite(x)=x isa AbstractFloat && !isfinite(x) ? nothing : x isa AbstractDict ? Dict(string(k)=>finite(v) for (k,v) in x) : x isa AbstractVector ? finite.(x) : x
panel_clean(x::AbstractDict)=Dict{String,Any}(string(k)=>panel_clean(v) for (k,v) in x if !startswith(string(k),"_"))
panel_clean(x::AbstractVector)=map(panel_clean,x)
panel_clean(x)=x
function prepare_case(path)
    net=endswith(lowercase(path),".json") ? BMOPFTools.parse_bmopf(path) : BMOPFTools.from_dss(path)
    provenance=get(net,"_meta",Dict());net=panel_clean(net)
    changes=String[];sources=Set(s["bus"] for s in values(net["voltage_source"]))
    for (id,g) in collect(get(net,"generator",Dict()))
        if g["bus"] in sources;delete!(net["generator"],id);push!(changes,"remove source generator $id");end
    end
    for s in values(net["voltage_source"]);s["cost"]=ones(length(s["terminal_map"]));pop!(s,"energy_cost_rate",nothing);end
    for g in values(get(net,"generator",Dict()));g["cost"]=zeros(length(g["p_max"]));pop!(g,"energy_cost_rate",nothing);end
    # Stress scenarios (all default 1 = off): BENCH_LOAD_SCALE scales load p_nom/q_nom,
    # BENCH_DER_SCALE scales generator p_min/p_max (before the Q rule below),
    # BENCH_IMAX_SCALE scales every line/linecode i_max (thermal derating).
    # Limitations of BENCH_DER_SCALE (kept as is so earlier stress results
    # reproduce): it scales only `generator` p_min/p_max, not s_max or explicit
    # q_min/q_max, and not `ibr` devices. The Q rule below then follows the
    # scaled p_max, and the returned s_base is derived from the scaled p_max.
    ls=parse(Float64,get(ENV,"BENCH_LOAD_SCALE","1"));ds=parse(Float64,get(ENV,"BENCH_DER_SCALE","1"))
    is=parse(Float64,get(ENV,"BENCH_IMAX_SCALE","1"))
    if ls!=1
        for d in values(get(net,"load",Dict())), k in ("p_nom","q_nom");haskey(d,k) && (d[k]=Float64.(d[k]).*ls);end
        push!(changes,"stress: loads x$ls")
    end
    if ds!=1
        for g in values(get(net,"generator",Dict())), k in ("p_min","p_max");haskey(g,k) && (g[k]=Float64.(g[k]).*ds);end
        push!(changes,"stress: DER generator p_min/p_max x$ds")
    end
    if is!=1
        for fam in ("line","linecode"), d in values(get(net,fam,Dict()));haskey(d,"i_max") && (d["i_max"]=Float64.(d["i_max"]).*is);end
        push!(changes,"stress: i_max x$is")
    end
    # Reactive capability: a generator without q_min/q_max/s_max has unbounded Q
    # (all 2064 ENWL reduced DERs). Apply BMOPFTools' augment_case rule
    # |q| ≤ p_max·tan(acos pf), EN 50549-1 pf = 0.9 (frederikgeth/BMOPFTools.jl#560).
    # BENCH_Q_PF=0 disables the rule (unlimited DER Q). Results committed under
    # examples/results/ before December 2026, and IVROA findings 1–29, used
    # unlimited Q: reproduce them with BENCH_Q_PF=0.
    pf=parse(Float64,get(ENV,"BENCH_Q_PF","0.9"))
    0<=pf<=1 || throw(ArgumentError("BENCH_Q_PF must lie in [0, 1] (0 disables the reactive limits), got $pf"))
    if pf>0
        t=tan(acos(pf));n=0
        for g in values(get(net,"generator",Dict()))
            (haskey(g,"q_min") || haskey(g,"q_max") || haskey(g,"s_max") || !haskey(g,"p_max")) && continue
            g["q_max"]=Float64.(g["p_max"]).*t;g["q_min"]=-g["q_max"];n+=1
        end
        n>0 && push!(changes,"reactive limits |q| <= p_max*tan(acos $pf) on $n generators (EN 50549-1, as BMOPFTools augment_case)")
    end
    for (family,table) in net
        table isa AbstractDict || continue
        for (id,d) in table
            d isa AbstractDict || continue
            if haskey(d,"control_profile");push!(changes,"omit control $family/$id");delete!(d,"control_profile");end
        end
    end
    pop!(net,"control_profile",nothing)
    for (kind,table) in get(net,"transformer",Dict()),(id,d) in table
        for w in (kind=="n_winding" ? d["windings"] : [d])
            for k in ("tap_min","tap_max","tap_ratio_min","tap_ratio_max")
                if haskey(w,k)
                    haskey(w,"tap") || haskey(w,"tap_ratio") || error("No fixed tap for $kind/$id")
                    delete!(w,k);push!(changes,"fixed tap: remove $kind/$id/$k")
                end
            end
        end
    end
    # s_base: a third of the larger of total load |S| and total generator p_max
    # (after BENCH_LOAD_SCALE / BENCH_DER_SCALE), at least 1000 VA.
    load=sum((sum(abs.(complex.(d["p_nom"],d["q_nom"]))) for d in values(get(net,"load",Dict())));init=0.)
    gen=sum((sum(abs.(d["p_max"])) for d in values(get(net,"generator",Dict())));init=0.)
    net,max(load,gen,3000.)/3,changes,provenance
end
function nlp_run(net,sb)
    bt=@elapsed begin
        ctx=BMOPFTools.build_opf_model(net;optimizer=Ipopt.Optimizer,per_unit=true,s_base=sb)
        BMOPFTools.enforce_kcl!(ctx)
    end
    m=BMOPFTools.opf_model(ctx)
    for (k,v) in ("print_level"=>0,"tol"=>1e-8,"constr_viol_tol"=>1e-8,"bound_relax_factor"=>0.,"max_iter"=>1500,"max_cpu_time"=>90.)
        set_optimizer_attribute(m,k,v)
    end
    st=@elapsed optimize!(m);et=@elapsed r=BMOPFTools.extract_result(ctx)
    findings=BMOPFTools.Finding[];check=BMOPFTools.solution_check(net,r,findings)
    accepted=termination_status(m) in (MOI.LOCALLY_SOLVED,MOI.OPTIMAL)
    imp=accepted ? sum(sum(t["ps"] for t in values(s)) for s in values(r["voltage_source"])) : nothing
    Dict("status"=>string(termination_status(m)),"primal_status"=>string(primal_status(m)),"build_seconds"=>bt,"solve_seconds"=>st,"extract_seconds"=>et,
        "source_W"=>imp,"variables"=>num_variables(m),"max_model_residual"=>has_values(m) ? maximum(values(primal_feasibility_report(m));init=0.) : nothing,
        "findings"=>[Dict("severity"=>string(f.severity),"code"=>f.code,"message"=>f.message) for f in findings],"solution_check"=>check)
end
function run_panel(manifest,output)
    cases=JSON3.read(read(manifest,String),Vector{Dict{String,Any}})
    data=Dict("julia"=>string(VERSION),"ipopt"=>string(pkgversion(Ipopt)),"clarabel"=>string(pkgversion(Clarabel)),
        "bmopftools_revision"=>readchomp(`git -C $(dirname(dirname(pathof(BMOPFTools)))) rev-parse HEAD`),
        "formulationlab_revision"=>readchomp(`git rev-parse HEAD`),"blas_threads"=>1,"time_limit_seconds"=>90,"cases"=>Any[])
    save()=open(io->JSON3.write(io,finite(data)),output,"w")
    # Warm up the actual build/solve paths on the smallest feeder.
    warm,sb,_,_=prepare_case(cases[1]["path"])
    nlp_run(warm,sb);benchmark_soc(warm;s_base=sb,variants=(:linear,:kim))
    for c in cases
        row=copy(c);push!(data["cases"],row);save()
        println("START ",c["name"]);flush(stdout)
        try
            row["sha256"]=bytes2hex(sha256(read(c["path"])))
            pt=@elapsed net,sb,changes,provenance=prepare_case(c["path"])
            row["parse_seconds"]=pt;row["changes"]=changes;row["parser_provenance"]=provenance;row["buses"]=length(net["bus"]);row["s_base_VA"]=sb
            row["normalized_sha256"]=bytes2hex(sha256(JSON3.write(net)))
            row["components"]=Dict(k=>length(get(net,k,Dict())) for k in ("bus","line","load","generator","transformer","switch","capacitor","ibr"))
            row["load_models"]=unique([get(d,"model","constant_power") for d in values(get(net,"load",Dict()))])
            save()
            try row["nlp"]=nlp_run(net,sb) catch e;row["nlp_error"]=sprint(showerror,e);end
            save();println("NLP ",get(get(row,"nlp",Dict()),"status",get(row,"nlp_error","?")));flush(stdout)
            row["soc"]=Any[]
            if length(net["bus"])>140
                row["soc_skipped"]="Use the externally bounded runner above 140 buses. This is an experiment budget, not a formulation applicability limit."
                save();continue
            end
            for variant in (:linear,:kim)
                try append!(row["soc"],benchmark_soc(net;s_base=sb,variants=(variant,)))
                catch e;push!(row["soc"],Dict("variant"=>string(variant),"error"=>sprint(showerror,e)));end
                save();println("SOC ",variant," ",get(last(row["soc"]),"termination",get(last(row["soc"]),"error","?")));flush(stdout)
            end
        catch e;row["input_error"]=sprint(showerror,e);save();println("INPUT ",row["input_error"]);end
        GC.gc();flush(stdout)
    end
end
abspath(PROGRAM_FILE)==(@__FILE__) && run_panel(ARGS[1],ARGS[2])
