using Test, FormulationLab, JuMP, Clarabel, LinearAlgebra, Random
const _FLSB=FormulationLab

# Exact (rational) helpers: every Float64 is a rational number.
_sbq(x::Float64)=Rational{BigInt}(x)
_sb_soc_in(t,x)=t>=0 && _sbq(t)^2>=sum(_sbq(v)^2 for v in x;init=Rational{BigInt}(0))
_sb_rsoc_in(p)=p[1]>=0 && p[2]>=0 && 2*_sbq(p[1])*_sbq(p[2])>=sum(_sbq(v)^2 for v in p[3:end];init=Rational{BigInt}(0))
function _sb_tri_matrix(w)   # weights (Wᵢᵢ, 2Wᵢⱼ) -> exact rational W
    n=round(Int,(sqrt(8length(w)+1)-1)/2);W=zeros(Rational{BigInt},n,n);k=0
    for j in 1:n,i in 1:j;k+=1;W[i,j]=W[j,i]=i==j ? _sbq(w[k]) : _sbq(w[k])/2;end
    W
end
function _sb_psd_exact(W)    # exact LDLᵀ: PSD iff it runs with pivots ≥ 0 (zero pivot ⇒ zero column)
    A=copy(W);n=size(A,1)
    for j in 1:n
        d=A[j,j]
        d<0 && return false
        if d==0
            all(iszero,A[j+1:n,j]) || return false
            continue
        end
        for i in j+1:n,k in j+1:n;A[i,k]-=A[i,j]*A[j,k]/d;end
    end
    true
end
# Exact min over the box of Σ r_v x_v + c0 with r, c0 recomputed in rationals.
function _sb_exact_min(obj::AffExpr,rows,ys,conic,box)
    r=Dict{VariableRef,Rational{BigInt}}();c=_sbq(obj.constant)
    for (v,a) in obj.terms;r[v]=get(r,v,0)+_sbq(a);end
    for ((f,set,_),y0) in zip(rows,ys)
        y=_FLSB._oa_proj_dual(y0,set);y==0 && continue
        b=set isa MOI.Interval ? _FLSB._oa_set_offset(set,y) : _FLSB._oa_set_offset(set)
        for (v,a) in f.terms;r[v]=get(r,v,0)-_sbq(y)*_sbq(a);end
        c+=_sbq(y)*(_sbq(b)-_sbq(f.constant))
    end
    for (f,w) in conic   # (AffExpr, projected weight)
        for (v,a) in f.terms;r[v]=get(r,v,0)-_sbq(w)*_sbq(a);end
        c-=_sbq(w)*_sbq(f.constant)
    end
    for (v,a) in r
        a==0 && continue
        lo,hi=box[v];s=a>0 ? lo : hi
        isfinite(s) || return -Inf
        c+=a*_sbq(s)
    end
    c
end
_sb_box(m)=Dict(v=>(has_lower_bound(v) ? lower_bound(v) : -Inf,has_upper_bound(v) ? upper_bound(v) : Inf) for v in all_variables(m))
_sb_solve(m)=(set_optimizer(m,Clarabel.Optimizer);set_silent(m);optimize!(m);m)

@testset "Safe bound with rounding error terms" begin
    @testset "known optima" begin
        # LP: min x + 2y, x + y ≥ 1, 0 ≤ x, y ≤ 10 → 1
        m=Model();@variable(m,0<=x<=10);@variable(m,0<=y<=10)
        c1=@constraint(m,x+y>=1);@objective(m,Min,x+2y);_sb_solve(m)
        s=oa_model_safe_bound(m)
        @test s.finite && s.bound<=1 && s.bound>=1-1e-6 && s.unboxed==0
        @test s.rounding>=0 && s.rounding<1e-12
        # adversarial linear multipliers: never above the optimum
        r0,c0,rows=_FLSB._oa_safe_parts(m);box=_FLSB._oa_model_box(m)
        rng=MersenneTwister(1)
        for _ in 1:200
            ys=[10*randn(rng) for _ in rows]
            @test first(_FLSB._oa_safe_eval(r0,c0,rows,ys,box))<=1
        end
        # SOC: min −x1 − x2, ‖(x1, x2)‖ ≤ 1, x ∈ [−2, 2]² → −√2
        m=Model();@variable(m,-2<=z[1:2]<=2)
        @constraint(m,[1.0;z] in SecondOrderCone());@objective(m,Min,-z[1]-z[2]);_sb_solve(m)
        s=oa_model_safe_bound(m)
        @test s.finite && s.bound<=-sqrt(2) && s.bound>=-sqrt(2)*(1+1e-6)
        # garbage conic multipliers (wrong sign, outside the cone): still valid
        for _ in 1:200
            g=5*randn(rng,3)
            r0,c0,rows=_FLSB._oa_safe_parts(m;conic_dual=_->g)
            @test first(_FLSB._oa_safe_eval(r0,c0,rows,Float64[],_FLSB._oa_model_box(m)))<=-sqrt(2)
        end
        # RSOC: min −x, 2tu ≥ x², t ≤ 1, u ≤ 1/2, x ∈ [−5, 5] → −1
        m=Model();@variable(m,0<=t<=1);@variable(m,0<=u<=0.5);@variable(m,-5<=x<=5)
        @constraint(m,[t,u,x] in RotatedSecondOrderCone());@objective(m,Min,-x);_sb_solve(m)
        s=oa_model_safe_bound(m)
        @test s.finite && s.bound<=-1 && s.bound>=-1-1e-6
        for _ in 1:200
            g=5*randn(rng,3)
            r0,c0,rows=_FLSB._oa_safe_parts(m;conic_dual=_->g)
            @test first(_FLSB._oa_safe_eval(r0,c0,rows,Float64[],_FLSB._oa_model_box(m)))<=-1
        end
        # PSD 3×3: min ⟨C, X⟩, tr X = 1, X ⪰ 0 → λmin(C)
        C=[2.0 -1 0.3;-1 1.5 0.2;0.3 0.2 1.0];λ=eigmin(Symmetric(C))
        m=Model();@variable(m,X[1:6]);k=0;obj=AffExpr(0.0)
        for j in 1:3,i in 1:j;k+=1;add_to_expression!(obj,i==j ? C[i,i] : 2C[i,j],X[k]);end
        @constraint(m,X in MOI.PositiveSemidefiniteConeTriangle(3))
        @constraint(m,X[1]+X[3]+X[6]==1);@objective(m,Min,obj);_sb_solve(m)
        s=oa_model_safe_bound(m)
        @test s.finite && s.bound<=λ+1e-12 && s.bound>=λ-1e-6
        for _ in 1:100
            g=3*randn(rng,6)
            r0,c0,rows=_FLSB._oa_safe_parts(m;conic_dual=_->g)
            ys=[3*randn(rng) for _ in rows]
            @test first(_FLSB._oa_safe_eval(r0,c0,rows,ys,_FLSB._oa_model_box(m)))<=λ+1e-12
        end
        # 2×2: min X12 with X11, X22 ≤ 1 → −1
        m=Model();@variable(m,w[1:3])
        @constraint(m,w in MOI.PositiveSemidefiniteConeTriangle(2))
        @constraint(m,w[1]<=1);@constraint(m,w[3]<=1);@objective(m,Min,w[2]);_sb_solve(m)
        s=oa_model_safe_bound(m)
        @test s.finite && s.bound<=-1 && s.bound>=-1-1e-6
    end

    @testset "unbounded side and cancellation" begin
        m=Model();@variable(m,x);@variable(m,y>=1)
        # reduced coefficient 1e-15 on a free variable: -Inf (was finite before)
        r0=Dict(x=>(1e-15,1e-15,1),y=>(1.0,1.0,1));box=_sb_box(m)
        b,unb,_=_FLSB._oa_safe_eval(r0,(0.0,0.0,0),Tuple{AffExpr,Any,Float64}[],Float64[],box)
        @test b==-Inf && unb==1
        # the same through a row multiplier that cancels exactly in floating point:
        # min x + y s.t. (1/3)·x ≥ 0 with multiplier 3: fl(3·fl(1/3)) = 1, but
        # exactly 1 − 3·fl(1/3) ≠ 0. On a free x this is -Inf ...
        a=1/3;obj=AffExpr(0.0,x=>1.0,y=>1.0)
        rows=[(AffExpr(0.0,x=>a),MOI.GreaterThan(0.0),3.0)]
        r0,c0,_=_FLSB._oa_safe_parts(let mm=m;@objective(mm,Min,obj);mm end)
        @test 1.0-3*a==0   # floating point cancels
        b,unb,_=_FLSB._oa_safe_eval(r0,c0,rows,[3.0],box)
        @test b==-Inf && unb==1
        # ... and on a finite box it is finite and below the exact minimum.
        fb=Dict(x=>(-1.0,2.0),y=>(1.0,Inf))
        b,unb,_,rnd=_FLSB._oa_safe_eval(r0,c0,rows,[3.0],fb)
        ex=_sb_exact_min(obj,rows,[3.0],[],fb)
        @test isfinite(b) && unb==0 && b<=ex && ex-b<1e-14 && rnd>0
        # exact zero coefficient with zero radius on a free variable: no effect
        r0=Dict(x=>(0.0,0.0,0),y=>(1.0,1.0,1))
        b,unb,_=_FLSB._oa_safe_eval(r0,(0.0,0.0,0),Tuple{AffExpr,Any,Float64}[],Float64[],box)
        @test b<=1 && b>=1-1e-14 && unb==0
    end

    @testset "random near-cancelling Lagrangians vs exact arithmetic" begin
        rng=MersenneTwister(11);viol_plain=0
        for trial in 1:300
            m=Model();n=rand(rng,2:6);@variable(m,v[1:n])
            box=Dict(v[i]=>(-rand(rng)*10.0^rand(rng,-3:3),rand(rng)*10.0^rand(rng,-3:3)) for i in 1:n)
            nr=rand(rng,1:4)
            rows=Tuple{AffExpr,Any,Float64}[]
            for _ in 1:nr
                f=AffExpr(randn(rng));for i in 1:n;add_to_expression!(f,randn(rng)*10.0^rand(rng,-2:2),v[i]);end
                push!(rows,(f,rand(rng,[MOI.GreaterThan(randn(rng)),MOI.LessThan(randn(rng)),MOI.EqualTo(randn(rng))]),0.0))
            end
            ys=[randn(rng)*10.0^rand(rng,-2:2) for _ in rows]
            # objective = Σ y·f (computed in floats) so the reduced costs nearly cancel
            obj=AffExpr(randn(rng))
            for i in 1:n
                c=0.0
                for ((f,set,_),y) in zip(rows,ys);c+=_FLSB._oa_proj_dual(y,set)*f.terms[v[i]];end
                add_to_expression!(obj,c,v[i])
            end
            @objective(m,Min,obj)
            r0,c0,_=_FLSB._oa_safe_parts(m)
            b,unb,_,rnd=_FLSB._oa_safe_eval(r0,c0,rows,ys,box)
            ex=_sb_exact_min(obj,rows,ys,[],box)
            @test unb==0 && b<=ex
            plain=b+rnd
            plain>ex && (viol_plain+=1)
        end
        @info "random Lagrangians: plain Float64 evaluation above the exact minimum in $viol_plain/300 trials"
    end

    @testset "projections are exact cone members" begin
        rng=MersenneTwister(5)
        for _ in 1:300
            n=rand(rng,1:6);s=10.0^rand(rng,-8:8)
            t,x=_FLSB._oa_proj_soc(s*randn(rng),s*randn(rng,n))
            @test _sb_soc_in(t,x)
            # boundary case: ‖x‖ = t in exact arithmetic up to rounding
            x0=s*randn(rng,n);t,x=_FLSB._oa_proj_soc(norm(x0),x0)
            @test _sb_soc_in(t,x)
            p=_FLSB._oa_proj_rsoc(s*randn(rng,n+2))
            @test _sb_rsoc_in(p)
            q0=s*randn(rng,n);tt=abs(s*randn(rng));p=_FLSB._oa_proj_rsoc([tt;sum(abs2,q0)/(2tt);q0])
            @test _sb_rsoc_in(p)
        end
        @test _FLSB._oa_proj_soc(NaN,[1.0])==(0.0,[0.0])
        for _ in 1:150
            n=rand(rng,2:6);s=10.0^rand(rng,-6:6)
            w=_FLSB._oa_proj_psd_triangle(s*randn(rng,n*(n+1)÷2))
            @test _sb_psd_exact(_sb_tri_matrix(w))
            # rank-deficient PSD input (eigenvalue clipping gives a singular matrix)
            V=randn(rng,n,1);P=s*(V*V');y=[P[i,j] for j in 1:n for i in 1:j]
            w=_FLSB._oa_proj_psd_triangle(y)
            @test _sb_psd_exact(_sb_tri_matrix(w))
            @test norm(w-[i==j ? P[i,i] : 2P[i,j] for j in 1:n for i in 1:j])<=1e-10*s*n
        end
        @test all(iszero,_FLSB._oa_proj_psd_triangle([NaN,0.0,1.0]))
    end

    @testset "derived boxes contain the exact interval" begin
        rng=MersenneTwister(9)
        for _ in 1:200
            m=Model();n=rand(rng,2:5);@variable(m,x);@variable(m,y[1:n])
            box=Dict{VariableRef,NTuple{2,Float64}}(x=>(-Inf,Inf))
            for i in 1:n;l=randn(rng)*10.0^rand(rng,-3:3);box[y[i]]=(l,l+rand(rng)*10.0^rand(rng,-3:3));end
            aj=randn(rng)*10.0^rand(rng,-2:2);co=[randn(rng)/3 for _ in 1:n];b=randn(rng)/7;c=randn(rng)/11
            @constraint(m,aj*x+sum(co[i]*y[i] for i in 1:n)+c==b)
            o=constraint_object(all_constraints(m,AffExpr,MOI.EqualTo{Float64})[1])
            f=o.func;ajs=f.terms[x];rhs=_sbq(o.set.value)-_sbq(f.constant)
            lo=rhs;hi=rhs
            for i in 1:n
                a=_sbq(f.terms[y[i]]);t1,t2=a*_sbq(box[y[i]][1]),a*_sbq(box[y[i]][2])
                lo-=max(t1,t2);hi-=min(t1,t2)
            end
            el,eh=minmax(lo/_sbq(ajs),hi/_sbq(ajs))
            bx=copy(box);_FLSB._oa_close_box!(bx,m)
            @test bx[x][1]<=el && bx[x][2]>=eh && eh-el>=0 && (bx[x][2]-bx[x][1])<=(eh-el)*(1+1e-10)+1e-12*(1+abs(el)+abs(eh))
            # the generic model box derives the same side from the row
            for i in 1:n;set_lower_bound(y[i],box[y[i]][1]);set_upper_bound(y[i],box[y[i]][2]);end
            mb=_FLSB._oa_model_box(m)
            @test mb[x][1]<=el && mb[x][2]>=eh
        end
    end
end

@testset "Safe bound: Hermitian PSD duals" begin
    # min tr(C X) over Hermitian X ⪰ 0 with tr(X) = 1: optimum λmin(C).
    C=[2.0 1-1im 0.5im;1+1im 3.0 0.2;-0.5im 0.2 1.5]
    m=Model(Clarabel.Optimizer);set_silent(m)
    @variable(m,H[1:3,1:3] in HermitianPSDCone())
    @constraint(m,real(sum(H[i,i] for i in 1:3))==1)
    @objective(m,Min,real(sum(C[j,i]*H[i,j] for i in 1:3,j in 1:3)))
    optimize!(m)
    opt=minimum(eigvals(Hermitian(C)))
    s=FormulationLab.oa_model_safe_bound(m)
    @test s.finite && s.bound<=opt && s.bound>=opt-1e-6
    # Garbage duals: still a valid (weaker) bound.
    for seed in 1:20
        rng=Random.MersenneTwister(seed)
        r0,c0,rows=FormulationLab._oa_safe_parts(m;conic_dual=c->randn(rng,9))
        b=first(FormulationLab._oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],FormulationLab._oa_model_box(m)))
        @test b<=opt
    end
    # Projection lands in the cone exactly (real embedding, rational LDLᵀ).
    for seed in 1:10
        y=randn(Random.MersenneTwister(100+seed),9)
        w=FormulationLab._oa_proj_psd_hermitian(y)
        P=zeros(Complex{Rational{BigInt}},3,3);k=0
        for j in 1:3,i in 1:j;k+=1;P[i,j]=i==j ? Rational{BigInt}(w[k]) : Rational{BigInt}(w[k])/2;end
        for j in 1:3,i in 1:j-1;k+=1;P[i,j]+=im*Rational{BigInt}(w[k])/2;end
        for j in 1:3,i in 1:j-1;P[j,i]=conj(P[i,j]);end
        R=[real(P) -imag(P);imag(P) real(P)]
        ok=true;A=copy(R)
        for j in 1:6       # rational LDLᵀ: all pivots ≥ 0 (and zero pivots only with zero column)
            d=A[j,j];d<0 && (ok=false;break)
            if d==0;all(iszero,A[j+1:end,j]) || (ok=false;break);continue;end
            for i in j+1:6,l in j+1:6;A[i,l]-=A[i,j]*A[j,l]/d;end
        end
        @test ok
    end
end

@testset "Safe bound: overflow and underflow" begin
    F=FormulationLab;Q(x)=Rational{BigInt}(x)
    # Overflowing sums never give +Inf or NaN: −Inf (any coefficient order).
    for perm in ([1,2,3,4],[3,4,1,2],[1,3,2,4],[3,1,4,2],[4,3,2,1])
        m=Model();@variable(m,v[1:4]);for i in 1:4;fix(v[i],1e8);end
        c=[1.7e300,1.7e300,-1.7e300,-1.7e300][perm]
        @objective(m,Min,sum(c[i]*v[i] for i in 1:4))
        r0,c0,rows=F._oa_safe_parts(m)
        b=first(F._oa_safe_eval(r0,c0,rows,Float64[],F._oa_model_box(m)))
        @test b==-Inf || (isfinite(b) && b<=0)
    end
    for c in ([1e300,-1e300,-1e300],[-1e300,-1e300,1e300])
        m=Model();@variable(m,v[1:3]);fix.(v,[2e8,1.5e8,1.5e8])
        @objective(m,Min,sum(c[i]*v[i] for i in 1:3))
        r0,c0,rows=F._oa_safe_parts(m)
        b=first(F._oa_safe_eval(r0,c0,rows,Float64[],F._oa_model_box(m)))
        @test !isnan(b) && b<=-1e308
    end
    @test F._oa_down(Inf,0.0)==-Inf && F._oa_down(NaN,0.0)==-Inf && F._oa_upto(-Inf,0.0)==Inf && F._oa_down(1.0,Inf)==-Inf
    # Overflowed interval arithmetic in box closing gives no box, not (Inf, Inf).
    m=Model();@variable(m,x);@variable(m,1e300<=z<=1e301)
    @constraint(m,1e10x-1e10z==0);@objective(m,Min,1e-300x)
    box=F._oa_safe_box(m,(pairs=[],scale=Dict{Int,Float64}()),(variables=Dict{Int,NTuple{2,Float64}}(),))
    @test box[x][1]<=1e300
    @test first(F._oa_safe_eval(Dict(x=>(1e-300,1e-300,1)),F._OA_ZERO,Tuple{AffExpr,Any,Float64}[],Float64[],box))<=1.0
    # PSD off-diagonal bound with an underflowing diagonal product.
    for d in (1e-162,2.2e-162,1e-170)
        m=Model();@variable(m,w[1:3]);@constraint(m,w in MOI.PositiveSemidefiniteConeTriangle(2))
        @constraint(m,w[1]<=d);@constraint(m,w[3]<=d)
        box=F._oa_model_box(m)
        @test Q(box[w[2]][1])<=-Q(d) && Q(box[w[2]][2])>=Q(d)
    end
    # Lifted-pair box with underflowing products and a small scale.
    m=Model();@variable(m,-1e-200<=a<=1e-200);@variable(m,1e-200<=b<=2e-200);@variable(m,Y)
    L=F._OALift(m;scale=Dict(F._oa_key(a)=>1e-150,F._oa_key(b)=>1e-150))
    push!(L.pairs,(a,b,Y))
    box=F._oa_safe_box(m,L,(variables=Dict{Int,NTuple{2,Float64}}(),))
    σ=1e-150*1e-150
    @test Q(box[Y][1])<=Q(-1e-200)*Q(2e-200)/Q(σ) && Q(box[Y][2])>=Q(1e-200)*Q(2e-200)/Q(σ)
end
