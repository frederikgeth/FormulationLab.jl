# Rounding-safe global optimality bound from a local NLP solution (finding 43).
#
#   [LS=..] [DS=..] julia --project=test/integration examples/oa/nlp_safe_certificate.jl CASE...
#
# For any feasible x and sign-projected multipliers y of the quadratic rows,
# f(x) ≥ L(x,y) = f(x) − Σ yᵢ(gᵢ(x) − bᵢ). Feasible points satisfy the linear
# equalities Ax = b exactly, so x = x₀ + Z w with x₀ = x* corrected onto Ax = b
# and Z an orthonormal null-space basis. With H the (constant) Lagrangian
# Hessian, g₀ = ∇L(x₀) = Σₖ νₖ aₖ + Aᵀμ + r (νₖ: sign-projected multipliers of
# the linear inequalities and variable bounds kept as constraints, r the
# residual):
#   L(x) ≥ L(x₀) − Σₖ νₖ(aₖᵀx₀ − rhsₖ) − ‖Zᵀr‖·R − ½(max(0,−λmin(ZᵀHZ)) + ε)·R² − δ
# where R ≥ ‖x − x₀‖ over a box valid for every feasible point (IVROA declared +
# propagated bounds), ε covers eigenvalue rounding and δ the null-space error.
# Every term is computed or bounded, so the result is a valid lower bound on
# the global optimum whatever the NLP solver returned.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
using LinearAlgebra,SparseArrays
const F=FormulationLab

_proj(y,s::MOI.GreaterThan)=max(y,0.0);_proj(y,s::MOI.LessThan)=min(y,0.0);_proj(y,s::MOI.EqualTo)=y
_proj(y,s::MOI.Interval)=y
_off(s::MOI.GreaterThan,y)=s.lower;_off(s::MOI.LessThan,y)=s.upper;_off(s::MOI.EqualTo,y)=s.value
_off(s::MOI.Interval,y)=y>0 ? s.lower : s.upper

function nlp_safe_certificate(ex,ivr,net;method=:sparse)
    m=ex.model
    vars=[v for v in JuMP.all_variables(m) if !JuMP.is_fixed(v)];idx=Dict(v=>i for (i,v) in enumerate(vars));n=length(vars)
    xs=[JuMP.value(v) for v in vars]
    val(v)=haskey(idx,v) ? nothing : JuMP.fix_value(v)
    # quadratic form pieces: f(x) = ½xᵀQx + qᵀx + c in free variables (fixed folded in)
    function quad_parts(f)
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
        sparse(I,J,V,n,n),q,c
    end
    Qf,qf,cf=quad_parts(JuMP.objective_function(m))
    H=copy(Qf);ql=copy(qf);cl=cf          # Lagrangian L = f − Σ y (g − b)
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.QuadExpr || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            o=JuMP.constraint_object(c);y=_proj(Float64(JuMP.dual(c)),o.set);y==0 && continue
            Q,q,c0=quad_parts(o.func);b=_off(o.set,y)
            H.-=y.*Q;ql.-=y.*q;cl-=y*(c0-b)
        end
    end
    # linear equalities Ax = b; linear inequalities / bounds kept with multipliers ν
    Arows=Vector{SparseVector{Float64,Int}}();bvec=Float64[]
    lin=Tuple{SparseVector{Float64,Int},Float64,Float64}[]   # (a, rhs, ν) with ν(aᵀx − rhs) ≥ 0 feasible
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.AffExpr || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            o=JuMP.constraint_object(c);a=spzeros(n);k=o.func.constant
            for (v,co) in o.func.terms;haskey(idx,v) ? (a[idx[v]]+=co) : (k+=co*JuMP.fix_value(v));end
            if o.set isa MOI.EqualTo
                nnz(a)>0 && (push!(Arows,a);push!(bvec,o.set.value-k))
            else
                y=_proj(Float64(JuMP.dual(c)),o.set);y==0 || push!(lin,(a,_off(o.set,y)-k,y))
            end
        end
    end
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.VariableRef || continue
        Sn<:Union{MOI.GreaterThan,MOI.LessThan,MOI.Interval} || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            o=JuMP.constraint_object(c);haskey(idx,o.func) || continue
            y=_proj(Float64(JuMP.dual(c)),o.set);y==0 && continue
            a=spzeros(n);a[idx[o.func]]=1.0;push!(lin,(a,_off(o.set,y),y))
        end
    end
    A=isempty(Arows) ? spzeros(0,n) : sparse(reduce(hcat,Arows)');b=bvec
    lingrad=isempty(lin) ? zeros(n) : Vector(sum(y.*a for (a,_,y) in lin))
    if method==:dense
        Ad=Matrix(A);Sv=svd(Ad;full=true);tol=maximum(size(Ad))*eps()*maximum(Sv.S;init=0.0);rk=count(>(tol),Sv.S)
        Z=Sv.V[:,rk+1:end];σmin=rk>0 ? Sv.S[rk] : 1.0
        x0=xs-pinv(Ad)*(Ad*xs-b);nonbasic=1:n;invnorm=1/σmin;orth=true
    else
        # SPQR with column pivoting: A P = Q [R11 R12; 0 0]; Z = P [−R11⁻¹R12; I].
        Fq=qr(A);rk=rank(Fq);pc=Fq.pcol;Rm=Fq.R[1:rk,:]
        R11=UpperTriangular(Rm[:,1:rk]);R12=Rm[:,rk+1:end]
        T=R11\Matrix(R12)
        Z=zeros(n,n-rk);Z[pc[1:rk],:]=-T;for k in 1:n-rk;Z[pc[rk+k],k]=1.0;end
        # particular correction onto Ax = b with the same factorisation
        e=b-A*xs;qe=(Fq.Q'*(e[Fq.prow]))[1:rk]
        x0=copy(xs);x0[pc[1:rk]].+=R11\qe
        nonbasic=pc[rk+1:end];orth=false
        # ‖R11⁻¹‖₂ estimate by power iteration on R11⁻ᵀR11⁻¹ (heuristic; ×10 safety)
        v=randn(rk);v./=norm(v);est=0.0
        for _ in 1:20;u=R11\v;w=R11'\u;est=sqrt(norm(w));v=w./norm(w);end
        invnorm=10*est
    end
    eqres=norm(A*x0-b,Inf)
    L0=0.5*dot(x0,H*x0)+dot(ql,x0)+cl
    g0=H*x0+ql
    comp=sum(y*(dot(a,x0)-rhs) for (a,rhs,y) in lin;init=0.0)
    r=g0-lingrad
    zr=norm(Z'*r)
    M=Symmetric(Z'*(H*Z));λ=eigvals(M);λmin=λ[1];normM=maximum(abs,λ;init=0.0)
    εeig=10*size(M,1)*eps()*max(normM,1.0)
    # box valid for every feasible point: IVROA declared + propagated bounds
    opts=OAOptions(ivr=ivr);exb=build_ivr_nlp_opf(net,nothing;options=ivr);ch=F._oa_channels(exb,opts);B=OABounds()
    F._oa_declared!(B,exb,ch);F._oa_propagate!(B,exb,ch)
    # The box is keyed by variable index: check the fresh model's variables align.
    byk=Dict(F._oa_key(w)=>JuMP.name(w) for w in JuMP.all_variables(exb.model))
    all(v->get(byk,F._oa_key(v),"")==JuMP.name(v),vars) || error("bound box does not align with the solved model")
    lo=Float64[];hi=Float64[]
    for v in vars;l,h=get(B.variables,F._oa_key(v),(-Inf,Inf));push!(lo,l);push!(hi,h);end
    unb=count(i->!(isfinite(lo[i]) && isfinite(hi[i])),1:n)
    R=sqrt(sum(max((lo[i]-x0[i])^2,(hi[i]-x0[i])^2) for i in 1:n))
    # ‖w‖ bound: orthonormal Z → ‖d‖ ≤ R; explicit basis Z=[−R11⁻¹R12;I] → w is
    # the nonbasic part of d, so ‖w‖ ≤ Rw over the nonbasic coordinates only.
    Rw=orth ? R : sqrt(sum(max((lo[i]-x0[i])^2,(hi[i]-x0[i])^2) for i in nonbasic))
    # null-space error: a feasible d differs from Z w by at most ‖R11⁻¹‖(‖AZ‖‖w‖+‖Ax₀−b‖)
    nz=norm(A*Z)
    normH=norm(H,1)   # ‖H‖₂ ≤ ‖H‖₁ for symmetric H
    κ=invnorm*nz;err=κ*Rw+invnorm*eqres
    δ=normH*(2*R*err+err^2)+norm(g0)*err
    # floating-point summation margin on the computed terms
    # standard bound for the rounding of L(x₀) and the complementarity sum:
    # γₙ(|x₀|ᵀ|H||x₀| + |q|ᵀ|x₀| + |c| + Σ|ν|(|a|ᵀ|x₀| + |rhs|)), γₙ = n·eps
    ax=abs.(x0)
    ρ=n*eps()*(dot(ax,abs.(H)*ax)+dot(abs.(ql),ax)+abs(cl)+
        sum(abs(y)*(dot(abs.(a),ax)+abs(rhs)) for (a,rhs,y) in lin;init=0.0))
    lb=L0-comp-zr*Rw-0.5*(max(0.0,-λmin)+εeig)*Rw^2-δ-ρ
    (;lb,fstar=JuMP.objective_value(m),L0,comp,zr,R=Rw,λmin,εeig,δ,ρ,eqres,unboxed=unb,nullity=size(Z,2))
end

if abspath(PROGRAM_FILE)==@__FILE__
    ENV["BENCH_LOAD_SCALE"]=get(ENV,"LS","1");ENV["BENCH_DER_SCALE"]=get(ENV,"DS","1")
    for case in ARGS
        path=isfile(case) ? case : joinpath(get(ENV,"ENWL_DIR",joinpath(homedir(),"Documents/GitHub/BMOPFDraftData/benchmarks/ENWLbenchmark/reduced")),case*".json")
        net,sb,_,_=_oa_prepare(path)
        ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
        ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr)
        r=FL.solve_ivr_nlp_opf(ex;solver_options=merge(ivr_ipopt_options(max_cpu_time=300.0),(tol=1e-10,constr_viol_tol=1e-10)))
        t=@elapsed c=nlp_safe_certificate(ex,ivr,net;method=Symbol(get(ENV,"METHOD","sparse")))
        scale=FL._ivrn_objective_scale(ivr)
        gap=100*(c.fstar-c.lb)/abs(c.fstar)
        println(rpad(case,20)," NLP(model)=",round(c.fstar;sigdigits=10)," safe LB=",round(c.lb;sigdigits=10)," certified gap%=",round(gap;sigdigits=3),
            " | λmin=",round(c.λmin;sigdigits=3)," compl=",round(c.comp;sigdigits=3)," ‖Zᵀr‖=",round(c.zr;sigdigits=3)," R=",round(c.R;sigdigits=3)," δ=",round(c.δ;sigdigits=3),
            " eqres=",round(c.eqres;sigdigits=3)," unboxed=",c.unboxed," t=",round(t;digits=1),"s"," | terms: gap=",round(c.fstar-c.lb;sigdigits=3)," fstar-L0=",round(c.fstar-c.L0;sigdigits=3)," comp=",round(c.comp;sigdigits=3)," zrR=",round(c.zr*c.R;sigdigits=3)," eig=",round(0.5*(max(0,-c.λmin)+c.εeig)*c.R^2;sigdigits=3)," δ=",round(c.δ;sigdigits=3)," ρ=",round(c.ρ;sigdigits=3)," nullity=",c.nullity)
        flush(stdout)
    end
end
