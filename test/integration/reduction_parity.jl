import BMOPFTools
using FormulationLab, Test
include("../network_reduction_tests.jl")
# Strip reference-only bookkeeping. Under declared `terminal_conventions`
# BMOPFTools stamps a derived per-bus `neutral_terminal` (a string, or `nothing`
# for a bus with no neutral) that `write_bmopf` strips again; FormulationLab
# resolves the same neutral without writing it. Only stamps absent from the input
# are removed, so an input `neutral_terminal` is still compared.
function clean_reduction(n,input)
    n=deepcopy(n);pop!(n,"_simplification_log",nothing)
    for l in values(get(n,"line",Dict()));pop!(l,"_merged_from",nothing);end
    for (id,b) in get(n,"bus",Dict())
        haskey(get(input["bus"],id,Dict()),"neutral_terminal") || pop!(b,"neutral_terminal",nothing)
    end
    n
end
@testset "BMOPFTools topology compatibility" begin
    for pi in (false,true),drop in (false,true),policy in (:off,:exact,:allow_approximate)
        n=reduction_case(;pi)
        n["bus"]["middle"]["v_min"]=[210.]
        p=prepare_network(n;reduction=ReductionOptions(allow_drop_bus_constraints=drop,series_merge_policy=policy),warn=false)
        ref=BMOPFTools.simplify_network(n;allow_drop_bus_constraints=drop,series_merge_policy=policy)
        @test p.network==clean_reduction(ref,n)
    end
    n=_l3f_case();n["bus"]["junction"]=deepcopy(n["bus"]["source"])
    n["line"]["line"]["bus_from"]="junction"
    n["switch"]=Dict("s"=>Dict("bus_from"=>"source","bus_to"=>"junction","terminal_map_from"=>["a"],"terminal_map_to"=>["a"],"open_switch"=>false,"i_max"=>[100.]))
    @test prepare_network(n;warn=false).network==clean_reduction(BMOPFTools.simplify_network(n),n)
    # Declared neutral label listed first on the absorbed bus (BMOPFTools 1cfa5d03e).
    n=declared_switch_case()
    m=FormulationLab._BMOPFReduction;r=deepcopy(n);m._collapse_closed_switches!(r)
    ref=clean_reduction(BMOPFTools.simplify_network(n;open_switches=false,dangling_lines=false,series_lines=false),n)
    pop!(r,"_simplification_log",nothing)
    @test r==ref
end
