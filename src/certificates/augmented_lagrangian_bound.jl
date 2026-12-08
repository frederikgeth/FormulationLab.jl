# Rounding-aware lower bound on the IVRNLP optimum from one local solution, with an
# unverified box (finding 55).
#
# Replaces the null-space construction of `nlp_multiplier_lower_bound` (whose QR
# coordinates and assembly were not verified, finding 48) by an augmented
# Lagrangian that needs no basis at all. For sign-projected multipliers y (any
# float values of the right sign are valid) and every feasible x,
#   f(x) ≥ ℓ(x) = f(x) − Σᵢ yᵢ(gᵢ(x) − bᵢ) + (ρ/2)‖Ax − b‖²,
# where the sum runs over all rows incl. variable bounds and fixed variables, and
# A x = b are the linear equalities (the penalty vanishes on the feasible set).
# ℓ is quadratic with Hessian H_ρ = H + ρAᵀA. With a diagonal weight W = diag(d̂)
# (d̂ᵢ = 4^eᵢ ≥ max(|H_ρ,ii|,1), so S = W^{-1/2} is an exact power of two) and a
# shift δ̂ on the boxed coordinates (D_w), suppose λmin(S H_ρ S + δ̂D_w) ≥ η > 0.
# Then q(x) = ℓ(x) + (δ̂/2)(x − x₀)ᵀW D_w(x − x₀) is strongly convex and
#   min q ≥ q(x₀) − ½ ∇ℓ(x₀)ᵀ W⁻¹ ∇ℓ(x₀) / η,
# so over the box B ∋ every feasible point
#   OPT ≥ ℓ(x₀) − ½‖S∇ℓ(x₀)‖²/η − (δ̂/2) Σ_{boxed} d̂ᵢ max_B (xᵢ − x₀ᵢ)².
# η is verified: a floating-point Cholesky of fl(S H_ρ S + δ̂D_w − (δ̂/2)I) that
# succeeds gives λmin ≥ δ̂/2 − γ_{k+1}‖|L||Lᵀ|‖∞ (Demmel) − ‖S E S‖∞ (assembly
# error of H_ρ, entrywise γ_K bounds) − shift rounding. ℓ(x₀) and ∇ℓ(x₀) carry
# a-priori γ_K enclosures (`_vvalue`, `_vgrad`). ρ and δ̂ are searched on grids.
#
# The bound is tight when the reduced Hessian ZᵀHZ ⪰ 0 (then H_ρ ⪰ 0 for large ρ,
# Finsler); with negative curvature no ρ gives a Cholesky certificate and the result is -Inf.
#
# Evidence level: rounding-aware relative to the JuMP model as stored, *given the
# box*. `box=:ivroa` uses IVROA's declared + propagated bounds, which use network
# metadata (nominal device powers, voltage sectors) not re-derived from the stored
# rows: that box is an unverified input, listed in `assumptions`. The result
# therefore always has `verified=false`; `certificate_found` says whether the
# Cholesky convexity certificate was found.

function _vlb_hess!(I,J,W,r,y)
    for t in eachindex(r.qa)
        i,j,a=r.qi[t],r.qj[t],y*r.qa[t]
        if i==j;push!(I,i);push!(J,i);push!(W,2a) else push!(I,i,j);push!(J,j,i);push!(W,a,a) end
    end
end

"""
    augmented_lagrangian_lower_bound(build::IVRNLPBuild; box=:ivroa, rho=exp2.(0:30),
                         delta=(2e-15,5e-15,1e-14,2e-14,5e-14,1e-13,2e-13,5e-13,1e-12,1e-11)) -> NamedTuple

Lower bound on the global optimum of the stored IVRNLP model from its current
(solved) primal point and constraint duals, via an augmented Lagrangian with a
convexity certificate (sparse Cholesky with Demmel's error bound) and a-priori
rounding enclosures; no null-space basis, no relaxation solve. Tight when the
reduced Lagrangian Hessian is PSD; `-Inf` with negative curvature.

Evidence: rounding-aware relative to the stored model, but the box it relies on
(IVROA's bound pipeline, built from network metadata) is not verified, so
`verified` is always `false`.

Fields: `lower_bound` (W, rounded downward), `lower_bound_model`, `verified=false`,
`certificate_found` (a Cholesky certificate was found and the bound is finite),
`rho`, `delta`, `eta`, `terms` (model units: `lagrangian`, `gradient`, `shift`),
`box`, `unboxed` (variables without a finite box; they get no shift),
`assumptions`, `seconds`. Call it before anything that re-solves or modifies the
model (it needs this solve's duals).
"""
function augmented_lagrangian_lower_bound(build::IVRNLPBuild;box::Symbol=:ivroa,rho=exp2.(0:30),
        delta=(2e-15,5e-15,1e-14,2e-14,5e-14,1e-13,2e-13,5e-13,1e-12,1e-11))
    box==:ivroa || throw(ArgumentError("box must be :ivroa (a verified box is future work)"))
    t0=time();m=build.model
    JuMP.has_values(m) && JuMP.has_duals(m) || throw(ArgumentError("solve the IVRNLP build first (primal values and duals required)"))
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("expected a minimisation objective"))
    scale=_ivrn_objective_scale(build.options)
    allv=JuMP.all_variables(m);N=length(allv);idx=Dict(v=>i for (i,v) in enumerate(allv))
    x0=[JuMP.value(v) for v in allv]
    obj=_vrow(JuMP.objective_function(m),0.0,0,nothing,idx)
    rows=Tuple{_VRow,Float64}[];Arows=_VRow[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F in (JuMP.VariableRef,JuMP.AffExpr,JuMP.QuadExpr) || throw(ArgumentError("unsupported constraint function $F"))
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c);s=o.set
            s isa Union{JuMP.MOI.EqualTo,JuMP.MOI.LessThan,JuMP.MOI.GreaterThan,JuMP.MOI.Interval} || throw(ArgumentError("unsupported set $(typeof(s))"))
            y=_oa_proj_dual(Float64(JuMP.dual(c)),s)
            rhs=s isa JuMP.MOI.Interval ? _oa_set_offset(s,y) : _oa_set_offset(s)
            r=_vrow(F==JuMP.VariableRef ? 1.0*o.func : o.func,rhs,0,c,idx)
            y==0 || push!(rows,(r,y))
            (s isa JuMP.MOI.EqualTo && isempty(r.qa)) && push!(Arows,r)
        end
    end
    # ℓ(x0) lower enclosure and ∇ℓ(x0) with entrywise error bounds
    v,e=_vvalue(obj,x0);ℓ0=v;ℓerr=e;ℓabs=abs(v);K=2
    g=zeros(N);gerr=zeros(N);gabs=zeros(N)
    addgrad!(r,y)=for (i,(gv,ga)) in _vgrad(r,x0);g[i]+=y*gv;gabs[i]+=abs(y*gv);gerr[i]+=abs(y)*_vup(_vγ(_vterms(r))*ga,2);end
    addgrad!(obj,1.0)
    for (r,y) in rows
        v,e=_vvalue(r,x0);ℓ0-=y*v;ℓerr+=abs(y)*e;ℓabs+=abs(y*v);K+=2
        addgrad!(r,-y)
    end
    ℓlo=ℓ0-_vup(ℓerr+_vγ(K)*ℓabs,K)                         # ≤ exact ℓ(x0) (penalty term ≥ 0 dropped)
    gerr=_vup.(gerr.+_vγ(K).*(gabs.+gerr),K)                 # evaluation error + summation rounding of the assembly
    nA=length(Arows)
    A=SparseArrays.sparse([k for (k,r) in enumerate(Arows) for _ in r.li],[i for r in Arows for i in r.li],[a for r in Arows for a in r.la],nA,N)
    bA=[r.rhs-r.c for r in Arows]
    resA=A*x0-bA;aA=abs.(A);kA=maximum(diff(SparseArrays.getcolptr(SparseArrays.sparse(transpose(A)))))
    reserr=_vup.(_vγ(kA+2).*(aA*abs.(x0).+abs.(bA)),kA+2)
    # Hessian of the Lagrangian and its entrywise assembly error
    II=Int[];JJ=Int[];WW=Float64[];_vlb_hess!(II,JJ,WW,obj,1.0);for (r,y) in rows;_vlb_hess!(II,JJ,WW,r,-y);end
    H=SparseArrays.sparse(II,JJ,WW,N,N);absH=SparseArrays.sparse(II,JJ,abs.(WW),N,N)
    cnt=SparseArrays.sparse(II,JJ,ones(length(WW)),N,N)
    AtA=SparseArrays.sparse(transpose(A)*A);aAtA=SparseArrays.sparse(transpose(aA)*aA)
    kAc=maximum(diff(SparseArrays.getcolptr(A));init=0)   # max nnz per column of A ≥ terms per entry of AᵀA
    KH=Int(maximum(SparseArrays.nonzeros(cnt);init=0.0))+maximum(diff(SparseArrays.getcolptr(A));init=0)+4
    # box
    ivr=build.options;net=build.network
    exb=build_ivr_nlp_opf(net,nothing;options=ivr);ch=_oa_channels(exb,OAOptions(ivr=ivr));B=OABounds()
    _oa_declared!(B,exb,ch);_oa_propagate!(B,exb,ch)
    byk=Dict(_oa_key(w)=>JuMP.name(w) for w in JuMP.all_variables(exb.model))
    all(w->JuMP.is_fixed(w) || get(byk,_oa_key(w),"")==JuMP.name(w),allv) || error("bound box does not align with the solved model")
    lo=fill(-Inf,N);hi=fill(Inf,N)
    for (i,w) in enumerate(allv)
        if JuMP.is_fixed(w);lo[i]=hi[i]=JuMP.fix_value(w);continue;end
        lo[i],hi[i]=get(B.variables,_oa_key(w),(-Inf,Inf))
    end
    boxed=[isfinite(lo[i]) && isfinite(hi[i]) for i in 1:N]
    dist2=[boxed[i] ? _vup(max((x0[i]-lo[i])^2,(hi[i]-x0[i])^2),2) : 0.0 for i in 1:N]
    wbox=Float64.(boxed)
    assumptions=["verified relative to the JuMP model as stored (network→model mapping not verified)",
                 "box from IVROA's bound pipeline (network metadata: nominal device powers, voltage sectors), not re-derived from the stored rows",
                 "a-priori IEEE round-to-nearest error bounds; CHOLMOD/BLAS assumed to satisfy the classical error bounds",
                 "implementation not independently audited"]
    best=(lb=-Inf,ρ=NaN,δ=NaN,η=NaN,terms=(lagrangian=ℓlo,gradient=NaN,shift=NaN))
    misses=0
    for ρ in rho
        Hρ=H+ρ*AtA
        e=[ceil(Int,log2(max(abs(Hρ[i,i]),1.0))/2) for i in 1:N];sv=exp2.(-e);dh=exp2.(2 .*e)
        M=SparseArrays.sparse(Diagonal(sv)*Hρ*Diagonal(sv))
        Ef=Diagonal(sv)*(_vγ(KH)*(absH+ρ*aAtA))*Diagonal(sv)
        # entries of Ef carry their own rounding (sums of ≤ kAc products in aAtA, then a
        # scale, an addition and the γ product); the row sums add ≤ N terms
        εform=_vup(_vup(opnorm(Ef,Inf),N),kAc+4)
        dmax=maximum(abs,SparseArrays.diag(M))
        gq=g.+ρ.*(transpose(A)*resA)
        kc=maximum(diff(SparseArrays.getcolptr(A));init=0)+2
        gqe=_vup.(gerr.+ρ.*(transpose(aA)*reserr.+_vγ(kc).*(transpose(aA)*abs.(resA))).+2_VU.*abs.(gq),kc+2)
        G=_vup(sum(abs2,sv.*_vup.(abs.(gq).+gqe,2)),N+1)
        found=false
        for δ in delta
            C=try cholesky(Symmetric(M+δ*Diagonal(wbox)-(δ/2)*I);check=false) catch;nothing end
            (C!==nothing && issuccess(C)) || continue
            Lf=SparseArrays.sparse(C.L);aL=abs.(Lf)
            k=maximum(diff(SparseArrays.getcolptr(SparseArrays.sparse(transpose(Lf)))))
            εch=_vup(_vγ(2k+2)*maximum(aL*(transpose(aL)*ones(N))),2N+2)   # two nested sums of ≤ N terms
            # δ/2 is exact; the subtraction is rounded once (relative u of the result)
            η=(δ/2-_vup(εch+εform+4_VU*(dmax+δ),3))*(1-4_VU)
            η>0 || continue
            shift=_vup(0.5*δ*sum(dh.*wbox.*dist2),N+2)
            gradt=_vup(0.5*G/η,2)
            # two subtractions: the error is relative to the operands, not to lb (cancellation)
            lb=ℓlo-gradt-shift;lb-=(abs(ℓlo)+gradt+shift)*4_VU+floatmin()
            lb>best.lb && (best=(lb=lb,ρ=ρ,δ=δ,η=η,terms=(lagrangian=ℓlo,gradient=gradt,shift=shift)))
            found=true;break
        end
        # stop once the bound has been found and stopped improving for a while
        if isfinite(best.lb);misses=(found && best.ρ==ρ) ? 0 : misses+1;misses>=4 && break;end
    end
    lbW=isfinite(best.lb) ? (s=best.lb*scale;s-abs(s)*4_VU-floatmin()) : -Inf
    (lower_bound=lbW,lower_bound_model=best.lb,verified=false,certificate_found=isfinite(best.lb),rho=best.ρ,delta=best.δ,eta=best.η,
     terms=best.terms,box,unboxed=count(!,boxed),assumptions,seconds=time()-t0)
end
