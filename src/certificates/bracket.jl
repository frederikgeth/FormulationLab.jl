# Bracket the global optimum of IVRNLP from one local solve (finding 53).
#
#   LB ≤ OPT ≤ UB
#
# UB: `verified_upper_bound` (exactly feasible point next to the candidate,
#     verified relative to the stored JuMP model).
# LB: the post-solve multiplier bound (`nlp_global_certificate`, seconds, tight
#     when the reduced Lagrangian Hessian is PSD); if the bracket is still wider
#     than `gap_tolerance` and a relaxation optimizer is given, the safe conic
#     bound of `certified_portfolio` (IVRSDP by default). The larger valid LB wins.
#
# Evidence: no part of this is called "certified" or "fully verified". Every
# result carries `fully_verified=false` and the list of unverified steps of the
# bounds it uses (see frederikgeth/BMOPFTools.jl#590 and finding 48).

const _BRACKET_LB_NOTES=Dict(
    :multiplier=>["multiplier LB: null-space residual in approximate QR coordinates, assembly cancellation and the IVROA box's quadratic-row implications are not verified (finding 48)",
                  "multiplier LB: network→model mapping not verified"],
    :ivrsdp=>["conic LB (IVRSDP): Neumaier–Shcherbina safe bound; entry box from formulation magnitude bounds and network→model mapping not verified"],
    :ivroa=>["conic LB (IVROA): Neumaier–Shcherbina safe bound; box pipeline (declared + propagated bounds) and network→model mapping not verified"])

"""
    global_optimality_bracket(input, optimizer; options::IVRNLPOptions, solver_options=(),
                              relaxation_optimizer=nothing, relaxation_methods=(:ivrsdp,),
                              relaxation_kwargs=(;), gap_tolerance=1e-4, upper_kwargs=(;))
        -> NamedTuple

Solve IVRNLP on `input` with `optimizer` (Ipopt with tight tolerances
recommended) and bracket its global optimum: `lower_bound ≤ OPT ≤ upper_bound`
(W). The upper bound comes from `verified_upper_bound`; the lower bound is the
post-solve multiplier bound and, when the bracket is wider than
`gap_tolerance` (percent) and `relaxation_optimizer` is given, also the safe
bound of `certified_portfolio(input, relaxation_optimizer; methods=relaxation_methods,
relaxation_kwargs...)`. The larger lower bound is reported.

Fields: `status` (`:closed` when `gap_percent ≤ gap_tolerance`, `:open`,
`:no_upper_bound` when the UB could not be verified, `:solve_failed`),
`lower_bound`, `upper_bound`, `gap_percent`, `lower_source`
(`:multiplier`, `:ivrsdp`, `:ivroa`), `lower_evidence` (`:rounding_aware` or
`:safe_conic`), `upper_evidence` (`:verified_model_relative` or `:none`),
`fully_verified=false`, `unverified` (the steps not verified, for both bounds),
`candidate` (solver objective, W), `multiplier`, `upper`, `relaxation` (the
underlying results), `seconds`.
"""
function global_optimality_bracket(input,optimizer;options::IVRNLPOptions,solver_options=(),
        relaxation_optimizer=nothing,relaxation_methods=(:ivrsdp,),relaxation_kwargs=(;),
        gap_tolerance::Real=1e-4,upper_kwargs=(;))
    t0=time()
    ex=build_ivr_nlp_opf(input,optimizer;options)
    r=solve_ivr_nlp_opf(ex;solver_options)
    if !r.solve.optimal
        return (status=:solve_failed,lower_bound=-Inf,upper_bound=Inf,gap_percent=Inf,lower_source=nothing,
            lower_evidence=nothing,upper_evidence=:none,fully_verified=false,unverified=String[],candidate=NaN,
            multiplier=nothing,upper=nothing,relaxation=nothing,seconds=time()-t0)
    end
    cand=r.objective
    mult=nlp_global_certificate(ex)                          # needs this solve's duals: before the UB may re-solve
    upper=verified_upper_bound(ex;solver_options,upper_kwargs...)
    ub=upper.verified ? upper.upper_bound : Inf
    lb=mult.lower_bound;src=:multiplier
    gapf(l)=isfinite(ub) ? 100*(ub-l)/max(abs(ub),eps()) : Inf
    relax=nothing
    if gapf(lb)>gap_tolerance && relaxation_optimizer!==nothing
        relax=certified_portfolio(input,relaxation_optimizer;s_base=options.s_base,objective=options.objective,
            methods=relaxation_methods,relaxation_kwargs...)
        if relax.bound>lb;lb=relax.bound;src=relax.best;end
    end
    gap=gapf(lb)
    status=!upper.verified ? :no_upper_bound : (gap<=gap_tolerance ? :closed : :open)
    unverified=vcat(upper.verified ? ["UB: "*a for a in upper.assumptions] : String[],_BRACKET_LB_NOTES[src])
    (status,lower_bound=lb,upper_bound=ub,gap_percent=gap,lower_source=src,
     lower_evidence=src==:multiplier ? :rounding_aware : :safe_conic,
     upper_evidence=upper.verified ? :verified_model_relative : :none,
     fully_verified=false,unverified,candidate=cand,multiplier=mult,upper,relaxation=relax,seconds=time()-t0)
end
