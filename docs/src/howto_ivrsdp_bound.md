# How to compute a safe lower bound with IVRSDP

This guide is for someone who has a network and a local OPF solution and wants
a lower bound on the global optimum. It gives the steps and the settings. The
[tech note](ivrsdp_method.md) explains why the bound is valid and what it does
not prove.

!!! note "Prerequisites"
    FormulationLab with Clarabel and Ipopt loaded. The example below solves in
    under a second. A reduced low-voltage feeder with a few hundred buses takes
    seconds to two minutes ([tech note, Section 9](ivrsdp_method.md)).

## Steps on a two-wire service

The network is the two-wire service of the
[exact-IVR tutorial](tutorial_exact_ivr.md): a 230 V source, a phase conductor
of 0.2 Ω and a neutral of 0.3 Ω that is grounded only at the source, and a
2 kW load between phase and neutral.

Build the relaxation and solve it. `delta_dispatch=:coil` makes the limits of
delta generators apply to their coils, as in the exact model `IVRNLP`; without
it the relaxation bounds a different OPF on networks with three-terminal delta
generators ([tech note, Section 4](ivrsdp_method.md)). This service has none,
but the setting belongs in every comparison with `IVRNLP`.
`oa_solver_options(:clarabel)` sets the static regularization and iterative
refinement used for all results in the tech note.

```@example howto_ivrsdp
using FormulationLab, Clarabel, Ipopt
include(joinpath(pkgdir(FormulationLab), "examples", "tutorial_exact_ivr.jl"))
net = ExactIVRTutorial.two_wire_case()

build = build_sdp_opf(net, Clarabel.Optimizer;
                      options = SDPOptions(objective = :source_import, delta_dispatch = :coil))
relaxed = solve_sdp_opf(build; solver_options = oa_solver_options(:clarabel))
safe = relaxed.numerical_diagnostics[:safe_bound]
@assert safe !== nothing && safe.finite && safe.unboxed == 0
(status = relaxed.solve.termination_status, safe_bound_W = safe.bound)
```

Check the safe bound before you use it. It is `nothing` when the solve
returned no multipliers (the reason is in
`relaxed.numerical_diagnostics[:safe_bound_error]`), and it is ``-\infty``
when some variable had no finite bound where the bound needed one
(`safe.unboxed > 0`). Then read `safe.bound`, in watts. The solver's own
objective, `relaxed.objective`, is not a bound you can rely on (see the
comparison below).

Solve the exact model locally at a tight tolerance. Its objective is a
candidate, not yet an upper bound: the solver satisfies the constraints only to
a tolerance. `verified_upper_bound` checks that an exactly feasible point
exists next to the candidate and returns an upper bound only if it does.

```@example howto_ivrsdp
exact = build_opf(net, IVRNLP(objective = :source_import); optimizer = Ipopt.Optimizer)
candidate = solve_ivr_nlp_opf(exact; solver_options = ExactIVRTutorial.SOLVER_OPTIONS)
gap_to_candidate_percent = 100 * (candidate.objective - safe.bound) / abs(candidate.objective)
upper = verified_upper_bound(exact)
@assert upper.verified
gap_percent = 100 * (upper.upper_bound - safe.bound) / abs(upper.upper_bound)
(candidate_W = candidate.objective, gap_to_candidate_percent = gap_to_candidate_percent,
 upper_bound_W = upper.upper_bound, gap_percent = gap_percent)
```

The verified upper bound is relative to the JuMP model as stored; the
[bracket](certificates.md) lists what it does not verify.

This case has a closed form. With ``I`` the load current,
``230\,I-0.5\,I^2=2000``, and the source supplies ``230\,I``. The block below
checks the numbers against it. The closed form is the objective of an
analytical feasible point, so it is an upper bound in its own right. The safe
bound lies below it, and the solver's objective lies above it by a few
microwatts, which is why that objective is not used as the bound.

```@example howto_ivrsdp
current = 230 - sqrt(230^2 - 4 * 0.5 * 2000)        # A, the high-voltage root
closed_form = 230 * current                         # W
@assert safe.bound <= closed_form                   # the safe bound is a lower bound
@assert closed_form - safe.bound < 1e-3             # and it is tight here
@assert isapprox(candidate.objective, closed_form; rtol = 1e-9)
@assert upper.upper_bound >= closed_form - 1e-9 * closed_form
(closed_form_W = closed_form, safe_minus_closed_W = safe.bound - closed_form,
 solver_minus_closed_W = relaxed.objective - closed_form)
```

## On a feeder

For a feeder, add linear-programming repair of the multipliers. It runs only
when the safe bound trails the solver's dual objective by more than
`repair_threshold`, and it can only raise the bound.

```julia
result = solve_sdp_opf(build; solver_options = oa_solver_options(:clarabel),
    repair_optimizer = Clarabel.Optimizer, repair_threshold = 2e-4)
```

`safe_bound_portfolio` wraps the build and the solve, sets
`delta_dispatch=:coil`, and can also run the outer approximation
[IVROA](oa.md) and return the larger safe bound:

```julia
portfolio = safe_bound_portfolio(network, Clarabel.Optimizer;
    s_base = 1e4, objective = :source_import, methods = (:ivrsdp, :ivroa),
    repair_optimizer = Clarabel.Optimizer)
portfolio.bound, portfolio.best
```

To get the upper bound and the lower bound in one call, with the multiplier
bound tried first, use the [bracket](certificates.md).

## Settings

These are the defaults of `IVRSDP()` and `SDPOptions()`, except for
`delta_dispatch`, the solver options and the repair solver, which you pass as
above. They produced the
results in Section 9 of the tech note.

| Choice | Setting | Reason |
|:--|:--|:--|
| Decomposition | chordal, minimum-degree ordering, cliques merged up to order 32 | dense blocks do not scale (tech note, Section 5) |
| Kirchhoff rows | split above 6 coordinates (`kcl_split_size=6`) | bounds the clique order at buses with many branches |
| Delta generators | `delta_dispatch=:coil` (set by `safe_bound_portfolio` and the bracket) | the convention of `IVRNLP`; the default `:conductor` bounds a different OPF (tech note, Section 4) |
| Clique coordinates | `clique_coordinates=:pivoted` | a voltage-first choice makes the solver fail (tech note, Section 8) |
| Scaling | per unit by voltage region, clique coordinates normalized | a neutral voltage can be ``10^{-12}`` of a phase voltage |
| Cone | real symmetric embedding of the Hermitian blocks | supported by Clarabel |
| Strengthening | `current_bounds=true`, `port_rlt=true` | tech note, Section 4 |
| Solver | Clarabel with `oa_solver_options(:clarabel)` | static regularization ``10^{-7}``, iterative refinement |
| Safe bound | on (`safe_bound=true`), repair threshold ``2\times10^{-4}`` | tech note, Section 6 |
| Candidate | Ipopt with `tol = constr_viol_tol = 1e-10` | default tolerances leave the objective optimistic by about ``10^{-5}`` relative ([finding 40](oa_findings.md)) |
| Upper bound | `verified_upper_bound` on the solved exact model | a candidate is not proven feasible |

## If something goes wrong

- **`safe.unboxed > 0` or a bound of ``-\infty``.** The bound propagation
  found no finite magnitude bound for some voltage or current, often a delta
  coil's circulating current or an unrated device. If the network data omit a
  limit that the equipment has, adding it makes the OPF the one you meant to
  solve. A limit added only to obtain a box changes the problem being bounded:
  the result is then a bound on the restricted OPF, and you should report it as
  such.
- **`NUMERICAL_ERROR` or a time limit.** The safe bound is still computed from
  whatever multipliers the solver returned, and it is still a lower bound, but
  it may be loose. Check `s_base`: a value near the per-phase feeder throughput
  is a reasonable start.
- **A negative gap.** The safe bound lies above the candidate's objective.
  Either the candidate is not feasible (tighten the local solver's
  tolerances, or use `verified_upper_bound`), or the two models encode
  different problems. Check the second with `containment_report`: lift the
  candidate into a build with `audit=true` and look at the constraint
  violation. Different delta dispatch conventions and problem-changing
  `IVRNLPOptions` are the known causes.
- **`SDPInapplicableError`.** The network uses a field that `IVRSDP` does not
  model. The message names it; see [component coverage](coverage.md).

The numerical options are documented in
[SDP numerical profiles](sdp_numerics.md).
