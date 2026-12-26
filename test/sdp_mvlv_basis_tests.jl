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
            # The feeder must keep exposing the fault of the QR basis.
            @test _cut_off_fraction(FormulationLab._sdp_qr_basis(A),T,cliques)>1e-6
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
