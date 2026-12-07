# Global optimality test from a local NLP solution's multipliers (finding 42).
#
#   [LS=1.2] [DS=2] julia --project=test/integration examples/oa/nlp_lagrangian_certificate.jl CASE...
#
# IVRNLP is a QCQP. With Ipopt's multipliers y (tight tolerances), the
# Lagrangian L = f − Σ yᵢ gᵢ over the quadratic rows has a constant Hessian H.
# If ZᵀHZ ⪰ 0 on the null space Z of the linear equality rows, x* minimises L
# over the polyhedron of the linear rows (KKT), so f(x) ≥ L(x,y) ≥ L(x*,y) = f(x*)
# for every feasible x: the local optimum is globally optimal (Shor-dual /
# Molzahn–Lesieutre style certificate). Numerical, not yet rounding-safe.
# Otherwise the negative eigen-directions show where convexity fails.
include(joinpath(@__DIR__,"run_oa_panel.jl"))
using SparseArrays,LinearAlgebra
const F=FormulationLab
ENV["BENCH_LOAD_SCALE"]=get(ENV,"LS","1");ENV["BENCH_DER_SCALE"]=get(ENV,"DS","1")
for case in ARGS
    net,sb,_,_=_oa_prepare(isfile(case) ? case : joinpath(get(ENV,"ENWL_DIR",joinpath(homedir(),"Documents/GitHub/BMOPFDraftData/benchmarks/ENWLbenchmark/reduced")),case*".json"))
    ivr=IVRNLPOptions(lifting=:powers,transformer_scaling=:nominal,ground_scaling=:voltage,s_base=sb,objective=:source_import)
    ex=build_ivr_nlp_opf(net,Ipopt.Optimizer;options=ivr);m=ex.model
    r=F.solve_ivr_nlp_opf(ex;solver_options=merge(ivr_ipopt_options(max_cpu_time=300.0),(tol=1e-10,constr_viol_tol=1e-10)))
    vars=[v for v in JuMP.all_variables(m) if !JuMP.is_fixed(v)];idx=Dict(v=>i for (i,v) in enumerate(vars));n=length(vars)
    I=Int[];J=Int[];V=Float64[]
    addq!(q::JuMP.QuadExpr,w)=for (p,a) in q.terms
        (haskey(idx,p.a) && haskey(idx,p.b)) || continue   # fixed factors only shift the gradient
        i,j=idx[p.a],idx[p.b]
        if i==j;push!(I,i);push!(J,i);push!(V,2a*w) else push!(I,i);push!(J,j);push!(V,a*w);push!(I,j);push!(J,i);push!(V,a*w) end
    end
    obj=JuMP.objective_function(m);obj isa JuMP.QuadExpr && addq!(obj,1.0)
    nq=0;nqact=0
    for (Fn,Sn) in JuMP.list_of_constraint_types(m)
        Fn==JuMP.QuadExpr || continue
        for c in JuMP.all_constraints(m,Fn,Sn)
            y=JuMP.dual(c);nq+=1;abs(y)>1e-8 && (nqact+=1)
            addq!(JuMP.constraint_object(c).func,-y)     # L = f − Σ yᵢ gᵢ (JuMP sign convention)
        end
    end
    H=sparse(I,J,V,n,n)
    # Linear equality rows (affine) define the affine set; their null space Z.
    A=spzeros(0,n);rows=Vector{SparseVector{Float64,Int}}()
    for c in JuMP.all_constraints(m,JuMP.AffExpr,MOI.EqualTo{Float64})
        f=JuMP.constraint_object(c).func;sv=spzeros(n)
        for (v,a) in f.terms;haskey(idx,v) && (sv[idx[v]]+=a);end
        nnz(sv)>0 && push!(rows,sv)
    end
    A=isempty(rows) ? spzeros(0,n) : sparse(reduce(hcat,rows)')
    t=@elapsed Z=nullspace(Matrix(A))
    R=Symmetric(Z'*Matrix(H)*Z)
    E=eigen(R)
    neg=count(<(-1e-7*max(1,maximum(abs,E.values))),E.values)
    println(rpad(case,20)," NLP=",round(r.objective;digits=2)," vars=",n," eq rows=",size(A,1)," nullity=",size(Z,2)," quad rows=",nq," active quad=",nqact,
        " | λmin(ZᵀHZ)=",round(E.values[1];sigdigits=3)," λmax=",round(E.values[end];sigdigits=3)," #neg=",neg," (nullspace ",round(t;digits=1),"s)")
    if neg>0
        d=Z*E.vectors[:,1];w=abs.(d)./norm(d)
        top=sortperm(w;rev=true)[1:8]
        names=[replace(JuMP.name(vars[k]),r"\[.*"=>"") for k in top]
        println("   most negative direction mass by variable family: ",[(nm,round(w[k];digits=2)) for (nm,k) in zip(names,top)])
        fam=Dict{String,Float64}();for k in 1:n;nm=replace(JuMP.name(vars[k]),r"\[.*"=>"");fam[nm]=get(fam,nm,0.0)+w[k]^2;end
        println("   energy share by family: ",first(sort(collect(fam);by=x->-x[2]),5))
    end
    flush(stdout)
end
