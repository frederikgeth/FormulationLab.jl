# Certified portfolio of root relaxations (finding 41).
#
# Every certified lower bound is valid, so the largest of several is too.
# IVRSDP (chordal) is tightest on most feeders; IVROA (line-terminal PSD
# blocks) wins on some (e.g. 13_4). Running both and reporting the larger
# certified bound takes the better of each.

"""
    certified_portfolio(input, optimizer; s_base, objective=:source_import,
                        methods=(:ivrsdp, :ivroa), solver_options=oa_solver_options(:clarabel),
                        repair_optimizer=nothing, repair_solver_options=(), repair_threshold=2e-4,
                        sdp_options=(;), oa_options=(;))
        -> (; bound, best, results)

Solve each relaxation in `methods` with `optimizer` (Clarabel recommended) and
return the largest certified lower bound (W). `results[method]` holds
`(; bound, seconds, status, error)`; a method that fails contributes `-Inf`.
`sdp_options` / `oa_options` are passed to `SDPOptions` / `IVROA`. With
`repair_optimizer` (an LP solver) each certificate's linear multipliers are
repaired when it trails the dual objective by more than `repair_threshold`.
"""
function certified_portfolio(input,optimizer;s_base,objective=:source_import,methods=(:ivrsdp,:ivroa),
        solver_options=oa_solver_options(:clarabel),repair_optimizer=nothing,repair_solver_options=(),
        repair_threshold=2e-4,sdp_options=(;),oa_options=(;))
    results=Dict{Symbol,NamedTuple}()
    for method in methods
        method in (:ivrsdp,:ivroa) || throw(ArgumentError("unknown portfolio method :$method"))
        t0=time()
        try
            if method==:ivrsdp
                b=build_sdp_opf(input,optimizer;options=SDPOptions(;s_base,objective,sdp_options...))
                r=solve_sdp_opf(b;solver_options,repair_optimizer,repair_solver_options,repair_threshold)
                s=r.numerical_diagnostics[:safe_bound]
                results[method]=(bound=s===nothing ? -Inf : s.bound,seconds=time()-t0,
                    status=string(r.solve.termination_status),error=nothing)
            else
                b=build_opf(input,IVROA(;s_base,objective,oa_options...);optimizer)
                r=solve_ivr_oa_opf(b;solver_options,repair_optimizer,repair_solver_options,repair_threshold)
                s=r.diagnostics[:safe_bound]
                results[method]=(bound=s===nothing ? -Inf : s.bound,seconds=time()-t0,
                    status=string(r.solve.termination_status),error=nothing)
            end
        catch e
            results[method]=(bound=-Inf,seconds=time()-t0,status="error",error=sprint(showerror,e)[1:min(end,300)])
        end
    end
    best=argmax(m->results[m].bound,collect(keys(results)))
    (bound=results[best].bound,best,results)
end
