using Test,FormulationLab,JuMP,Clarabel,Ipopt,LinearAlgebra
include("mvlv_fixtures.jl")

# Largest part of a physical state (relative) that the local coordinates of a
# clique cannot represent, when those coordinates are chosen from basis N.
# T spans the circuit's states and comes from an independent computation.
function _cut_off_fraction(N,T,cliques)
    worst=0.0
    for q in cliques
        C=N[q,:];s=svdvals(C)
        r=count(>(maximum(size(C))*eps()*maximum(s;init=0.0)),s)
        selected=qr(Matrix(C'),ColumnNorm()).p[1:r]
        E=T[q,:]-(C/C[selected,:])*T[q[selected],:]
        worst=max(worst,maximum(abs,E)/maximum(abs,T[q,:]))
    end
    worst
end

@testset "Sparse null-space basis on an earthed MV/LV feeder" begin
    net=_mvlv_case(48;device_every=2,earth_every=1,section_m=5.0,charging_S=1e-9)
    for state_scaling in (:global,:voltage_region), basis in (:auto,:sparse)
        b=build_sdp_opf(net,nothing;options=SDPOptions(;basis,state_scaling,s_base=1e5,
            objective=:source_import,decomposition=:chordal,consistency=:local,audit=true))
        d=b.numerical_diagnostics
        @test d[:sparse_basis_method]==:lu
        @test d[:sparse_basis_growth]<10
        @test d[:sparse_basis_residual]<1e-12
        if basis==:auto && state_scaling==:global
            A=b.model.ext[:ac_audit].equations
            T=nullspace(Matrix{ComplexF64}(A)) # SVD, independent of QR and LU
            cliques=b.moment.cliques
            @test _cut_off_fraction(FormulationLab._sdp_lu_basis(A),T,cliques)<1e-10
            # The feeder must keep exposing the cause of the QR basis fault, its
            # huge entries (3.8e10). The error they cause is accumulated rounding
            # and varies with the Julia version (1e-8 to 4e-5), so it is not tested.
            @test maximum(abs,FormulationLab._sdp_qr_basis(A))>1e9
        end
    end
    # Any multipliers give a valid bound, so a short solve is enough.
    net=_mvlv_case(48;device_every=2,section_m=5.0)
    nlp=solve_ivr_nlp_opf(build_ivr_nlp_opf(net,Ipopt.Optimizer;options=IVRNLPOptions(s_base=1e5,objective=:source_import)))
    @test nlp.solve.optimal
    r=sdp_lower_bound(net,Clarabel.Optimizer;options=(s_base=1e5,objective=:source_import),
        solver_options=merge(sdp_bound_solver_options(:clarabel),(max_iter=25,)))
    @test r.build.numerical_diagnostics[:sparse_basis_method]==:lu
    @test isfinite(r.bound)
    @test r.bound<=nlp.objective*(1+1e-6)
end

@testset "Sparse basis selection" begin
    # A chain whose first unknown has a tiny coefficient, as with line charging.
    n=8;A=zeros(ComplexF64,n,n+2)
    for k in 1:n
        A[k,k]=1e-8;A[k,k+1]=1;A[k,k+2]=0.5im
        A[k,:]./=norm(A[k,:])
    end
    N=FormulationLab._sdp_lu_basis(A)
    @test size(N)==(n+2,2)
    @test norm(A*N,Inf)<1e-13
    @test maximum(abs,N)<1e3
    # Dependent equations do not change the null space.
    M=FormulationLab._sdp_lu_basis([A;A[3:3,:]])
    @test size(M)==(n+2,2)
    @test norm(A*M,Inf)<1e-13
    # A well-conditioned network keeps the QR basis.
    B=ComplexF64[1 -1 0 0;0 1 -1 0]./sqrt(2);d=Dict{Symbol,Any}()
    @test FormulationLab._sdp_sparse_basis(B,d)==FormulationLab._sdp_qr_basis(B)
    @test d[:sparse_basis_method]==:qr
end

@testset "Ampacity current units" begin
    net=_mvlv_case(48;device_every=2,section_m=5.0)
    nominal=Dict(b=>(b in ("src","hv") ? 6350.0 : 240.0) for b in keys(net["bus"]))
    units(n)=FormulationLab._sdp_zone_currents(n,nominal)
    lv=Set(b for b in keys(net["bus"]) if startswith(b,"b"))
    # Only the low-voltage zone gets a unit: the largest rating of its lines.
    @test units(net)==Dict(b=>250.0 for b in lv)
    # A line's own rating takes precedence over its linecode's.
    own=deepcopy(net);own["line"]["l1"]["i_max"]=fill(400.0,4)
    @test units(own)["b48"]==400.0
    # Power ratings are divided by the zone voltage.
    power=deepcopy(net);delete!(power["linecode"]["lv"],"i_max");power["linecode"]["lv"]["s_max"]=fill(24e3,4)
    @test units(power)["b0"]≈100.0
    # Without line ratings the transformer rating is used, else no unit.
    unrated=deepcopy(net);delete!(unrated["linecode"]["lv"],"i_max")
    @test units(unrated)["b0"]≈315e3/(3*240)
    delete!(unrated["transformer"]["delta_wye"]["tx"],"s_rating")
    @test isempty(units(unrated))
    # A zone above 1 kV keeps the unit of s_base.
    @test isempty(FormulationLab._sdp_zone_currents(net,Dict(b=>6350.0 for b in keys(net["bus"]))))

    # The units change coordinates, not the network, the relaxation or the bound.
    original=deepcopy(net)
    a,b=(build_sdp_opf(net,nothing;options=SDPOptions(;state_scaling,s_base=1e6,objective=:source_import,
        decomposition=:chordal,consistency=:local)) for state_scaling in (:voltage_region,:ampacity))
    @test net==original
    @test b.numerical_diagnostics[:state_scaling].ampacity_buses==length(lv)
    @test b.numerical_diagnostics[:state_scaling].maximum<a.numerical_diagnostics[:state_scaling].maximum
    @test a.numerical_diagnostics[:clique_orders]==b.numerical_diagnostics[:clique_orders]
end
