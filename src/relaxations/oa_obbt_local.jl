# Local OBBT subproblems.
#
# A full-network OBBT subproblem costs a whole relaxation solve per bound
# (8–10 s on a 538-bus feeder). With `obbt_scope=:local` each target is
# bounded over the rows within `obbt_depth` hops of its coordinates in the
# variable–row graph, plus the current boxes of every variable those rows
# touch (lifted moments boxed from their factor boxes). Dropping rows only
# enlarges the feasible set, so the bound stays valid; the safe bound of the
# submodel is the bound. Boxes of neighbouring coordinates carry the rest of
# the network, so local OBBT is iterated (`obbt_rounds`) with propagation in
# between, like FBBT with LP/conic strength (cf. Chen, Atamtürk and Oren's
# neighbourhood bound tightening for AC OPF).

# Plain-data copy of a relaxation: rows as (components, set), components as
# (variable indices, coefficients, constant) with fixed variables substituted.
# Built once, read concurrently by the worker threads.
struct _OALocalData
    index::Dict{JuMP.VariableRef,Int}
    lo::Vector{Float64}
    hi::Vector{Float64}
    rows::Vector{Tuple{Vector{Tuple{Vector{Int},Vector{Float64},Float64}},Any}}
    adj::Vector{Vector{Int}}
end

function _oa_local_comp(f,index)
    f isa JuMP.VariableRef && (f=1.0*f)
    idx=Int[];co=Float64[];c=Float64(f.constant)
    for (v,a) in f.terms
        iszero(a) && continue
        if _oa_fixed(v)
            c+=a*_oa_fixval(v)
        else
            push!(idx,index[v]);push!(co,a)
        end
    end
    (idx,co,c)
end

function _oa_local_data(m::JuMP.Model,L,B)
    box=_oa_safe_box(m,L,B)
    vars=[v for v in JuMP.all_variables(m) if !_oa_fixed(v)]
    index=Dict(v=>i for (i,v) in enumerate(vars))
    lo=[box[v][1] for v in vars];hi=[box[v][2] for v in vars]
    rows=Tuple{Vector{Tuple{Vector{Int},Vector{Float64},Float64}},Any}[]
    adj=[Int[] for _ in vars]
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue
        F in (JuMP.AffExpr,Vector{JuMP.AffExpr}) ||
            throw(ArgumentError("local OBBT supports affine and vector-affine (conic) rows only, not $F"))
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c)
            comps=o.func isa AbstractVector ? [_oa_local_comp(g,index) for g in o.func] : [_oa_local_comp(o.func,index)]
            all(q->isempty(q[1]),comps) && continue
            push!(rows,(comps,o.set));r=length(rows)
            for (idx,_,_) in comps, i in idx
                (isempty(adj[i]) || adj[i][end]!=r) && push!(adj[i],r)
            end
        end
    end
    _OALocalData(index,lo,hi,rows,adj)
end

# Rows within `depth` hops of the start variables (capped at `maxrows`).
function _oa_local_rows(D::_OALocalData,start,depth::Int,maxrows::Int)
    seenv=falses(length(D.lo));seenr=falses(length(D.rows));kept=Int[]
    frontier=Int[]
    for i in start;seenv[i] || (seenv[i]=true;push!(frontier,i));end
    for _ in 1:depth
        next=Int[]
        for v in frontier, r in D.adj[v]
            seenr[r] && continue
            seenr[r]=true;push!(kept,r)
            length(kept)>=maxrows && return sort!(kept)
            for (idx,_,_) in D.rows[r][1], i in idx
                seenv[i] || (seenv[i]=true;push!(next,i))
            end
        end
        isempty(next) && break
        frontier=next
    end
    sort!(kept)
end

# Submodel over the kept rows; every variable gets its box as bounds.
function _oa_local_model(D::_OALocalData,rows,optimizer,solver_options)
    sm=JuMP.Model(optimizer);JuMP.set_silent(sm);_set_solver_options!(sm,solver_options)
    x=Dict{Int,JuMP.VariableRef}()
    var(i)=get!(x,i) do
        w=JuMP.@variable(sm);lo,hi=D.lo[i],D.hi[i]
        if lo==hi
            JuMP.fix(w,lo)
        else
            isfinite(lo) && JuMP.set_lower_bound(w,lo);isfinite(hi) && JuMP.set_upper_bound(w,hi)
        end
        w
    end
    expr(q)=begin
        idx,co,c=q;g=JuMP.AffExpr(c)
        for k in eachindex(idx);JuMP.add_to_expression!(g,co[k],var(idx[k]));end
        g
    end
    for r in rows
        comps,set=D.rows[r]
        set isa JuMP.MOI.AbstractVectorSet ? JuMP.@constraint(sm,[expr(q) for q in comps] in set) :
            JuMP.@constraint(sm,expr(comps[1]) in set)
    end
    sm,x,expr
end

# Safe-bound minimum of a solved submodel (its variable bounds are the box).
function _oa_local_safe_min(sm::JuMP.Model,x::Dict{Int,JuMP.VariableRef},D::_OALocalData)
    JuMP.has_duals(sm) || return -Inf
    box=Dict{JuMP.VariableRef,NTuple{2,Float64}}(w=>(D.lo[i],D.hi[i]) for (i,w) in x)
    r0,c0,rows=_oa_safe_parts(sm)
    first(_oa_safe_eval(r0,c0,rows,[y for (_,_,y) in rows],box))
end
