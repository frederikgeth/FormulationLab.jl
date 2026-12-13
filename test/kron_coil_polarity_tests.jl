using Test, FormulationLab
isdefined(@__MODULE__,:_sdp_tx_case) || include("sdp_transformer_fixtures.jl")

# A two-terminal transformer coil is oriented by terminal order: ["n","p"] is
# dotted at the neutral (BMOPFTools e36e39dea). Kron reduction must not turn it
# into the forward coil ["p"].
@testset "Kron reduction refuses reversed two-terminal coils" begin
    for kind in ("single_phase","single_phase_autotransformer"),side in ("from","to")
        net=_sdp_tx_case(kind)
        reduced=kron_reduce_bmopf(net)
        @test reduced["transformer"][kind]["tx"]["terminal_map_$side"]==["p"]
        rev=deepcopy(net);rev["transformer"][kind]["tx"]["terminal_map_$side"]=["n","p"]
        err=try kron_reduce_bmopf(rev);nothing catch e;e end
        @test err isa ArgumentError && occursin("dotted at the neutral",sprint(showerror,err))
    end
    net=_sdp_tx_case("center_tap");net["transformer"]["center_tap"]["tx"]["terminal_map_from"]=["n","p"]
    @test_throws ArgumentError kron_reduce_bmopf(net)
end
