using Test, FormulationLab, JuMP, Ipopt, Clarabel, LinearAlgebra
if !isdefined(@__MODULE__,:linivr_case)
    include("../examples/linivr_cases.jl")
end
const _FLOA=FormulationLab

_oa_ivr(sb)=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
function _oa_reference(net,sb)
    ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_oa_ivr(sb))
    r=_FLOA.solve_ivr_nlp_opf(ex;solver_options=ivr_ipopt_options(tol=1e-9))
    @test r.solve.optimal
    r.objective,oa_point(ex.model)
end

using Random
@testset "IVROA lifting primitives" begin
    # Safe box closure: a free variable defined by an equality row of boxed
    # variables gets the interval of that row (here x = 1 + 2y − z).
    let m=Model();@variable(m,x);@variable(m,0<=y<=1);@variable(m,-1<=z<=2)
        @constraint(m,x-2y+z==1)
        bx=Dict(v=>(has_lower_bound(v) ? lower_bound(v) : -Inf,has_upper_bound(v) ? upper_bound(v) : Inf) for v in all_variables(m))
        _FLOA._oa_close_box!(bx,m)
        @test bx[x][1]<=-1 && bx[x][1]>=-1-1e-6 && bx[x][2]>=4 && bx[x][2]<=4+1e-6
    end
    # PSD dual projection: weights give ⟨Ŷ, M⟩ with Ŷ ⪰ 0, so the Lagrangian
    # term is nonnegative on every PSD matrix (random triangle duals).
    let rng=Random.MersenneTwister(3)
        for _ in 1:50
            n=rand(rng,2:5);y=randn(rng,n*(n+1)÷2)
            w=_FLOA._oa_proj_psd_triangle(y)
            A=randn(rng,n,n);M=A*A';k=0;tot=0.0
            for j in 1:n,i in 1:j;k+=1;tot+=w[k]*M[i,j];end
            @test tot>=-1e-10
        end
    end
    # Generic conic safe bound: PSD rows over plain variables, box derived from
    # the model (diag ≤ 1 rows, PSD off-diagonal bound). min X12 s.t.
    # [X11 X12; X12 X22] ⪰ 0, X11, X22 ≤ 1 has optimum −1.
    let m=Model(Clarabel.Optimizer);set_silent(m);@variable(m,x[1:3])
        @constraint(m,[x[1],x[2],x[3]] in MOI.PositiveSemidefiniteConeTriangle(2))
        @constraint(m,x[1]<=1);@constraint(m,x[3]<=1);@objective(m,Min,x[2]);optimize!(m)
        bx=_FLOA._oa_model_box(m)
        @test all(v->isfinite(bx[v][1]) && isfinite(bx[v][2]),x) && bx[x[2]][1]>=-1-1e-6
        sb=oa_model_safe_bound(m)
        @test sb.finite && -1-1e-5<=sb.bound<=-1+1e-9
    end
    # Generator P/Q box + voltage sector -> rotated current box (device law):
    # every sampled (p, q, u) gives a current inside the derived box.
    let m=Model();@variable(m,z[1:4]);e(x)=1.0*x
        θu,θi=0.3,0.3-0.2;sbox=(0.0,0.07,-0.033,0.033)
        ch=_FLOA._OAChannel("generator/g/1",:generator,"g",1,e(z[1]),e(z[2]),e(z[3]),e(z[4]),nothing,sbox,:k,θu,θi)
        B=_FLOA.OABounds();cb=_FLOA._oa_cb(B,ch);cb.u=(0.6,1.1,-0.4,0.4);cb.umag=(0.9,1.1)
        _FLOA._oa_device_laws!(B,[ch])
        @test cb.i[1]>-0.05 && cb.i[2]<=hypot(0.07,0.033)/0.9+1e-6  # real part well inside the magnitude square
        rng=Random.MersenneTwister(7);ok=true;nin=0
        for _ in 1:20000
            ur,ui=0.6+0.5rand(rng),-0.4+0.8rand(rng);mag=hypot(ur,ui);0.9<=mag<=1.1 || continue
            u=complex(ur,ui)*cis(θu);s=complex(0.07rand(rng),-0.033+0.066rand(rng))
            ir=conj(s/u)*cis(-θi);nin+=1
            ok&=cb.i[1]<=real(ir)<=cb.i[2] && cb.i[3]<=imag(ir)<=cb.i[4]
        end
        @test nin>1000 && ok
    end
    m=Model();@variable(m,x[1:3]);fix(x[3],2.0)
    L=_FLOA._OALift(m)
    q=x[1]*x[2]+x[1]*x[3]+3x[3]^2
    quad,aff=_FLOA._oa_split_quad(q)
    @test length(quad.terms)==1 && aff.constant≈12 && aff.terms[x[1]]≈2
    @test _FLOA._oa_curvature(_FLOA._oa_split_quad(x[1]^2+x[2]^2)[1])==:convex
    @test _FLOA._oa_curvature(_FLOA._oa_split_quad(x[1]*x[2])[1])==:indefinite
    @test _FLOA._oa_curvature(_FLOA._oa_split_quad(-(x[1]-x[2])^2)[1])==:concave
    # The moment of (x1 + 1)(x1 - x2) reuses one X per monomial.
    f=_FLOA._oa_moment!(L,x[1]+1,x[1]-x[2])
    @test length(L.pairs)==2
    g=_FLOA._oa_moment!(L,x[2],x[1])
    @test length(L.pairs)==2
    t=_FLOA._oa_convex_factors(_FLOA._oa_split_quad((x[1]-x[2])^2)[1])
    @test length(t)==1
    # Rotated-cone projection lands in the cone and is idempotent there.
    p=_FLOA._oa_proj_rsoc([1.0,-2.0,3.0,0.5])
    @test p[1]>=-1e-12 && p[2]>=-1e-12 && sum(abs2,p[3:end])<=2p[1]p[2]+1e-9
    @test _FLOA._oa_proj_rsoc([2.0,1.0,1.0])≈[2.0,1.0,1.0]
    @test _FLOA._oa_violation([0.5,0.0,0.0],MOI.RotatedSecondOrderCone(3))==0
end

@testset "IVROA exact grounds" begin
    net=linivr_case(segments=2,ground=1e-9)   # earth shunts of 1e9 S on every neutral
    net["shunt"]["soft"]=Dict("bus"=>"b1","terminal_map"=>["n"],"G_1_1"=>10.0)
    g,rep=oa_exact_grounds(net)
    @test length(rep)==2 && all(r->r.admittance_S>=1e6,rep)
    @test haskey(g["shunt"],"soft") && !any(startswith("earth"),keys(g["shunt"]))
    @test "n" in g["bus"]["b1"]["perfectly_grounded_terminals"]
    @test haskey(net["shunt"],"earth1")          # the input is not modified
    # The exact and relaxed models stay consistent on the grounded network.
    ub,point=_oa_reference(g,1e4)
    b=build_ivr_oa_opf(g,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(1e4)))
    @test isempty(oa_containment_report(b,point;atol=1e-6))
end

@testset "IVROA options" begin
    f=IVROA(s_base=1e4,objective=:source_import,families=[:network_rlt])
    @test f.options.ivr.s_base==1e4 && f.options.ivr.lifting==:powers
    @test formulation_kind(f)==:relaxation
    @test_throws ArgumentError IVROA(families=[:nonsense])
    @test_throws ArgumentError IVROA(bounds=[:magic])
    @test_throws ArgumentError IVROA(lifting=:off)
end

@testset "IVROA contains the exact local optimum and bounds it" begin
    for (label,net) in (("wye dispatch",linivr_case(segments=3,dispatch=true)),
                        ("delta",linivr_case(segments=2,delta=true,loading=1.5)))
        sb=1e4
        ub,point=_oa_reference(net,sb)
        # Every stored bound must contain the exact point.
        ex=build_ivr_nlp_opf(net,nothing;options=_oa_ivr(sb))
        opts=OAOptions(ivr=_oa_ivr(sb))
        ch=_FLOA._oa_channels(ex,opts);B=OABounds()
        _FLOA._oa_declared!(B,ex,ch);_FLOA._oa_propagate!(B,ex,ch)
        for (k,(lo,hi)) in B.variables
            @test lo-1e-7<=point[k]<=hi+1e-7
        end
        for c in ch
            cb=_FLOA._oa_cb(B,c);val=v->get(point,_FLOA._oa_key(v),0.0)
            ur,ui=_FLOA._oa_rotated_u(c)
            @test cb.u[1]-1e-7<=_FLOA._oa_eval(ur,val)<=cb.u[2]+1e-7
            @test cb.u[3]-1e-7<=_FLOA._oa_eval(ui,val)<=cb.u[4]+1e-7
        end
        # Validity is structural: the exact optimum (with X = x x') satisfies every
        # row of every family combination, including all presolve options.
        for (families,kw) in (
                ([:network_rlt,:complex_minor],(;)),
                ([:network_rlt,:complex_minor,:rlt,:power_cone,:cp_secant,:sector],(;)),
                ([:network_rlt,:complex_minor,:minor,:rlt,:power_cone,:cp_secant,:sector,:mccormick,:local_psd],(psd_channels=[:load,:generator,:voltage_source,:line_from,:line_to],)),
                ([:network_rlt,:complex_minor,:rlt,:power_cone,:cp_secant,:sector],(homogenize=true,)),
                ([:network_rlt,:complex_minor,:rlt,:power_cone,:cp_secant,:sector],(alias_max_terms=8,alias_max_fill=24)),
                ([:network_rlt,:complex_minor,:rlt,:power_cone,:cp_secant,:sector],(aliasing=false,fix_zero_variables=false)),
                ([:network_rlt,:minor,:rlt,:power_cone],(merge_duplicate_rows=true,)),
                ([:network_rlt,:minor,:rlt,:power_cone],(moment_scaling=:nominal,row_conditioning=:clean_equilibrate)),
                ([:network_rlt,:complex_minor,:rlt,:power_cone,:sector],(row_conditioning=:clean,row_clean_tol=1e-3)),
                ([:network_rlt,:minor,:rlt,:power_cone],(minor_basis=:drop,)),
                ([:network_rlt,:minor],(minor_basis=:drop,moment_scaling=:nominal,row_conditioning=:clean_equilibrate)),
                ([:network_rlt,:minor,:rlt,:power_cone],(minor_basis=:drop,rlt_basis=:combine,moment_scaling=:nominal)),
                ([:network_rlt,:minor],(moment_scaling=:nominal,small_scale_ratio=0.2)))
            b=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(;ivr=_oa_ivr(sb),families,kw...))
            @test isempty(oa_containment_report(b,point;atol=1e-6))
        end
        # PSD blocks get certified multipliers (projected duals): the safe bound
        # is finite, below the local optimum, and no weaker than without them.
        bp(f)=solve_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),families=f,psd_channels=[:load,:generator,:voltage_source,:line_from,:line_to]),
            solver_options=(verbose=false,)).diagnostics[:safe_bound].bound
        s0=bp([:network_rlt,:minor,:rlt]);s1=bp([:network_rlt,:minor,:rlt,:local_psd])
        @test isfinite(s1) && s1<=ub+1e-6*abs(ub)+1e-3 && s1>=s0-1e-4*abs(ub)
        # Certified bound: valid for every solver status, so it is tested unconditionally.
        for families in ([:network_rlt,:complex_minor],[:network_rlt,:complex_minor,:rlt,:power_cone,:cp_secant,:sector])
            r=solve_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(;ivr=_oa_ivr(sb),families),
                solver_options=(verbose=false,))
            sbd=r.diagnostics[:safe_bound]
            @test sbd!==nothing && sbd.bound<=ub+1e-6*abs(ub)+1e-3
        end
        # Bounds: any usable solver bound must not exceed the exact local optimum.
        for (families,optimizer,so) in (
                ([:network_rlt,:minor],Clarabel.Optimizer,(verbose=false,)),
                ([:complex_minor,:rlt,:power_cone,:cp_secant,:sector],Clarabel.Optimizer,(verbose=false,)),
                ([:network_rlt,:complex_minor,:rlt,:power_cone,:cp_secant,:sector],Ipopt.Optimizer,
                    ivr_ipopt_options(max_cpu_time=60.0)))
            o=OAOptions(;ivr=_oa_ivr(sb),families,cone_smoothing=1e-2)
            r=solve_ivr_oa_opf(net,optimizer;options=o,solver_options=so)
            # A dual objective is only a bound at a converged solve.
            if r.solve.optimal
                @test r.objective<=ub+1e-6*abs(ub)+1e-3
                d=r.diagnostics[:dual_objective]
                d===nothing || @test d<=ub+1e-6*abs(ub)+1e-3
            end
        end
    end
end

@testset "IVROA network consistency and OBBT keep validity" begin
    net=linivr_case(segments=3,dispatch=true);sb=1e4
    ub,point=_oa_reference(net,sb)
    # Network RLT tightens the lifted model (Clarabel solves these cleanly).
    solve(families)=solve_ivr_oa_opf(net,Clarabel.Optimizer;
        options=OAOptions(;ivr=_oa_ivr(sb),families),solver_options=(verbose=false,))
    lift=solve([:minor]);core=solve([:network_rlt,:minor])
    @test lift.solve.optimal && core.solve.optimal
    @test core.objective>=lift.objective-1e-6*abs(lift.objective)
    @test core.objective<=ub+1e-3
    # OBBT with the exact objective as cutoff keeps the exact point.
    b=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),
        families=[:network_rlt,:minor,:rlt,:sector],bounds=[:declared,:propagate,:obbt],
        obbt_cutoff=ub/sb+1e-6,obbt_targets=:voltage,obbt_solver_options=(verbose=false,)))
    @test isempty(oa_containment_report(b,point;atol=1e-6))
    @test any(x->x.stage==:obbt,b.bounds.log)
    # Feasibility OBBT on a cheaper relaxation (certified subproblem bounds).
    b=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),
        families=[:network_rlt,:minor,:rlt,:sector],obbt_families=[:network_rlt,:minor],
        bounds=[:declared,:propagate,:obbt],obbt_targets=:all,obbt_solver_options=(verbose=false,)))
    @test isempty(oa_containment_report(b,point;atol=1e-6))
    lg=only(filter(x->x.stage==:obbt,b.bounds.log))
    @test lg.solves>0 && lg.improved>0
    # Local OBBT (row neighbourhoods, threaded, two rounds) keeps the exact
    # point at any depth.
    bl(depth;rounds=2,threads=2)=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),
        families=[:network_rlt,:minor,:rlt],obbt_families=[:network_rlt,:rlt],bounds=[:declared,:propagate,:obbt],
        obbt_targets=:all,obbt_scope=:local,obbt_depth=depth,obbt_rounds=rounds,obbt_threads=threads,
        obbt_solver_options=(verbose=false,)))
    b=bl(3)
    @test isempty(oa_containment_report(b,point;atol=1e-6))
    lgs=filter(x->x.stage==:obbt,b.bounds.log)
    @test length(lgs)==2 && all(x->x.scope==:local && x.mean_rows>0 && x.model_rows>=x.mean_rows,lgs) && lgs[1].improved>0
    @test isempty(oa_containment_report(bl(1;rounds=1,threads=1),point;atol=1e-6))
    @test_throws ArgumentError OAOptions(obbt_scope=:nearby) |> _FLOA._oa_check
    # :auto: global (one round) on a small model, local (all rounds) above the threshold.
    ba(rows)=filter(x->x.stage==:obbt,build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),
        families=[:network_rlt,:minor],bounds=[:declared,:propagate,:obbt],obbt_scope=:auto,obbt_auto_rows=rows,
        obbt_rounds=2,obbt_solver_options=(verbose=false,))).bounds.log)
    @test [x.scope for x in ba(10^7)]==[:global]
    @test [x.scope for x in ba(1)]==[:local,:local]
    # Dual-ranked OBBT: a ranking solve (certified bound logged), then only the
    # top half of the targets; still contains the exact point.
    br(rerank)=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),
        families=[:network_rlt,:minor,:rlt],obbt_families=[:network_rlt,:minor],bounds=[:declared,:propagate,:obbt],
        obbt_scope=:local,obbt_rounds=2,obbt_rank=:dual,obbt_fraction=0.5,obbt_rerank=rerank,obbt_solver_options=(verbose=false,)))
    b=br(true)
    @test isempty(oa_containment_report(b,point;atol=1e-6))
    rk=filter(x->x.stage==:rank,b.bounds.log);ob=filter(x->x.stage==:obbt,b.bounds.log)
    @test length(rk)==2 && all(x->isfinite(x.bound) && x.owners>0,rk)
    @test all(x->0<x.solves<=2*x.targets+4,ob) && ob[1].improved>0
    b2=br(false)
    @test length(filter(x->x.stage==:rank,b2.bounds.log))==1
    # A fixed budget (no time limit) is reproducible across thread schedules.
    b3=br(false)
    rd(x,y)=isfinite(x) || isfinite(y) ? abs(x-y)/(1+abs(x)) : 0.0
    du=maximum(k->maximum(rd.(b2.bounds.channels[k].u,b3.bounds.channels[k].u)),keys(b2.bounds.channels))
    dv=maximum(k->maximum(rd.(b2.bounds.variables[k],b3.bounds.variables[k])),keys(b2.bounds.variables))
    @test du<=1e-5 && dv<=1e-5  # solver-tolerance level (row order), not schedule-dependent
    @test_throws ArgumentError OAOptions(obbt_rank=:random) |> _FLOA._oa_check
    @test_throws ArgumentError OAOptions(obbt_fraction=0.0) |> _FLOA._oa_check
    # Threaded OBBT: same subproblems, same boxes (workers own their models).
    obbt(n)=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb),
        families=[:network_rlt,:minor],bounds=[:declared,:propagate,:obbt],obbt_targets=:voltage,
        obbt_threads=n,obbt_solver_options=(verbose=false,))).bounds
    b1,b2=obbt(1),obbt(3)
    # The nominal snapshot is taken at the declared stage and never tightened.
    bd=build_ivr_oa_opf(net,nothing;options=OAOptions(ivr=_oa_ivr(sb),bounds=[:declared])).bounds
    @test !isempty(b1.nominal) && b1.nominal==bd.nominal
    @test keys(b1.channels)==keys(b2.channels)
    @test all(isapprox(collect(b1.channels[k].u),collect(b2.channels[k].u);atol=1e-6) for k in keys(b1.channels))
    # Fallback portfolio: a second attempt only after a non-OPTIMAL first one,
    # and the reported certified bound is the best of the attempts.
    r=solve_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb)),
        solver_options=(verbose=false,max_iter=3),fallback_solver_options=(max_iter=200,))
    a=r.diagnostics[:attempts]
    @test length(a)==2 && a[1].status!="OPTIMAL"
    @test r.diagnostics[:safe_bound].bound==maximum(x->something(x.safe_bound,-Inf),a)
    @test r.diagnostics[:safe_bound].bound<=ub+1e-3
    # Dual repair: never below the solver's own multipliers, still a valid bound.
    r=solve_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb)),
        solver_options=(verbose=false,max_iter=12),repair_optimizer=Clarabel.Optimizer,
        repair_solver_options=(verbose=false,))
    s=r.diagnostics[:safe_bound]
    @test s.bound>=s.solver_bound
    @test s.bound<=ub+1e-6*abs(ub)+1e-3
    # repair_threshold: a huge threshold skips the LP (bound = solver bound).
    r=solve_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb)),
        solver_options=(verbose=false,max_iter=12),repair_optimizer=Clarabel.Optimizer,
        repair_solver_options=(verbose=false,),repair_threshold=1e6)
    s=r.diagnostics[:safe_bound]
    @test !s.repaired && s.bound==s.solver_bound
    # repair_cutoff: no repair when the dual objective is below the cutoff (the
    # node branches anyway); repair when it lies between bound and dual objective.
    rc(cut)=solve_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(ivr=_oa_ivr(sb)),
        solver_options=(verbose=false,max_iter=12),repair_optimizer=Clarabel.Optimizer,
        repair_solver_options=(verbose=false,),repair_cutoff=cut)
    r=rc(1e12);s=r.diagnostics[:safe_bound]
    @test !s.repaired && s.repair_seconds==0
    r0=rc(nothing);s0=r0.diagnostics[:safe_bound];d=r0.diagnostics[:dual_objective]
    if s0.solver_bound<d
        s=rc((s0.solver_bound+d)/2).diagnostics[:safe_bound]
        @test s.repair_seconds>0 && isapprox(s.bound,s0.bound;rtol=1e-6,atol=1e-6)
    end
end

@testset "IVROA implicit equalities" begin
    # x ≥ 1 and x + y ≤ 1 with y ≥ 0 force x = 1, y = 0; z ≤ 2 stays strict.
    m=Model();@variable(m,x);@variable(m,y>=0);@variable(m,z)
    c1=@constraint(m,x>=1);c2=@constraint(m,x+y<=1);c3=@constraint(m,z<=2);c4=@constraint(m,z>=-1)
    r=_FLOA._oa_implicit_equalities(m;optimizer=Clarabel.Optimizer,solver_options=(verbose=false,))
    found=Set((ref,side) for (ref,side,_) in r.implicit)
    @test (c1,:lower) in found && (c2,:upper) in found && (y,:lower) in found
    @test !((c3,:upper) in found) && !((c4,:lower) in found)
    # A cone held on its boundary: x ≥ ‖(y)‖ with y = 1, x ≤ 1 makes the cone tight.
    m=Model();@variable(m,x<=1);@variable(m,y);fix(y,1.0)
    k=@constraint(m,[x,y] in SecondOrderCone())
    r=_FLOA._oa_implicit_equalities(m;optimizer=Clarabel.Optimizer,solver_options=(verbose=false,),cone_slacks=true)
    @test any(ref==k && side==:cone for (ref,side,_) in r.implicit)
    # Drop-basis minors on a feeder: some pairs found, relaxation stays valid.
    net,sb=linivr_case(segments=3),1e4
    b=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(;ivr=_oa_ivr(sb),families=[:network_rlt,:minor],minor_basis=:drop))
    @test get(b.diagnostics[:families],:minor_drop,0)>0
    # Convergence rule for the fallback: OPTIMAL, or primal/dual objectives within the gap.
    fake(st,opt,raw,dual)=(;outcome=(;optimal=opt,has_primal=raw!==nothing),raw,dual)
    @test _FLOA._oa_converged(fake(:x,false,1.0,1.0-1e-7),1e-5)
    @test !_FLOA._oa_converged(fake(:x,false,1.0,0.99),1e-5)
    @test !_FLOA._oa_converged(fake(:x,false,1.0,1.0-1e-7),0.0)
    @test _FLOA._oa_converged(fake(:x,true,nothing,nothing),1e-5)
    # Re-based network RLT keeps the row count (row operations only).
    bc=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(;ivr=_oa_ivr(sb),families=[:network_rlt,:minor],rlt_basis=:combine))
    bp=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(;ivr=_oa_ivr(sb),families=[:network_rlt,:minor]))
    @test bc.diagnostics[:families][:network_rlt]==bp.diagnostics[:families][:network_rlt]
    # OBBT never removes drop minors: pairs chosen on the pre-OBBT boxes are kept.
    bo=build_ivr_oa_opf(net,Clarabel.Optimizer;options=OAOptions(;ivr=_oa_ivr(sb),families=[:network_rlt,:minor],
        minor_basis=:drop,bounds=[:declared,:propagate,:obbt],obbt_solver_options=(verbose=false,)))
    @test bo.bounds.selection!==nothing
    @test get(bo.diagnostics[:families],:minor_drop,0)>=get(b.diagnostics[:families],:minor_drop,0)
end

@testset "IVRNLP global optimality certificate" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_oa_ivr(sb))
        @test_throws ArgumentError nlp_global_certificate(ex)          # not solved yet
        r=_FLOA.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        for method in (:dense,:sparse)
            c=nlp_global_certificate(ex;method)
            @test c.unboxed==0 && !c.verified && !c.upper_bound_verified && isfinite(c.inverse_norm_bound)
            @test c.lower_bound<=c.objective+1e-9*abs(c.objective)      # a valid lower bound
            @test c.gap_percent<1e-3                                     # tight on these convex-on-affine cases
        end
        # Valid against an independent certified relaxation bound as well.
        sdp=solve_sdp_opf(build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import));
            solver_options=(verbose=false,)).numerical_diagnostics[:safe_bound]
        @test nlp_global_certificate(ex).lower_bound<=r.objective+1e-6 && sdp.bound<=r.objective+1e-6
        pc=certify_global_optimality(net,Ipopt.Optimizer;options=_oa_ivr(sb),solver_options=tight,reduction=:none)
        @test pc.lower_bound<=pc.objective+1e-9*abs(pc.objective) && pc.reduction===nothing
    end
    @test_throws ArgumentError nlp_global_certificate(build_ivr_nlp_opf(linivr_case(),Ipopt.Optimizer;options=_oa_ivr(1e4));method=:bad)
end

@testset "IVRNLP verified upper bound" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_oa_ivr(sb))
        @test_throws ArgumentError verified_upper_bound(ex)               # not solved yet
        r=_FLOA.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        u=verified_upper_bound(ex;solver_options=tight)
        @test u.verified && u.status==:verified && u.min_slack>0 && u.radius<1e-9
        @test isapprox(u.upper_bound,u.candidate;rtol=1e-8)              # a feasible point next to the candidate
        c=nlp_global_certificate(ex)
        @test c.lower_bound<=u.upper_bound                                # LB ≤ OPT ≤ UB
        @test verified_upper_bound(ex;max_dense=10,krawczyk=:dense).status==:too_large
        us=verified_upper_bound(ex;krawczyk=:sparse);ud=verified_upper_bound(ex;krawczyk=:dense)
        @test us.verified && us.krawczyk==:sparse && ud.verified && ud.krawczyk==:dense
        @test isapprox(us.upper_bound,ud.upper_bound;rtol=1e-10)         # sparse LU preconditioner, same point
        @test_throws ArgumentError verified_upper_bound(ex;krawczyk=:bad)
        # Inward-shift fallback path (re-solve with limits shifted, then restore exactly).
        uf=verified_upper_bound(ex;solver_options=tight,margins=(1e-7,))
        @test uf.verified && uf.margin==1e-7 && uf.upper_bound>=ud.upper_bound-1e-6*abs(ud.upper_bound)
        @test !JuMP.has_values(ex.model)                                  # model was modified and restored
    end
end

@testset "IVRNLP verified lower bound" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    for (net,sb) in ((linivr_case(segments=3),1e4),(linivr_case(segments=2,delta=true,loading=1.5),1e4))
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=_oa_ivr(sb))
        @test_throws ArgumentError verified_lower_bound(ex)               # not solved yet
        r=_FLOA.solve_ivr_nlp_opf(ex;solver_options=tight);@test r.solve.optimal
        l=verified_lower_bound(ex)
        @test l.verified && isfinite(l.lower_bound) && l.unboxed==0 && l.eta>0
        u=verified_upper_bound(ex)
        @test l.lower_bound<=u.upper_bound                                # LB ≤ OPT ≤ UB
        @test 100*(u.upper_bound-l.lower_bound)/abs(u.upper_bound)<1e-3   # tight on these convex-on-affine cases
    end
    ex=build_ivr_nlp_opf(linivr_case(),Ipopt.Optimizer;options=_oa_ivr(1e4))
    _FLOA.solve_ivr_nlp_opf(ex;solver_options=tight)
    @test_throws ArgumentError verified_lower_bound(ex;box=:bad)
    @test !verified_lower_bound(ex;rho=Float64[]).verified                # no penalty tried: no certificate
end

@testset "IVRNLP global optimality bracket" begin
    tight=ivr_ipopt_options(tol=1e-10,constr_viol_tol=1e-10)
    net,sb=linivr_case(segments=2,delta=true,loading=1.5),1e4
    b=global_optimality_bracket(net,Ipopt.Optimizer;options=_oa_ivr(sb),solver_options=tight,gap_tolerance=1e-3,lower_methods=(:verified,))
    @test b.status==:closed && b.lower_source==:verified && b.relaxation===nothing
    @test b.lower_bound<=b.upper_bound && b.gap_percent<=1e-3
    @test b.upper_evidence==:verified_model_relative && b.lower_evidence==:verified_model_relative
    @test !b.fully_verified && !isempty(b.unverified)
    bm=global_optimality_bracket(net,Ipopt.Optimizer;options=_oa_ivr(sb),solver_options=tight)   # default: both
    @test bm.lower_bound==max(bm.lower[:verified].lower_bound,bm.lower[:multiplier].lower_bound)
    @test bm.lower_evidence==(bm.lower_source==:verified ? :verified_model_relative : :rounding_aware)
    @test_throws ArgumentError global_optimality_bracket(net,Ipopt.Optimizer;options=_oa_ivr(sb),lower_methods=())
    # A negative tolerance never closes, which forces the conic lower bound.
    bc=global_optimality_bracket(net,Ipopt.Optimizer;options=_oa_ivr(sb),solver_options=tight,
        relaxation_optimizer=Clarabel.Optimizer,gap_tolerance=-1.0,relaxation_methods=(:ivrsdp,:ivroa))
    @test bc.status==:open && bc.relaxation!==nothing && isfinite(bc.relaxation.bound)   # IVROA's (IVRSDP is −Inf here: unboxed)
    @test bc.lower_bound==max(maximum(v.lower_bound for v in values(bc.lower)),bc.relaxation.bound) && bc.lower_bound<=bc.upper_bound
    @test bc.relaxation.bound<=bc.upper_bound
end
