# Assembly, bound pipeline orchestration, OBBT and solving of IVROA.

"""
    OAOptions(; kwargs...)

Configuration of the exact-network outer approximation (`IVROA`).

The exact IVR model (`ivr`, an `IVRNLPOptions`) supplies variables, linear
circuit rows, objective and physical limits unchanged. Every nonconvex
quadratic row is replaced by its lifted linear image in moments `X ≈ x x'`;
convex rows are kept and (with `lift_convex`) also lifted. Strength then comes
from independent switches:

- `families`: subset of `OA_FAMILIES`
  - `:network_rlt` lifted circuit consistency (KCL × voltages, rows × own
    currents); `kcl_multipliers` = `:bus` or `:terminal`, `row_multipliers` =
    `:support` (all row coordinates) or `:currents`; `rlt_presolve=:qr` drops
    linearly dependent lifted rows (`:none` keeps them)
- `fix_zero_variables`: fix variables whose bound interval has collapsed
- `moment_scaling`: lift `X_ab = s_a s_b Y_ab` with typical magnitudes `s`
  from the bound store, so all moment variables are O(1)
- `homogenize`: keep fixed source-voltage coordinates as lifted coordinates
  with known moments, so source power and Tellegen's balance live in moment
  space (as in SDP/IVRSOC) instead of coupling linear x to lifted X
- `merge_duplicate_rows`: merge exactly proportional linear rows into one row
  with the intersected interval (default off: it did not make Mosek reliable)
- `aliasing`: lift only representatives after sparse affine elimination of
  equality rows with at most `alias_max_terms` terms (fill capped by
  `alias_max_fill`); removes cones that are tight at every feasible point
  - `:rlt` factor McCormick/RLT on rotated channel coordinates
  - `:power_cone` per-channel `|s|² ≤ |u|²|i|²`
  - `:cp_secant` constant-power chord `l ≤ |s|²/w`
  - `:sector` annular-sector hull cuts (chord, wedge, lifted magnitude secant)
  - `:complex_minor` complex 2×2 minors over complex coordinate pairs
  - `:minor` real pairwise minors over lifted products (weaker, larger)
  - `:local_psd` per-channel 5×5 moment PSD (conic solvers only)
  - `:mccormick` monomial McCormick on every lifted product
- `bounds`: ordered stages from `(:declared, :propagate, :obbt)`
- `frames`: channel reference angles, `:start` (exact model start point),
  `:point` (`frame_point`, variable index => value), or `:none`
- `power_channels`: device families whose products are treated as channels;
  add `:limits` for lifted equipment-power limits
- `obbt_targets`: `:voltage`, `:current`, or `:all` channel coordinates
- `obbt_cutoff`: objective upper bound (model units) for optimality-based
  tightening; `nothing` gives feasibility-based OBBT only. Every OBBT bound is
  certified (safe bound of the subproblem), but with Mosek a cutoff row left
  the subproblem duals so inaccurate that no bound improved on ENWL feeders
- `obbt_families`: families of the relaxation solved by OBBT (`nothing`: the
  same as `families`); a cheaper relaxation can tighten boxes for a stronger one
- `cones`: `:auto` (conic if the optimizer supports cones, else `:smooth`),
  `:conic`, `:smooth` (ε-smoothed convex rows, `cone_smoothing`, still an
  outer approximation) or `:quadratic` (Σt² ≤ wl rows, degenerate at apexes)
"""
Base.@kwdef struct OAOptions
    ivr::IVRNLPOptions=IVRNLPOptions(lifting=:powers,ground_scaling=:voltage)
    families::Vector{Symbol}=[:network_rlt,:minor,:rlt]
    bounds::Vector{Symbol}=[:declared,:propagate]
    frames::Symbol=:start
    frame_point::Dict{Int,Float64}=Dict{Int,Float64}()
    power_channels::Vector{Symbol}=[:load,:generator,:voltage_source,:ibr,:ibr_internal]
    lift_convex::Bool=true
    margin::Float64=1e-7
    propagation_passes::Int=4
    fbbt_sweeps::Int=30
    obbt_rounds::Int=1
    obbt_targets::Symbol=:voltage
    obbt_cutoff::Union{Nothing,Float64}=nothing
    obbt_time_limit::Float64=Inf
    obbt_solver_options::Any=()
    obbt_families::Union{Nothing,Vector{Symbol}}=nothing
    cones::Symbol=:auto
    kcl_multipliers::Symbol=:bus
    row_multipliers::Symbol=:support
    rlt_presolve::Symbol=:none
    fix_zero_variables::Bool=true
    aliasing::Bool=true
    merge_duplicate_rows::Bool=false
    homogenize::Bool=false
    moment_scaling::Bool=true
    alias_max_terms::Int=2
    alias_max_fill::Int=typemax(Int)
    cone_smoothing::Float64=1e-6
    power_cone_xlink::Bool=false
end

function _oa_check(o::OAOptions)
    for f in [o.families;something(o.obbt_families,Symbol[])];f in OA_FAMILIES || throw(ArgumentError("unknown OA family :$f"));end
    for b in o.bounds;b in (:declared,:propagate,:obbt) || throw(ArgumentError("unknown OA bound stage :$b"));end
    o.frames in (:start,:point,:none) || throw(ArgumentError("unknown OA frames :$(o.frames)"))
    o.obbt_targets in (:voltage,:current,:all) || throw(ArgumentError("unknown OBBT targets :$(o.obbt_targets)"))
    o.cones in (:auto,:conic,:quadratic,:smooth) || throw(ArgumentError("unknown cones mode :$(o.cones)"))
    o.ivr.lifting==:off && throw(ArgumentError("IVROA requires power lifting (ivr lifting != :off) to keep limits quadratic"))
    o
end

"""
    IVROA(; families, bounds, frames, ..., ivr_kwargs...)

Exact-network outer approximation: the linear IVR circuit is kept exactly and
only device/limit products are relaxed. See `OAOptions`. Keywords that are not
`OAOptions` fields are passed to `IVRNLPOptions` (e.g. `s_base`, `objective`).
"""
struct IVROA <: AbstractFormulation
    options::OAOptions
end
function IVROA(;kwargs...)
    oa=Dict{Symbol,Any}();ivr=Dict{Symbol,Any}(:lifting=>:powers,:ground_scaling=>:voltage)
    for (k,v) in kwargs
        k in fieldnames(OAOptions) ? (oa[k]=v) : (ivr[k]=v)
    end
    haskey(oa,:ivr) && !isempty(setdiff(keys(ivr),(:lifting,:ground_scaling))) &&
        throw(ArgumentError("pass either `ivr=IVRNLPOptions(...)` or IVR keywords, not both"))
    haskey(oa,:ivr) || (oa[:ivr]=IVRNLPOptions(;ivr...))
    IVROA(_oa_check(OAOptions(;oa...)))
end
formulation_kind(::IVROA)=:relaxation

"""Built outer approximation; `bounds` can be passed to later builds."""
struct IVROABuild
    model::JuMP.Model
    exact::IVRNLPBuild
    lift::_OALift
    channels::Vector{_OAChannel}
    bounds::OABounds
    options::OAOptions
    diagnostics::Dict{Symbol,Any}
end

struct IVROAResult <: AbstractSolveResult
    objective::Float64
    solve::SolveStatus
    diagnostics::Dict{Symbol,Any}
end
solve_status(r::IVROAResult)=r.solve
solve_diagnostics(r::IVROAResult)=(model_kind=:relaxation,numerical=r.diagnostics,bound_certified=false)

function _oa_conic(cones,optimizer)
    cones==:conic && return true
    cones in (:quadratic,:smooth) && return false
    optimizer===nothing && return false
    opt=JuMP.MOI.instantiate(optimizer;with_bridge_type=Float64)
    JuMP.MOI.supports_constraint(opt,JuMP.MOI.VectorAffineFunction{Float64},JuMP.MOI.RotatedSecondOrderCone)
end

"""Replace nonconvex quadratic rows of `model` by lifted linear rows."""
function _oa_lift_model!(L::_OALift,options;conic=false)
    model=L.model;stats=Dict(:kept_convex=>0,:lifted_nonconvex=>0,:affine_after_fixing=>0,:lifted_convex=>0)
    for (F,S) in JuMP.list_of_constraint_types(model)
        F<:JuMP.GenericNonlinearExpr && throw(ArgumentError(
            "IVROA supports quadratic exact models only; voltage-dependent load laws are not yet relaxed"))
    end
    for (c,obj) in _oa_quadratic_constraints(model)
        quad,aff=_oa_split_quad(obj.func);curv=_oa_curvature(quad)
        lo,hi=_oa_set_bounds(obj.set)
        name=JuMP.name(c);JuMP.delete(model,c)
        if curv==:zero
            JuMP.@constraint(model,aff in obj.set);stats[:affine_after_fixing]+=1;continue
        end
        convex=(curv==:convex && lo==-Inf) || (curv==:concave && hi==Inf)
        if convex
            if conic
                # Explicit factors: MOI cannot bridge rank-deficient convex rows.
                sgn=curv==:convex ? 1.0 : -1.0
                t=_oa_convex_factors(sgn*quad)
                rhs=sgn*((curv==:convex ? hi : lo)-aff)
                _oa_emit_rsoc!(L,JuMP.AffExpr(0.5),rhs,t,:kept_convex,first(string(name,"|",obj.func),120);sa=0.0)
            else
                JuMP.@constraint(model,quad+aff in obj.set)
            end
            stats[:kept_convex]+=1
            options.lift_convex || continue
            stats[:lifted_convex]+=1
        else
            stats[:lifted_nonconvex]+=1
        end
        JuMP.@constraint(model,_oa_lift_quad!(L,obj.func) in obj.set)
    end
    f=JuMP.objective_function(model)
    if f isa JuMP.QuadExpr
        JuMP.set_objective_function(model,_oa_lift_quad!(L,f))
    end
    stats
end

"""Build the exact model, lift it, and add the selected families (no bound stages)."""
function _oa_assemble(input,optimizer,options::OAOptions,B::OABounds;conic::Bool,probe_margin::Bool=false)
    exact=build_ivr_nlp_opf(input,nothing;options=options.ivr)
    model=exact.model
    zeros=0
    if options.fix_zero_variables
        # Variables proven identically zero by the bound stages vanish from every product.
        for (k,(lo,hi)) in B.variables
            hi-lo<=1e-10*(1+abs(lo)) || continue
            v=JuMP.VariableRef(model,JuMP.MOI.VariableIndex(k))
            mid=(lo+hi)/2;abs(mid)<=1e-9 && (mid=0.0)  # zero up to propagation round-off
            JuMP.is_valid(model,v) && !_oa_fixed(v) && (JuMP.fix(v,mid;force=true);zeros+=1)
        end
    end
    homog=Set{Int}()
    if options.homogenize
        for f in values(model.ext[:ivr_source_fixes]),c in f.constraints
            push!(homog,_oa_key(JuMP.constraint_object(c).func))
        end
    end
    determined=0
    if options.fix_zero_variables
        # Nearly collapsed intervals: verify exact determinacy by the linear rows.
        cand=[JuMP.VariableRef(model,JuMP.MOI.VariableIndex(k)) for (k,(lo,hi)) in B.variables
              if hi-lo<=1e-6*(1+max(abs(lo),abs(hi)))]
        determined=_oa_fix_determined!(model,filter(v->JuMP.is_valid(model,v),cand))
    end
    channels=_oa_channels(exact,options)
    probe=probe_margin ? JuMP.@variable(model,base_name="oa_probe",upper_bound=1.0) : nothing
    scale=Dict{Int,Float64}()
    if options.moment_scaling
        # Typical magnitude per variable from the bound store (unbounded: 1).
        for (k,(lo,hi)) in B.variables
            m=max(abs(lo),abs(hi));isfinite(m) && (scale[k]=clamp(m,1e-4,1e2))
        end
    end
    L=_OALift(model;homog,probe,scale)
    aliasing=options.aliasing ? _oa_aliases!(L;max_terms=options.alias_max_terms,max_fill=options.alias_max_fill) : (fixed=0,aliased=0)
    stats=_oa_lift_model!(L,options;conic)
    ctx=_OAContext(model,exact,L,B,channels,conic,options.margin,Dict{Symbol,Int}(),
        Dict{Symbol,Any}(:kcl_multipliers=>options.kcl_multipliers,:row_multipliers=>options.row_multipliers,
            :rlt_presolve=>options.rlt_presolve,:power_cone_xlink=>options.power_cone_xlink),
        conic ? :conic : options.cones==:auto ? :smooth : options.cones,options.cone_smoothing)
    for f in OA_FAMILIES
        f in options.families && _OA_FAMILY_FUNCTIONS[f](ctx)
    end
    duplicates=options.merge_duplicate_rows ? _oa_merge_duplicate_rows!(model) : (groups=0,rows_removed=0)
    optimizer===nothing || JuMP.set_optimizer(model,optimizer)
    exact,channels,L,(;lifting=stats,families=copy(ctx.counts),lifted_products=length(L.pairs),
        fixed_zero_variables=zeros,determined_variables=determined,aliasing,duplicates)
end

"""
Optimization-based bound tightening of channel coordinates over the relaxation.

Every new bound is certified: each subproblem is posed as a minimization
(of ±coordinate) and its value is the safe bound of its multipliers
(`_oa_safe_min`), independent of the solver status. A subproblem without
usable duals leaves its bound unchanged.
"""
function _oa_obbt!(B::OABounds,model,channels,options,L)
    t0=time();solves=0;improved=0;failed=0
    original=JuMP.objective_function(model);sense=JuMP.objective_sense(model)
    cut=options.obbt_cutoff===nothing ? nothing : JuMP.@constraint(model,original<=options.obbt_cutoff)
    _set_solver_options!(model,options.obbt_solver_options)
    targets=Any[];seen=Set{Any}()
    for c in channels
        if options.obbt_targets in (:voltage,:all)
            key=(c.vkey,round(c.θu;digits=12))
            key in seen || (push!(seen,key);push!(targets,(c,:u)))
        end
        options.obbt_targets in (:current,:all) && _oa_is_power(c) && push!(targets,(c,:i))
    end
    margin=options.margin
    for (c,part) in targets
        time()-t0>options.obbt_time_limit && break
        re,im=part==:u ? _oa_rotated_u(c) : _oa_rotated_i(c)
        cb=_oa_cb(B,c);box=collect(part==:u ? cb.u : cb.i)
        for (k,(f,s)) in enumerate(((re,JuMP.MOI.MIN_SENSE),(re,JuMP.MOI.MAX_SENSE),(im,JuMP.MOI.MIN_SENSE),(im,JuMP.MOI.MAX_SENSE)))
            sg=s==JuMP.MOI.MIN_SENSE ? 1.0 : -1.0
            JuMP.set_objective(model,JuMP.MOI.MIN_SENSE,sg*f);JuMP.optimize!(model);solves+=1
            lb=_oa_safe_min(model,L,B)
            if !isfinite(lb);failed+=1;continue;end
            v=sg*lb;v-=sg*margin*(1+abs(v))
            old=box[k]
            box[k]=s==JuMP.MOI.MIN_SENSE ? max(old,v) : min(old,v)
            box[k]!=old && (improved+=1)
        end
        part==:u ? (cb.u=Tuple(box)) : (cb.i=Tuple(box))
        part==:u && cb.u[1]>0 && (cb.umag=(max(cb.umag[1],cb.u[1]),cb.umag[2]))
    end
    cut===nothing || JuMP.delete(model,cut)
    JuMP.set_objective(model,sense,original)
    _oa_unify!(B,channels)
    push!(B.log,(;stage=:obbt,targets=length(targets),solves,improved,failed,seconds=time()-t0))
    B
end

"""
    build_ivr_oa_opf(input, optimizer; options=OAOptions(), bounds=nothing)

Run the configured bound stages and assemble the outer approximation. An
existing `OABounds` (e.g. from an earlier build of the same input) is refined,
not replaced. OBBT solves the current relaxation with `optimizer`.
"""
function build_ivr_oa_opf(input,optimizer;options::OAOptions=OAOptions(),bounds::Union{Nothing,OABounds}=nothing)
    _oa_check(options)
    conic=_oa_conic(options.cones,optimizer)
    B=bounds===nothing ? OABounds() : bounds
    timings=Dict{Symbol,Float64}()
    t=@elapsed exact=build_ivr_nlp_opf(input,nothing;options=options.ivr)
    timings[:exact_build]=t
    channels=_oa_channels(exact,options)
    if :declared in options.bounds
        timings[:declared]=@elapsed _oa_declared!(B,exact,channels)
    end
    if :propagate in options.bounds
        timings[:propagate]=@elapsed _oa_propagate!(B,exact,channels;passes=options.propagation_passes,sweeps=options.fbbt_sweeps)
    end
    if :obbt in options.bounds
        optimizer===nothing && throw(ArgumentError("OBBT requires an optimizer"))
        timings[:obbt]=0.0
        oopt=options.obbt_families===nothing ? options :
            OAOptions(;(f=>getfield(options,f) for f in fieldnames(OAOptions))...,families=options.obbt_families)
        for _ in 1:options.obbt_rounds
            timings[:obbt]+=@elapsed begin
                ex,ch,Lo,_=_oa_assemble(input,optimizer,oopt,B;conic)
                JuMP.set_silent(ex.model)
                _oa_obbt!(B,ex.model,ch,options,Lo)
                # Propagate on a fresh exact model: bounds are keyed by original
                # variable indices, never by lifted variables of a relaxation.
                if :propagate in options.bounds
                    fresh=build_ivr_nlp_opf(input,nothing;options=options.ivr)
                    _oa_propagate!(B,fresh,_oa_channels(fresh,options);passes=options.propagation_passes,sweeps=options.fbbt_sweeps)
                end
            end
        end
    end
    t=@elapsed exact,channels,L,stats=_oa_assemble(input,optimizer,options,B;conic)
    timings[:assemble]=t
    diagnostics=Dict{Symbol,Any}(:timings=>timings,:conic=>conic,:families=>stats.families,
        :lifting=>stats.lifting,:lifted_products=>stats.lifted_products,:fixed_pinned_variables=>stats.fixed_zero_variables,
        :aliasing=>stats.aliasing,:determined_variables=>stats.determined_variables,:duplicate_rows=>stats.duplicates,
        :variables=>JuMP.num_variables(exact.model),
        :constraints=>JuMP.num_constraints(exact.model;count_variable_in_set_constraints=false),
        :channels=>(power=count(_oa_is_power,channels),voltage=count(!_oa_is_power,channels)),
        :bound_summary=>oa_bound_summary(B,channels),:bound_log=>copy(B.log))
    IVROABuild(exact.model,exact,L,channels,B,options,diagnostics)
end

function _oa_attempt(build::IVROABuild,solver_options;repair=(;))
    _set_solver_options!(build.model,solver_options)
    t=@elapsed JuMP.optimize!(build.model)
    outcome=_solve_outcome(build.model)
    scale=_ivrn_objective_scale(build.options.ivr)
    conic=build.diagnostics[:conic]
    (;outcome,seconds=t,
      objective=outcome.optimal ? JuMP.objective_value(build.model)*scale : NaN,
      # Only a conic dual objective is a bound; an NLP solver's "dual objective" is not.
      dual=conic ? (try JuMP.dual_objective_value(build.model)*scale catch;nothing end) : nothing,
      # Diagnostic only: the candidate objective of a non-optimal (e.g. ALMOST_OPTIMAL) solve.
      raw=outcome.has_primal ? JuMP.objective_value(build.model)*scale : nothing,
      safe=conic ? (try oa_safe_bound(build;repair...) catch;(bound=-Inf,finite=false,unboxed=-1,residual=NaN,solver_bound=-Inf,repaired=false,repair_seconds=0.0) end) : nothing)
end

"""
    solve_ivr_oa_opf(build; solver_options=(), fallback_solver_options=nothing,
                     repair_optimizer=nothing, repair_solver_options=())

Solve a built outer approximation. Objectives are in the exact model's SI
units. Diagnostics include `:safe_bound` (see `oa_safe_bound`), the only bound
valid independently of the solver status.

If `fallback_solver_options` is given and the first solve is not OPTIMAL, the
model is solved again with those options (e.g. another interior-point form),
and the attempt with the larger certified bound is reported. Taking the best
of several certified bounds is itself certified. `:attempts` records both.
`repair_optimizer` (an LP solver) repairs the linear multipliers before the
certified bound is computed (see `oa_safe_bound`).
"""
function solve_ivr_oa_opf(build::IVROABuild;solver_options=(),fallback_solver_options=nothing,
        repair_optimizer=nothing,repair_solver_options=())
    repair=(;repair_optimizer,repair_solver_options)
    attempts=[_oa_attempt(build,solver_options;repair)]
    if fallback_solver_options!==nothing && !attempts[1].outcome.optimal
        push!(attempts,_oa_attempt(build,fallback_solver_options;repair))
    end
    score(a)=a.safe===nothing ? (a.outcome.optimal ? 0.0 : -Inf) : a.safe.bound
    best=attempts[argmax(score.(attempts))]
    d=copy(build.diagnostics)
    d[:solve_seconds]=sum(a.seconds for a in attempts)
    d[:dual_objective]=best.dual;d[:raw_objective]=best.raw;d[:safe_bound]=best.safe
    d[:attempts]=[(;status=string(a.outcome.termination_status),seconds=a.seconds,
        safe_bound=a.safe===nothing ? nothing : a.safe.bound,
        solver_safe_bound=a.safe===nothing ? nothing : a.safe.solver_bound) for a in attempts]
    IVROAResult(best.objective,SolveStatus(best.outcome),d)
end
solve_ivr_oa_opf(input,optimizer;options=OAOptions(),solver_options=(),fallback_solver_options=nothing,bounds=nothing,
        repair_optimizer=nothing,repair_solver_options=())=
    solve_ivr_oa_opf(build_ivr_oa_opf(input,optimizer;options,bounds);solver_options,fallback_solver_options,
        repair_optimizer,repair_solver_options)

build_opf(input,f::IVROA;optimizer=nothing,bounds=nothing,kwargs...)=
    build_ivr_oa_opf(input,optimizer;options=f.options,bounds)
solve_opf(input,f::IVROA;optimizer,bounds=nothing,solver_options=())=
    solve_ivr_oa_opf(input,optimizer;options=f.options,bounds,solver_options)

_oa_violation(v::Real,s::JuMP.MOI.LessThan)=max(0.0,v-s.upper)
_oa_violation(v::Real,s::JuMP.MOI.GreaterThan)=max(0.0,s.lower-v)
_oa_violation(v::Real,s::JuMP.MOI.EqualTo)=abs(v-s.value)
_oa_violation(v::Real,s::JuMP.MOI.Interval)=max(0.0,s.lower-v,v-s.upper)
_oa_violation(v::AbstractVector,::JuMP.MOI.RotatedSecondOrderCone)=max(0.0,-v[1],-v[2],sum(abs2,v[3:end])-2v[1]*v[2])
_oa_violation(v::AbstractVector,::JuMP.MOI.SecondOrderCone)=max(0.0,norm(v[2:end])-v[1])
function _oa_violation(v::AbstractVector,s::JuMP.MOI.PositiveSemidefiniteConeTriangle)
    n=s.side_dimension;M=zeros(n,n);k=0
    for j in 1:n,i in 1:j;k+=1;M[i,j]=M[j,i]=v[k];end
    max(0.0,-eigmin(Symmetric(M)))
end
_oa_violation(v,s::JuMP.MOI.PositiveSemidefiniteConeSquare)=_oa_violation(v,JuMP.MOI.PositiveSemidefiniteConeTriangle(s.side_dimension))

"""
    oa_containment_report(build, point; atol=1e-7)

Check that an exact-model point (stable variable index => value, see
`oa_point`, from an identically configured exact build) lies in the relaxation
with `X = x x'`, and inside the stored variable and channel bounds. Returns a
vector of `(label, violation)` above `atol`; empty means contained.
"""
function oa_containment_report(build::IVROABuild,point::AbstractDict{Int,Float64};atol=1e-7)
    values=Dict{JuMP.VariableRef,Float64}()
    lifted=Set(X for (_,_,X) in build.lift.pairs)
    for v in JuMP.all_variables(build.model)
        v in lifted && continue
        # Evaluate at the exact point; presolve fixes are checked separately below.
        values[v]=haskey(point,_oa_key(v)) ? point[_oa_key(v)] : _oa_fixed(v) ? _oa_fixval(v) : NaN
    end
    L=build.lift
    for (a,b,Y) in L.pairs;values[Y]=values[a]*values[b]/(_oa_scale(L,a)*_oa_scale(L,b));end
    val(x)=get(values,x,NaN)
    out=Tuple{String,Float64}[]
    for (F,S) in JuMP.list_of_constraint_types(build.model)
        for c in JuMP.all_constraints(build.model,F,S)
            o=JuMP.constraint_object(c)
            f=o.func isa AbstractVector ? [JuMP.value(val,g) for g in o.func] : JuMP.value(val,o.func)
            v=_oa_violation(f,o.set)
            (isnan(v) || v>atol*(1+maximum(abs,f))) && push!(out,(string(c),v))
        end
    end
    for (k,(lo,hi)) in build.bounds.variables
        x=get(point,k,NaN);(lo-atol<=x<=hi+atol) || push!(out,("variable bound $k",max(lo-x,x-hi)))
    end
    # Variables fixed by presolve must take the exact point's value.
    for v in JuMP.all_variables(build.model)
        k=_oa_key(v);(haskey(point,k) && _oa_fixed(v)) || continue
        d=abs(_oa_fixval(v)-point[k]);d>atol*(1+abs(point[k])) && push!(out,("presolve fix $(JuMP.name(v))",d))
    end
    out
end
"""Exact-model solution point keyed by stable variable index."""
oa_point(model::JuMP.Model)=Dict(_oa_key(v)=>JuMP.value(v) for v in JuMP.all_variables(model) if !_oa_fixed(v))

"""
    oa_interior_probe(input, optimizer; options=OAOptions(), bounds=nothing, top=15)

Phase-I diagnostic for Slater failure (conic optimizers only). Every conic row
is shifted by a common margin `t ≤ 1` and `t` is maximized subject to all
relaxation rows (objective dropped). `t* > 0` means a point strictly inside
every cone exists. At `t* ≈ 0`, cones with nonzero duals are the ones forcing
the relaxation onto a face. Returns `(margin, status, by_family, top)` where
`top` lists the largest-dual cones as `(family, label, dual_norm)`.
"""
function oa_interior_probe(input,optimizer;options::OAOptions=OAOptions(),bounds::Union{Nothing,OABounds}=nothing,top=15,solver_options=())
    B=bounds===nothing ? OABounds() : bounds
    exact=build_ivr_nlp_opf(input,nothing;options=options.ivr)
    channels=_oa_channels(exact,options)
    :declared in options.bounds && _oa_declared!(B,exact,channels)
    :propagate in options.bounds && _oa_propagate!(B,exact,channels;passes=options.propagation_passes,sweeps=options.fbbt_sweeps)
    ex,ch,L,_=_oa_assemble(input,optimizer,options,B;conic=true,probe_margin=true)
    m=ex.model;JuMP.@objective(m,Max,L.probe)
    _set_solver_options!(m,solver_options)
    JuMP.optimize!(m)
    status=string(JuMP.termination_status(m))
    margin=JuMP.has_values(m) ? JuMP.value(L.probe) : NaN
    duals=Tuple{Symbol,String,Float64}[]
    if JuMP.has_duals(m)
        for (c,family,label) in L.cones
            push!(duals,(family,label,norm(JuMP.dual(c))))
        end
    end
    sort!(duals;by=x->-x[3])
    scale=isempty(duals) ? 0.0 : duals[1][3]
    by_family=Dict{Symbol,Tuple{Int,Int}}()  # family => (binding, total)
    for (family,_,d) in duals
        b,n=get(by_family,family,(0,0))
        by_family[family]=(b+(d>1e-6*max(scale,1e-12)),n+1)
    end
    (;margin,status,by_family,top=duals[1:min(top,end)])
end
