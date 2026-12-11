# Joint current–voltage lift against separate delta blocks (docs/src/ivrsdp_method.md).
#
#   julia --project=test/integration examples/oa/delta_block_experiment.jl [OUTPUT.json]
#
# A two-bus, three-wire network: a fixed balanced source at bus 0, one line with
# a full series impedance matrix, and at bus 1 a delta constant-power load and a
# delta generator with a dispatch box. Three numbers are compared per instance:
#
#   joint     eliminate the linear laws (KCL, source ratios), lift the reduced
#             state: every product of KCL with a coordinate holds (AM = 0).
#   separate  a voltage matrix W and one matrix per delta device of bus voltages
#             and coil currents, sharing the bus-voltage block; KCL enters only
#             as the per-phase power balance (the diagonal of KCL × conj(U1)).
#   full      one PSD matrix over the whole state (U0, U1, JL, Jg) with the
#             rows of `separate`. By the completion theorem it should equal
#             `separate`: the difference to `joint` is then due to the KCL
#             products, not to joint semidefiniteness.
#   local     Ipopt on the nonconvex model, best of several starts (an upper
#             bound; not verified).
#
# Quantities are in per unit. Solver values are numerical (Clarabel, default
# tolerances); nothing here is a safe or verified bound.
using JuMP, Clarabel, Ipopt, LinearAlgebra, JSON3
using FormulationLab: oa_solver_options

const IMAX2=4.0                              # bound on squared coil current magnitudes
conic_model()=(m=Model(Clarabel.Optimizer);for (k,v) in pairs(oa_solver_options(:clarabel));set_attribute(m,string(k),v);end;m)
result(m)=(value=objective_value(m),dual=dual_objective_value(m),status=string(termination_status(m)))

const α=cis(2π/3)
const U0=[1.0+0im,α^2,α]
const D=[1.0 -1 0;0 1 -1;-1 0 1]          # terminal voltages -> coil voltages

line_admittance(scale)=inv(scale*ComplexF64[0.05+0.10im 0.015+0.04im 0.012+0.035im;
                                            0.015+0.04im 0.055+0.11im 0.014+0.038im;
                                            0.012+0.035im 0.014+0.038im 0.048+0.095im])

"Lifted rows common to both relaxations, from products P(a,b) standing for a*b'."
function add_rows!(m,Y,sL,pmax,vmin,vmax;W00,W01,W11,XL,Xg)
    @variable(m,0<=pg[k=1:3]<=pmax[k])
    SL=diag(D*XL);Sg=diag(D*Xg)            # coil powers into the devices
    @constraint(m,[k=1:3],real(SL[k])==real(sL[k]));@constraint(m,[k=1:3],imag(SL[k])==imag(sL[k]))
    @constraint(m,[k=1:3],real(Sg[k])==-pg[k]);@constraint(m,[k=1:3],imag(Sg[k])==0)
    @constraint(m,[k=1:3],vmin^2<=real(W11[k,k])<=vmax^2)
    @objective(m,Min,real(tr((W00-W01)*Y')))     # active power leaving the source
end

function joint(Y,sL,pmax,vmin,vmax)
    # state z = (U0, U1, JL, Jg); KCL: Y(U0-U1) - D'(JL+Jg) = 0; source ratios
    A=zeros(ComplexF64,5,12)
    A[1:3,1:3]=Y;A[1:3,4:6]=-Y;A[1:3,7:9]=-D';A[1:3,10:12]=-D'
    A[4,1]=-U0[2];A[4,2]=1;A[5,1]=-U0[3];A[5,3]=1
    N=nullspace(A);n=size(N,2)
    m=conic_model()
    @variable(m,H[1:n,1:n] in HermitianPSDCone())
    M=N*H*N'
    @constraint(m,real(M[1,1])==1)
    @constraint(m,[k=7:12],real(M[k,k])<=IMAX2)
    add_rows!(m,Y,sL,pmax,vmin,vmax;W00=M[1:3,1:3],W01=M[1:3,4:6],W11=M[4:6,4:6],XL=M[4:6,7:9],Xg=M[4:6,10:12])
    optimize!(m)
    result(m)
end

function separate(Y,sL,pmax,vmin,vmax)
    m=conic_model()
    @variable(m,W[1:6,1:6] in HermitianPSDCone())
    @variable(m,BL[1:6,1:6] in HermitianPSDCone())      # [U1; JL][U1; JL]'
    @variable(m,Bg[1:6,1:6] in HermitianPSDCone())      # [U1; Jg][U1; Jg]'
    fix0=U0*U0'
    for i in 1:3,j in i:3
        @constraint(m,real(W[i,j])==real(fix0[i,j]));i==j || @constraint(m,imag(W[i,j])==imag(fix0[i,j]))
        for B in (BL,Bg)
            @constraint(m,real(B[i,j])==real(W[3+i,3+j]));i==j || @constraint(m,imag(B[i,j])==imag(W[3+i,3+j]))
        end
    end
    @constraint(m,[k=4:6],real(BL[k,k])<=IMAX2);@constraint(m,[k=4:6],real(Bg[k,k])<=IMAX2)
    W00,W01,W11=W[1:3,1:3],W[1:3,4:6],W[4:6,4:6];XL,Xg=BL[1:3,4:6],Bg[1:3,4:6]
    # per-phase power balance at bus 1: diag(I_line U1') = diag(D'(JL+Jg) U1')
    lhs=diag(Y*(W01-W11));rhs=diag(D'*(XL'+Xg'))
    @constraint(m,[k=1:3],real(lhs[k])==real(rhs[k]));@constraint(m,[k=1:3],imag(lhs[k])==imag(rhs[k]))
    add_rows!(m,Y,sL,pmax,vmin,vmax;W00,W01,W11,XL,Xg)
    optimize!(m)
    result(m)
end

function full(Y,sL,pmax,vmin,vmax)
    m=conic_model()
    @variable(m,M[1:12,1:12] in HermitianPSDCone())
    fix0=U0*U0'
    for i in 1:3,j in i:3
        @constraint(m,real(M[i,j])==real(fix0[i,j]));i==j || @constraint(m,imag(M[i,j])==imag(fix0[i,j]))
    end
    @constraint(m,[k=7:12],real(M[k,k])<=IMAX2)
    W00,W01,W11=M[1:3,1:3],M[1:3,4:6],M[4:6,4:6];XL,Xg=M[4:6,7:9],M[4:6,10:12]
    lhs=diag(Y*(W01-W11));rhs=diag(D'*(XL'+Xg'))
    @constraint(m,[k=1:3],real(lhs[k])==real(rhs[k]));@constraint(m,[k=1:3],imag(lhs[k])==imag(rhs[k]))
    add_rows!(m,Y,sL,pmax,vmin,vmax;W00,W01,W11,XL,Xg)
    optimize!(m)
    result(m)
end

function local_optimum(Y,sL,pmax,vmin,vmax)
    best=Inf
    for (shift,g0) in ((0.0,0.0),(0.0,1.0),(-0.05,0.5),(0.05,0.5))
        m=Model(Ipopt.Optimizer);set_silent(m);set_attribute(m,"tol",1e-10)
        @variable(m,ur[k=1:3],start=real(U0[k]*cis(shift)));@variable(m,ui[k=1:3],start=imag(U0[k]*cis(shift)))
        @variable(m,jr[1:6],start=0.0);@variable(m,ji[1:6],start=0.0)
        @variable(m,0<=pg[k=1:3]<=pmax[k],start=g0*pmax[k])
        U1=ur.+im.*ui;JL=jr[1:3].+im.*ji[1:3];Jg=jr[4:6].+im.*ji[4:6]
        kcl=Y*(U0-U1)-D'*(JL+Jg)
        @constraint(m,real.(kcl).==0);@constraint(m,imag.(kcl).==0)
        uc=D*U1
        for k in 1:3
            sl=uc[k]*conj(JL[k]);sg=uc[k]*conj(Jg[k])
            @constraint(m,real(sl)==real(sL[k]));@constraint(m,imag(sl)==imag(sL[k]))
            @constraint(m,real(sg)==-pg[k]);@constraint(m,imag(sg)==0)
            @constraint(m,vmin^2<=ur[k]^2+ui[k]^2<=vmax^2)
            @constraint(m,jr[k]^2+ji[k]^2<=IMAX2);@constraint(m,jr[3+k]^2+ji[3+k]^2<=IMAX2)
        end
        @objective(m,Min,real(sum(U0[k]*conj((Y*(U0-U1))[k]) for k in 1:3)))
        optimize!(m)
        is_solved_and_feasible(m;allow_local=true) && (best=min(best,objective_value(m)))
    end
    best
end

function run(out)
    rows=Any[]
    patterns=([1.0,1.0,1.0],[1.0,0.3,0.1],[0.05,1.0,0.05])   # balanced, unbalanced, mostly one coil
    for zs in (1.0,3.0),ls in (0.1,0.3),gs in (0.1,0.4,0.7,1.0),(pi_,pat) in enumerate(patterns),vmax in (1.05,1.10)
        Y=line_admittance(zs);sL=ls.*pat.*(1+0.3im);pmax=gs.*reverse(pat)
        j=joint(Y,sL,pmax,0.9,vmax);s=separate(Y,sL,pmax,0.9,vmax);f=full(Y,sL,pmax,0.9,vmax);l=local_optimum(Y,sL,pmax,0.9,vmax)
        push!(rows,Dict("z_scale"=>zs,"load_scale"=>ls,"gen_scale"=>gs,"pattern"=>pi_,"v_max"=>vmax,
            "joint"=>j.value,"joint_dual"=>j.dual,"joint_status"=>j.status,"separate"=>s.value,"separate_dual"=>s.dual,"separate_status"=>s.status,"full"=>f.value,"full_status"=>f.status,"local"=>isfinite(l) ? l : nothing))
    end
    good(st)=st in ("OPTIMAL","ALMOST_OPTIMAL")
    ok=[r for r in rows if good(r["joint_status"]) && good(r["separate_status"]) && r["local"]!==nothing]
    noise=maximum(max(abs(r["joint"]-r["joint_dual"]),abs(r["separate"]-r["separate_dual"])) for r in ok)
    diff=[r["joint"]-r["separate"] for r in ok]
    gapj=[r["local"]-r["joint"] for r in ok];gaps=[r["local"]-r["separate"] for r in ok]
    println(length(rows)," instances, ",length(ok)," usable; statuses OPTIMAL: joint ",count(r->r["joint_status"]=="OPTIMAL",rows),", separate ",count(r->r["separate_status"]=="OPTIMAL",rows))
    println("largest primal-dual objective difference (solver noise, pu): ",noise)
    println("joint - separate (pu): min ",minimum(diff)," max ",maximum(diff)," count > 1e-4: ",count(>(1e-4),diff))
    println("full - separate  (pu): max abs ",maximum(abs(r["full"]-r["separate"]) for r in ok))
    println("local - joint    (pu): max ",maximum(gapj)," count > 1e-4: ",count(>(1e-4),gapj))
    println("local - separate (pu): max ",maximum(gaps)," count > 1e-4: ",count(>(1e-4),gaps))
    out===nothing || open(io->JSON3.pretty(io,rows),out,"w")
    rows
end
if abspath(PROGRAM_FILE)==@__FILE__
    run(isempty(ARGS) ? nothing : ARGS[1])
end
