# Safe lower bounds from approximate duals (Neumaier–Shcherbina style).
#
# For min cᵀx + c₀ s.t. fᵢ(x) ∈ Cᵢ with x in a box, and any yᵢ ∈ Cᵢ*,
#   L(x, y) = cᵀx + c₀ − Σᵢ ⟨yᵢ, fᵢ(x)⟩ ≤ cᵀx + c₀   for every feasible x,
# so min_{x ∈ box} L(x, y) is a valid lower bound. The solver's multipliers are
# only projected onto Cᵢ*; nothing depends on its termination status. A
# variable with a possibly nonzero reduced coefficient and an infinite box side
# makes the bound -Inf (reported in `unboxed`, never hidden).
#
# Evidence level ("safe bound"): valid for every feasible point inside the box,
# with a-priori floating-point error bounds. Not verified: the box provenance
# (declared/propagated bounds or formulation entry boxes) and the
# network-to-model mapping; the bound is relative to the model as stored in JuMP.
#
# Rounding model (IEEE double, round-to-nearest, no directed rounding): with
# u = eps()/2 and γ_k = k·u/(1 − k·u), a computed sum of k terms (products
# included, any order, FMA allowed) differs from the exact sum by at most
# γ_k·Σ|terms|; floatmin() terms absorb underflow.
#  * Reduced coefficients r_v = c_v − Σ yᵢ aᵢᵥ and the constant c₀ carry an
#    error radius e from that bound; the box minimum uses the worst coefficient
#    in [r_v − e_v, r_v + e_v], and the final summation error is subtracted.
#  * Projected multipliers are made exact members of their dual cones (for the
#    floating-point values returned): SOC/RSOC by raising t (or u) above an
#    upper bound of ‖x‖, PSD by a diagonal shift proved by a floating-point
#    Cholesky with Demmel's backward error bound. If that fails, the
#    multiplier is zero, which is always valid.
#  * Derived box sides are widened by the error bounds of the interval
#    arithmetic that produced them.

# u = eps()/2 and γ_k = k·u/(1−k·u): `_OA_U` and `_oa_γ` from oa_bounds.jl.
# upper bound of the exact value of a computed sum of k non-negative terms
_oa_upsum(s,k)=s*(1+2_oa_γ(k))+2floatmin()
# a float ≤ x − e (resp. ≥ x + e) for floats x and e ≥ 0, absorbing the
# rounding of the subtraction itself (|fl(a) − a| ≤ u|a|; subnormal results of
# a subtraction are exact)
# A non-finite x or e (overflow, NaN) gives the trivial side, never a value
# that could be read as a bound: −Inf below, +Inf above.
_oa_down(x,e)=(isfinite(x) && isfinite(e)) ? x-((e+2_OA_U*abs(x))*(1+8_OA_U)+floatmin()) : -Inf
_oa_upto(x,e)=(isfinite(x) && isfinite(e)) ? x+((e+2_OA_U*abs(x))*(1+8_OA_U)+floatmin()) : Inf

# Accumulated coefficient: (computed value, Σ|computed terms|, error weight k).
# Its exact value lies within _oa_radius of the computed one: each term is a
# product rounded once or a difference-then-product rounded twice (weight 2),
# the sum adds γ_k, and each nonzero product may underflow (floatmin each).
const _OA_ZERO=(0.0,0.0,0)
_oa_acc(c,t,a,k=1)=(c[1]+t,c[2]+a,c[3]+k)
_oa_radius(c)=c[3]==0 ? 0.0 : _oa_upsum(_oa_γ(c[3]+2)*_oa_upsum(c[2],c[3]+1)+c[3]*floatmin(),3)

"""Upper bound of the exact Euclidean norm of a float vector (Inf if not finite)."""
function _oa_norm_ub(x::AbstractVector{Float64})
    k=length(x);k==0 && return 0.0
    s=0.0;for v in x;s+=v*v;end
    isfinite(s) || return Inf
    # ‖x‖² ≤ (s + k·floatmin)/(1 − γ_k); sqrt and the products add u each
    sqrt(s+k*floatmin())*(1+_oa_γ(k+6))
end

"""
Project onto the second-order cone {(t, x) : ‖x‖ ≤ t}. The result is an exact
member for its floating-point values: t is raised to an upper bound of ‖x‖.
Non-finite input gives the zero vector.
"""
function _oa_proj_soc(t::Float64,x::AbstractVector{Float64})
    (isfinite(t) && all(isfinite,x)) || return (0.0,zeros(length(x)))
    n=norm(x)
    if n<=t
        t,x=t,collect(x)
    elseif n<=-t
        return (0.0,zeros(length(x)))
    else
        a=(t+n)/2;t,x=a,(a/n).*x
    end
    nb=_oa_norm_ub(x)
    isfinite(nb) || return (0.0,zeros(length(x)))
    (max(t,nb,0.0),x)
end

"""
Project onto the rotated cone {(t, u, x) : 2tu ≥ ‖x‖², t, u ≥ 0}, then make the
result an exact member for its floating-point values (t or u raised).
"""
function _oa_proj_rsoc(v::AbstractVector{Float64})
    all(isfinite,v) || return zeros(length(v))
    t,u=v[1],v[2];x=v[3:end]
    s,r=_oa_proj_soc((t+u)/sqrt(2),[(t-u)/sqrt(2);x])
    p=[(s+r[1])/sqrt(2);(s-r[1])/sqrt(2);r[2:end]]
    _oa_rsoc_member!(p)
end
function _oa_rsoc_member!(p)
    p[1]=max(p[1],0.0);p[2]=max(p[2],0.0);x=@view p[3:end]
    nb=_oa_norm_ub(collect(x))
    isfinite(nb) || return fill!(p,0.0)
    nb==0 && return p
    # q ≥ nb² ≥ ‖x‖²; fl(fl(2t·u)·(1 − 2u)) ≥ q implies 2tu ≥ q (exactly)
    q=nb*nb*(1+4_OA_U)+floatmin()
    ok(t,u)=(2t*u)*(1-2_OA_U)>=q
    ok(p[1],p[2]) && return p
    if p[1]>=p[2] && p[1]>0
        p[2]=max(p[2],(q/(2p[1]))*(1+8_OA_U)+floatmin())
    elseif p[2]>0
        p[1]=max(p[1],(q/(2p[2]))*(1+8_OA_U)+floatmin())
    end
    ok(p[1],p[2]) && return p
    # 2·nb·nb ≥ nb² ≥ ‖x‖² holds exactly for the float nb
    p[1]=max(p[1],nb);p[2]=max(p[2],nb)
    all(isfinite,p) || fill!(p,0.0)
    p
end

# True if the float symmetric matrix A is PSD (exactly), via a floating-point
# Cholesky of B = fl(A − cI): the computed factor satisfies R̃R̃ᵀ = B + ΔB,
# |ΔB| ≤ γ_{n+1}|R̃||R̃ᵀ| (Demmel; Higham, Thm 10.3), so
# λmin(A) ≥ c − γ_{n+1}‖R̃‖_F² − u·max|Bᵢᵢ| − (underflow). Plain loops: no BLAS
# assumption.
function _oa_psd_proved(A::Matrix{Float64},c::Float64)
    n=size(A,1);R=zeros(n,n);dmax=0.0
    for j in 1:n
        d=A[j,j]-c;dmax=max(dmax,abs(d))
        for k in 1:j-1;d-=R[j,k]^2;end
        (d>0 && isfinite(d)) || return false
        R[j,j]=sqrt(d)
        for i in j+1:n
            s=A[i,j]
            for k in 1:j-1;s-=R[i,k]*R[j,k];end
            R[i,j]=s/R[j,j]
        end
    end
    fro2=0.0;for v in R;fro2+=v*v;end
    isfinite(fro2) || return false
    err=_oa_upsum(_oa_γ(n+1)*_oa_upsum(fro2,n*n)+2_OA_U*dmax+4(n+1)^2*floatmin(),3)
    c>err
end

"""
Multipliers for the rows of a `PositiveSemidefiniteConeTriangle` constraint
(upper triangle, column by column) from its MOI dual. MOI's set scalar product
doubles off-diagonal entries, so the dual vector read as a symmetric matrix Ŷ
must be PSD. Ŷ's negative eigenvalues are clipped; the reconstruction W is
then shifted by s·I with s chosen so that `_oa_psd_proved` shows W + sI ⪰ 0
exactly (the eigensolver's accuracy only affects the size of s, not validity;
s starts at ≈ 8(n+1)u·tr(W) and grows ×16 if the test fails). The returned
weights (Wᵢᵢ on diagonal rows, 2Wᵢⱼ on off-diagonal rows, both exact) give
Σₖ wₖ fₖ = ⟨W, M⟩ ≥ 0 for every PSD M. If no shift is proved, the multiplier is
zero (always valid).
"""
function _oa_proj_psd_triangle(y::AbstractVector{Float64})
    n=round(Int,(sqrt(8length(y)+1)-1)/2)
    all(isfinite,y) || return zeros(length(y))
    Y=zeros(n,n);k=0
    for j in 1:n,i in 1:j;k+=1;Y[i,j]=Y[j,i]=y[k];end
    E=LinearAlgebra.eigen(LinearAlgebra.Symmetric(Y))
    P=E.vectors*LinearAlgebra.Diagonal(max.(E.values,0.0))*E.vectors'
    W=zeros(n,n)
    for j in 1:n,i in 1:j;W[i,j]=W[j,i]=i==j ? P[i,i] : (P[i,j]+P[j,i])/2;end
    out=zeros(length(y))
    Ws=_oa_psd_shift(W);Ws===nothing && return out
    k=0;for j in 1:n,i in 1:j;k+=1;out[k]=i==j ? Ws[i,i] : 2Ws[i,j];end
    all(isfinite,out) ? out : zeros(length(y))
end

# W + 2τI with τ grown until `_oa_psd_proved` shows it PSD; `nothing` if never
# (or W is zero). The shift keeps any block structure of W off the diagonal.
function _oa_psd_shift(W::Matrix{Float64})
    n=size(W,1)
    all(iszero,W) && return nothing
    tr=0.0;mx=0.0;for i in 1:n,j in 1:n;mx=max(mx,abs(W[i,j]));end
    for i in 1:n;tr+=max(W[i,i],0.0);end
    τ=4_oa_γ(2n+2)*max(tr,n*mx)+n*floatmin()
    for _ in 1:24
        Ws=copy(W);for i in 1:n;Ws[i,i]+=2τ;end
        _oa_psd_proved(Ws,τ) && return Ws
        τ*=16
    end
    nothing
end

"""
Multipliers for the rows of a `HermitianPositiveSemidefiniteConeTriangle`
constraint: the real parts of the upper triangle (column by column), then the
imaginary parts of the strict upper triangle. The dual vector read the same way
as a Hermitian matrix Ŷ is clipped to its PSD part P, made exactly Hermitian, and
shifted until its real embedding [Re −Im; Im Re] is shown PSD by
`_oa_psd_proved` (a Hermitian matrix is PSD iff its real embedding is). The
weights (Pᵢᵢ, 2 Re Pᵢⱼ, 2 Im Pᵢⱼ) give Σₖ wₖ fₖ = ⟨P, M⟩ ≥ 0 for every M in the
cone, whichever sign convention the imaginary entries use, because the same
reading maps M to a Hermitian PSD matrix or its conjugate. Zero if not proved.
"""
function _oa_proj_psd_hermitian(y::AbstractVector{Float64})
    n=isqrt(length(y));out=zeros(length(y))
    (n*n==length(y) && all(isfinite,y)) || return out
    Y=zeros(ComplexF64,n,n);k=0
    for j in 1:n,i in 1:j;k+=1;Y[i,j]=y[k];end
    for j in 1:n,i in 1:j-1;k+=1;Y[i,j]+=im*y[k];end
    for j in 1:n,i in 1:j-1;Y[j,i]=conj(Y[i,j]);end
    for i in 1:n;Y[i,i]=real(Y[i,i]);end
    E=LinearAlgebra.eigen(LinearAlgebra.Hermitian(Y))
    P=E.vectors*LinearAlgebra.Diagonal(max.(E.values,0.0))*E.vectors'
    Re=zeros(n,n);Im=zeros(n,n)
    for j in 1:n,i in 1:j
        if i==j;Re[i,i]=real(P[i,i])
        else
            r=(real(P[i,j])+real(P[j,i]))/2;q=(imag(P[i,j])-imag(P[j,i]))/2
            Re[i,j]=Re[j,i]=r;Im[i,j]=q;Im[j,i]=-q
        end
    end
    W=[Re -Im;Im Re]    # exactly symmetric: Im is exactly antisymmetric
    Ws=_oa_psd_shift(W);Ws===nothing && return out
    k=0
    for j in 1:n,i in 1:j;k+=1;out[k]=i==j ? Ws[i,i] : 2Ws[i,j];end
    for j in 1:n,i in 1:j-1;k+=1;out[k]=2Ws[n+i,j];end      # Im block: Ws[n+i,j] = Im[i,j]
    all(isfinite,out) ? out : zeros(length(y))
end

_oa_proj_dual(y::Float64,::JuMP.MOI.GreaterThan)=isfinite(y) ? max(y,0.0) : 0.0
_oa_proj_dual(y::Float64,::JuMP.MOI.LessThan)=isfinite(y) ? min(y,0.0) : 0.0
_oa_proj_dual(y::Float64,::JuMP.MOI.EqualTo)=isfinite(y) ? y : 0.0
_oa_proj_dual(y::Float64,::JuMP.MOI.Interval)=isfinite(y) ? y : 0.0
_oa_set_offset(s::JuMP.MOI.GreaterThan)=s.lower
_oa_set_offset(s::JuMP.MOI.LessThan)=s.upper
_oa_set_offset(s::JuMP.MOI.EqualTo)=s.value
_oa_set_offset(s::JuMP.MOI.Interval,y)=y>0 ? s.lower : s.upper

"""Box of every model variable for the safe bound (lifted moments from factor boxes)."""
_oa_safe_box(build)=_oa_safe_box(build.model,build.lift,build.bounds)
function _oa_safe_box(m::JuMP.Model,L,B)
    vb(v)=begin
        _oa_fixed(v) && return (_oa_fixval(v),_oa_fixval(v))
        lo=JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf
        hi=JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf
        s=get(B.variables,_oa_key(v),(-Inf,Inf))
        (max(lo,s[1]),min(hi,s[2]))
    end
    box=Dict{JuMP.VariableRef,NTuple{2,Float64}}()
    for v in JuMP.all_variables(m);box[v]=vb(v);end
    for (a,b,Y) in L.pairs
        _oa_fixed(Y) && continue   # its only value is the stored one
        (la,ha),(lb,hb)=vb(a),vb(b)
        σ=_oa_scale(L,a)*_oa_scale(L,b)  # the model's X_ab = σ·Y uses this float σ
        prods=[p for p in (la*lb,la*hb,ha*lb,ha*hb) if !isnan(p)]
        lo,hi=(isempty(prods) || !(all(isfinite,(la,ha,lb,hb)))) ? (-Inf,Inf) : extrema(prods)
        a==b && (lo=max(lo,0.0);(la<=0<=ha) && (lo=0.0))
        # product and division: relative error ≤ γ₂ < 3u; a product that
        # underflows loses up to floatmin absolutely, amplified by 1/|σ|
        ql,qh=minmax(lo/σ,hi/σ)
        eu=2floatmin()/abs(σ)+2floatmin()
        ql=_oa_down(ql,3_OA_U*abs(ql)+eu)
        qh=_oa_upto(qh,3_OA_U*abs(qh)+eu)
        a==b && (ql=max(ql,0.0))
        y=box[Y];box[Y]=(max(y[1],ql),min(y[2],qh))
    end
    _oa_close_box!(box,m)
    box
end

# Variables without a declared box (e.g. a DER's reactive power, defined only
# by q = Im(u ī) in lifted moments) get one from equality rows whose other
# terms are boxed: x_j = (b − Σ_{k≠j} a_k x_k)/a_j by interval arithmetic,
# widened by the a-priori error of that arithmetic (k products and sums:
# γ_{k+3}·Σ|terms|; the division: relative u). Every feasible point satisfies
# the row, so the box stays valid for the safe bound; without it, a residual
# of 1e-10 on such a variable makes the bound -Inf.
function _oa_close_box!(box,m::JuMP.Model;passes::Int=3)
    for _ in 1:passes
        changed=false
        for cr in JuMP.all_constraints(m,JuMP.AffExpr,JuMP.MOI.EqualTo{Float64})
            o=JuMP.constraint_object(cr);f=o.func
            open=0;j=nothing
            for (v,a) in f.terms
                iszero(a) && continue
                lo,hi=get(box,v,(-Inf,Inf))
                (isfinite(lo) && isfinite(hi)) && continue
                open+=1;j=v;open>1 && break
            end
            open==1 || continue
            aj=f.terms[j];rlo=rhi=o.set.value-f.constant
            mag=abs(o.set.value)+abs(f.constant);k=2
            for (v,a) in f.terms
                (v==j || iszero(a)) && continue
                lo,hi=box[v];t1,t2=a*lo,a*hi
                rlo-=max(t1,t2);rhi-=min(t1,t2);mag+=max(abs(t1),abs(t2));k+=1
            end
            er=_oa_γ(k+3)*_oa_upsum(mag,k)
            q1,q2=rlo/aj,rhi/aj
            e1=er/abs(aj)*(1+4_OA_U)+2_OA_U*abs(q1)+floatmin()
            e2=er/abs(aj)*(1+4_OA_U)+2_OA_U*abs(q2)+floatmin()
            lo,hi=aj>0 ? (_oa_down(q1,e1),_oa_upto(q2,e2)) : (_oa_down(q2,e2),_oa_upto(q1,e1))
            (isnan(lo) || isnan(hi) || lo==Inf || hi==-Inf) && continue   # overflow: no information
            old=get(box,j,(-Inf,Inf));new=(max(old[1],lo),min(old[2],hi))
            new!=old && (box[j]=new;changed=true)
        end
        changed || break
    end
    box
end

# Objective and conic terms of the Lagrangian (with projected conic multipliers),
# and the linear rows with the solver's multipliers, kept apart so the linear
# multipliers can be repaired. Coefficients are accumulators (see _oa_acc):
# r maps each variable to (value, Σ|terms|, k), c0 likewise. `conic_dual`
# (constraint -> raw dual vector, MOI convention) replaces the solver's duals
# (tests feed arbitrary multipliers through it).
_oa_conic_dual(m,c,S)=S in (JuMP.MOI.PositiveSemidefiniteConeTriangle,JuMP.MOI.HermitianPositiveSemidefiniteConeTriangle) ?
    Float64.(JuMP.MOI.get(JuMP.backend(m),JuMP.MOI.ConstraintDual(),JuMP.index(c))) : Float64.(JuMP.dual(c))
_oa_safe_parts(build;kw...)=_oa_safe_parts(build.model;kw...)
function _oa_safe_parts(m::JuMP.Model;conic_dual=nothing)
    cdual(c,S)=conic_dual===nothing ? _oa_conic_dual(m,c,S) : Float64.(conic_dual(c))
    obj=JuMP.objective_function(m)
    r=Dict{JuMP.VariableRef,Tuple{Float64,Float64,Int}}();c0=_OA_ZERO
    if obj isa JuMP.VariableRef
        r[obj]=(1.0,1.0,1)
    else
        c0=(obj.constant,abs(obj.constant),1)
        for (v,a) in obj.terms;iszero(a) || (r[v]=_oa_acc(get(r,v,_OA_ZERO),a,abs(a)));end
    end
    sub!(f::JuMP.AffExpr,w)=begin
        iszero(w) && return
        for (v,a) in f.terms
            iszero(a) && continue
            t=w*a;r[v]=_oa_acc(get(r,v,_OA_ZERO),-t,abs(t))
        end
        iszero(f.constant) || (t=w*f.constant;c0=_oa_acc(c0,-t,abs(t)))
    end
    sub!(v::JuMP.VariableRef,w)=(iszero(w) || (r[v]=_oa_acc(get(r,v,_OA_ZERO),-w,abs(w))))
    rows=Tuple{JuMP.AffExpr,Any,Float64}[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue  # handled by the box
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c)
            if F==JuMP.AffExpr
                push!(rows,(o.func,o.set,Float64(JuMP.dual(c))))
            elseif S==JuMP.MOI.RotatedSecondOrderCone
                y=_oa_proj_rsoc(cdual(c,S))
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            elseif S==JuMP.MOI.SecondOrderCone
                d=cdual(c,S);t,x=_oa_proj_soc(d[1],d[2:end]);y=[t;x]
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            elseif S==JuMP.MOI.PositiveSemidefiniteConeTriangle
                y=_oa_proj_psd_triangle(cdual(c,S))
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            elseif S==JuMP.MOI.HermitianPositiveSemidefiniteConeTriangle
                y=_oa_proj_psd_hermitian(cdual(c,S))
                for (k,f) in enumerate(o.func);sub!(f,y[k]);end
            end  # other cones: zero multiplier
        end
    end
    r,c0,rows
end

# min over the box of the Lagrangian for linear multipliers ys (projected here).
# Returns (bound, unboxed, residual, rounding): `rounding` is the plain
# floating-point evaluation minus `bound` (NaN if the bound is -Inf).
function _oa_safe_eval(r0,c0,rows,ys,box)
    r=copy(r0)
    for ((f,set,_),y0) in zip(rows,ys)
        y=_oa_proj_dual(y0,set)
        y==0 && continue
        b=set isa JuMP.MOI.Interval ? _oa_set_offset(set,y) : _oa_set_offset(set)
        for (v,a) in f.terms
            iszero(a) && continue
            t=y*a;r[v]=_oa_acc(get(r,v,_OA_ZERO),-t,abs(t))
        end
        # y·(b − f₀): two roundings, weight 2
        c0=_oa_acc(c0,y*(b-f.constant),abs(y)*(abs(b)+abs(f.constant)),2)
    end
    e0=_oa_radius(c0)
    acc=c0[1]-e0;mag=abs(c0[1])+e0;N=1
    nominal=c0[1];unboxed=0;res=0.0
    for (v,c) in r
        val=c[1];e=_oa_radius(c)
        (val==0 && e==0) && continue
        lo,hi=get(box,v,(-Inf,Inf))
        # sign of fl(val ± e) equals the sign of the exact value (round to nearest)
        ρl,ρh=val-e,val+e
        if lo==hi && isfinite(lo)
            t=min(ρl*lo,ρh*lo);x=abs(lo);nominal+=val*lo
        else
            val==0 || (res=max(res,abs(val)))
            needlo=ρh>0;needhi=ρl<0
            if (needlo && !isfinite(lo)) || (needhi && !isfinite(hi))
                unboxed+=1;continue
            end
            t=Inf;x=0.0;seen=false
            for s in (lo,hi)
                isfinite(s) || continue
                t=min(t,ρl*s,ρh*s);x=max(x,abs(s));seen=true
            end
            seen || (t=0.0)   # no finite side and no side needed: ρ = 0
            # an overflowed product stays ±Inf: the final _oa_down turns it into −Inf
            side=val>0 ? lo : hi
            val!=0 && isfinite(side) && (nominal+=val*side)
        end
        acc+=t;mag+=(abs(val)+e)*x;N+=1
    end
    unboxed>0 && return -Inf,unboxed,res,NaN
    # each term is exact up to γ₂ (ρ and the product rounded); the sum of N terms
    err=_oa_upsum(_oa_γ(N+4)*_oa_upsum(mag,N+1),3)+(N+2)*floatmin()
    bound=_oa_down(acc,err)
    bound,unboxed,res,(isfinite(bound) ? nominal-bound : NaN)
end

# Dual repair: with the conic multipliers fixed, the best linear multipliers
# solve an LP (min of the conic Lagrangian over the linear rows and the box).
# Its duals are evaluated like any other multipliers, so LP accuracy only
# affects strength, never validity. Returns nothing if the LP gives no duals.
function _oa_repair_duals(r0,c0,rows,box,optimizer,solver_options)
    lp=JuMP.Model(optimizer);JuMP.set_silent(lp)
    _set_solver_options!(lp,solver_options)
    x=Dict{JuMP.VariableRef,JuMP.VariableRef}()
    var(v)=get!(x,v) do
        lo,hi=get(box,v,(-Inf,Inf));w=JuMP.@variable(lp)
        lo==hi ? JuMP.fix(w,lo) : (isfinite(lo) && JuMP.set_lower_bound(w,lo);isfinite(hi) && JuMP.set_upper_bound(w,hi))
        w
    end
    map(f)=begin
        g=JuMP.AffExpr(f.constant)
        for (v,a) in f.terms;JuMP.add_to_expression!(g,a,var(v));end
        g
    end
    cons=[JuMP.@constraint(lp,map(f) in set) for (f,set,_) in rows]
    obj=JuMP.AffExpr(c0[1])
    # dropping tiny terms only changes the LP (strength), not the evaluation
    for (v,c) in r0;abs(c[1])>1e-14 && JuMP.add_to_expression!(obj,c[1],var(v));end
    JuMP.@objective(lp,Min,obj)
    JuMP.optimize!(lp)
    JuMP.has_duals(lp) || return nothing
    [Float64(JuMP.dual(c)) for c in cons]
end

"""
    oa_safe_bound(build; repair_optimizer=nothing, repair_solver_options=())
        -> (; bound, finite, unboxed, residual, solver_bound, repaired, repair_seconds, rounding)

Safe lower bound of a solved `IVROABuild` (in the exact model's SI objective
units), valid for any solver status that returned duals. Conic multipliers are
projected onto their dual cones (and made exact members); linear-row
multipliers onto their sign constraints. Variable bounds are used as the box,
not as rows. `unboxed` counts variables whose infinite box side was needed
(bound -Inf). PSD rows get their duals projected onto the PSD cone
(eigenvalue clipping plus a proved diagonal shift).

Evidence level: valid for every feasible point inside the box, with a-priori
floating-point error bounds (round-to-nearest, classical γ_k bounds). Not
verified: the box provenance (declared/propagated bounds, `build.bounds`) and
the network-to-model mapping. `rounding` is the error term subtracted for
floating-point arithmetic (SI units; NaN if the bound is -Inf).

With `repair_optimizer` (an LP solver), the linear multipliers are repaired:
the conic multipliers stay fixed and the best linear multipliers come from an
LP over the same rows and box. The solver's own multipliers are feasible for
that LP, so the repaired bound is never worse; `bound` is the larger of the
two, and `solver_bound` the unrepaired one.
"""
function oa_safe_bound(build;repair_optimizer=nothing,repair_solver_options=())
    m=build.model
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("safe bound expects minimization"))
    JuMP.has_duals(m) || return (bound=-Inf,finite=false,unboxed=-1,residual=NaN,solver_bound=-Inf,repaired=false,repair_seconds=0.0,rounding=NaN)
    r0,c0,rows=_oa_safe_parts(build)
    box=_oa_safe_box(build)
    scale=_ivrn_objective_scale(build.options.ivr)
    b,unboxed,res,rnd=_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],box)
    solver_bound=_oa_scale_down(b,scale);repaired=false;tr=0.0
    if repair_optimizer!==nothing
        tr=@elapsed ys=try _oa_repair_duals(r0,c0,rows,box,repair_optimizer,repair_solver_options) catch;nothing end
        if ys!==nothing
            b2,u2,res2,rnd2=_oa_safe_eval(r0,c0,rows,ys,box)
            b2>b && ((b,unboxed,res,rnd)=(b2,u2,res2,rnd2);repaired=true)
        end
    end
    (bound=_oa_scale_down(b,scale),finite=isfinite(b),unboxed,residual=res,solver_bound,repaired,repair_seconds=tr,rounding=rnd*scale)
end

# b·scale rounded so that the result is ≤ the exact product (scale > 0).
_oa_scale_down(b,scale)=(p=b*scale;_oa_down(p,_OA_U*abs(p)))

# Safe lower bound (model units) of a solved minimization relaxation, e.g.
# one OBBT subproblem: no dependence on the solver status, -Inf without duals.
function _oa_safe_min(m::JuMP.Model,L,B)
    JuMP.has_duals(m) || return -Inf
    r0,c0,rows=_oa_safe_parts(m)
    first(_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],_oa_safe_box(m,L,B)))
end

# --------------------------------------------------------------------------
# Safe bound of a generic conic JuMP model (e.g. IVRSDP)
# --------------------------------------------------------------------------

_oa_aff(f)=f isa JuMP.VariableRef ? 1.0*f : f
# Outward interval of an affine form over the box (k products and sums:
# γ_{k+2}·Σ|terms| each side, plus underflow).
_oa_iv(f::JuMP.AffExpr,box)=begin
    lo=hi=f.constant;ml=mh=abs(f.constant);k=1
    for (v,a) in f.terms
        iszero(a) && continue
        l,u=get(box,v,(-Inf,Inf))
        tl,th=a>0 ? (a*l,a*u) : (a*u,a*l)
        lo+=tl;hi+=th;ml+=abs(tl);mh+=abs(th);k+=1
    end
    (_oa_down(lo,_oa_γ(k+2)*_oa_upsum(ml,k)+k*floatmin()),_oa_upto(hi,_oa_γ(k+2)*_oa_upsum(mh,k)+k*floatmin()))
end
_oa_set_iv(s::JuMP.MOI.EqualTo)=(s.value,s.value)
_oa_set_iv(s::JuMP.MOI.LessThan)=(-Inf,s.upper)
_oa_set_iv(s::JuMP.MOI.GreaterThan)=(s.lower,Inf)
_oa_set_iv(s::JuMP.MOI.Interval)=(s.lower,s.upper)

"""
Valid box of every variable of a conic JuMP model, from its own constraints:
variable bounds, interval propagation (FBBT) over the affine rows, and PSD
structure (diagonal ≥ 0, |Xᵢⱼ| ≤ √(XᵢᵢXⱼⱼ)) for PSD rows whose entries are
single variables or affine forms. Derived sides are widened by the a-priori
error bound of the interval arithmetic that produced them (γ_k·Σ|terms| for
sums of k products, relative u per division or square root, floatmin against
underflow). Every feasible point of the stored model lies in the box. Not
verified: entry boxes recorded by a formulation in `model.ext[:oa_entry_box]`
(valid for AC-feasible lifts by construction of that formulation, not checked
here).
"""
function _oa_model_box(m::JuMP.Model;passes::Int=20)
    box=Dict{JuMP.VariableRef,NTuple{2,Float64}}()
    for v in JuMP.all_variables(m)
        box[v]=JuMP.is_fixed(v) ? (JuMP.fix_value(v),JuMP.fix_value(v)) :
            (JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf,JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf)
    end
    # A formulation may record a box valid for every AC-feasible lift (not
    # imposed on the model), e.g. IVRSDP's PSD block entries from coordinate
    # magnitude bounds: the safe bound then bounds the AC optimum.
    for (v,(lo,hi)) in get(m.ext,:oa_entry_box,Dict{JuMP.VariableRef,NTuple{2,Float64}}())
        haskey(box,v) || continue
        old=box[v];box[v]=(max(old[1],lo),min(old[2],hi))
    end
    rows=Tuple{JuMP.AffExpr,NTuple{2,Float64}}[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        if F==JuMP.GenericAffExpr{ComplexF64,JuMP.VariableRef} && S<:JuMP.MOI.EqualTo
            for c in JuMP.all_constraints(m,F,S),part in (real,imag)
                o=JuMP.constraint_object(c);x=part(o.set.value);push!(rows,(part(o.func),(x,x)))
            end
        end
        F in (JuMP.AffExpr,JuMP.VariableRef) || continue
        S<:Union{JuMP.MOI.EqualTo,JuMP.MOI.LessThan,JuMP.MOI.GreaterThan,JuMP.MOI.Interval} || continue
        F==JuMP.VariableRef && continue
        for c in JuMP.all_constraints(m,F,S);o=JuMP.constraint_object(c);push!(rows,(_oa_aff(o.func),_oa_set_iv(o.set)));end
    end
    # PSD rows: real (upper triangle) and Hermitian (real upper triangle, then the
    # imaginary strict upper triangle); in both, |Re Mᵢⱼ|, |Im Mᵢⱼ| ≤ √(MᵢᵢMⱼⱼ).
    psd=Tuple{Vector{JuMP.AffExpr},Bool}[]
    for (F,S) in JuMP.list_of_constraint_types(m)
        herm=S==JuMP.MOI.HermitianPositiveSemidefiniteConeTriangle
        (herm || S==JuMP.MOI.PositiveSemidefiniteConeTriangle) || continue
        for c in JuMP.all_constraints(m,F,S);push!(psd,([_oa_aff(f) for f in JuMP.constraint_object(c).func],herm));end
    end
    tighten!(v,lo,hi)=begin
        old=box[v];new=(max(old[1],lo),min(old[2],hi))
        better(n,o,dir)=isfinite(n) && (!isfinite(o) || dir*(n-o)>1e-12*(1+abs(o)))
        ch=better(new[1],old[1],1) || better(new[2],old[2],-1)
        ch && (box[v]=new);ch
    end
    # rows bounding an affine form f ∈ [lo,hi]: propagate to each variable
    function prop!(f,lo,hi)
        ch=false
        for (v,a) in f.terms
            iszero(a) && continue
            rlo=f.constant;rhi=f.constant;ml=mh=abs(f.constant);k=1
            for (w,b) in f.terms
                (w==v || iszero(b)) && continue
                l,u=box[w];t1,t2=b*l,b*u
                tl,th=min(t1,t2),max(t1,t2)
                rlo+=tl;rhi+=th;ml+=abs(tl);mh+=abs(th);k+=1
            end
            # a·v ∈ [lo − rhi, hi − rlo]; error of each numerator: γ_{k+3}·Σ|terms|
            q1,q2=(lo-rhi)/a,(hi-rlo)/a
            (isnan(q1) || isnan(q2)) && continue
            e1=_oa_γ(k+3)*_oa_upsum(mh+abs(lo),k+1)/abs(a)*(1+4_OA_U)+2_OA_U*abs(q1)+(k+1)*floatmin()
            e2=_oa_γ(k+3)*_oa_upsum(ml+abs(hi),k+1)/abs(a)*(1+4_OA_U)+2_OA_U*abs(q2)+(k+1)*floatmin()
            vl,vh=a>0 ? (_oa_down(q1,e1),_oa_upto(q2,e2)) : (_oa_down(q2,e2),_oa_upto(q1,e1))
            (isnan(vl) || isnan(vh)) && continue
            ch|=tighten!(v,vl,vh)
        end
        ch
    end
    for _ in 1:passes
        changed=false
        for (f,(lo,hi)) in rows;changed|=prop!(f,lo,hi);end
        for (M,herm) in psd
            n=herm ? isqrt(length(M)) : round(Int,(sqrt(8length(M)+1)-1)/2);k=0;dg=zeros(n);idx=Dict{Tuple{Int,Int},Int}()
            for j in 1:n,i in 1:j;k+=1;idx[(i,j)]=k;end
            imk=Dict{Tuple{Int,Int},Int}()
            herm && for j in 1:n,i in 1:j-1;k+=1;imk[(i,j)]=k;end
            for i in 1:n
                f=M[idx[(i,i)]];changed|=prop!(f,0.0,Inf);dg[i]=_oa_iv(f,box)[2]
            end
            for j in 1:n,i in 1:j-1
                (isfinite(dg[i]) && isfinite(dg[j])) || continue
                # product (relative u, or < floatmin absolute if it underflows,
                # covered by adding floatmin before the root), square root and
                # the final multiply: relative error < 4u
                r=sqrt(max(dg[i],0.0)*max(dg[j],0.0)+floatmin())*(1+8_OA_U)
                changed|=prop!(M[idx[(i,j)]],-r,r)
                herm && (changed|=prop!(M[imk[(i,j)]],-r,r))
            end
        end
        changed || break
    end
    box
end

"""
    oa_model_safe_bound(model; scale=1.0, repair_optimizer=nothing, repair_solver_options=(), repair_threshold=0.0)
        -> (; bound, finite, unboxed, residual, solver_bound, repaired, repair_seconds, rounding)

Safe lower bound of a solved minimisation over affine rows, second-order,
rotated second-order and PSD cones (any JuMP model of that form, e.g. an
`IVRSDP` build), valid for any solver status that returned duals: conic
multipliers are projected onto their dual cones (exact members) and the
Lagrangian is minimised over a box derived from the model's own constraints
(`_oa_model_box`). `scale` (> 0) converts the objective to reporting units.

Evidence level: valid for every feasible point inside the box, with a-priori
floating-point error bounds (round-to-nearest, classical γ_k bounds). Not
verified: the box provenance (declared/propagated bounds or formulation entry
boxes, `model.ext[:oa_entry_box]`) and the network-to-model mapping.
`rounding` is the error term subtracted for floating-point arithmetic.

With `repair_optimizer` (an LP solver) the linear multipliers are repaired as
in `oa_safe_bound` (conic multipliers fixed; never worse); with
`repair_threshold > 0` only when the safe bound trails the dual objective
by more than that fraction of it.
"""
function oa_model_safe_bound(m::JuMP.Model;scale=1.0,repair_optimizer=nothing,repair_solver_options=(),repair_threshold=0.0)
    JuMP.objective_sense(m)==JuMP.MOI.MIN_SENSE || throw(ArgumentError("safe bound expects minimization"))
    JuMP.has_duals(m) || return (bound=-Inf,finite=false,unboxed=-1,residual=NaN,solver_bound=-Inf,repaired=false,repair_seconds=0.0,rounding=NaN)
    r0,c0,rows=_oa_safe_parts(m);box=_oa_model_box(m)
    b,unboxed,res,rnd=_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],box)
    solver_bound=_oa_scale_down(b,scale);repaired=false;tr=0.0
    if repair_optimizer!==nothing
        dual=try JuMP.dual_objective_value(m) catch;NaN end
        want=repair_threshold<=0 || (isfinite(dual) && (dual-b)>repair_threshold*max(abs(dual),eps()))
        if want
            tr=@elapsed ys=try _oa_repair_duals(r0,c0,rows,box,repair_optimizer,repair_solver_options) catch;nothing end
            if ys!==nothing
                b2,u2,res2,rnd2=_oa_safe_eval(r0,c0,rows,ys,box)
                b2>b && ((b,unboxed,res,rnd)=(b2,u2,res2,rnd2);repaired=true)
            end
        end
    end
    (bound=_oa_scale_down(b,scale),finite=isfinite(b),unboxed,residual=res,solver_bound,repaired,repair_seconds=tr,rounding=rnd*scale)
end
