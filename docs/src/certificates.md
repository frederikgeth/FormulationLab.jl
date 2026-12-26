# Bracketing the global optimum from one local solve

For the exact `IVRNLP` model, one Ipopt solve plus a few sparse factorizations
give an interval `LB ≤ OPT ≤ UB` around the global optimum. On the reduced
ENWL feeders it is about 1e-5 % wide in seconds, wherever the reduced
Lagrangian Hessian is PSD. Elsewhere, the lower bound comes from a conic safe
bound (`safe_bound_portfolio`).

```julia
using FormulationLab, Ipopt, Clarabel
opts  = IVRNLPOptions(lifting=:powers, s_base=sb, objective=:source_import)
tight = ivr_ipopt_options(tol=1e-10, constr_viol_tol=1e-10)
b = global_optimality_bracket(net, Ipopt.Optimizer; options=opts, solver_options=tight,
                              relaxation_optimizer=Clarabel.Optimizer)
b.lower_bound, b.upper_bound, b.gap_percent, b.status   # :closed / :open / :inconsistent / ...
b.lower_source, b.lower_evidence, b.upper_evidence       # where each side comes from
b.unverified                                             # steps not verified
```

## Pieces

| Function | Gives | How |
|:--|:--|:--|
| `verified_upper_bound(build)` | UB, W, rounded upward | Controls pinned at the candidate. Newton refinement, then an existence proof for an exactly feasible point: sparse norm-based contraction (`krawczyk=:sparse`) or dense Krawczyk, with a-priori rounding bounds. The inequalities and the objective are bounded over the box. If a limit has no slack, the limits are shifted inward and the NLP is re-solved. |
| `nlp_multiplier_lower_bound(build)` | multiplier LB | Lagrangian with projected multipliers on the null space of the linear equalities (sparse QR). Margins cover curvature, stationarity, null-space and rounding errors. |
| `augmented_lagrangian_lower_bound(build)` | augmented-Lagrangian LB | No basis. A sparse Cholesky with Demmel's error bound shows that the penalised Lagrangian plus a small shift is convex. |
| `safe_bound_portfolio(...)` | conic LB | Safe IVRSDP / IVROA bounds, used when the post-solve LB leaves the bracket open. |
| `reduced_multiplier_lower_bound(...)` | multiplier LB through a relaxation-only reduction | `:exact_circuit` series merges. |

Both post-solve lower bounds are tight when the reduced Lagrangian Hessian
`ZᵀHZ` is PSD ("hidden convexity"). With negative curvature they are useless,
and the conic bound takes over.

The conic bounds must bound the same problem as `options`. IVROA receives all
`IVRNLPOptions` fields (`lifting=:off` becomes `:powers`, an exact lift).
IVRSDP sees only `s_base` and `objective`, so it is refused (recorded in
`b.relaxation.results[:ivrsdp].error`) when a problem-changing field such as
`power_terms` or `transformer_nameplate` differs from its default.

## Results (findings 53–55)

On the 17 reduced ENWL cases (12 base feeders, 5 DER ×2 stress cases):

- **Closed (15 of 17), all by the multiplier bound** (`nlp_multiplier_lower_bound`,
  error terms partly estimated, not verified) against the verified UB, gaps ≤ 1.7e-5 %.
  `augmented_lagrangian_lower_bound` never wins: where it finds a certificate it is
  10–30× looser. It finds one on the 10 base feeders 23_3 … 2_4, on 8_2 base
  and on 13_1 and 18_9 DER ×2. It finds none on 13_4 (base and DER ×2) and is
  useless on the 907-bus lvtestcase (gap 1e3–1e4 %).
- **Open (2 of 17)**: 2_4 and 8_2 DER ×2 have negative curvature. There the
  lower bound is IVRSDP's safe bound (gaps 0.18 % and 0.41 %).
- **Upper-bound time** (sparse existence test): ≤ 1.1 s on the base cases and
  the 907-bus case; 1.5–5.8 s for the DER ×2 cases that need the inward-shift
  fallback.

## Evidence levels

Three levels are used: numerical; rounding-aware with known unverified steps;
fully verified. The multiplier bound sits between the first two: rounding is
accounted for, but some of its error terms are estimates rather than bounds. No result here is fully verified (`fully_verified=false`), and
every result lists its unverified steps.

- **UB** (`:verified_model_relative`): an exactly feasible point of the model
  *as stored in JuMP* exists in the box, and its objective is ≤ UB. Not
  verified: the network-to-model mapping, the SI scale factor, BLAS conformance
  to the classical error bounds, and the implementation itself (not
  independently audited).
- **`augmented_lagrangian_lower_bound`** (`:rounding_aware_box_unverified`, its result has
  `verified=false`, `certificate_found` says whether a Cholesky certificate was
  found): rounding-aware relative to the stored model, but the box comes from
  IVROA's bound pipeline, which uses network metadata. Also unverified: the
  network-to-model mapping.
- **`nlp_multiplier_lower_bound`** (`:rounding_estimated`): several of its error
  terms are estimates rather than bounds (eigensolver error, formation error of
  ZᵀHZ, the dense-path inverse norm from a floating-point SVD, the summation term,
  which does not cover the gradient evaluation). Also unverified: the
  QR-coordinate residual, assembly cancellation and the box implications. It is
  therefore weaker evidence than the augmented-Lagrangian bound, though tighter.
- **Conic bounds** (from `safe_bound_portfolio`): IVROA's bound carries
  a-priori rounding error terms (`:safe_conic`). IVRSDP's is evaluated by
  `multiplier_bound` in ordinary double precision (`:numerical_conic`): dual
  infeasibility is charged, rounding is not. Not verified for either: the box provenance (IVROA
  bound pipeline / IVRSDP magnitude rows) and the network-to-model mapping.
- **`reduced_multiplier_lower_bound`** (`verified=false`,
  `upper_bound_verified=false`): the multiplier bound's gaps, plus, with a
  reduction, the transfer from the reduced to the original network. The
  reduction is relaxation-only in exact arithmetic, but merged impedances are
  rebuilt in floating point (not bit-exact), so `LB(reduced) ≤ OPT(original)`
  is not verified. Its gap is against the candidate objective, not a verified
  UB.

If `lower_bound > upper_bound` with a verified UB, `status` is `:inconsistent`
and `inconsistent_sources` names the lower bounds above the UB. This includes
an IVROA bound of `+Inf` (infeasibility reported by its bound stages). One of
the two bounds then violates its stated assumptions.
