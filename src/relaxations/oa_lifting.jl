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
end
_OALift(model;homog=Set{Int}())=_OALift(model,Dict{Tuple{Int,Int},JuMP.VariableRef}(),
    Tuple{JuMP.VariableRef,JuMP.VariableRef,JuMP.VariableRef}[],Dict{Int,JuMP.VariableRef}(),
    Dict{Int,JuMP.AffExpr}(),homog)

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

"""Lifted variable for x_a x_b (order-independent, shared)."""
function _oa_X!(L::_OALift,a::JuMP.VariableRef,b::JuMP.VariableRef)
    ka,kb=_oa_key(a),_oa_key(b)
    ka>kb && ((a,b,ka,kb)=(b,a,kb,ka))
    get!(L.X,(ka,kb)) do
        start=something(JuMP.start_value(a),0.0)*something(JuMP.start_value(b),0.0)
        X=JuMP.@variable(L.model,base_name="oaX[$ka,$kb]",start=start)
        if _oa_fixed(a) && _oa_fixed(b)
            JuMP.fix(X,_oa_fixval(a)*_oa_fixval(b))  # homogenizing coordinates: known moment
        elseif ka==kb
            JuMP.set_lower_bound(X,0.0)
        end
        push!(L.pairs,(a,b,X));L.variables[ka]=a;L.variables[kb]=b
        X
    end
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
    # Noise threshold relative to each row's original scale: after substitution a
    # used row cancels to round-off, which must not be read as a new equation.
    scale=[maximum(abs,values(o.func.terms);init=0.0) for o in rows]
    users=Dict{Int,Vector{Int}}()  # representative => eliminated variables whose alias uses it
    while changed
        changed=false
        for (r,o) in enumerate(rows)
            g=_oa_canon(L,o.func);s=scale[r]
            s>0 || continue
            t=[(v,c) for (v,c) in g.terms if abs(c)>1e-13s]
            isempty(t) && continue
            # Ambiguous small coefficients: keep the row as an ordinary constraint.
            any(x->abs(x[2])<=1e-7s,t) && continue
            length(t)<=max_terms || continue
            rhs=o.set.value-g.constant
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
