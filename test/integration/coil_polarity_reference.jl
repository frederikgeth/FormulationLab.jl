# Optional live reference: two-terminal transformer coils oriented by terminal
# order (BMOPFTools 682248582, e36e39dea). BMOPFTools is not a runtime dependency.
using Test,FormulationLab,JuMP,Ipopt,JSON3,SHA
import BMOPFTools
include("../sdp_transformer_fixtures.jl")
include("../ivr_nwinding_limit_fixtures.jl")
const SETTINGS=(print_level=0,tol=1e-10,constr_viol_tol=1e-10,acceptable_iter=0,bound_relax_factor=0.)
rows=Any[]

reference(net,sb)=BMOPFTools.solve_opf(net;optimizer=Ipopt.Optimizer,per_unit=true,s_base=sb,
    solver_options=Tuple(string(k)=>v for (k,v) in pairs(SETTINGS)))
function ours(net,sb)
    b=build_opf(net,IVRNLP(;s_base=sb,objective_scale=1.,transformer_nameplate=:bmopftools);optimizer=Ipopt.Optimizer)
    r=solve_ivr_nlp_opf(b;solver_options=SETTINGS)
    b,r,result_dict(b,r)
end
# Bus voltages in SI from both result dictionaries; the terminal set must agree.
function compare_buses(d,ref)
    worst=0.
    for (bus,terms) in ref["bus"],(t,x) in terms
        x isa AbstractDict && haskey(x,"vr") || continue
        y=d["bus"][bus][t]
        worst=max(worst,abs(complex(y["vr"],y["vi"])-complex(x["vr"],x["vi"])))
    end
    worst
end
function compare_transformer(d,ref,id)
    worst=0.
    for (side,channels) in ref["transformer"][id],(channel,theirs) in channels
        theirs isa AbstractDict || continue
        mine=d["transformer"][id][side][channel]
        @test Set(keys(mine))==Set(keys(theirs))
        for k in keys(theirs)
            k=="ca" && max(mine["cm"],theirs["cm"])<1e-6 && continue
            worst=max(worst,abs(mine[k]-theirs[k])/max(1,abs(theirs[k])))
        end
    end
    worst
end

@testset "Live BMOPFTools single_phase reversed coil and return-terminal ground" begin
    # Only finite grounding is compared: BMOPFTools reads r = x = 0 as no
    # branch, while FormulationLab reads an explicit zero as a solid ground.
    for reversed in (false,true),ground in (:none,:resistive,:reactive),sb in (1e3,1e5)
        net=_sdp_tx_case("single_phase")
        tx=net["transformer"]["single_phase"]["tx"];tx["tap_ratio"]=pop!(tx,"tap")
        reversed && (tx["terminal_map_to"]=["n","p"])
        if ground!=:none
            net["bus"]["t"]["perfectly_grounded_terminals"]=String[]
            tx["r_neutral_to"]=ground==:resistive ? 0.5 : 0.05;tx["x_neutral_to"]=ground==:resistive ? 0.2 : 1.5
            # A second earth path makes the earth branch carry current.
            net["shunt"]=Dict("leak"=>Dict("bus"=>"t","terminal_map"=>["n"],"G_1_1"=>0.2,"B_1_1"=>0.))
        end
        net["load"]=Dict("d"=>Dict("bus"=>"t","terminal_map"=>["p","n"],"configuration"=>"SINGLE_PHASE","p_nom"=>[200.],"q_nom"=>[50.]))
        net["generator"]=Dict("g"=>Dict("bus"=>"t","terminal_map"=>["p","n"],"configuration"=>"SINGLE_PHASE",
            "p_min"=>[0.],"p_max"=>[300.],"q_min"=>[0.],"q_max"=>[0.],"s_max"=>[300.],"cost"=>[1.]))
        ref=reference(net,sb);@test ref["feasible"]
        b,r,d=ours(net,sb)
        @test r.solve.optimal && physical_residuals(net,r).passed
        @test r.objective≈ref["objective"] atol=1e-6
        dv=compare_buses(d,ref);dt=compare_transformer(d,ref,"tx")
        @test dv<1e-5
        @test dt<1e-5
        # The secondary coil voltage is V_first - V_second = 115 V either way.
        @test real(d["bus"]["t"]["p"]["vr"]-d["bus"]["t"]["n"]["vr"])≈(reversed ? -1 : 1)*115 rtol=1e-3
        push!(rows,(;case="single_phase",reversed,ground,s_base=sb,objective=r.objective,reference_objective=ref["objective"],
            max_voltage_difference_V=dv,max_transformer_relative_difference=dt))
    end
end

@testset "Live BMOPFTools n_winding reversed two-terminal WYE coil" begin
    for reversed in (false,true),bounded in (false,true),sb in (1e3,1e5)
        net,_=_nwinding_limit_case(;phases=1,rating=bounded ? 100. : nothing)
        reversed && (net["transformer"]["n_winding"]["tx"]["windings"][2]["terminal_map"]=["n","a"])
        ref=reference(net,sb);@test ref["feasible"]
        b,r,d=ours(net,sb)
        @test r.solve.optimal && physical_residuals(net,r).passed
        @test r.objective≈ref["objective"] atol=1e-6
        dv=compare_buses(d,ref);dt=compare_transformer(d,ref,"tx")
        @test dv<1e-5
        @test dt<1e-5
        @test d["bus"]["b2"]["a"]["vr"]≈(reversed ? -115. : 115.) rtol=1e-6
        push!(rows,(;case="n_winding",reversed,bounded,s_base=sb,objective=r.objective,reference_objective=ref["objective"],
            max_voltage_difference_V=dv,max_transformer_relative_difference=dt))
    end
end

@testset "Both refuse a reversed single-phase regulator coil" begin
    for side in ("from","to")
        net=_sdp_tx_case("single_phase_autotransformer";tap=1.04)
        _sdp_zload!(net,"l",["p","n"],0.08-0.02im)
        net["transformer"]["single_phase_autotransformer"]["tx"]["terminal_map_$side"]=["n","p"]
        @test_throws ArgumentError reference(net,1e3)
        @test_throws IVRNLPInapplicableError build_opf(net,IVRNLP())
        push!(rows,(;case="single_phase_autotransformer",reversed_side=side,refused_by_reference=true,refused_by_formulationlab=true))
    end
end

if !isempty(ARGS)
    root=dirname(dirname(pathof(BMOPFTools)))
    files=("src/BMOPFTools.jl","src/io/nwinding.jl","ext/BMOPFOpfExt/transformer.jl","ext/BMOPFOpfExt/nwinding.jl")
    report=(;reference_path=root,reference_revision=readchomp(`git -C $root rev-parse HEAD`),
        reference_dirty=!isempty(readchomp(`git -C $root status --porcelain`)),
        reference_source_sha256=Dict(p=>bytes2hex(sha256(read(joinpath(root,p)))) for p in files),
        cases=rows,note="Per-unit live comparison of forward and polarity-reversed two-terminal coils: single_phase with no grounding and two finite r/x_neutral_to impedances; single-phase n_winding with a reversed second winding; reversed single-phase regulators refused by both. Local NLP optima; no global or certified claim.")
    open(io->JSON3.write(io,report),ARGS[1],"w")
end
