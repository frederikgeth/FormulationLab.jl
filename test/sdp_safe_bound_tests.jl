# Safe bound of IVRSDP (`numerical_diagnostics[:safe_bound]`) and the entry box
# it relies on (`model.ext[:oa_entry_box]`): the box must contain the lift of
# every AC-feasible point, and the bound must not exceed the AC optimum.
using Test, FormulationLab, Clarabel, LinearAlgebra, JuMP, Ipopt
isdefined(@__MODULE__,:linivr_case) || include("../examples/linivr_cases.jl")
isdefined(@__MODULE__,:_l3f_case) || include("lindist3flow_fixtures.jl")

const _SB_TIGHT=(print_level=0,tol=1e-10,constr_viol_tol=1e-10)
_sb_nlp(net,sb)=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=IVRNLPOptions(s_base=sb,objective=:source_import))
_sb_point(r)=ACPoint(voltage=r.voltage_candidate,currents=r.current_candidate)
_sb_in(x,(lo,hi);tol=1e-7)=lo-tol*(1+abs(lo))<=x<=hi+tol*(1+abs(hi))
# Delta loads with a declared line-to-line floor (without it the delta coil
# currents have no magnitude bound and no entry box exists; tested below).
function _sb_delta_case()
    net=linivr_case(segments=2,delta=true,loading=1.5)
    for k in 1:2;net["bus"]["b$k"]["vpp_min"]=fill(300.,3);end
    net
end
const _SB_CASES=[("two-bus",_l3f_case(),1e4),("unbalanced four-wire",linivr_case(segments=3),1e4),
    ("delta",_sb_delta_case(),1e4)]

# Feasible AC points with active limits: the NLP with deterministic "random"
# linear objectives over the state (phases spread by the golden angle).
function _sb_extreme_points(net,sb;count=3)
    pts=ACPoint[]
    for t in 1:count
        ex=_sb_nlp(net,sb)
        obj=JuMP.AffExpr(0.0)
        for (k,zk) in enumerate(ex.state)
            zk isa Number && continue
            c=cis(2.399963*(k+7t))*(1+0.5sin(3k+t))
            JuMP.add_to_expression!(obj,real(conj(c)*zk))
        end
        JuMP.@objective(ex.model,Min,obj)
        r=FormulationLab.solve_ivr_nlp_opf(ex;solver_options=_SB_TIGHT)
        r.solve.optimal && push!(pts,_sb_point(r))
    end
    pts
end

@testset "IVRSDP safe bound: entry box contains AC points; bound ≤ AC optimum" begin
    for (name,net,sb) in _SB_CASES
        r=FormulationLab.solve_ivr_nlp_opf(_sb_nlp(net,sb);solver_options=_SB_TIGHT)
        @test r.solve.optimal
        exact=r.objective
        b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=sb,objective=:source_import,audit=true))
        @test b.numerical_diagnostics[:safe_bound_box]==:recorded
        res=solve_sdp_opf(b;solver_options=(verbose=false,))
        s=res.numerical_diagnostics[:safe_bound]
        @test !haskey(res.numerical_diagnostics,:safe_bound_error)
        @test s!==nothing && s.finite && s.unboxed==0                  # finite: no vacuous pass
        @test s.bound<=exact+1e-7*abs(exact)
        @test s.bound>=exact-1e-3*abs(exact)                             # and tight on these cases
        # (a) the exact AC optimum, lifted, lies in the full safe-bound box.
        box=FormulationLab._oa_model_box(b.model);eb=b.model.ext[:oa_entry_box]
        cr=containment_report(b,_sb_point(r))
        @test cr.max_constraint_violation<1e-6
        @test all(v->_sb_in(cr.values[v],box[v]),keys(cr.values))
        # (b) feasible points with active limits: every recorded PSD-block entry
        # of the lifted point lies in the entry box.
        pts=_sb_extreme_points(net,sb)
        @test length(pts)>=2
        active=false
        for p in pts
            c=containment_report(b,p)
            @test c.max_constraint_violation<1e-6
            @test all(v->_sb_in(c.values[v],eb[v]),filter(v->haskey(c.values,v),collect(keys(eb))))
            @test all(v->_sb_in(c.values[v],box[v]),keys(c.values))
            active|=c.max_bound_violation_pu>-1e-5
        end
        @test active                                                       # some limit was active
    end
end

@testset "IVRSDP safe bound for cone=:hermitian and decomposition=:dense" begin
    for (name,net,sb) in _SB_CASES[2:3]
        exact=FormulationLab.solve_ivr_nlp_opf(_sb_nlp(net,sb);solver_options=_SB_TIGHT).objective
        pts=_sb_extreme_points(net,sb)
        for opts in ((cone=:hermitian,),(decomposition=:dense,),(decomposition=:chordal,consistency=:local),
                     (decomposition=:chordal,consistency=:shared))
            b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(;s_base=sb,objective=:source_import,audit=true,opts...))
            @test b.numerical_diagnostics[:safe_bound_box]==:recorded
            eb=b.model.ext[:oa_entry_box]
            @test !isempty(eb)
            # Plain Clarabel can stop far from the optimum on the shared-moment form.
            s=solve_sdp_opf(b;solver_options=oa_solver_options(:clarabel)).numerical_diagnostics[:safe_bound]
            # Valid, finite and tight (Hermitian PSD multipliers are projected too).
            @test s!==nothing && s.finite && s.bound<=exact+1e-7*abs(exact) && s.bound>=exact-1e-3*abs(exact)
            # Lifted AC points with active limits lie in the entry box on this path too.
            for p in pts
                c=containment_report(b,p)
                @test c.max_constraint_violation<1e-6
                @test all(v->_sb_in(c.values[v],eb[v]),filter(v->haskey(c.values,v),collect(keys(eb))))
            end
        end
    end
end

@testset "Entry box: diagonal real parts are non-negative" begin
    # Small 2×2 block (two-bus case) and a HermitianPSDCone block.
    for (net,opts) in ((_l3f_case(),(;)),(linivr_case(segments=3),(cone=:hermitian,decomposition=:dense)))
        b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(;s_base=1e4,objective=:source_import,opts...))
        H=b.moment;eb=b.model.ext[:oa_entry_box]
        @test H isa AbstractMatrix && size(H,1)>=2
        for a in axes(H,1),c in axes(H,2)
            re=collect(keys(real(H[a,c]).terms));im_=collect(keys(imag(H[a,c]).terms))
            length(re)==1 && @test eb[only(re)][1]==(a==c ? 0.0 : -eb[only(re)][2])
            length(im_)==1 && @test eb[only(im_)][1]==-eb[only(im_)][2]
        end
        @test all(a->eb[only(keys(real(H[a,a]).terms))][1]==0.0,axes(H,1))
    end
end

@testset "Safe bound: missing box, skip switch, and recorded errors" begin
    net=linivr_case(segments=2,delta=true,loading=1.5)      # no line-to-line floor
    b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=1e4,objective=:source_import))
    @test b.numerical_diagnostics[:safe_bound_box]==:missing
    @test b.numerical_diagnostics[:safe_bound_unboxed_blocks]>=1
    s=solve_sdp_opf(b;solver_options=(verbose=false,)).numerical_diagnostics[:safe_bound]
    @test s!==nothing && !s.finite                                  # reported, not hidden
    r=solve_sdp_opf(b;solver_options=(verbose=false,),safe_bound=false)
    @test r.numerical_diagnostics[:safe_bound]===nothing && !haskey(r.numerical_diagnostics,:safe_bound_error)
    # A failing safe bound does not fail the solve; the message is recorded.
    b.model.ext[:oa_entry_box]=42                            # corrupt: the safe bound throws
    r=solve_sdp_opf(b;solver_options=(verbose=false,))
    @test r.solve.termination_status!="OPTIMIZE_NOT_CALLED"
    @test r.numerical_diagnostics[:safe_bound]===nothing
    @test r.numerical_diagnostics[:safe_bound_error] isa String
    delete!(b.model.ext,:oa_entry_box)
    r=solve_sdp_opf(b;solver_options=(verbose=false,))
    @test !haskey(r.numerical_diagnostics,:safe_bound_error)        # cleared on the next solve
end

@testset "Reduced-coordinate bound: valid for z = N y, refused without a left inverse" begin
    m=JuMP.Model();N=ComplexF64[1 0;1 1;0 2im;1e-3 1]
    mz=[1.0,2.0,3.0,4.0];m.ext[:sdp_magnitudes]=mz
    yb=FormulationLab._sdp_reduced_bound(m,N)
    @test yb!==nothing && length(yb)==2
    # every y with |N y| ≤ m componentwise satisfies |y| ≤ yb (sampled)
    hits=0;ok=true
    for t in 1:2000
        y=[ComplexF64(sin(7t),cos(11t)),ComplexF64(cos(5t),sin(3t))]*0.8
        all(abs.(N*y).<=mz) || continue
        hits+=1;ok&=all(abs.(y).<=yb)
    end
    @test hits>100 && ok
    @test all(yb.<=10)                                                 # not vacuous
    m.ext[:sdp_magnitudes]=[1.0,Inf,3.0,4.0]
    @test FormulationLab._sdp_reduced_bound(m,N)===nothing          # infinite magnitude used
    # Magnitude propagation: |z1| ≤ 1 fixed, z2 = z1/2 (row z1 − 2 z2 = 0).
    mb=FormulationLab._sdp_magnitude_bounds(2,[(Dict(1=>1.0+0im,2=>-2.0+0im),0.0)],Dict(1=>1.0+0im))
    @test 0.5<=mb[2]<=0.5*(1+1e-14) && 1.0<=mb[1]<=1+1e-14
end

@testset "Size-policy clique merge keeps running intersection and the limit" begin
    # Moderately sized synthetic feeder: a 300-node tree with triangle supports.
    n=300;supports=Vector{Int}[]
    for k in 2:n
        p=max(1,k-1-(k*7)%5)
        push!(supports,[p,k]);k>2 && k%3==0 && push!(supports,[p,k,k-2])
    end
    cliques,parents=FormulationLab._sdp_cliques(n,supports)
    for limit in (4,8,16)
        merged,ps=FormulationLab._sdp_merge_cliques(cliques,parents,limit)
        @test length(merged)<length(cliques)
        @test all(length(c)<=max(limit,maximum(length,cliques)) for c in merged)
        @test all(any(issubset(s,c) for c in merged) for s in supports)
        @test ps[1]==0 && all(1<=ps[i]<i for i in 2:length(merged))
        seen=Set(merged[1]);rip=true
        for i in 2:length(merged)
            rip&=issubset(intersect(merged[i],seen),merged[ps[i]]);union!(seen,merged[i])
        end
        @test rip
    end
end

@testset "IVRSDP: a zero-power coil keeps its zero-current face" begin
    net=linivr_case(segments=3)
    ld=first(values(net["load"]))
    for k in ("p_nom","q_nom");ld[k]=copy(ld[k]);ld[k][2]=0.0;end
    b=build_sdp_opf(net,Clarabel.Optimizer;options=SDPOptions(s_base=1e4,objective=:source_import))
    @test b.numerical_diagnostics[:face_equations]>=1
    s=solve_sdp_opf(b;solver_options=(verbose=false,)).numerical_diagnostics[:safe_bound]
    exact=FormulationLab.solve_ivr_nlp_opf(_sb_nlp(net,1e4);solver_options=_SB_TIGHT).objective
    @test s!==nothing && s.finite && s.bound<=exact+1e-7*abs(exact)
end
