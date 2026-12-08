# Rounding-aware lower bounds on the global optimum from a local IVRNLP solution
# (findings 42–45). Neither is a certificate of global optimality.
#
# IVRNLP is a QCQP. For sign-projected multipliers y of its quadratic rows,
# f(x) ≥ L(x,y) = f(x) − Σ yᵢ(gᵢ(x) − bᵢ) for every feasible x. Feasible points
# satisfy the linear equalities Ax = b exactly, so x = x₀ + Zw with x₀ the local
# solution corrected onto Ax = b and Z a null-space basis. With H the constant
# Lagrangian Hessian and g₀ = ∇L(x₀) = Σ νₖaₖ + Aᵀμ + r (νₖ the sign-projected
# multipliers of the linear inequalities and variable bounds kept as
# constraints, r the residual):
#   L(x) ≥ L(x₀) − Σ νₖ(aₖᵀx₀ − rhsₖ) − ‖Zᵀr‖·R − ½(max(0,−λmin(ZᵀHZ)) + ε)·R² − δ − ρ,
# with R ≥ ‖w‖ over a box (IVROA's declared and propagated bounds), ε for
# eigenvalue rounding, δ for the inexact null space and ρ for summation
# rounding. If ZᵀHZ ⪰ 0 the bound is tight against the candidate objective.
#
# Status (see frederikgeth/BMOPFTools.jl#590 for a fully verified design): this
# is a *lower bound with partly estimated error terms, not a verified one*.
# The eigensolver and formation errors of ZᵀHZ, the dense-path inverse norm and
# the summation term ρ are estimates, not bounds. Further gaps: the
# null-space residual is measured in approximate QR coordinates (Q's rounding is
# not covered); ρ uses magnitudes of the assembled coefficients (cancellation
# during assembly is not covered); the box relies on IVROA's bound pipeline,
# whose quadratic-row implications are not proved on the stored coefficients.
# The candidate objective is *not* a verified upper bound (the candidate may be
# infeasible within solver tolerance), so a small gap is not a proof of global
# optimality.

function _nlpc_quad(f,idx,n)
    I=Int[];J=Int[];V=Float64[];q=zeros(n);c=0.0
    aff=f isa JuMP.QuadExpr ? f.aff : (f isa JuMP.VariableRef ? 1.0*f : f)
    c+=aff.constant
    for (v,a) in aff.terms;haskey(idx,v) ? (q[idx[v]]+=a) : (c+=a*JuMP.fix_value(v));end
    if f isa JuMP.QuadExpr
        for (p,a) in f.terms
            ia=get(idx,p.a,0);ib=get(idx,p.b,0)
            if ia>0 && ib>0
                if ia==ib;push!(I,ia);push!(J,ia);push!(V,2a) else push!(I,ia);push!(J,ib);push!(V,a);push!(I,ib);push!(J,ia);push!(V,a) end
            elseif ia>0;q[ia]+=a*JuMP.fix_value(p.b)
            elseif ib>0;q[ib]+=a*JuMP.fix_value(p.a)
            else c+=a*JuMP.fix_value(p.a)*JuMP.fix_value(p.b) end
        end
    end
    SparseArrays.sparse(I,J,V,n,n),q,c
end
_nlpc_off(s,y)=s isa JuMP.MOI.Interval ? _oa_set_offset(s,y) : _oa_set_offset(s)

"""
    nlp_multiplier_lower_bound(build::IVRNLPBuild; method=:sparse) -> NamedTuple

Rounding-aware lower bound on the global optimum of the IVRNLP problem in
`build`, from its current (locally optimal) solution and constraint duals,
without any relaxation solve. Fields: `lower_bound` and `objective` (SI
objective units, W; `objective` is the *candidate's* objective, not a verified
upper bound), `gap_percent` (candidate objective vs lower bound), `min_eigenvalue`
(of the reduced Lagrangian Hessian ZᵀHZ; ≥ 0 up to rounding means the bound is
tight against the candidate), `nullity`, `terms` (margin contributions, model
units), `verified=false`, `upper_bound_verified=false`, `seconds`.

Not a fully verified bound (see the file header and frederikgeth/BMOPFTools.jl#590):
treat the result as a high-quality numerical estimate of a valid lower bound.

`method=:sparse` (default) builds Z from a sparse QR with column pivoting
(Z = P[−R₁₁⁻¹R₁₂; I]); its null-space margin bounds ‖R₁₁⁻¹‖₂ via the comparison
matrix of R₁₁ (two triangular solves on non-negative data), but the residual is
measured in approximate QR coordinates. `method=:dense` uses an SVD
(orthonormal Z), practical only for small models. The bound is valid for any multipliers; it is
useful when ZᵀHZ ⪰ 0, i.e. where the problem is "convex on the affine set".
"""
function nlp_multiplier_lower_bound(build::IVRNLPBuild;method::Symbol=:sparse)
    method in (:sparse,:dense) || throw(ArgumentError("method must be :sparse or :dense"))
    t0=time();m=build.model
    JuMP.has_values(m) && JuMP.has_duals(m) || throw(ArgumentError("solve the IVRNLP build first (primal values and duals required)"))
    vars=[v for v in JuMP.all_variables(m) if !JuMP.is_fixed(v)];idx=Dict(v=>i for (i,v) in enumerate(vars));n=length(vars)
    xs=[JuMP.value(v) for v in vars]
    H,ql,cl=_nlpc_quad(JuMP.objective_function(m),idx,n)
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.QuadExpr || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            o=JuMP.constraint_object(c);y=_oa_proj_dual(Float64(JuMP.dual(c)),o.set);y==0 && continue
            Q,q,c0=_nlpc_quad(o.func,idx,n)
            H=H-y*Q;ql.-=y.*q;cl-=y*(c0-_nlpc_off(o.set,y))
        end
    end
    Arows=SparseArrays.SparseVector{Float64,Int}[];bvec=Float64[]
    lin=Tuple{SparseArrays.SparseVector{Float64,Int},Float64,Float64}[]
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.AffExpr || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            o=JuMP.constraint_object(c);a=SparseArrays.spzeros(n);k=o.func.constant
            for (v,co) in o.func.terms;haskey(idx,v) ? (a[idx[v]]+=co) : (k+=co*JuMP.fix_value(v));end
            if o.set isa JuMP.MOI.EqualTo
                SparseArrays.nnz(a)>0 && (push!(Arows,a);push!(bvec,o.set.value-k))
            else
                y=_oa_proj_dual(Float64(JuMP.dual(c)),o.set);y==0 || push!(lin,(a,_nlpc_off(o.set,y)-k,y))
            end
        end
    end
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.VariableRef || continue
        Sn<:Union{JuMP.MOI.GreaterThan,JuMP.MOI.LessThan,JuMP.MOI.Interval} || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            o=JuMP.constraint_object(c);haskey(idx,o.func) || continue
            y=_oa_proj_dual(Float64(JuMP.dual(c)),o.set);y==0 && continue
            a=SparseArrays.spzeros(n);a[idx[o.func]]=1.0;push!(lin,(a,_nlpc_off(o.set,y),y))
        end
    end
    A=isempty(Arows) ? SparseArrays.spzeros(0,n) : SparseArrays.sparse(reduce(hcat,Arows)');b=bvec
    lingrad=isempty(lin) ? zeros(n) : Vector(sum(y.*a for (a,_,y) in lin))
    if method==:dense
        Ad=Matrix(A);Sv=svd(Ad;full=true);tol=maximum(size(Ad))*eps()*maximum(Sv.S;init=0.0);rk=count(>(tol),Sv.S)
        Z=Sv.V[:,rk+1:end];invnorm=rk>0 ? 1/Sv.S[rk] : 1.0
        x0=xs-pinv(Ad)*(Ad*xs-b);nonbasic=collect(1:n);orth=true
    else
        Fq=qr(A);rk=rank(Fq);pc=Fq.pcol;Rm=Fq.R[1:rk,:]
        R11=UpperTriangular(Rm[:,1:rk]);R12=Rm[:,rk+1:end]
        T=R11\Matrix(R12)
        Z=zeros(n,n-rk);Z[pc[1:rk],:]=-T;for k in 1:n-rk;Z[pc[rk+k],k]=1.0;end
        e=b-A*xs;qe=(Fq.Q'*(e[Fq.prow]))[1:rk]
        x0=copy(xs);x0[pc[1:rk]].+=R11\qe
        nonbasic=pc[rk+1:end];orth=false
        # Verified ‖R11⁻¹‖₂: for triangular R, |R⁻¹| ≤ M(R)⁻¹ entrywise with the
        # comparison matrix M (|diag|, −|offdiag|) (Higham, Accuracy and
        # Stability, Thm 8.12), so ‖R⁻¹‖₂ ≤ √(‖R⁻¹‖₁‖R⁻¹‖∞) ≤ √(‖M⁻ᵀe‖∞‖M⁻¹e‖∞).
        # Both solves have non-negative data (no cancellation); (1+4r·eps) covers rounding.
        Rs=SparseArrays.sparse(parent(R11))
        Mc=-abs.(Rs);for i in 1:rk;Mc[i,i]=abs(Rs[i,i]);end
        MU=UpperTriangular(Mc);onev=ones(rk)
        invnorm=sqrt(maximum(MU\onev;init=0.0)*maximum(MU'\onev;init=0.0))*(1+4rk*eps())
        # null-space residual of the computed T (in the R coordinates)
        resT=norm(parent(R11)*T-Matrix(R12))*(1+4rk*eps())
    end
    eqres=norm(A*x0-b,Inf)
    L0=0.5*dot(x0,H*x0)+dot(ql,x0)+cl
    g0=H*x0+ql
    comp=sum(y*(dot(a,x0)-rhs) for (a,rhs,y) in lin;init=0.0)
    zr=norm(Z'*(g0-lingrad))
    λ=eigvals(Symmetric(Z'*(H*Z)));λmin=isempty(λ) ? 0.0 : λ[1];normM=maximum(abs,λ;init=0.0)
    # Weyl: λmin(exact ZᵀHZ) ≥ λmin(computed) − (rounding in forming M) − (eigensolver
    # backward error): γ·‖|Z|ᵀ|H||Z|‖_F with γ=(n+2)eps, plus 10·k·eps·‖M‖.
    aZ=abs.(Z);formerr=isempty(λ) ? 0.0 : (n+2)*eps()*norm(aZ'*(abs.(H)*aZ))
    εeig=formerr+10*length(λ)*eps()*max(normM,1.0)
    # box valid for every feasible point: IVROA declared + propagated bounds
    ivr=build.options;net=build.network
    exb=build_ivr_nlp_opf(net,nothing;options=ivr);ch=_oa_channels(exb,OAOptions(ivr=ivr));B=OABounds()
    _oa_declared!(B,exb,ch);_oa_propagate!(B,exb,ch)
    byk=Dict(_oa_key(w)=>JuMP.name(w) for w in JuMP.all_variables(exb.model))
    all(v->get(byk,_oa_key(v),"")==JuMP.name(v),vars) || error("bound box does not align with the solved model")
    lo=[get(B.variables,_oa_key(v),(-Inf,Inf))[1] for v in vars];hi=[get(B.variables,_oa_key(v),(-Inf,Inf))[2] for v in vars]
    unboxed=count(i->!(isfinite(lo[i]) && isfinite(hi[i])),1:n)
    dist(i)=max((lo[i]-x0[i])^2,(hi[i]-x0[i])^2)
    R=sqrt(sum(dist,1:n;init=0.0));Rw=orth ? R : sqrt(sum(dist,nonbasic;init=0.0))
    normH=opnorm(H,1)
    if orth
        err=invnorm*(norm(A*Z)*Rw+eqres)
    else
        # feasible d: R11 d_B = (Qᵀe₀)₁ − R12 w, so ‖d_B + T w‖ ≤ ‖R11⁻¹‖(‖R11T − R12‖‖w‖ + ‖(Qᵀe₀)₁‖)
        e0=b-A*x0;qe0=norm((Fq.Q'*(e0[Fq.prow]))[1:rk])
        err=invnorm*(resT*Rw+qe0)
    end
    δ=normH*(2*R*err+err^2)+norm(g0)*err
    ax=abs.(x0)
    ρ=n*eps()*(dot(ax,abs.(H)*ax)+dot(abs.(ql),ax)+abs(cl)+sum(abs(y)*(dot(abs.(a),ax)+abs(rhs)) for (a,rhs,y) in lin;init=0.0))
    lb=L0-comp-zr*Rw-0.5*(max(0.0,-λmin)+εeig)*Rw^2-δ-ρ
    scale=_ivrn_objective_scale(ivr);fstar=JuMP.objective_value(m)
    (lower_bound=lb*scale,objective=fstar*scale,gap_percent=100*(fstar-lb)/max(abs(fstar),eps()),
     min_eigenvalue=λmin,nullity=length(λ),unboxed,verified=false,upper_bound_verified=false,inverse_norm_bound=invnorm,
     terms=(L0_gap=fstar-L0,complementarity=comp,stationarity=zr*Rw,curvature=0.5*(max(0.0,-λmin)+εeig)*Rw^2,
            nullspace=δ,rounding=ρ,radius=Rw,equality_residual=eqres),
     seconds=time()-t0)
end

"""
    reduced_multiplier_lower_bound(input, optimizer; options::IVRNLPOptions, solver_options=(),
                              reduction=:exact_circuit, method=:sparse) -> NamedTuple

Solve the IVRNLP problem on `input` with `optimizer` (e.g. Ipopt; tight
tolerances recommended) and compute a lower bound (error terms partly estimated) on its global
optimum (`nlp_multiplier_lower_bound`). With `reduction=:exact_circuit` the bound is
computed on a reduced network (series merges, intermediate bus bounds dropped);
the reduction is intended as a relaxation (`reduction_report(...)["relaxation_only"]`
is checked), so LB(reduced) ≤ OPT(original) in exact arithmetic. The merged
impedances are rebuilt in floating point (e.g. `fl(0.1·3)` vs the sum of two
stamped segments), so the transfer is not bit-exact; a verified mapping is
future work. The gap is against the original candidate objective, which is not
a verified upper bound: a small gap is evidence, not a proof of global optimality.
`reduction=:none` bounds the original model directly.

Returns `(; lower_bound, objective, gap_percent, verified, upper_bound_verified,
unverified, multiplier_bound, reduction)` in SI objective units (W); `multiplier_bound` is
the `nlp_multiplier_lower_bound` result. `verified=false` and
`upper_bound_verified=false` always; `unverified` lists the steps that are not
verified (the reduction transfer when a reduction is used, the box, the
network→model mapping and the multiplier bound's own gaps).
"""
function reduced_multiplier_lower_bound(input,optimizer;options::IVRNLPOptions,solver_options=(),
        reduction::Symbol=:exact_circuit,method::Symbol=:sparse)
    reduction in (:exact_circuit,:none) || throw(ArgumentError("reduction must be :exact_circuit or :none"))
    ex=build_ivr_nlp_opf(input,optimizer;options)
    r=solve_ivr_nlp_opf(ex;solver_options)
    r.solve.optimal || throw(ArgumentError("the original IVRNLP solve did not converge: $(r.solve.termination_status)"))
    fstar=r.objective
    unverified=["multiplier LB: null-space residual in approximate QR coordinates and assembly cancellation not covered (finding 48)",
                "box: IVROA's declared + propagated bounds (network metadata), quadratic-row implications not proved on the stored coefficients",
                "network→model mapping not verified",
                "objective is the candidate's, not a verified upper bound"]
    if reduction==:none
        c=nlp_multiplier_lower_bound(ex;method)
        return (lower_bound=c.lower_bound,objective=fstar,gap_percent=100*(fstar-c.lower_bound)/abs(fstar),
                verified=false,upper_bound_verified=false,unverified,multiplier_bound=c,reduction=nothing)
    end
    pushfirst!(unverified,"reduction transfer: relaxation-only in exact arithmetic, but merged impedances are rebuilt in floating point (not bit-exact), so LB(reduced) ≤ OPT(original) is not verified")
    p=prepare_network(input;reduction=ReductionOptions(series_merge_policy=:exact_circuit,allow_drop_bus_constraints=true),warn=false)
    rep=reduction_report(p)
    rep["relaxation_only"] || error("reduction is not relaxation-only: a lower bound on it would not be valid for the original")
    exr=build_ivr_nlp_opf(p.network,optimizer;options)
    rr=solve_ivr_nlp_opf(exr;solver_options)
    rr.solve.optimal || throw(ArgumentError("the reduced IVRNLP solve did not converge: $(rr.solve.termination_status)"))
    c=nlp_multiplier_lower_bound(exr;method)
    (lower_bound=c.lower_bound,objective=fstar,gap_percent=100*(fstar-c.lower_bound)/abs(fstar),
     verified=false,upper_bound_verified=false,unverified,multiplier_bound=c,reduction=(buses_before=rep["buses_before"],buses_after=rep["buses_after"],reduced_objective=rr.objective))
end
