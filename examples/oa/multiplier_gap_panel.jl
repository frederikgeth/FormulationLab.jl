# Multiplier lower bound on the cases of a manifest, for comparison with the
# IVRSDP safe bound (docs/src/ivrsdp_method.md).
#
#   julia --project=test/integration examples/oa/multiplier_gap_panel.jl MANIFEST OUTPUT.json [MAX_BUSES]
#
# One local IVRNLP solve per case (Ipopt, tolerance 1e-10; not verified), then
# `nlp_multiplier_lower_bound` (error terms partly estimated, not verified).
# The gap is (objective - bound)/|objective| in percent. Scenario knobs as in
# run_oa_panel.jl.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
if abspath(PROGRAM_FILE)==@__FILE__
    cases=oa_read_manifest(ARGS[1]);max_buses=length(ARGS)>=3 ? parse(Int,ARGS[3]) : 1000;rows=Any[]
    for c in cases
        row=Dict{String,Any}("name"=>c["name"])
        try
            net,sb,_,_=_oa_prepare(c["path"]);row["buses"]=length(net["bus"])
            if row["buses"]<=max_buses
                ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
                ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr)
                r=FL.solve_ivr_nlp_opf(ex;solver_options=_oa_nlp_options())
                row["optimal"]=r.solve.optimal;row["objective_W"]=finite(r.objective)
                if r.solve.optimal
                    t=@elapsed m=nlp_multiplier_lower_bound(ex)
                    row["multiplier_bound_W"]=finite(m.lower_bound);row["multiplier_gap_percent"]=finite(m.gap_percent);row["seconds"]=t
                end
            end
        catch e
            row["error"]=first(sprint(showerror,e),300)
        end
        println(rpad(c["name"],40)," multiplier gap % ",get(row,"multiplier_gap_percent","-"));flush(stdout)
        push!(rows,row);open(io->JSON3.pretty(io,Dict("cases"=>rows)),ARGS[2],"w")
    end
end
