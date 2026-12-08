# Assembly, bound pipeline orchestration, OBBT and solving of IVROA.

"""
    OAOptions(; kwargs...)

Configuration of the exact-network outer approximation (`IVROA`).

The defaults are the best tested setup (findings 19–32): network RLT, drop-basis
minors, rotated McCormick, power cones on every power channel including line
terminals, and certified 5×5 PSD blocks on line terminals; nominal moment scales,
row conditioning and re-based RLT rows. Solve it with Clarabel and
`oa_solver_options(:clarabel)` (tighter regularisation), which certifies far better
than Mosek once PSD blocks are present. With a solver without PSD support
`:local_psd` is skipped.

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
- `moment_scaling`: lift `X_ab = s_a s_b Y_ab`. `:bounds` (or `true`) takes
  `s` from the current bound store, clamped to `[moment_scale_floor, 100]`;
  `:nominal` from the declared-stage magnitudes (`OABounds.nominal`, per-unit
  ratings), clamped to `[1, 100]`, so the scales do not change under OBBT or
  branching; `:none` (or `false`) uses `s = 1`
- `moment_scale_floor`: smallest magnitude `s` used by `:bounds` scaling
- `row_conditioning`: `:none`; `:clean` moves terms below `row_clean_tol`
  (relative to the row's largest coefficient) into the row's bounds using the
  box of their variable (a valid relaxation of the row); `:clean_equilibrate`
  also scales every linear row by a power of two so its largest coefficient
  lies in `[0.5, 1)`
- `small_scale_ratio`: with `moment_scaling=:nominal`, a coordinate whose
  propagated magnitude (taken before OBBT, so it stays fixed under OBBT) is
  below `small_scale_ratio` times its nominal magnitude is scaled by that
  magnitude instead (floor `1e-3`). This gives neutral coordinates their own
  base, the expected neutral-voltage rise instead of the phase voltage. `0`
  disables it.
- `rlt_basis`: `:plain` keeps the network RLT rows as products; `:combine`
  replaces one row of each nearly dependent short-line group (circuit row ×
  the other row's drop coordinates) by the group's cancelled combination.
  The row space, and so the relaxation, is unchanged, but the duals are no
  longer huge.
- `minor_basis`: `:plain` writes each 2×2 minor on its coordinates `(a, b)`;
  `:drop` writes it on `(a, (a − b)/δ)` when a circuit row gives `a − b` as
  a short voltage drop with box bound `δ` (an equivalent cone, so the same
  relaxation, but with an O(1) interior margin instead of O(δ²))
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
- `obbt_threads`: Julia threads solving OBBT subproblems in parallel (each
  with its own model; start Julia with `-t N`)
- `obbt_families`: families of the relaxation solved by OBBT (`nothing`: the
  same as `families`); a cheaper relaxation can tighten boxes for a stronger one
- `obbt_scope`: `:global` solves every OBBT subproblem over the whole
  relaxation; `:local` over the rows within `obbt_depth` hops of the target in
  the variable–row graph (at most `obbt_max_rows`), with the current boxes of
  the variables they touch. Still certified; far cheaper on large feeders,
  and meant to be iterated (`obbt_rounds`). `:auto` picks `:global` (one
  round) when the OBBT relaxation has at most `obbt_auto_rows` rows, else
  `:local` (`obbt_rounds` rounds)
- `obbt_rank`: target order. `:width` (widest box first) or `:dual`: before
  each OBBT round the full relaxation is solved once (`obbt_solver_options`),
  and each target is ranked by the duals of the McCormick rows built from its
  box (Σ |y|·max|coefficient|, times the box width). That solve's certified
  bound is logged (`stage=:rank`, `bound` in model units).
- `obbt_fraction`: the share of targets (highest rank first) that OBBT
  bounds in each round; with `obbt_rank=:dual`, targets whose box rows carry
  no dual are skipped as well
- `obbt_rank_solver_options`: solver options of the ranking solve (`nothing`:
  `obbt_solver_options`)
- `psd_channels`: channel families that get a `:local_psd` block (default
  line terminals: they carry the strength; load blocks made the solve
  ill-posed on lightly loaded cases, finding 32)
- `obbt_rerank`: re-solve and re-rank before every round (`false`: rank once,
  before the first round)
- `cones`: `:auto` (conic if the optimizer supports cones, else `:smooth`),
  `:conic`, `:smooth` (ε-smoothed convex rows, `cone_smoothing`, still an
  outer approximation) or `:quadratic` (Σt² ≤ wl rows, degenerate at apexes)
"""
Base.@kwdef struct OAOptions
    ivr::IVRNLPOptions=IVRNLPOptions(lifting=:powers,ground_scaling=:voltage)
    families::Vector{Symbol}=[:network_rlt,:minor,:rlt,:power_cone,:local_psd]
    bounds::Vector{Symbol}=[:declared,:propagate]
    frames::Symbol=:start
    frame_point::Dict{Int,Float64}=Dict{Int,Float64}()
    power_channels::Vector{Symbol}=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to]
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
    obbt_threads::Int=1
    obbt_scope::Symbol=:global
    obbt_depth::Int=4
    obbt_max_rows::Int=20000
    obbt_auto_rows::Int=28000
    obbt_rank::Symbol=:width
    obbt_fraction::Float64=1.0
    obbt_rank_solver_options::Any=nothing
    obbt_rerank::Bool=true
    psd_channels::Vector{Symbol}=[:line_from,:line_to]
    cones::Symbol=:auto
    kcl_multipliers::Symbol=:bus
    row_multipliers::Symbol=:support
    rlt_presolve::Symbol=:none
    fix_zero_variables::Bool=true
    aliasing::Bool=true
    merge_duplicate_rows::Bool=false
    homogenize::Bool=false
    moment_scaling::Union{Bool,Symbol}=:nominal
    row_conditioning::Symbol=:clean_equilibrate
    row_clean_tol::Float64=1e-9
    moment_scale_floor::Float64=1e-4
    alias_max_terms::Int=2
    alias_max_fill::Int=typemax(Int)
    cone_smoothing::Float64=1e-6
    power_cone_xlink::Bool=true
    minor_basis::Symbol=:drop
    small_scale_ratio::Float64=0.0
    rlt_basis::Symbol=:combine
end

function _oa_check(o::OAOptions)
    for f in [o.families;something(o.obbt_families,Symbol[])];f in OA_FAMILIES || throw(ArgumentError("unknown OA family :$f"));end
    for b in o.bounds;b in (:declared,:propagate,:obbt) || throw(ArgumentError("unknown OA bound stage :$b"));end
    o.frames in (:start,:point,:none) || throw(ArgumentError("unknown OA frames :$(o.frames)"))
    o.obbt_targets in (:voltage,:current,:all) || throw(ArgumentError("unknown OBBT targets :$(o.obbt_targets)"))
    o.obbt_scope in (:global,:local,:auto) || throw(ArgumentError("unknown OBBT scope :$(o.obbt_scope)"))
    (o.obbt_depth>=1 && o.obbt_max_rows>=1) || throw(ArgumentError("obbt_depth and obbt_max_rows must be positive"))
    o.obbt_rank in (:width,:dual) || throw(ArgumentError("unknown OBBT rank :$(o.obbt_rank)"))
    0<o.obbt_fraction<=1 || throw(ArgumentError("obbt_fraction must lie in (0, 1]"))
    o.cones in (:auto,:conic,:quadratic,:smooth) || throw(ArgumentError("unknown cones mode :$(o.cones)"))
    o.moment_scaling in (true,false,:bounds,:nominal,:none) || throw(ArgumentError("unknown moment_scaling $(o.moment_scaling)"))
    o.minor_basis in (:plain,:drop) || throw(ArgumentError("unknown minor_basis :$(o.minor_basis)"))
    o.rlt_basis in (:plain,:combine) || throw(ArgumentError("unknown rlt_basis :$(o.rlt_basis)"))
    o.row_conditioning in (:none,:clean,:clean_equilibrate) || throw(ArgumentError("unknown row_conditioning :$(o.row_conditioning)"))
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
    ms=options.moment_scaling===true ? :bounds : options.moment_scaling===false ? :none : options.moment_scaling
    if ms==:bounds
        # Typical magnitude per variable from the bound store (unbounded: 1).
        for (k,(lo,hi)) in B.variables
            m=max(abs(lo),abs(hi));isfinite(m) && (scale[k]=clamp(m,options.moment_scale_floor,1e2))
        end
    elseif ms==:nominal
        # Per-unit ratings from the declared stage: fixed under OBBT/branching.
        # Small magnitudes are never scaled up (that broke OBBT boxes).
        for (k,m) in B.nominal;scale[k]=clamp(m,1.0,1e2);end
        if options.small_scale_ratio>0
            # Coordinates far below their rating (neutrals) get their own base.
            for (k,(lo,hi)) in something(B.selection,B.variables)
                m=max(abs(lo),abs(hi));n=get(B.nominal,k,Inf)
                (isfinite(m) && m<options.small_scale_ratio*n) && (scale[k]=clamp(m,1e-3,1.0))
            end
        end
    end
    L=_OALift(model;homog,probe,scale)
    aliasing=options.aliasing ? _oa_aliases!(L;max_terms=options.alias_max_terms,max_fill=options.alias_max_fill) : (fixed=0,aliased=0)
    tags=Dict{JuMP.ConstraintRef,Symbol}();model.ext[:oa_row_tags]=tags
    owners=Dict{JuMP.ConstraintRef,Vector{String}}();model.ext[:oa_row_owners]=owners
    _oa_tag_rows!(tags,model,:exact)
    stats=_oa_lift_model!(L,options;conic)
    _oa_tag_rows!(tags,model,:lift)
    ctx=_OAContext(model,exact,L,B,channels,conic,options.margin,Dict{Symbol,Int}(),
        Dict{Symbol,Any}(:kcl_multipliers=>options.kcl_multipliers,:row_multipliers=>options.row_multipliers,
            :rlt_presolve=>options.rlt_presolve,:power_cone_xlink=>options.power_cone_xlink,:minor_basis=>options.minor_basis,:rlt_basis=>options.rlt_basis,:psd_channels=>options.psd_channels),
        conic ? :conic : options.cones==:auto ? :smooth : options.cones,options.cone_smoothing)
    for f in OA_FAMILIES
        f in options.families && (_OA_FAMILY_FUNCTIONS[f](ctx);_oa_tag_rows!(tags,model,f))
    end
    duplicates=options.merge_duplicate_rows ? _oa_merge_duplicate_rows!(model) : (groups=0,rows_removed=0)
    conditioning=options.row_conditioning==:none ? (cleaned_terms=0,rows=0) :
        _oa_condition_rows!(model,_oa_safe_box(model,L,B);tol=options.row_clean_tol,
            equilibrate=options.row_conditioning==:clean_equilibrate,tags,owners)
    optimizer===nothing || JuMP.set_optimizer(model,optimizer)
    exact,channels,L,(;lifting=stats,families=copy(ctx.counts),lifted_products=length(L.pairs),
        fixed_zero_variables=zeros,determined_variables=determined,aliasing,duplicates,conditioning)
end

"""
Optimization-based bound tightening of channel coordinates over the relaxation.

Every new bound is certified: each subproblem is posed as a minimization
(of ±coordinate) and its value is the safe bound of its multipliers
(`_oa_safe_min`), independent of the solver status. A subproblem without
usable duals leaves its bound unchanged.

`assemble()` returns a fresh `(exact, channels, lift, stats)` relaxation. With
`obbt_threads > 1` every worker thread assembles its own model and takes
subproblems from a shared queue. All subproblems of a round use the boxes from
the start of the round, so the result does not depend on the thread count
(up to the time limit).
"""
function _oa_obbt!(B::OABounds,assemble,options;optimizer=nothing,weights=nothing)
    t0=time()
    ex,channels,L,_=assemble()
    scope=options.obbt_scope
    model_rows=JuMP.num_constraints(ex.model;count_variable_in_set_constraints=false)
    scope==:auto && (scope=model_rows>options.obbt_auto_rows ? :local : :global)
    targets=Tuple{String,Symbol}[];seen=Set{Any}()
    for c in channels
        if options.obbt_targets in (:voltage,:all)
            key=(c.vkey,round(c.θu;digits=12))
            key in seen || (push!(seen,key);push!(targets,(c.label,:u)))
        end
        options.obbt_targets in (:current,:all) && _oa_is_power(c) && push!(targets,(c.label,:i))
    end
    # Widest boxes first: under a time limit, they have the most to gain.
    bylabel=Dict(c.label=>c for c in channels)
    width(t)=begin
        cb=_oa_cb(B,bylabel[targets[t][1]]);x=targets[t][2]==:u ? cb.u : cb.i
        w=max(x[2]-x[1],x[4]-x[3]);isfinite(w) ? w : Inf
    end
    order=sortperm(eachindex(targets);by=width,rev=true)
    if weights!==nothing
        # Dual rank: a voltage target's box is shared by its channel group.
        group=Dict{Any,Vector{String}}()
        for c in channels;push!(get!(group,(c.vkey,round(c.θu;digits=12)),String[]),c.label);end
        score(t)=begin
            label,part=targets[t];c=bylabel[label]
            names=part==:u ? [l*"/u" for l in group[(c.vkey,round(c.θu;digits=12))]] : [label*"/i"]
            w=width(t);sum(n->get(weights,n,0.0),names)*(isfinite(w) ? w : 1.0)
        end
        sc=Dict(t=>score(t) for t in eachindex(targets))
        order=sort(filter(t->sc[t]>0,order);by=t->sc[t],rev=true,alg=MergeSort)
    end
    order=order[1:min(end,ceil(Int,options.obbt_fraction*length(targets)))]
    jobs=[(t,k) for t in order for k in 1:4]
    values=fill(NaN,length(jobs));done=falses(length(jobs))
    next=Threads.Atomic{Int}(0)
    function worker(model,chs,Lw,Bw)
        JuMP.set_silent(model)
        local original=JuMP.objective_function(model)
        options.obbt_cutoff===nothing || JuMP.@constraint(model,original<=options.obbt_cutoff)
        _set_solver_options!(model,options.obbt_solver_options)
        # `local`: these names also exist in the enclosing function, and a
        # closure would otherwise share them across worker threads.
        local bl=Dict(c.label=>c for c in chs)
        while true
            local j=Threads.atomic_add!(next,1)+1
            (j>length(jobs) || time()-t0>options.obbt_time_limit) && break
            local (t,k)=jobs[j];local (label,part)=targets[t]
            local c=bl[label]
            local (re,im)=part==:u ? _oa_rotated_u(c) : _oa_rotated_i(c)
            local f=k<=2 ? re : im;local sg=isodd(k) ? 1.0 : -1.0
            JuMP.set_objective(model,JuMP.MOI.MIN_SENSE,sg*f);JuMP.optimize!(model)
            values[j]=sg*_oa_safe_min(model,Lw,Bw);done[j]=true
        end
    end
    nt=max(1,options.obbt_threads)
    rowcount=0
    if scope==:local
        optimizer===nothing && throw(ArgumentError("local OBBT requires an optimizer"))
        D=_oa_local_data(ex.model,L,B)
        comps=[begin
                   c=bylabel[targets[t][1]]
                   re,im=targets[t][2]==:u ? _oa_rotated_u(c) : _oa_rotated_i(c)
                   (_oa_local_comp(re,D.index),_oa_local_comp(im,D.index))
               end for t in order]
        rc=Threads.Atomic{Int}(0)
        function local_worker()
            while true
                local p=Threads.atomic_add!(next,1)+1
                (p>length(order) || time()-t0>options.obbt_time_limit) && break
                local (cr,ci)=comps[p]
                local rows=_oa_local_rows(D,unique([cr[1];ci[1]]),options.obbt_depth,options.obbt_max_rows)
                Threads.atomic_add!(rc,length(rows))
                local (sm,x,expr)=_oa_local_model(D,rows,optimizer,options.obbt_solver_options)
                local fr,fi=expr(cr),expr(ci)
                for k in 1:4
                    local f=k<=2 ? fr : fi;local sg=isodd(k) ? 1.0 : -1.0
                    JuMP.set_objective(sm,JuMP.MOI.MIN_SENSE,sg*f);JuMP.optimize!(sm)
                    local j=4(p-1)+k
                    values[j]=sg*_oa_local_safe_min(sm,x,D);done[j]=true
                end
            end
        end
        @sync for _ in 1:nt;Threads.@spawn local_worker();end
        rowcount=rc[]
    elseif nt==1
        worker(ex.model,channels,L,B)
    else
        # Build worker models one at a time (cheap; the input dictionary is
        # shared), then solve in parallel.
        lk=ReentrantLock()
        @sync for w in 1:nt
            Threads.@spawn begin
                if w==1
                    worker(ex.model,channels,L,B)
                else
                    Bw,built=lock(lk) do
                        Bc=deepcopy(B);(Bc,assemble(Bc))
                    end
                    worker(built[1].model,built[2],built[3],Bw)
                end
            end
        end
    end
    solves=count(done);failed=count(j->done[j] && !isfinite(values[j]),eachindex(jobs));improved=0
    margin=options.margin
    for (pos,t) in enumerate(order)
        label,part=targets[t]
        c=bylabel[label];cb=_oa_cb(B,c);box=collect(part==:u ? cb.u : cb.i)
        for k in 1:4
            j=4(pos-1)+k;v=values[j]
            (done[j] && isfinite(v)) || continue
            sg=isodd(k) ? 1.0 : -1.0
            v-=sg*margin*(1+abs(v))
            old=box[k];box[k]=sg>0 ? max(old,v) : min(old,v)
            box[k]!=old && (improved+=1)
        end
        part==:u ? (cb.u=Tuple(box)) : (cb.i=Tuple(box))
        part==:u && cb.u[1]>0 && (cb.umag=(max(cb.umag[1],cb.u[1]),cb.umag[2]))
    end
    _oa_unify!(B,channels)
    push!(B.log,(;stage=:obbt,targets=length(targets),solves,improved,failed,threads=nt,seconds=time()-t0,
        scope,model_rows,mean_rows=scope==:local ? rowcount/max(1,count(done)÷4) : 0.0))
    B
end

"""
Solve the full relaxation once and weight every box owner (channel label plus
"/u" or "/i") by the duals of the McCormick rows built from its box:
Σ |y|·max|coefficient| (invariant under row scaling). The solve's certified
bound is logged as `stage=:rank`.
"""
function _oa_rank!(B::OABounds,assemble,options)
    t0=time()
    ex,_,L,_=assemble();m=ex.model;JuMP.set_silent(m)
    _set_solver_options!(m,something(options.obbt_rank_solver_options,options.obbt_solver_options))
    JuMP.optimize!(m)
    weights=Dict{String,Float64}()
    if JuMP.has_duals(m)
        for (c,names) in get(m.ext,:oa_row_owners,Dict{JuMP.ConstraintRef,Vector{String}}())
            JuMP.is_valid(m,c) || continue
            f=JuMP.constraint_object(c).func
            w=abs(JuMP.dual(c))*maximum(abs,values(f.terms);init=0.0)
            (isfinite(w) && w>0) || continue
            for n in names;weights[n]=get(weights,n,0.0)+w;end
        end
    end
    bound=_oa_safe_min(m,L,B)
    push!(B.log,(;stage=:rank,bound,status=string(JuMP.termination_status(m)),owners=length(weights),seconds=time()-t0))
    weights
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
        B.selection===nothing && (B.selection=copy(B.variables))
        oopt=options.obbt_families===nothing ? options :
            OAOptions(;(f=>getfield(options,f) for f in fieldnames(OAOptions))...,families=options.obbt_families)
        weights=nothing
        for round in 1:options.obbt_rounds
            timings[:obbt]+=@elapsed begin
                options.obbt_rank==:dual && (round==1 || options.obbt_rerank) &&
                    (weights=_oa_rank!(B,()->_oa_assemble(input,optimizer,options,B;conic),options))
                _oa_obbt!(B,(Bw=B)->_oa_assemble(input,optimizer,oopt,Bw;conic),options;optimizer,weights)
                # Propagate on a fresh exact model: bounds are keyed by original
                # variable indices, never by lifted variables of a relaxation.
                if :propagate in options.bounds
                    fresh=build_ivr_nlp_opf(input,nothing;options=options.ivr)
                    _oa_propagate!(B,fresh,_oa_channels(fresh,options);passes=options.propagation_passes,sweeps=options.fbbt_sweeps)
                end
            end
            # :auto chose global OBBT (a small model): one round.
            options.obbt_scope==:auto && B.log[findlast(x->x.stage==:obbt,B.log)].scope==:global && break
        end
    end
    t=@elapsed exact,channels,L,stats=_oa_assemble(input,optimizer,options,B;conic)
    timings[:assemble]=t
    diagnostics=Dict{Symbol,Any}(:timings=>timings,:conic=>conic,:families=>stats.families,
        :lifting=>stats.lifting,:lifted_products=>stats.lifted_products,:fixed_pinned_variables=>stats.fixed_zero_variables,
        :aliasing=>stats.aliasing,:determined_variables=>stats.determined_variables,:duplicate_rows=>stats.duplicates,:row_conditioning=>stats.conditioning,
        :variables=>JuMP.num_variables(exact.model),
        :constraints=>JuMP.num_constraints(exact.model;count_variable_in_set_constraints=false),
        :channels=>(power=count(_oa_is_power,channels),voltage=count(!_oa_is_power,channels)),
        :bound_summary=>oa_bound_summary(B,channels),:bound_log=>copy(B.log))
    IVROABuild(exact.model,exact,L,channels,B,options,diagnostics)
end

function _oa_attempt(build::IVROABuild,solver_options;repair=(;),repair_threshold=0.0,repair_cutoff=nothing)
    _set_solver_options!(build.model,solver_options)
    t=@elapsed JuMP.optimize!(build.model)
    outcome=_solve_outcome(build.model)
    scale=_ivrn_objective_scale(build.options.ivr)
    conic=build.diagnostics[:conic]
    dual=conic ? (try JuMP.dual_objective_value(build.model)*scale catch;nothing end) : nothing
    failed=(bound=-Inf,finite=false,unboxed=-1,residual=NaN,solver_bound=-Inf,repaired=false,repair_seconds=0.0)
    safe=nothing
    if conic
        # Repair only when the certified bound trails the dual objective by more
        # than `repair_threshold` (relative): the repair LP can be expensive.
        safe=try oa_safe_bound(build) catch;failed end
        want=get(repair,:repair_optimizer,nothing)!==nothing &&
            (repair_threshold<=0 || (dual!==nothing && isfinite(dual) &&
             (dual-safe.bound)>repair_threshold*max(abs(dual),eps()))) &&
            # With a cutoff (a B&B incumbent), repair only when it can decide
            # pruning: the dual objective reaches the cutoff, the bound does not.
            (repair_cutoff===nothing || (dual!==nothing && dual>=repair_cutoff && safe.bound<repair_cutoff))
        want && (safe=try oa_safe_bound(build;repair...) catch;safe end)
    end
    (;outcome,seconds=t,
      objective=outcome.optimal ? JuMP.objective_value(build.model)*scale : NaN,
      # Only a conic dual objective is a bound; an NLP solver's "dual objective" is not.
      dual,
      # Diagnostic only: the candidate objective of a non-optimal (e.g. ALMOST_OPTIMAL) solve.
      raw=outcome.has_primal ? JuMP.objective_value(build.model)*scale : nothing,
      safe)
end

"""
    solve_ivr_oa_opf(build; solver_options=(), fallback_solver_options=nothing,
                     repair_optimizer=nothing, repair_solver_options=(),
                     repair_threshold=0.0, repair_cutoff=nothing, converged_gap=1e-5)

Solve a built outer approximation. Objectives are in the exact model's SI
units. Diagnostics include `:safe_bound` (see `oa_safe_bound`), the only bound
valid independently of the solver status.

If `fallback_solver_options` is given and the first solve has not converged,
the model is solved again with those options (e.g. another interior-point form),
and the attempt with the larger certified bound is reported. Taking the best
of several certified bounds is itself certified. `:attempts` records both.
`repair_optimizer` (an LP solver) repairs the linear multipliers before the
certified bound is computed (see `oa_safe_bound`). With `repair_threshold > 0`
it runs only when the certified bound trails the conic dual objective by more
than that fraction of it (e.g. `5e-4`), so cheap, already-tight bounds skip
the LP. With `repair_cutoff` (SI objective units, e.g. a branch-and-bound
incumbent) it runs only when it can decide pruning: the conic dual objective
is at least the cutoff and the certified bound is below it.

A solve counts as converged when it is OPTIMAL, or when its primal and dual
objectives agree to `converged_gap` (relative). Interior-point solvers often
stop at SLOW_PROGRESS with a duality gap of 1e-6 because feasibility cannot
reach 1e-8; a second form then rarely helps. `converged_gap=0` restores
"fallback on anything but OPTIMAL". Convergence only decides whether to try
again: the reported bound is always the certified one.
"""
function solve_ivr_oa_opf(build::IVROABuild;solver_options=(),fallback_solver_options=nothing,
        repair_optimizer=nothing,repair_solver_options=(),repair_threshold=0.0,repair_cutoff=nothing,converged_gap=1e-5)
    repair=(;repair_optimizer,repair_solver_options)
    attempts=[_oa_attempt(build,solver_options;repair,repair_threshold,repair_cutoff)]
    if fallback_solver_options!==nothing && !_oa_converged(attempts[1],converged_gap)
        push!(attempts,_oa_attempt(build,fallback_solver_options;repair,repair_threshold,repair_cutoff))
    end
    score(a)=a.safe===nothing ? (a.outcome.optimal ? 0.0 : -Inf) : a.safe.bound
    best=attempts[argmax(score.(attempts))]
    d=copy(build.diagnostics)
    d[:solve_seconds]=sum(a.seconds for a in attempts)
    d[:dual_objective]=best.dual;d[:raw_objective]=best.raw;d[:safe_bound]=best.safe
    d[:attempts]=[(;status=string(a.outcome.termination_status),seconds=a.seconds,relative_gap=_oa_relgap(a),
        safe_bound=a.safe===nothing ? nothing : a.safe.bound,
        solver_safe_bound=a.safe===nothing ? nothing : a.safe.solver_bound) for a in attempts]
    IVROAResult(best.objective,SolveStatus(best.outcome),d)
end
solve_ivr_oa_opf(input,optimizer;options=OAOptions(),solver_options=(),fallback_solver_options=nothing,bounds=nothing,
        repair_optimizer=nothing,repair_solver_options=(),repair_threshold=0.0,repair_cutoff=nothing,converged_gap=1e-5)=
    solve_ivr_oa_opf(build_ivr_oa_opf(input,optimizer;options,bounds);solver_options,fallback_solver_options,
        repair_optimizer,repair_solver_options,repair_threshold,repair_cutoff,converged_gap)

"""
    oa_solver_options(solver::Symbol; time_limit=nothing, threads=nothing) -> NamedTuple

Recommended solver options for IVROA (findings 27–32).

- `:clarabel` (the default choice): static regularisation 1e-7, iterative
  refinement to 1e-14 (up to 50 steps) and up to 50 equilibration iterations.
  Default Clarabel settings fail on about half of the larger feeders.
- `:mosek`: the dual form (`MSK_IPAR_INTPNT_SOLVE_FORM=2`) and `threads`
  (default 4), which beats one thread in both speed and certified bound.
  Mosek certifies much worse than Clarabel once PSD blocks are present.

`time_limit` is in seconds.
"""
function oa_solver_options(solver::Symbol;time_limit=nothing,threads=nothing)
    if solver==:clarabel
        o=(verbose=false,static_regularization_constant=1e-7,iterative_refinement_reltol=1e-14,
           iterative_refinement_max_iter=50,equilibrate_max_iter=50)
        time_limit===nothing ? o : merge(o,(time_limit=Float64(time_limit),))
    elseif solver==:mosek
        o=(QUIET=true,MSK_IPAR_INTPNT_SOLVE_FORM=2,MSK_IPAR_NUM_THREADS=something(threads,4))
        time_limit===nothing ? o : merge(o,(MSK_DPAR_OPTIMIZER_MAX_TIME=Float64(time_limit),))
    else
        throw(ArgumentError("no recommended options for solver :$solver (use :clarabel or :mosek)"))
    end
end

# Relative primal-dual objective gap of an attempt (NaN without both values).
_oa_relgap(a)=(a.raw===nothing || a.dual===nothing || !isfinite(a.raw) || !isfinite(a.dual)) ? NaN :
    abs(a.raw-a.dual)/max(abs(a.raw),abs(a.dual),eps())
_oa_converged(a,tol)=a.outcome.optimal || (a.outcome.has_primal && _oa_relgap(a)<=tol)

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
