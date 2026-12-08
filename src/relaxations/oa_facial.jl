# Implicit equalities (cheap facial reduction of the linear part).
#
# An inequality row that holds with equality at every feasible point puts the
# whole feasible set on a face: no strict interior exists, and interior-point
# solvers stall. Such rows are found by LPs that maximise a common slack: each
# candidate inequality side j gets tⱼ ∈ [0, 1] and is tightened by tⱼ (in units
# of its largest coefficient). Rows that reach tⱼ > tol can be strict, and drop
# out. When the best Σ tⱼ over the remaining candidates is below tol, no
# remaining side can move by more than tol: they are implicit equalities (to
# that tolerance). Every round removes at least one candidate, so at most
# (candidates + 1) LPs are solved; usually a handful.
#
# The result is numerical, not certified. Turning detected rows into
# equalities is therefore paired with `:oa_true_sets`, which keeps the
# original sets for `oa_safe_bound` so certified bounds stay valid.

"""
    oa_implicit_equalities(build; optimizer, solver_options=(), tol=1e-7,
                           max_rounds=50, cones=false, variable_bounds=true,
                           cone_slacks=false, linear_slacks=true, cone_scale=false,
                           cone_weights=nothing)

Detect the inequality rows (and, with `variable_bounds`, the variable bounds)
of an assembled IVROA model that are tight at every feasible point. Only
affine rows are candidates. With `cones=false` the conic rows are dropped, so
the LP describes a polyhedral outer set: every row it reports is an implicit
equality of the full relaxation too, but implicit equalities caused by the
cones are missed. `cones=true` keeps the conic rows (needs a conic optimizer).
`cone_slacks=true` also makes every second-order cone a candidate (its radius
is shifted by the slack): reported cones are tight at every feasible point,
i.e. they hold the relaxation on a face. `linear_slacks=false` keeps the
affine rows as plain constraints (cones only). With `cone_scale=true` a cone's
slack is measured relative to its radius: the shift is `t·w` with `w` the
largest value the radius term(s) can take over the variable bounds, so a cone
on small coordinates (neutrals, ~1e-3 pu) is not reported merely because its
absolute slack cannot exceed `tol`. `cone_weights` (a `Dict` from cone
constraint to weight, e.g. the radius at a relaxation optimum) overrides it.

Returns `(; implicit, by_tag, candidates, rounds, status, seconds, slack)`.
`implicit` lists `(ref, side, tag)` with `ref` a constraint or a variable,
`side ∈ (:lower, :upper, :cone)`, `tag` the family that added the row
(`:bound` for variable bounds). `slack` holds the final maximal slack of each
implicit side (all below `tol`).
"""
oa_implicit_equalities(build;kwargs...)=_oa_implicit_equalities(build.model;kwargs...)

function _oa_implicit_equalities(m::JuMP.Model;optimizer,solver_options=(),tol=1e-7,max_rounds=50,
                                 cones=false,variable_bounds=true,cone_slacks=false,linear_slacks=true,cone_scale=false,cone_weights=nothing)
    t0=time()
    cone_slacks && (cones=true)
    tags=get(m.ext,:oa_row_tags,Dict{JuMP.ConstraintRef,Symbol}())
    lp=JuMP.Model(optimizer);JuMP.set_silent(lp);_set_solver_options!(lp,solver_options)
    x=Dict{JuMP.VariableRef,JuMP.VariableRef}()
    var(v)=get!(()->JuMP.@variable(lp),x,v)
    map(f::JuMP.AffExpr)=begin
        g=JuMP.AffExpr(f.constant)
        for (v,a) in f.terms
            _oa_fixed(v) ? (g.constant+=a*_oa_fixval(v)) : JuMP.add_to_expression!(g,a,var(v))
        end
        g
    end
    cand=Tuple{Any,Symbol,Symbol}[];slack=JuMP.VariableRef[]
    side!(ref,s,tag,g,bound,w)=begin
        t=JuMP.@variable(lp,lower_bound=0.0,upper_bound=1.0)
        s==:lower ? JuMP.@constraint(lp,g-w*t>=bound) : JuMP.@constraint(lp,g+w*t<=bound)
        push!(cand,(ref,s,tag));push!(slack,t)
    end
    for (F,S) in JuMP.list_of_constraint_types(m)
        F==JuMP.VariableRef && continue
        for c in JuMP.all_constraints(m,F,S)
            o=JuMP.constraint_object(c)
            if F==JuMP.AffExpr
                g=map(o.func);isempty(g.terms) && continue
                w=maximum(abs,values(g.terms));lo,hi=_oa_interval(o.set)
                tag=get(tags,c,:unknown)
                if lo==hi || !linear_slacks
                    lo==hi ? JuMP.@constraint(lp,g==lo) : (isfinite(lo) && JuMP.@constraint(lp,g>=lo);isfinite(hi) && JuMP.@constraint(lp,g<=hi))
                else
                    isfinite(lo) && side!(c,:lower,tag,g,lo,w)
                    isfinite(hi) && side!(c,:upper,tag,g,hi,w)
                end
            elseif cones && S in (JuMP.MOI.SecondOrderCone,JuMP.MOI.RotatedSecondOrderCone)
                fs=[map(f isa JuMP.AffExpr ? f : 1.0*f) for f in o.func]
                if cone_slacks
                    # Shift the cone's radius (SOC: t; rotated: t and u) by its slack.
                    t=JuMP.@variable(lp,lower_bound=0.0,upper_bound=1.0)
                    w=1.0
                    if cone_scale
                        r=S==JuMP.MOI.RotatedSecondOrderCone ? [_oa_affine_hi(o.func[1]),_oa_affine_hi(o.func[2])] : [_oa_affine_hi(o.func[1])]
                        w=minimum(r);(isfinite(w) && w>0) || (w=1.0)
                    end
                    cone_weights===nothing || (w=get(cone_weights,c,w))
                    fs[1]=fs[1]-w*t;S==JuMP.MOI.RotatedSecondOrderCone && (fs[2]=fs[2]-w*t)
                    push!(cand,(c,:cone,get(tags,c,:unknown)));push!(slack,t)
                end
                JuMP.@constraint(lp,fs in S(length(fs)))
            end
        end
    end
    for v in JuMP.all_variables(m)
        _oa_fixed(v) && continue
        lo=JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf
        hi=JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf
        (isfinite(lo) || isfinite(hi)) || continue
        y=var(v)
        if lo==hi
            JuMP.fix(y,lo)
        elseif variable_bounds && linear_slacks
            isfinite(lo) && side!(v,:lower,:bound,JuMP.AffExpr(0.0,y=>1.0),lo,1.0)
            isfinite(hi) && side!(v,:upper,:bound,JuMP.AffExpr(0.0,y=>1.0),hi,1.0)
        else
            isfinite(lo) && JuMP.set_lower_bound(y,lo);isfinite(hi) && JuMP.set_upper_bound(y,hi)
        end
    end
    active=collect(eachindex(cand));rounds=0;status="NOT_RUN";val=zeros(length(cand))
    while !isempty(active) && rounds<max_rounds
        rounds+=1
        JuMP.@objective(lp,Max,sum(slack[j] for j in active))
        JuMP.optimize!(lp)
        status=string(JuMP.termination_status(lp))
        JuMP.has_values(lp) || break
        for j in active;val[j]=JuMP.value(slack[j]);end
        strict=[j for j in active if val[j]>tol]
        isempty(strict) && break
        for j in strict;JuMP.fix(slack[j],0.0;force=true);end
        active=setdiff(active,strict)
    end
    ok=status in ("OPTIMAL","ALMOST_OPTIMAL","SLOW_PROGRESS") && all(val[j]<=tol for j in active)
    implicit=ok ? cand[active] : Tuple{Any,Symbol,Symbol}[]
    by_tag=Dict{Symbol,Int}()
    for (_,_,tag) in implicit;by_tag[tag]=get(by_tag,tag,0)+1;end
    (;implicit,by_tag,candidates=length(cand),rounds,status,seconds=time()-t0,
      slack=ok ? val[active] : Float64[])
end

# Largest value of an affine (or variable) expression over the variable bounds
# of its model (fixed variables at their values); Inf when unbounded.
function _oa_affine_hi(f)
    f isa JuMP.VariableRef && (f=1.0*f)
    s=f.constant
    for (v,a) in f.terms
        iszero(a) && continue
        if _oa_fixed(v)
            s+=a*_oa_fixval(v)
        else
            b=a>0 ? (JuMP.has_upper_bound(v) ? JuMP.upper_bound(v) : Inf) : (JuMP.has_lower_bound(v) ? JuMP.lower_bound(v) : -Inf)
            s+=a*b
        end
    end
    s
end
