# Safe-bound portfolio of root relaxations (finding 41).
#
# Every safe lower bound is valid under the same assumptions, so the largest
# of several is too. IVRSDP (chordal) is tightest on most feeders; IVROA
# (line-terminal PSD blocks) wins on some (e.g. 13_4). Running both and
# reporting the larger safe bound takes the better of each.

# IVROA is built from IVRNLP's model, which applies the P/Q/S/I limits of a
# three-terminal delta generator to its coils and those of a three-leg inverter
# to its conductors. IVRSDP uses the same conventions here, so both methods
# bound the same problem and the larger bound is valid. A run that combines
# both methods refuses `sdp_options` that change these conventions.
const _PORTFOLIO_SDP_DISPATCH=(delta_dispatch=:coil,ibr_delta_dispatch=:conductor)

"""
    safe_bound_portfolio(input, optimizer; s_base, objective=:source_import,
                        methods=(:ivrsdp, :ivroa), solver_options=oa_solver_options(:clarabel),
                        repair_optimizer=nothing, repair_solver_options=(), repair_threshold=2e-4,
                        sdp_options=(;), oa_options=(;))
        -> (; bound, best, results)

Solve each relaxation in `methods` with `optimizer` (Clarabel recommended) and
return the largest safe lower bound (W) (`oa_model_safe_bound` /
`oa_safe_bound`: projected duals over a box; the box's mapping from network
data is not verified). `results[method]` holds `(; bound, seconds, status,
error)`; a method that throws contributes `-Inf` with the message in `error`
(and a one-time warning), a method whose safe bound failed keeps its status
and reports the safe-bound error.
`sdp_options` / `oa_options` are passed to `SDPOptions` / `IVROA`. IVRSDP uses
`delta_dispatch=:coil, ibr_delta_dispatch=:conductor` (the conventions of
IVRNLP and IVROA) unless `sdp_options` overrides them; an override is refused
(`ArgumentError`) when both methods run, because the two bounds would then
refer to different OPFs. `s_base` and `objective` are given once, at the top
level; nested options that set them are refused. With
`repair_optimizer` (an LP solver) each safe bound's linear multipliers are
repaired when it trails the dual objective by more than `repair_threshold`.
"""
function safe_bound_portfolio(input,optimizer;s_base,objective=:source_import,methods=(:ivrsdp,:ivroa),
        solver_options=oa_solver_options(:clarabel),repair_optimizer=nothing,repair_solver_options=(),
        repair_threshold=2e-4,sdp_options=(;),oa_options=(;))
    # The top-level s_base and objective define the problem for every method.
    for (name,o) in (("sdp_options",sdp_options),("oa_options",oa_options))
        clash=intersect(keys(o),(:s_base,:objective))
        isempty(clash) || throw(ArgumentError("$name must not set $(join(clash,", ")): pass them to safe_bound_portfolio, which applies them to every method"))
    end
    sdp=try SDPOptions(;s_base,objective,_PORTFOLIO_SDP_DISPATCH...,sdp_options...) catch e;e end
    if sdp isa SDPOptions && :ivrsdp in methods && :ivroa in methods &&
            (sdp.delta_dispatch,sdp.ibr_delta_dispatch)!=values(_PORTFOLIO_SDP_DISPATCH)
        throw(ArgumentError("sdp_options set delta_dispatch=:$(sdp.delta_dispatch), ibr_delta_dispatch=:$(sdp.ibr_delta_dispatch); "*
            "IVROA bounds the OPF with delta_dispatch=:coil, ibr_delta_dispatch=:conductor, so the larger of the two bounds would not be valid"))
    end
    results=Dict{Symbol,NamedTuple}()
    for method in methods
        method in (:ivrsdp,:ivroa) || throw(ArgumentError("unknown portfolio method :$method"))
        t0=time()
        try
            if method==:ivrsdp
                sdp isa SDPOptions || throw(sdp)
                b=build_sdp_opf(input,optimizer;options=sdp)
                r=solve_sdp_opf(b;solver_options,repair_optimizer,repair_solver_options,repair_threshold)
                s=r.numerical_diagnostics[:safe_bound]
                results[method]=(bound=s===nothing ? -Inf : s.bound,seconds=time()-t0,
                    status=string(r.solve.termination_status),error=get(r.numerical_diagnostics,:safe_bound_error,nothing))
            else
                b=build_opf(input,IVROA(;s_base,objective,oa_options...);optimizer)
                r=solve_ivr_oa_opf(b;solver_options,repair_optimizer,repair_solver_options,repair_threshold)
                s=r.diagnostics[:safe_bound]
                results[method]=(bound=s===nothing ? -Inf : s.bound,seconds=time()-t0,
                    status=string(r.solve.termination_status),error=get(r.diagnostics,:safe_error,nothing))
            end
        catch e
            msg=first(sprint(showerror,e),300)
            @warn "safe_bound_portfolio: $method failed; it contributes -Inf" error=msg maxlog=1
            results[method]=(bound=-Inf,seconds=time()-t0,status="error",error=msg)
        end
    end
    best=argmax(m->results[m].bound,collect(keys(results)))
    (bound=results[best].bound,best,results)
end
