# Does any existing IVRSDP option close the remaining gap? (docs/src/ivrsdp_method.md, Section 12.)
#
#   [BENCH_DER_SCALE=2] julia --project=test/integration examples/oa/ivrsdp_option_sweep.jl CASE REFERENCE.json OUTPUT.jsonl [VARIANTS]
#
# Builds and solves IVRSDP on one reduced ENWL feeder (prepared as in
# run_sdp_panel.jl, pf 0.9 DER limits, BENCH_* stress knobs) under several
# option variants and appends one JSON line per variant. Gaps are measured
# against the local IVRNLP objective recorded for the same case and scenario in
# REFERENCE.json (an output of run_sdp_panel.jl), so the NLP is not resolved.
# Safe bounds use Clarabel LP dual repair, as in the panel. Solver: Clarabel with
# oa_solver_options(:clarabel) and a 600 s limit. The smallest feeder is solved
# once first so that times exclude compilation.
include(joinpath(@__DIR__,"run_oa_panel.jl"))

const SWEEP_VARIANTS=Dict(
    "default"=>(;),
    "cap16"=>(clique_size=16,),
    "cap24"=>(clique_size=24,),
    "merge_cost"=>(clique_merge=:cost,),
    "minfill"=>(chordal_ordering=:minimum_fill,),
    "minfill_cost"=>(chordal_ordering=:minimum_fill,clique_merge=:cost),
    "cap48"=>(clique_size=48,),
    "lines"=>(lnc=:lines,),
    "minfill_cost_lines"=>(chordal_ordering=:minimum_fill,clique_merge=:cost,lnc=:lines),
)
# consistency=:shared is left out: it assembles one m-by-m reduced matrix entry
# by entry, which does not finish on these feeders. :local is what :auto picks
# for every feeder here (more than 32 reduced coordinates).
const SWEEP_ORDER=["default","cap16","cap24","cap48","merge_cost","minfill","minfill_cost","lines","minfill_cost_lines"]

function sweep_variant(net,sb,variant;time_limit=600.0)
    row=Dict{String,Any}("variant"=>variant)
    opts=SDPOptions(;s_base=sb,objective=:source_import,SWEEP_VARIANTS[variant]...)
    bt=@elapsed b=build_sdp_opf(net,Clarabel.Optimizer;options=opts)
    d=b.numerical_diagnostics
    orders=get(d,:clique_orders,Int[])
    row["consistency"]=string(get(d,:consistency,""));row["cliques"]=length(something(orders,Int[]))
    row["max_clique"]=maximum(something(orders,Int[]);init=0)
    row["variables"]=JuMP.num_variables(b.model)
    FL._set_solver_options!(b.model,oa_solver_options(:clarabel;time_limit))
    st=@elapsed JuMP.optimize!(b.model)
    row["build_seconds"]=bt;row["solve_seconds"]=st
    row["status"]=string(JuMP.termination_status(b.model))
    row["iterations"]=try JuMP.barrier_iterations(b.model) catch;nothing end
    row["dual_objective_W"]=finite(try JuMP.dual_objective_value(b.model)*b.objective_scale catch;NaN end)
    row["primal_objective_W"]=finite(try JuMP.objective_value(b.model)*b.objective_scale catch;NaN end)
    s=try oa_model_safe_bound(b.model;scale=b.objective_scale,repair_optimizer=Clarabel.Optimizer,
            repair_solver_options=(verbose=false,),repair_threshold=2e-4)
        catch;(bound=NaN,unboxed=-1,repaired=false,repair_seconds=0.0) end
    row["safe_bound_W"]=finite(s.bound);row["safe_unboxed"]=s.unboxed
    row["safe_repaired"]=s.repaired;row["repair_seconds"]=s.repair_seconds
    row
end

if abspath(PROGRAM_FILE)==@__FILE__
    case,reference,out=ARGS[1:3]
    variants=length(ARGS)>=4 ? split(ARGS[4],",") : SWEEP_ORDER
    ref=JSON3.read(read(reference,String))
    hit=[c for c in ref["cases"] if startswith(String(c["name"]),case*".")]
    ub=isempty(hit) || !get(hit[1]["nlp"],"optimal",false) ? NaN : Float64(hit[1]["nlp"]["objective_W"])
    let (w,wsb,_,_)=_oa_prepare(joinpath(oa_enwl_dir(),"network_23_Feeder_3.json"))
        for v in ["default","minfill_cost_lines"];try sweep_variant(w,wsb,v) catch e;@warn "warm-up failed" v e end;end
    end
    net,sb,_,_=_oa_prepare(joinpath(oa_enwl_dir(),case*".json"))
    for v in variants
        row=Dict{String,Any}("case"=>case,"der_scale"=>get(ENV,"BENCH_DER_SCALE","1"),"nlp_objective_W"=>finite(ub))
        try
            merge!(row,sweep_variant(net,sb,String(v)))
            for (k,f) in (("dual","dual_objective_W"),("safe_bound","safe_bound_W"),("primal","primal_objective_W"))
                x=row[f]
                row[k*"_gap_percent"]=x===nothing ? nothing : finite(100*(ub-x)/abs(ub))
            end
        catch e
            row["variant"]=v;row["error"]=first(sprint(showerror,e),300)
        end
        open(io->(JSON3.write(io,finite(row));println(io)),out,"a")
        println(rpad(case,22),rpad(v,13),rpad(get(row,"status",get(row,"error","")),16),
            " dual gap% ",get(row,"dual_gap_percent","-")," safe gap% ",get(row,"safe_bound_gap_percent","-"),
            " t=",round(get(row,"build_seconds",0)+get(row,"solve_seconds",0);digits=1));flush(stdout)
    end
end
