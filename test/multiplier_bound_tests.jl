# Lower bounds from arbitrary multipliers: charges, forms, reuse, dispatch cuts.
using Test, FormulationLab, Clarabel, Ipopt, JuMP, LinearAlgebra, Random
isdefined(@__MODULE__,:linivr_case) || include("../examples/linivr_cases.jl")
const _MB=FormulationLab
_mb_exact(net)=(r=_MB.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=IVRNLPOptions(s_base=1e4,objective=:source_import));
    solver_options=(print_level=0,tol=1e-10,constr_viol_tol=1e-10,bound_relax_factor=0.0));@assert r.solve.optimal;r.objective)
_mb_ok(bound,exact;tight=1e-3)=exact-tight*abs(exact)<=bound<=exact+1e-7*abs(exact)
function _mb_scale_loads(net,f)
    out=deepcopy(net)
    for l in values(out["load"]),k in ("p_nom","q_nom");l[k]=f.*l[k];end
    out
end

@testset "Cone charges bound every point with a bounded diagonal" begin
    rng=MersenneTwister(1);ok=true;tight=0
    for _ in 1:400
        n=rand(rng,1:4);G=randn(rng,ComplexF64,n,rand(rng,1:n));X=G*G'
        u=real(diag(X)).*(1 .+rand(rng,n));Y=randn(rng,ComplexF64,n,n);Y=(Y+Y')/2
        d=sqrt.(u);c=_MB._sm_psd_charge(Matrix(Hermitian(Y.*(d*d'))))
        ok&=real(dot(Y,X))>=-c-1e-9*(1+c)
        a,b,w=randn(rng,3);T,U=2rand(rng,2).+0.1;t,v=T*rand(rng),U*rand(rng)
        c=_MB._sm_rsoc_charge(a,b,abs(w),T,U);x=a*t+b*v-2abs(w)*sqrt(t*v)
        ok&=x>=-c-1e-9
        α=0.05+0.9rand(rng);c=_MB._sm_power_charge(a,b,abs(w),α,T,U)
        ok&=a*t+b*v-abs(w)*t^α*v^(1-α)>=-c-1e-9
        # the charge is attained (not just an upper bound) up to a grid
        g=minimum(a*p+b*q-abs(w)*p^α*q^(1-α) for p in range(0,T,60),q in range(0,U,60))
        tight+=c<=-min(g,0.0)+0.05*(1+c)
    end
    @test ok
    @test tight==400
end

@testset "Dispatch secants hold at every point of the box" begin
    rng=MersenneTwister(2);worst=-Inf
    for _ in 1:300
        pl,pu=minmax(randn(rng,2)...);ql,qu=minmax(randn(rng,2)...);lo=0.8+0.1rand(rng);hi=lo+0.3rand(rng)
        rand(rng)<0.2 && (pu=pl;qu=ql)                                   # constant-power load
        m=Model();@variable(m,x[1:4])
        n=_MB._add_dispatch_secants!(m,x...,(lo,hi),(pl,pu,ql,qu),Inf,Inf)
        n>0 || (@test max(pl^2,pu^2)+max(ql^2,qu^2)<=1e-10;continue)
        for _ in 1:20
            p=pl+(pu-pl)*rand(rng);q=ql+(qu-ql)*rand(rng);w=(lo+(hi-lo)*rand(rng))^2
            v=Dict(zip(x,(w,(p^2+q^2)/w,p,q)))
            worst=max(worst,maximum(values(primal_feasibility_report(m,v;atol=0.0));init=0.0))
        end
    end
    @test worst<1e-9
    m=Model();@variable(m,x[1:4])
    @test _MB._add_dispatch_secants!(m,x...,(0.0,1.1),(0,1,0,1),Inf,Inf)==0      # no voltage floor
    @test _MB._add_dispatch_secants!(m,x...,(0.9,1.1),(0,Inf,0,1),Inf,Inf)==0   # open box
end

@testset "Shared and linked clique entries give the same bound" begin
    for (segments,delta) in ((6,false),(5,true))
        net=linivr_case(;segments,delta,loading=0.5)
        delta && for k in 1:segments;net["bus"]["b$k"]["vpp_min"]=fill(300.,3);end
        exact=_mb_exact(net);base=(s_base=1e4,objective=:source_import,decomposition=:chordal,clique_size=4)
        linked=sdp_lower_bound(net,Clarabel.Optimizer;options=base)
        dual=sdp_lower_bound(net,Clarabel.Optimizer;options=base,form=:dual)
        # every clique linked explicitly (the fallback path)
        fallback=sdp_lower_bound(net,Clarabel.Optimizer;options=(;base...,clique_map_limit=1.0),form=:dual)
        d=dual.build.numerical_diagnostics;f=fallback.build.numerical_diagnostics
        @test linked.best.form==:primal && dual.best.form==:dual
        @test d[:consistency]==:substituted && f[:linked_cliques]>d[:linked_cliques]
        @test num_variables(dual.build.model)<num_variables(linked.build.model)
        for r in (linked,dual,fallback);@test _mb_ok(r.bound,exact);end
        both=sdp_lower_bound(net,Clarabel.Optimizer;options=base,dispatch_secants=(false,true))
        @test length(both.runs)==2 && both.bound==maximum(r.bound for r in both.runs)
    end
    @test_throws ArgumentError sdp_lower_bound(linivr_case(),Clarabel.Optimizer;form=:other)
    @test_throws ArgumentError sdp_lower_bound(linivr_case(),Clarabel.Optimizer;options=(dispatch_secants=true,))
    @test_throws ArgumentError sdp_lower_bound(linivr_case(),Clarabel.Optimizer;dispatch_secants=())
end

@testset "Lifted AC point satisfies the shared-entry model" begin
    net=linivr_case(segments=3)
    r=_MB.solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=IVRNLPOptions(s_base=1e4,objective=:source_import));
        solver_options=(print_level=0,tol=1e-10,constr_viol_tol=1e-10,bound_relax_factor=0.0))
    for limit in (1.0,20.0)
        b=build_sdp_opf(net,nothing;options=SDPOptions(s_base=1e4,objective=:source_import,audit=true,
            decomposition=:chordal,clique_size=4,consistency=:substituted,clique_map_limit=limit))
        c=containment_report(b,ACPoint(voltage=r.voltage_candidate,currents=r.current_candidate))
        @test c.max_constraint_violation<1e-6
        box=b.model.ext[:oa_entry_box]
        @test all(v->box[v][1]-1e-7<=c.values[v]<=box[v][2]+1e-7,filter(v->haskey(c.values,v),collect(keys(box))))
    end
end

@testset "Any multipliers give a lower bound; reuse across loads" begin
    net=linivr_case(segments=4);exact=_mb_exact(net);rng=MersenneTwister(3)
    options=(s_base=1e4,objective=:source_import)
    r=sdp_lower_bound(net,Clarabel.Optimizer;options)
    @test _mb_ok(r.bound,exact)
    y=r.multipliers;P=r.problem
    for δ in (1e-6,1e-3,1e-1,10.0)
        z=SafeMultipliers(P,y.rows.+δ.*randn(rng,length(y.rows)),[c.+δ.*randn(rng,length(c)) for c in y.cones])
        s=multiplier_bound(P,z)
        @test s.finite && s.bound<=exact+1e-7*abs(exact)
    end
    @test multiplier_bound(P,SafeMultipliers(P,zero(y.rows),zero.(y.cones))).bound<=exact
    bad=SafeMultipliers(P,fill(NaN,length(y.rows)),[fill(NaN,length(c)) for c in y.cones])
    @test multiplier_bound(P,bad).bound<=exact
    early=sdp_lower_bound(net,Clarabel.Optimizer;options,solver_options=(verbose=false,max_iter=6))
    @test early.bound<=exact+1e-7*abs(exact)
    for f in (0.9,1.1)
        other=_mb_scale_loads(net,f);b=build_sdp_opf(other,nothing;options=SDPOptions(;options...,consistency=:local))
        s=multiplier_bound(SafeBoundProblem(b),y);e=_mb_exact(other)
        @test s.unmatched==0 && _mb_ok(s.bound,e;tight=0.02)
    end
    # A different network matches only partly: a weaker bound, still valid.
    small=linivr_case(segments=2)
    s=multiplier_bound(SafeBoundProblem(build_sdp_opf(small,nothing;options=SDPOptions(;options...))),y)
    @test s.unmatched>0 && s.bound<=_mb_exact(small)
end

@testset "Voltage-dependent loads (power cones)" begin
    net=linivr_case(segments=3)
    for l in values(net["load"]);l["model"]="exponential";l["v_nom"]=fill(230.0,3);l["gamma_p"]=fill(1.3,3);l["gamma_q"]=fill(0.6,3);end
    exact=_mb_exact(net);options=(s_base=1e4,objective=:source_import)
    for form in (:primal,:dual)
        r=sdp_lower_bound(net,Clarabel.Optimizer;options,form)
        @test isfinite(r.bound) && r.bound<=exact+1e-7*abs(exact)
        @test r.bound>=exact-0.05*abs(exact)
    end
end

@testset "Complex equalities and toy conic problems" begin
    m=Model(Clarabel.Optimizer);set_silent(m)
    @variable(m,-2<=x<=2);@variable(m,-2<=y<=2);@variable(m,0<=t<=5)
    @constraint(m,x+im*y==1.0+0.5im);@constraint(m,[t,x,y] in SecondOrderCone());@objective(m,Min,3t+1)
    optimize!(m);P=SafeBoundProblem(m;scale=2.0)
    s=multiplier_bound(P,SafeMultipliers(P,m));exact=2*(3*hypot(1,0.5)+1)
    @test exact-1e-5<=s.bound<=exact+1e-9
    @test _mb_ok(dual_lower_bound(P,Clarabel.Optimizer).bound,exact;tight=1e-5)
    @objective(m,Max,x);@test_throws ArgumentError SafeBoundProblem(m)
end

@testset "solve_sdp_opf bound methods" begin
    net=linivr_case(segments=3);exact=_mb_exact(net)
    b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=1e4,objective=:source_import))
    s=_MB._sdp_safe_bound(b,:multiplier)                                  # no solve, no multipliers
    @test s.bound==-Inf && !s.finite && s.unboxed==-1
    for (method,expected) in ((true,:multiplier),(:multiplier,:multiplier),(:rounded,:rounded))
        s=solve_sdp_opf(b;solver_options=(verbose=false,),safe_bound=method).numerical_diagnostics[:safe_bound]
        @test s.method==expected && _mb_ok(s.bound,exact)
    end
    @test_throws ArgumentError solve_sdp_opf(b;safe_bound=:other)
    s=solve_sdp_opf(b;solver_options=(verbose=false,max_iter=6)).numerical_diagnostics[:safe_bound]
    @test s.bound<=exact+1e-6abs(exact)                                 # stopped early, still a bound
end

@testset "Reused multipliers follow rows that change order" begin
    # Rows over the same variables with the same sense are told apart by their
    # coefficients, not by their position in the model.
    build(order)=begin
        m=Model();@variable(m,0<=x[1:2]<=10);@objective(m,Min,x[1]+3x[2])
        rows=(([1.0,2.0],4.0),([3.0,1.0],6.0),([1.0,5.0],7.0))
        for k in order;(a,b)=rows[k];@constraint(m,a[1]*x[1]+a[2]*x[2]>=b);end
        m
    end
    P=SafeBoundProblem(build(1:3));y=SafeMultipliers(P,[0.5,0.1,0.02],Vector{Float64}[])
    reference=multiplier_bound(P,y)
    for order in ((2,1,3),(3,1,2),(3,2,1))
        s=multiplier_bound(SafeBoundProblem(build(order)),y)
        @test s.unmatched==0 && s.bound ≈ reference.bound
    end
    m=build(1:3);@constraint(m,sum(all_variables(m))>=0.0)
    @test multiplier_bound(SafeBoundProblem(m),y).unmatched==1
end
