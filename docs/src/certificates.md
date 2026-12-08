# Bracketing the global optimum from one local solve

For the exact `IVRNLP` model, one Ipopt solve plus a few sparse factorizations
give an interval `LB ≤ OPT ≤ UB` around the global optimum. On the reduced
ENWL feeders it is about 1e-5 % wide in seconds, wherever the reduced
Lagrangian Hessian is PSD. Elsewhere, a certified relaxation provides the
lower bound.

```julia
using FormulationLab, Ipopt, Clarabel
opts  = IVRNLPOptions(lifting=:powers, s_base=sb, objective=:source_import)
tight = ivr_ipopt_options(tol=1e-10, constr_viol_tol=1e-10)
b = global_optimality_bracket(net, Ipopt.Optimizer; options=opts, solver_options=tight,
                              relaxation_optimizer=Clarabel.Optimizer)
b.lower_bound, b.upper_bound, b.gap_percent, b.status   # :closed / :open
b.lower_source, b.lower_evidence, b.upper_evidence       # where each side comes from
b.unverified                                             # steps not verified
```

## Pieces

| Function | Gives | How |
|:--|:--|:--|
| `verified_upper_bound(build)` | UB, W, rounded upward | Controls pinned at the candidate. Newton refinement, then an existence proof for an exactly feasible point: sparse norm-based contraction (`krawczyk=:sparse`) or dense Krawczyk, with a-priori rounding bounds. The inequalities and the objective are bounded over the box. If a limit has no slack, the limits are shifted inward and the NLP is re-solved. |
| `nlp_global_certificate(build)` | multiplier LB | Lagrangian with projected multipliers on the null space of the linear equalities (sparse QR). Margins cover curvature, stationarity, null-space and rounding errors. |
| `verified_lower_bound(build)` | augmented-Lagrangian LB | No basis. A sparse Cholesky with Demmel's error bound certifies convexity of the penalised Lagrangian plus a small shift. |
| `certified_portfolio(...)` | conic LB | Safe IVRSDP / IVROA bounds, used when the post-solve LB leaves the bracket open. |
| `certify_global_optimality(...)` | multiplier LB through a relaxation-only reduction | `:exact_circuit` series merges. |

Both post-solve lower bounds are tight when the reduced Lagrangian Hessian
`ZᵀHZ` is PSD ("hidden convexity"). With negative curvature they are useless,
and the conic bound takes over.

## Evidence levels

Nothing here is called certified unless every step is verified.

- **UB** (`:verified_model_relative`): an exactly feasible point of the model
  *as stored in JuMP* exists in the box, and its objective is ≤ UB. Not
  verified: the network-to-model mapping, the SI scale factor, and the
  implementation itself (not independently audited).
- **`verified_lower_bound`** (`:verified_model_relative`): same level, except
  that the box comes from IVROA's bound pipeline, which uses network metadata.
- **`nlp_global_certificate`** (`:rounding_aware`): additionally unverified are
  the QR-coordinate residual, assembly cancellation and the box implications.
- **Conic bounds** (`:safe_conic`): Neumaier–Shcherbina bounds over a box
  derived from formulation magnitude bounds.

Every result has `fully_verified=false` and lists its unverified steps.
