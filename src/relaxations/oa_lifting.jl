# Moment lifting of an exact quadratic model into (x, X) space.
#
# Every product x_a x_b of free variables is replaced by one shared lifted
# variable X[a,b]. Fixed variables are constants. The lifted model is exact on
# the graph X = x x' and relaxes it elsewhere; the families in
# `oa_families.jl` add valid inequalities that couple X back to x.

"""
Lifted-moment registry attached to one relaxation model.

`alias` maps an eliminated variable to an affine form over representative
variables, as implied by the exact linear rows. Moments are formed only between
representatives: lifted products of linearly dependent coordinates make cones
tight at every feasible point (no Slater point) and stall interior-point solvers.
"""
mutable struct _OALift
    model::JuMP.Model
    X::Dict{Tuple{Int,Int},JuMP.VariableRef}
    pairs::Vector{Tuple{JuMP.VariableRef,JuMP.VariableRef,JuMP.VariableRef}}
    variables::Dict{Int,JuMP.VariableRef}
    alias::Dict{Int,JuMP.AffExpr}   # eliminated variable => affine form in representatives
    homog::Set{Int}                 # fixed variables kept as lifted coordinates
    probe::Union{Nothing,JuMP.VariableRef}  # interior-probe margin (diagnostics only)
    cones::Vector{Tuple{Any,Symbol,String}} # (constraint, family, label) of every conic row
    scale::Dict{Int,Float64}        # typical magnitude per variable; X_ab = s_a s_b Y_ab
end
_OALift(model;homog=Set{Int}(),probe=nothing,scale=Dict{Int,Float64}())=_OALift(model,Dict{Tuple{Int,Int},JuMP.VariableRef}(),
    Tuple{JuMP.VariableRef,JuMP.VariableRef,JuMP.VariableRef}[],Dict{Int,JuMP.VariableRef}(),
    Dict{Int,JuMP.AffExpr}(),homog,probe,Tuple{Any,Symbol,String}[],scale)
_oa_scale(L::_OALift,a::JuMP.VariableRef)=get(L.scale,_oa_key(a),1.0)

"""
Emit `[a; b; terms] ∈ RSOC` (2ab ≥ ‖terms‖²) and register it. With an interior
probe margin `t`, the cone is shifted to `[a - t·sa; b - t; terms]`, so `t > 0`
exhibits a strictly feasible point for it (`sa=0` when `a` is a constant).
"""
function _oa_emit_rsoc!(L::_OALift,a,b,terms,family::Symbol,label::String;sa=1.0)
    # Normalize: the cone is invariant under (a,b,v) -> (αa, βb, sqrt(αβ) v).
    mag(f)=f isa Number ? abs(f) : max(maximum(abs,values(f.terms);init=0.0),abs(f.constant))
    α=mag(a);β=mag(b);α=α>0 ? 1/α : 1.0;β=β>0 ? 1/β : 1.0
    a=α*a;b=β*b;terms=sqrt(α*β).*terms
    t=L.probe
    a2=t===nothing ? a : a-sa*0.5*t
    b2=t===nothing ? b : b-t
    c=JuMP.@constraint(L.model,vcat(a2,b2,terms) in JuMP.RotatedSecondOrderCone())
    push!(L.cones,(c,family,label))
    c
end

_oa_key(v::JuMP.VariableRef)=JuMP.index(v).value
_oa_fixed(v)=JuMP.is_fixed(v)
_oa_fixval(v)=JuMP.fix_value(v)

"""Substitute fixed variables by their values; the result has only free terms."""
function _oa_free(f::JuMP.AffExpr)
    g=JuMP.AffExpr(f.constant)
    for (v,c) in f.terms
        iszero(c) && continue
        if _oa_fixed(v)
            g.constant+=c*_oa_fixval(v)
        else
            JuMP.add_to_expression!(g,c,v)
        end
    end
    g
end
_oa_free(x::Number)=JuMP.AffExpr(float(real(x)))
_oa_free(v::JuMP.VariableRef)=_oa_free(JuMP.AffExpr(0.0,v=>1.0))

"""
Lifted moment for x_a x_b (order-independent, shared), as an affine expression
`s_a s_b Y_ab` in a scaled variable `Y_ab`. With typical magnitudes `s`, every
`Y` is O(1): neutral moments (~1e-4…1e-8 in per unit) would otherwise sit next
to O(1) current moments under absolute interior-point tolerances.
"""
function _oa_X!(L::_OALift,a::JuMP.VariableRef,b::JuMP.VariableRef)
    ka,kb=_oa_key(a),_oa_key(b)
    ka>kb && ((a,b,ka,kb)=(b,a,kb,ka))
    σ=_oa_scale(L,a)*_oa_scale(L,b)
    Y=get!(L.X,(ka,kb)) do
        start=something(JuMP.start_value(a),0.0)*something(JuMP.start_value(b),0.0)/σ
        Y=JuMP.@variable(L.model,base_name="oaX[$ka,$kb]",start=start)
        if _oa_fixed(a) && _oa_fixed(b)
            JuMP.fix(Y,_oa_fixval(a)*_oa_fixval(b)/σ)  # homogenizing coordinates: known moment
        elseif ka==kb
            JuMP.set_lower_bound(Y,0.0)
        end
        push!(L.pairs,(a,b,Y));L.variables[ka]=a;L.variables[kb]=b
        Y
    end
    σ==1.0 ? JuMP.AffExpr(0.0,Y=>1.0) : JuMP.AffExpr(0.0,Y=>σ)
end

"""Substitute fixed variables except homogenizing coordinates."""
function _oa_free(L::_OALift,f)
    isempty(L.homog) && return _oa_free(f)
    f=f isa Number ? JuMP.AffExpr(float(real(f))) : f isa JuMP.VariableRef ? JuMP.AffExpr(0.0,f=>1.0) : f
    g=JuMP.AffExpr(f.constant)
    for (v,c) in f.terms
        iszero(c) && continue
        if _oa_fixed(v) && !(_oa_key(v) in L.homog)
            g.constant+=c*_oa_fixval(v)
        else
            JuMP.add_to_expression!(g,c,v)
        end
    end
    g
end

"""Affine form over representatives only (fixed variables and aliases substituted)."""
function _oa_canon(L::_OALift,f)
    f=_oa_free(L,f);isempty(L.alias) && return f
    g=JuMP.AffExpr(f.constant)
    for (v,c) in f.terms
        a=get(L.alias,_oa_key(v),nothing)
        a===nothing ? JuMP.add_to_expression!(g,c,v) : JuMP.add_to_expression!(g,c,a)
    end
    _oa_free(L,g)
end
_oa_isconst(L::_OALift,f)=isempty(_oa_canon(L,f).terms)

const _OA_CLEAN_RTOL=1e-14

"""
Canonical form of `f` with cancellation round-off removed.

Substituting aliases and fixed values makes terms cancel, leaving residue such
as 1e-17 where the exact coefficient is zero. A coefficient is treated as zero
only when it is below `rtol` times the sum of the magnitudes that were added to
form it, never because it is small next to the rest of the row: behind a stiff
ground a row reads 1e14·Vn + ΣI = 0, and its unit coefficients are real.
Returns the cleaned form and the magnitude sum of its constant.

`rtol` (`_OA_CLEAN_RTOL` = 1e-14, about 90 units of round-off) is a judgement,
not a proof: alias coefficients are themselves rounded, so residue and a genuine
coefficient below ~1e-14 of the cancelled magnitudes cannot be told apart in
floating point. Floating-point elimination (aliasing, RLT re-basis) is listed
among the unverified steps of the IVROA safe bound.
"""
function _oa_canon_clean(L::_OALift,f;rtol=_OA_CLEAN_RTOL)
    f=f isa Number ? JuMP.AffExpr(float(real(f))) : f isa JuMP.VariableRef ? JuMP.AffExpr(0.0,f=>1.0) : f
    coef=JuMP.AffExpr(0.0);mag=JuMP.AffExpr(0.0)   # insertion-ordered: the term order must not depend on hashing
    constant=f.constant;cmag=abs(f.constant)
    function add!(v,c)
        if _oa_fixed(v) && !(_oa_key(v) in L.homog)
            x=c*_oa_fixval(v);constant+=x;cmag+=abs(x)
        else
            JuMP.add_to_expression!(coef,c,v);JuMP.add_to_expression!(mag,abs(c),v)
        end
    end
    for (v,c) in f.terms
        iszero(c) && continue
        a=_oa_fixed(v) ? nothing : get(L.alias,_oa_key(v),nothing)
        if a===nothing
            add!(v,c)
        else
            x=c*a.constant;constant+=x;cmag+=abs(x)
            for (w,d) in a.terms;add!(w,c*d);end
        end
    end
    g=JuMP.AffExpr(abs(constant)<=rtol*cmag ? 0.0 : constant)
    for (v,c) in coef.terms;abs(c)>rtol*mag.terms[v] && JuMP.add_to_expression!(g,c,v);end
    g,cmag
end

"""`a − κ·b` with cancellation round-off removed (see `_oa_canon_clean`)."""
function _oa_combine_clean(a::JuMP.AffExpr,κ::Float64,b::JuMP.AffExpr;rtol=_OA_CLEAN_RTOL)
    x=a.constant-κ*b.constant
    g=JuMP.AffExpr(abs(x)<=rtol*(abs(a.constant)+abs(κ*b.constant)) ? 0.0 : x)
    for (v,ca) in a.terms
        cb=κ*get(b.terms,v,0.0);c=ca-cb
        abs(c)>rtol*(abs(ca)+abs(cb)) && JuMP.add_to_expression!(g,c,v)
    end
    for (v,cb) in b.terms
        (haskey(a.terms,v) || iszero(κ*cb)) || JuMP.add_to_expression!(g,-κ*cb,v)
    end
    g
end

"""
Sparse affine elimination over the exact model's equality rows.

Each row (in canonical form) with at most `max_terms` terms eliminates its
largest-coefficient variable, so every substitution coefficient is at most one
in magnitude. Substitutions are kept fully resolved (aliases never refer to
eliminated variables) and are skipped when any resolved alias would exceed
`max_fill` terms. One-term rows fix their variable. Returns counts.
"""
function _oa_aliases!(L::_OALift;max_terms=2,max_fill=typemax(Int))
    model=L.model;fixed=0;aliased=0;changed=true
    rows=[JuMP.constraint_object(c) for c in JuMP.all_constraints(model,JuMP.AffExpr,JuMP.MOI.EqualTo{Float64})]
    scale=[maximum(abs,values(o.func.terms);init=0.0) for o in rows]
    users=Dict{Int,Vector{Int}}()  # representative => eliminated variables whose alias uses it
    while changed
        changed=false
        for (r,o) in enumerate(rows)
            # After substitution a used row cancels to round-off, which must not
            # be read as a new equation: only cancellation residue is removed.
            g,cmag=_oa_canon_clean(L,o.func);s=scale[r]
            s>0 || continue
            t=collect(g.terms)
            isempty(t) && continue
            # A coefficient far below the row's scale is real (a stiff row), but
            # eliminating through it is ill-conditioned: keep the row as it is.
            any(x->abs(x[2])<=1e-7s,t) && continue
            length(t)<=max_terms || continue
            rhs=o.set.value-g.constant
            abs(rhs)<=_OA_CLEAN_RTOL*(abs(o.set.value)+cmag) && (rhs=0.0)  # cancellation round-off
            if length(t)==1
                v,c=t[1];_oa_key(v) in L.homog && continue
                JuMP.fix(v,rhs/c;force=true);fixed+=1;changed=true;continue
            end
            cand=[k for (k,(v,c)) in enumerate(t) if !(_oa_key(v) in L.homog)]
            isempty(cand) && continue
            k=cand[argmax([(abs(t[k][2]),_oa_key(t[k][1])) for k in cand])];v,c=t[k]
            a=JuMP.AffExpr(rhs/c)
            for (w,d) in t;w==v || JuMP.add_to_expression!(a,-d/c,w);end
            dependents=get(users,_oa_key(v),Int[])
            # Resolving v inside existing aliases must respect the fill cap.
            if max_fill<typemax(Int)
                length(a.terms)>max_fill && continue
                any(j->length(L.alias[j].terms)+length(a.terms)-1>max_fill,dependents) && continue
            end
            for j in dependents
                b=L.alias[j];cv=get(b.terms,v,0.0);iszero(cv) && continue
                delete!(b.terms,v);JuMP.add_to_expression!(b,cv,a)
                for w in keys(a.terms);push!(get!(users,_oa_key(w),Int[]),j);end
            end
            L.alias[_oa_key(v)]=a;delete!(users,_oa_key(v))
            for w in keys(a.terms);push!(get!(users,_oa_key(w),Int[]),_oa_key(v));end
            aliased+=1;changed=true
        end
    end
    (;fixed,aliased)
end

"""Lifted image of the product of two real affine forms."""
function _oa_moment!(L::_OALift,f,g)
    f=_oa_canon(L,f);g=_oa_canon(L,g)
    r=JuMP.AffExpr(f.constant*g.constant)
    for (v,c) in g.terms;JuMP.add_to_expression!(r,f.constant*c,v);end
    for (v,c) in f.terms;JuMP.add_to_expression!(r,g.constant*c,v);end
    for (a,ca) in f.terms,(b,cb) in g.terms
        JuMP.add_to_expression!(r,ca*cb,_oa_X!(L,a,b))
    end
    r
end

"""Split a quadratic expression into its free quadratic part and an affine part."""
function _oa_split_quad(q::JuMP.QuadExpr)
    aff=_oa_free(q.aff);quad=JuMP.QuadExpr()
    for (pair,c) in q.terms
        iszero(c) && continue
        a,b=pair.a,pair.b;fa,fb=_oa_fixed(a),_oa_fixed(b)
        if fa && fb
            aff.constant+=c*_oa_fixval(a)*_oa_fixval(b)
        elseif fa
            JuMP.add_to_expression!(aff,c*_oa_fixval(a),b)
        elseif fb
            JuMP.add_to_expression!(aff,c*_oa_fixval(b),a)
        else
            JuMP.add_to_expression!(quad,c,a,b)
        end
    end
    quad,aff
end

"""Linear lifted image of a quadratic expression."""
function _oa_lift_quad!(L::_OALift,q::JuMP.QuadExpr)
    aff=_oa_canon(L,q.aff)
    for (pair,c) in q.terms
        iszero(c) && continue
        JuMP.add_to_expression!(aff,c,_oa_moment!(L,JuMP.AffExpr(0.0,pair.a=>1.0),JuMP.AffExpr(0.0,pair.b=>1.0)))
    end
    aff
end

"""Curvature of a free quadratic part: `:zero`, `:convex`, `:concave` or `:indefinite`."""
function _oa_curvature(quad::JuMP.QuadExpr;tol=1e-10)
    isempty(quad.terms) && return :zero
    vars=unique(v for pair in keys(quad.terms) for v in (pair.a,pair.b))
    idx=Dict(v=>k for (k,v) in enumerate(vars));n=length(vars)
    Q=zeros(n,n)
    for (pair,c) in quad.terms
        i,j=idx[pair.a],idx[pair.b]
        if i==j;Q[i,i]+=c else Q[i,j]+=c/2;Q[j,i]+=c/2 end
    end
    λ=eigvals(Symmetric(Q));s=max(1.0,maximum(abs,λ))
    minimum(λ)>=-tol*s && return :convex
    maximum(λ)<=tol*s && return :concave
    :indefinite
end

"""Normalized identity of a free quadratic form, with its leading coefficient."""
function _oa_quad_key(quad::JuMP.QuadExpr)
    terms=[(minmax(_oa_key(p.a),_oa_key(p.b))...,c) for (p,c) in quad.terms if !iszero(c)]
    isempty(terms) && return nothing,0.0
    sort!(terms)
    lead=terms[1][3]
    Tuple((a,b,round(c/lead;sigdigits=10)) for (a,b,c) in terms),lead
end

"""Square-root factors of a convex free quadratic: quad = Σ t_k², t_k affine."""
function _oa_convex_factors(quad::JuMP.QuadExpr;tol=1e-12)
    vars=unique(v for pair in keys(quad.terms) for v in (pair.a,pair.b))
    idx=Dict(v=>k for (k,v) in enumerate(vars));n=length(vars)
    Q=zeros(n,n)
    for (pair,c) in quad.terms
        i,j=idx[pair.a],idx[pair.b]
        if i==j;Q[i,i]+=c else Q[i,j]+=c/2;Q[j,i]+=c/2 end
    end
    F=eigen(Symmetric(Q));s=max(1.0,maximum(abs,F.values))
    terms=JuMP.AffExpr[]
    for k in 1:n
        λ=F.values[k];λ<=tol*s && continue
        t=JuMP.AffExpr(0.0)
        for j in 1:n
            c=sqrt(λ)*F.vectors[j,k];abs(c)>1e-15 && JuMP.add_to_expression!(t,c,vars[j])
        end
        push!(terms,t)
    end
    terms
end

"""
Fix variables that the affine equality rows determine uniquely.

A variable x_j is constant on {x : A x = b} iff e_j lies in the row space of A;
then x_j = bᵀy for any y with Aᵀy = e_j. `candidates` (e.g. variables whose
propagated interval nearly collapsed) are tested with one sparse QR of Aᵀ.
FBBT alone only converges geometrically to such values and can leave
coordinates at ±1e-10 that are identically zero, whose moments then make every
minor through them tight (no Slater point). Returns the number fixed.

Acceptance, for the computed y (sparse QR solve):
- a floating-point screen: ‖Aᵀy − e_j‖ below `tol·1e-3` (stiff rows: a
  near-perfect ground with admittance ~1e11 makes a variable *nearly*
  determined), and every entry of Aᵀy at its target up to the a-priori
  evaluation error γ_k·(|Aᵀ||y|);
- then an exact check in rational arithmetic: after dropping round-off entries
  of y, Aᵀy = e_j must hold exactly, and bᵀy (with fixed variables folded into b
  exactly) must be exactly representable in Float64. Only then is x_j fixed to
  that value, so a fix never removes a feasible point; otherwise x_j stays free.
`box` is accepted for compatibility and not used.
"""
function _oa_fix_determined!(model::JuMP.Model,candidates;tol=1e-9,box=nothing)
    cand=[v for v in candidates if !_oa_fixed(v)]
    isempty(cand) && return 0
    rows=[JuMP.constraint_object(c) for c in JuMP.all_constraints(model,JuMP.AffExpr,JuMP.MOI.EqualTo{Float64})]
    col=Dict{JuMP.VariableRef,Int}();I=Int[];J=Int[];V=Float64[];b=Float64[]
    Q(x)=Rational{BigInt}(x)
    exact=Tuple{Vector{Tuple{Int,Float64}},Rational{BigInt}}[]   # (free terms, exact rhs) per row
    for o in rows
        g=_oa_free(o.func);isempty(g.terms) && continue
        push!(b,o.set.value-g.constant);r=length(b)
        rhs=Q(o.set.value)-Q(o.func.constant);terms=Tuple{Int,Float64}[]
        for (v,c) in o.func.terms
            iszero(c) && continue
            _oa_fixed(v) && (rhs-=Q(c)*Q(_oa_fixval(v));continue)
            k=get!(col,v,length(col)+1);push!(terms,(k,c))
        end
        for (v,c) in g.terms;iszero(c) || (push!(I,r);push!(J,col[v]);push!(V,c));end
        push!(exact,(terms,rhs))
    end
    isempty(b) && return 0
    A=sparse(I,J,V,length(b),length(col))
    At=sparse(A');absAt=abs.(At)
    F=qr(At)
    # Longest row of Aᵀ (a variable's row count): the dot products in Aᵀy.
    k=maximum(diff(A.colptr);init=0)+1
    n=0
    for v in cand
        j=get(col,v,0);j==0 && continue
        e=zeros(length(col));e[j]=1.0
        y=F\e
        r=At*y
        # Floating-point screen: residual test (stiff rows, see the docstring),
        # then every entry at its target up to the evaluation error of Aᵀy.
        norm(r-e)<=tol*1e-3 || continue
        err=_oa_γ(k+2).*(absAt*abs.(y)).+k*_OA_ETA
        all(i->abs(r[i]-e[i])<=err[i],eachindex(r)) || continue
        # Exact check in rational arithmetic: any y with Aᵀy = e_j exactly proves
        # x_j = bᵀy on every feasible point. Round-off entries of the computed y
        # are dropped first; if the identity is not exact, x_j is left free. The
        # value is fixed only if bᵀy is exactly representable, so the fix never
        # removes a feasible point.
        ymax=maximum(abs,y);S=[i for i in eachindex(y) if abs(y[i])>1e-12*ymax]
        s=Dict{Int,Rational{BigInt}}();val=Q(0)
        for i in S
            yi=Q(y[i]);terms,rhs=exact[i]
            for (c,a) in terms;s[c]=get(s,c,Q(0))+Q(a)*yi;end
            val+=rhs*yi
        end
        all(((c,x),)->x==(c==j ? 1 : 0),s) && get(s,j,Q(0))==1 || continue
        vf=Float64(val);Q(vf)==val || continue
        JuMP.fix(v,vf;force=true);n+=1
    end
    n
end

_oa_interval(s::JuMP.MOI.EqualTo)=(s.value,s.value)
_oa_interval(s::JuMP.MOI.GreaterThan)=(s.lower,Inf)
_oa_interval(s::JuMP.MOI.LessThan)=(-Inf,s.upper)
_oa_interval(s::JuMP.MOI.Interval)=(s.lower,s.upper)


"""
Condition every linear row of the relaxation (after all families).

Terms whose coefficient is below `tol` times the row's largest coefficient are
mostly round-off from eliminations and rotations; with ratios up to 1e10 in
one row they defeat interior-point scaling. A term `a⋅y` with a finite box
`y ∈ [l, u]` is removed and the row's bounds are widened by the range of `a⋅y`,
so the new row is implied by the old one (a valid relaxation; an equality may
become a narrow interval). Terms of unboxed variables are kept. With
`equilibrate`, each row is then scaled by a power of two (exact in floating
point) so its largest coefficient lies in [0.5, 1).
"""
function _oa_condition_rows!(model::JuMP.Model,box;tol=1e-9,equilibrate=true,tags=nothing,owners=nothing)
    cleaned=0;changed=0
    for (F,S) in collect(JuMP.list_of_constraint_types(model))
        F==JuMP.AffExpr || continue
        refs=JuMP.all_constraints(model,F,S);new=JuMP.ScalarConstraint[];keep=trues(length(refs));newtags=Symbol[];newowners=Any[]
        for (n,c) in enumerate(refs)
            o=JuMP.constraint_object(c);f=o.func
            isempty(f.terms) && continue
            amax=maximum(abs,values(f.terms))
            lo,hi=_oa_interval(o.set) .- f.constant
            g=JuMP.AffExpr(0.0);k=0
            for (v,a) in f.terms
                l,u=get(box,v,(-Inf,Inf))
                if abs(a)<tol*amax && isfinite(l) && isfinite(u)
                    cl,cu=minmax(a*l,a*u);lo-=cu;hi-=cl;k+=1
                else
                    JuMP.add_to_expression!(g,a,v)
                end
            end
            (k==0 && !equilibrate) && continue
            σ=1.0
            if equilibrate && !isempty(g.terms)
                e=exponent(maximum(abs,values(g.terms)))+1;σ=2.0^(-e)  # max |σa| in [0.5, 1)
            end
            (k==0 && σ==1.0) && continue
            g=σ*g;lo,hi=σ*lo,σ*hi
            set=lo==hi ? JuMP.MOI.EqualTo(lo) : isinf(lo) ? JuMP.MOI.LessThan(hi) :
                isinf(hi) ? JuMP.MOI.GreaterThan(lo) : JuMP.MOI.Interval(lo,hi)
            push!(new,JuMP.ScalarConstraint(g,set));keep[n]=false
            tags===nothing || push!(newtags,get(tags,c,:unknown))
            owners===nothing || push!(newowners,get(owners,c,nothing))
            cleaned+=k;changed+=1
        end
        for (n,c) in enumerate(refs);keep[n] || (JuMP.delete(model,c);tags===nothing || delete!(tags,c);owners===nothing || delete!(owners,c));end
        for (n,con) in enumerate(new)
            c=JuMP.add_constraint(model,con);tags===nothing || (tags[c]=newtags[n])
            owners===nothing || newowners[n]===nothing || (owners[c]=newowners[n])
        end
    end
    (cleaned_terms=cleaned,rows=changed)
end

"""Tag every untagged row (affine or conic) of `model` with `tag` (row provenance for diagnostics)."""
function _oa_tag_rows!(tags,model::JuMP.Model,tag::Symbol)
    for (F,S) in JuMP.list_of_constraint_types(model)
        F==JuMP.VariableRef && continue
        for c in JuMP.all_constraints(model,F,S);haskey(tags,c) || (tags[c]=tag);end
    end
    tags
end
