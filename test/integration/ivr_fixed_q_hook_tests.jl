using Test,JuMP,Ipopt
import BMOPFTools
include("../ivr_nwinding_limit_fixtures.jl")
include("ivr_fixed_q_hook.jl")
@testset "Fixed-Q pair diagnostic intervention" begin
    for sb in (1e3,1e5)
        net=_nwinding_connection_case()
        net["generator"]["g2"]["q_min"]=[7.]
        net["generator"]["g2"]["q_max"]=[7.]
        net["generator"]["g3"]["q_min"]=[-2.]
        net["generator"]["g3"]["q_max"]=[3.]
        original=deepcopy(net)
        ctx=BMOPFTools.build_opf_model(net;optimizer=Ipopt.Optimizer,per_unit=true,s_base=sb)
        key(f,id)=BMOPFTools.OpfModelKey(:constraint,f,(id,1))
        # The reference stamps equal static Q limits as one equality (BMOPFTools #490).
        @test _native_fixed_q_equalities(ctx)==2
        before=Dict(id=>JuMP.constraint_object(BMOPFTools.opf_object(ctx,key(:generator_q_equality,id))) for id in ("g1","g2"))
        ranged=[BMOPFTools.opf_object(ctx,key(f,"g3")) for f in (:generator_q_lower,:generator_q_upper)]
        n=JuMP.num_constraints(ctx.model;count_variable_in_set_constraints=false)
        @test _fixed_q_pairs!(ctx)==2
        @test JuMP.num_constraints(ctx.model;count_variable_in_set_constraints=false)==n+2
        @test _fixed_q_pairs!(ctx)==0 # idempotent, does not split intervals
        @test _native_fixed_q_equalities(ctx)==0
        for id in ("g1","g2")
            lo=JuMP.constraint_object(BMOPFTools.opf_object(ctx,key(:diagnostic_generator_q_lower,id)))
            hi=JuMP.constraint_object(BMOPFTools.opf_object(ctx,key(:diagnostic_generator_q_upper,id)))
            @test lo.set isa JuMP.MOI.GreaterThan && hi.set isa JuMP.MOI.LessThan
            @test lo.set.lower==hi.set.upper==before[id].set.value
            @test JuMP.isequal_canonical(lo.func,before[id].func)
            @test JuMP.isequal_canonical(hi.func,before[id].func)
            @test !haskey(ctx.objects,key(:generator_q_equality,id))
        end
        @test all(c->JuMP.is_valid(ctx.model,c),ranged)
        @test all(!(c isa JuMP.ConstraintRef) || JuMP.is_valid(ctx.model,c) for c in values(ctx.objects))
        @test net==original
    end
end
