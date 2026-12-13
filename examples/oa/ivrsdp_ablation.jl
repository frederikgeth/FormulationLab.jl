# Where does the size of the IVRSDP conic program go? (docs/src/ivrsdp_method.md, Section 5.)
#
#   julia --project=test/integration examples/oa/ivrsdp_ablation.jl CASE RUNG OUTPUT.jsonl
#
# One process per (CASE, RUNG), so that Sys.maxrss() is that run's peak memory.
# CASE is a reduced ENWL feeder name (looked up in ENWL_DIR); the network is
# prepared as in run_oa_panel.jl, base scenario unless BENCH_* are set. RUNG:
#
#   dense            eliminate the circuit laws, lift the reduced state in one
#                    PSD block of order k (`decomposition=:dense`);
#   dense_size       the dense rung, built and measured but not solved (on
#                    larger feeders one solve takes hours);
#   chordal_nosplit  chordal decomposition with local elimination, without
#                    splitting high-degree Kirchhoff rows;
#   default          the default (chordal, local elimination, split above 6);
#   branch_flow      BranchFlowSDP (per-line voltage/current blocks with matrix
#                    KCL), on the same network with the source extended to the
#                    grounded neutral of its bus (zero phasor), which that
#                    formulation requires.
#
# The full lift of the physical state (one PSD block of order n with the
# circuit laws as rows) is reported by its size only, from the default build:
# it is not solved. Rungs dense, chordal_nosplit and default have the same
# optimal value in exact arithmetic (Propositions 1 to 3 of the tech note), so
# differences between them are differences of cost and numerics. BranchFlowSDP
# is a different relaxation. Solver: Clarabel with oa_solver_options(:clarabel)
# and a 900 s limit. Clarabel checks its time limit between iterations, so a
# dense solve can run well past it. Each process first builds and solves the smallest feeder
# (network_23_Feeder_3) so that the timed run excludes compilation.
include(joinpath(@__DIR__,"run_oa_panel.jl"))

function psd_sides(m)
    o=Int[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        S<:Union{JuMP.MOI.PositiveSemidefiniteConeTriangle,JuMP.MOI.HermitianPositiveSemidefiniteConeTriangle} || continue
        for c in JuMP.all_constraints(m,F,S);push!(o,JuMP.MOI.get(m,JuMP.MOI.ConstraintSet(),c).side_dimension);end
    end
    o
end
equality_rows(m)=sum(JuMP.num_constraints(m,F,S) for (F,S) in JuMP.list_of_constraint_types(m) if S<:JuMP.MOI.EqualTo;init=0)

function extend_source!(net)
    for s in values(net["voltage_source"])
        b=net["bus"][s["bus"]]
        for t in b["terminal_names"]
            t in s["terminal_map"] && continue
            t in get(b,"perfectly_grounded_terminals",String[]) || error("source bus terminal $t is not grounded")
            push!(s["terminal_map"],t);push!(s["v_magnitude"],0.0);push!(s["v_angle"],0.0)
            haskey(s,"cost") && push!(s["cost"],0.0)
        end
    end
    net
end

function sdp_options(rung,sb)
    rung in ("dense","dense_size") ? SDPOptions(s_base=sb,objective=:source_import,decomposition=:dense) :
    rung=="chordal_nosplit" ? SDPOptions(s_base=sb,objective=:source_import,kcl_split_size=10^9) :
    rung=="default" ? SDPOptions(s_base=sb,objective=:source_import) : error("unknown rung $rung")
end

function run_rung(path,rung;time_limit=900.0)
    net,sb,_,_=_oa_prepare(path)
    row=Dict{String,Any}("rung"=>rung,"buses"=>length(net["bus"]))
    opts=oa_solver_options(:clarabel;time_limit)
    if rung=="branch_flow"
        extend_source!(net)
        bt=@elapsed b=build_opf(net,BranchFlowSDP(s_base=sb,objective=:source_import);optimizer=Clarabel.Optimizer)
        m=b.model
        FL._set_solver_options!(m,opts)
        st=@elapsed JuMP.optimize!(m)
        scale=b.objective_scale
    else
        bt=@elapsed b=build_sdp_opf(net,Clarabel.Optimizer;options=sdp_options(rung,sb))
        m=b.model;d=b.numerical_diagnostics
        row["n"]=d[:state_dimension];row["k"]=get(d,:reduced_dimension,nothing)
        row["decomposition"]=string(get(d,:decomposition,""))
        row["clique_orders"]=get(d,:clique_orders,nothing)
        if rung=="dense_size"
            sides=psd_sides(m)
            row["psd_blocks"]=length(sides);row["psd_sides"]=sides;row["max_side"]=maximum(sides;init=0)
            row["sum_side_cubed"]=sum(Float64.(sides).^3;init=0.0);row["variables"]=JuMP.num_variables(m)
            row["equality_rows"]=equality_rows(m);row["build_seconds"]=bt;row["status"]="NOT_SOLVED"
            return row
        end
        FL._set_solver_options!(m,opts)
        st=@elapsed JuMP.optimize!(m)
        scale=b.objective_scale
        s=try oa_model_safe_bound(m;scale) catch;(bound=NaN,) end
        row["safe_bound_W"]=finite(s.bound)
    end
    sides=psd_sides(m)
    row["psd_blocks"]=length(sides);row["psd_sides"]=sides
    row["max_side"]=maximum(sides;init=0);row["sum_side_cubed"]=sum(Float64.(sides).^3;init=0.0)
    row["variables"]=JuMP.num_variables(m);row["equality_rows"]=equality_rows(m)
    row["build_seconds"]=bt;row["solve_seconds"]=st
    row["status"]=string(JuMP.termination_status(m))
    row["iterations"]=try JuMP.barrier_iterations(m) catch;nothing end
    row["dual_objective_W"]=finite(try JuMP.dual_objective_value(m)*scale catch;NaN end)
    row["primal_objective_W"]=finite(try JuMP.objective_value(m)*scale catch;NaN end)
    row
end

if abspath(PROGRAM_FILE)==@__FILE__
    case,rung,out=ARGS
    try run_rung(joinpath(oa_enwl_dir(),"network_23_Feeder_3.json"),rung=="dense_size" ? "dense" : rung) catch e;@warn "warm-up failed" e end
    row=Dict{String,Any}("case"=>case,"rung"=>rung)
    try
        merge!(row,run_rung(joinpath(oa_enwl_dir(),case*".json"),rung))
    catch e
        row["error"]=first(sprint(showerror,e),300)
    end
    row["peak_rss_MiB"]=Sys.maxrss()/2^20
    open(io->(JSON3.write(io,finite(row));println(io)),out,"a")
    println(case," ",rung," ",get(row,"status",get(row,"error",""))," build ",get(row,"build_seconds","-")," solve ",get(row,"solve_seconds","-"),
        " peak MiB ",round(row["peak_rss_MiB"])," dual W ",get(row,"dual_objective_W","-"))
end
