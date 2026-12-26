# Bracket the global optimum of IVRNLP from one local solve (finding 53).
#
#   LB ≤ OPT ≤ UB
#
# UB: `verified_upper_bound` (exactly feasible point next to the candidate,
#     verified relative to the stored JuMP model, under its listed assumptions).
# LB: the post-solve bounds in `lower_methods`: `:augmented_lagrangian` (`augmented_lagrangian_lower_bound`,
#     augmented Lagrangian with a Cholesky convexity certificate; rounding-aware,
#     box unverified) and/or `:multiplier` (`nlp_multiplier_lower_bound`, null-space
#     form, error terms partly estimated, not bounded); both are tight when the
#     reduced Lagrangian Hessian is PSD. If the bracket is still wider than
#     `gap_tolerance` and a relaxation optimizer is given, the conic lower bound
#     comes from `safe_bound_portfolio`:
#     a Neumaier–Shcherbina safe bound with a-priori rounding error terms, whose
#     box provenance and network→model mapping are not verified. The larger LB wins.
#
# Evidence: no result here is fully verified. Every result carries
# `fully_verified=false`, the evidence level of each side and the list of
# unverified steps of the bounds it uses (see frederikgeth/BMOPFTools.jl#590 and
# finding 48).

const _BRACKET_LB_NOTES=Dict(
    :augmented_lagrangian=>["augmented-Lagrangian LB (augmented_lagrangian_lower_bound): rounding-aware relative to the stored JuMP model, but the box comes from IVROA's bound pipeline (network metadata), not re-derived from the stored rows",
                "augmented-Lagrangian LB: network→model mapping not verified"],
    :multiplier=>["multiplier LB: several error terms are estimates, not bounds: the eigensolver error, the formation error of ZᵀHZ, the dense-path inverse norm from a floating-point SVD, and the summation term ρ (it does not cover the evaluation of the gradient terms)",
                  "multiplier LB: null-space residual in approximate QR coordinates, assembly cancellation and the IVROA box (quadratic-row implications) are not verified (finding 48)",
                  "multiplier LB: network→model mapping not verified"],
    :ivrsdp=>["conic LB (IVRSDP): evaluated in ordinary double precision, without rounding error terms unless a repair optimizer selects the rounded method; not verified: box provenance (IVRSDP magnitude rows), network→model mapping"],
    :ivroa=>["conic LB (IVROA): safe bound with a-priori rounding error terms; not verified: box provenance (IVROA bound pipeline), network→model mapping"])

# The multiplier bound has estimated (not bounded) error terms, so it ranks below
# the augmented-Lagrangian bound although it is usually tighter.
const _BRACKET_LB_EVIDENCE=Dict(:augmented_lagrangian=>:rounding_aware_box_unverified,:multiplier=>:rounding_estimated,
                                :ivrsdp=>:numerical_conic,:ivroa=>:safe_conic)

# IVRNLPOptions fields that do not change the optimisation problem in SI units:
# unit/row scalings and exact lifts, as documented in `IVRNLPOptions`. `s_base`
# and `objective` are reproduced by SDPOptions. Every other field is treated as
# problem-changing and must keep its default for IVRSDP: `power_terms`,
# `transformer_nameplate`, any field added later, and the floating-point
# eliminations `linear_elimination` / `device_elimination` (an LU solve accepted
# at relative residual 1e-12, so the stored IVRNLP model only approximates the
# network problem that IVRSDP bounds).
const _BRACKET_SDP_REPRODUCED=(:s_base,:objective)
const _BRACKET_PROBLEM_PRESERVING=(:objective_scale,:current_power_bases,:generator_power_bases,
    :lifted_power_base,:power_sharing,:specialization,:passive_component_limit,
    :series_selection,:ground_scaling,:transformer_scaling,:row_scaling,:kcl_row_max_base,:lifting,
    :observation_support_threshold,:observation_selection,:observation_sharing,
    :fixed_observation_elimination,:fixed_bound_elimination,:coincident_voltage_bounds,
    :zero_load_elimination,:load_power_lifting,:load_power_base,:load_power_bases,
    :load_power_row_scaling,:load_power_row_base,:load_power_row_bases)

# Problem-changing IVRNLPOptions fields that SDPOptions(s_base, objective) cannot reproduce.
function _bracket_sdp_mismatch(options::IVRNLPOptions)
    d=IVRNLPOptions()
    [f for f in fieldnames(IVRNLPOptions) if !(f in _BRACKET_SDP_REPRODUCED) && !(f in _BRACKET_PROBLEM_PRESERVING) &&
        !isequal(getfield(options,f),getfield(d,f))]
end

# IVR keywords that make IVROA bound exactly the problem `options` defines. IVROA needs
# lifting != :off; `lifting=:powers` only adds exact P/Q definitions (IVRNLPOptions:
# "physical outputs are unchanged"), so it does not change the feasible set.
function _bracket_ivroa_ivr(options::IVRNLPOptions)
    o=options.lifting==:off ? IVRNLPOptions(;(f=>getfield(options,f) for f in fieldnames(IVRNLPOptions))...,lifting=:powers) : options
    o,(;(f=>getfield(o,f) for f in fieldnames(IVRNLPOptions) if !(f in (:s_base,:objective)))...)
end

_bracket_refused(msg)=(bound=-Inf,seconds=0.0,status="refused",error=msg)

# Conic lower bounds on the problem defined by `options`, one `safe_bound_portfolio`
# call per method. Methods that cannot represent `options` are refused (recorded in
# `results[method].error`), never run on a different problem.
function _bracket_relaxation(input,optimizer,options::IVRNLPOptions,methods,relaxation_kwargs)
    kw=Dict{Symbol,Any}(pairs(relaxation_kwargs))
    sdp_kw=get(kw,:sdp_options,(;));oa_kw=get(kw,:oa_options,(;))
    base=(;(k=>v for (k,v) in kw if !(k in (:sdp_options,:oa_options,:methods,:s_base,:objective)))...)
    results=Dict{Symbol,NamedTuple}()
    for m in methods
        m in (:ivrsdp,:ivroa) || throw(ArgumentError("unknown relaxation method :$m"))
        if m==:ivrsdp
            bad=_bracket_sdp_mismatch(options)
            clash=intersect(keys(sdp_kw),(:s_base,:objective,:delta_dispatch,:ibr_delta_dispatch))
            if !isempty(bad)
                results[m]=_bracket_refused("IVRSDP cannot represent the IVRNLP options $(join(bad,", ")): SDPOptions(s_base, objective) would bound a different problem");continue
            elseif !isempty(clash)
                results[m]=_bracket_refused("sdp_options must not set $(join(clash,", ")): the problem is defined by `options`");continue
            end
            results[m]=safe_bound_portfolio(input,optimizer;s_base=options.s_base,objective=options.objective,
                methods=(:ivrsdp,),sdp_options=sdp_kw,base...).results[:ivrsdp]
        else
            clash=[k for k in keys(oa_kw) if k==:ivr || k in fieldnames(IVRNLPOptions)]
            if !isempty(clash)
                results[m]=_bracket_refused("oa_options must not set $(join(clash,", ")): the IVR problem is defined by `options`");continue
            end
            ivr,ivrkw=_bracket_ivroa_ivr(options)
            oa=merge(ivrkw,oa_kw)
            # guard: the formulation the portfolio builds must carry exactly these IVR options
            f=try IVROA(;s_base=options.s_base,objective=options.objective,oa...) catch e
                results[m]=(bound=-Inf,seconds=0.0,status="error",error=sprint(showerror,e)[1:min(end,300)]);continue end
            all(k->isequal(getfield(f.options.ivr,k),getfield(ivr,k)),fieldnames(IVRNLPOptions)) ||
                (results[m]=_bracket_refused("IVROA options do not reproduce `options`");continue)
            results[m]=safe_bound_portfolio(input,optimizer;s_base=options.s_base,objective=options.objective,
                methods=(:ivroa,),oa_options=oa,base...).results[:ivroa]
        end
    end
    best=_bracket_best(Dict(m=>r.bound for (m,r) in results))
    (bound=_bracket_num(results[best].bound),best,results)
end

# A NaN bound carries no information: it counts as −Inf, so it can neither win
# nor hide another method's finite bound.
_bracket_num(x)=isnan(x) ? -Inf : x
_bracket_best(d)=argmax(k->_bracket_num(d[k]),sort!(collect(keys(d))))

# Bracket status from the final bounds. Both sides are already rounded outward
# (LB downward, UB upward), so the comparison is strict with no tolerance: any
# LB > UB contradicts the stated assumptions of one of the bounds.
function _bracket_status(lb,ub,ub_verified::Bool,gap_tolerance)
    ub_verified || return :no_upper_bound
    lb=_bracket_num(lb)
    lb>ub && return :inconsistent
    gap=100*(ub-lb)/max(abs(ub),eps())
    gap<=gap_tolerance ? :closed : :open
end

"""
    global_optimality_bracket(input, optimizer; options::IVRNLPOptions, solver_options=(),
                              relaxation_optimizer=nothing, relaxation_methods=(:ivrsdp,),
                              relaxation_kwargs=(;), gap_tolerance=1e-4, upper_kwargs=(;),
                              lower_methods=(:augmented_lagrangian,:multiplier))
        -> NamedTuple

Solve IVRNLP on `input` with `optimizer` (Ipopt with tight tolerances
recommended) and bracket its global optimum: `lower_bound ≤ OPT ≤ upper_bound`
(W). The upper bound comes from `verified_upper_bound`; the lower bound is the
best of the post-solve bounds in `lower_methods` (default both: `:augmented_lagrangian`,
`augmented_lagrangian_lower_bound`; `:multiplier`, `nlp_multiplier_lower_bound`; the result
reports which one won and its evidence level) and, when the bracket is wider than
`gap_tolerance` (percent) and `relaxation_optimizer` is given, also the conic
safe bounds of `safe_bound_portfolio` for `relaxation_methods` (each method run
on its own; `relaxation_kwargs` are passed on: `solver_options`, `repair_*`,
`sdp_options`, `oa_options`). The larger lower bound is reported.

The relaxations bound the problem defined by `options`, or are refused:

- IVROA receives every `options` field (as IVR keywords merged with
  `relaxation_kwargs.oa_options`, which must not set IVR fields itself). IVROA
  needs `lifting != :off`; `lifting=:off` is replaced by `:powers`, which only
  adds exact P/Q definitions and does not change the feasible set.
- IVRSDP only sees `SDPOptions(s_base, objective)`. Fields that rescale, lift or
  eliminate exactly (scalings, unit bases, `objective_scale`, exact
  eliminations, `lifting`, observation and load-power options) are accepted;
  every other field (today `power_terms` and `transformer_nameplate`) changes the
  problem and must keep its default, otherwise IVRSDP is not run and
  `relaxation.results[:ivrsdp]` has `status="refused"` and an `error` message.

Fields: `status` (`:closed` when `0 ≤ gap_percent ≤ gap_tolerance`, `:open`,
`:inconsistent` when `lower_bound > upper_bound` with a verified UB, which shows
that the assumptions of one of the bounds fail (also when IVROA's bound stages
report infeasibility, bound `+Inf`); `:no_upper_bound` when the UB could not be
verified, `:solve_failed`), `inconsistent_sources` (the lower-bound sources
above the UB, empty otherwise), `lower_bound`, `upper_bound`, `gap_percent`,
`lower_source` (`:augmented_lagrangian`, `:multiplier`, `:ivrsdp`, `:ivroa`),
`lower_evidence` (`:rounding_aware_box_unverified` for `augmented_lagrangian_lower_bound`,
`:rounding_estimated` for the multiplier bound, whose error terms are partly
estimates, `:numerical_conic` for IVRSDP's bound in double precision, `:safe_conic` for IVROA's
with rounding error terms; a NaN lower bound counts as −Inf),
`upper_evidence` (`:verified_model_relative` or `:none`), `fully_verified=false`,
`unverified` (the steps not verified, for both bounds), `candidate` (solver
objective, W), `lower` (the post-solve results by method), `upper`,
`relaxation` (`(; bound, best, results)` or `nothing`), `seconds`.
"""
function global_optimality_bracket(input,optimizer;options::IVRNLPOptions,solver_options=(),
        relaxation_optimizer=nothing,relaxation_methods=(:ivrsdp,),relaxation_kwargs=(;),
        gap_tolerance::Real=1e-4,upper_kwargs=(;),lower_methods=(:augmented_lagrangian,:multiplier))
    all(in((:augmented_lagrangian,:multiplier)),lower_methods) && !isempty(lower_methods) ||
        throw(ArgumentError("lower_methods must be a non-empty subset of (:augmented_lagrangian, :multiplier)"))
    all(in((:ivrsdp,:ivroa)),relaxation_methods) && !isempty(relaxation_methods) ||
        throw(ArgumentError("relaxation_methods must be a non-empty subset of (:ivrsdp, :ivroa)"))
    bad=intersect(keys(relaxation_kwargs),(:s_base,:objective,:methods))
    isempty(bad) || throw(ArgumentError("relaxation_kwargs must not set $(join(bad,", ")): use `options` and `relaxation_methods`"))
    t0=time()
    ex=build_ivr_nlp_opf(input,optimizer;options)
    r=solve_ivr_nlp_opf(ex;solver_options)
    if !r.solve.optimal
        return (status=:solve_failed,inconsistent_sources=Symbol[],lower_bound=-Inf,upper_bound=Inf,gap_percent=Inf,lower_source=nothing,
            lower_evidence=nothing,upper_evidence=:none,fully_verified=false,unverified=String[],candidate=NaN,
            lower=nothing,upper=nothing,relaxation=nothing,seconds=time()-t0)
    end
    cand=r.objective
    # post-solve LBs need this solve's duals: compute them before the UB, which may re-solve
    lower=Dict{Symbol,Any}()
    :augmented_lagrangian in lower_methods && (lower[:augmented_lagrangian]=augmented_lagrangian_lower_bound(ex))
    :multiplier in lower_methods && (lower[:multiplier]=nlp_multiplier_lower_bound(ex))
    upper=verified_upper_bound(ex;solver_options,upper_kwargs...)
    ub=upper.verified ? upper.upper_bound : Inf
    src=_bracket_best(Dict(k=>v.lower_bound for (k,v) in lower));lb=_bracket_num(lower[src].lower_bound)
    gapf(l)=isfinite(ub) ? 100*(ub-l)/max(abs(ub),eps()) : Inf
    relax=nothing
    if gapf(lb)>gap_tolerance && relaxation_optimizer!==nothing
        relax=_bracket_relaxation(input,relaxation_optimizer,options,relaxation_methods,relaxation_kwargs)
        if relax.bound>lb;lb=relax.bound;src=relax.best;end
    end
    gap=gapf(lb)
    status=_bracket_status(lb,ub,upper.verified,gap_tolerance)
    srcs=Pair{Symbol,Float64}[k=>_bracket_num(v.lower_bound) for (k,v) in lower]
    relax===nothing || append!(srcs,[k=>_bracket_num(v.bound) for (k,v) in relax.results])
    inconsistent=status==:inconsistent ? [k for (k,v) in srcs if v>ub] : Symbol[]
    unverified=vcat(upper.verified ? ["UB: "*a for a in upper.assumptions] : String[],_BRACKET_LB_NOTES[src])
    (status,inconsistent_sources=inconsistent,lower_bound=lb,upper_bound=ub,gap_percent=gap,lower_source=src,
     lower_evidence=_BRACKET_LB_EVIDENCE[src],
     upper_evidence=upper.verified ? :verified_model_relative : :none,
     fully_verified=false,unverified,candidate=cand,lower,upper,relaxation=relax,seconds=time()-t0)
end
