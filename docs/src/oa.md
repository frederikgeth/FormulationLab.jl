# Exact-network outer approximation (IVROA, experimental)

`IVROA` is a research scaffold for a cheap, reliable, scalable outer
approximation of the multiconductor AC OPF, intended e.g. for root-node
relaxations. It is built to answer one question by experiment: *which
combination of lifting, valid inequalities and bounds gives most of the SDP's
strength at a fraction of its cost?*

## Construction

1. **Exact model.** Build `IVRNLP` (power lifting on, so every row is at most
   quadratic). Its variables, linear circuit rows (KCL, Ohm, transformers,
   shunts, switches), objective and physical limits are reused unchanged.
2. **Lifting.** Every quadratic row is classified after substituting fixed
   variables. Nonconvex rows are replaced by their linear image in shared
   moments ``X_{ab}\approx x_a x_b``; convex rows are kept (as explicit cones
   for conic solvers) and, by default, also lifted. Nothing else is relaxed:
   the network stays exact in ``x``.
3. **Valid-inequality families** (independent switches, `OA_FAMILIES`):

| Family | Adds | Needs bounds |
|:--|:--|:--|
| `:network_rlt` | KCL rows × bus voltages, other circuit rows × their own coordinates (lifted power balance, lifted Ohm law ``U_iI^H-U_jI^H=ZII^H`` and the voltage-drop law carrying ``W`` between buses) | no |
| `:complex_minor` | ``\lvert W_{kl}\rvert^2\le W_{kk}W_{ll}`` over complex coordinate pairs | no |
| `:minor` | ``X_{ab}^2\le X_{aa}X_{bb}`` for every lifted product | no |
| `:power_cone` | per device channel ``p^2+q^2\le w\,l`` and ``w\ge\lvert u\rvert^2``, ``l\ge\lvert i\rvert^2`` | no |
| `:cp_secant` | constant-power chord ``l\le \lvert s\rvert^2/w`` | magnitudes |
| `:sector` | annular-sector hull: chord, angle wedge, lifted magnitude secant | sectors |
| `:rlt` | factor McCormick on rotated channel coordinates | channel boxes |
| `:mccormick` | monomial McCormick on every lifted product | variable boxes |
| `:local_psd` | per-channel ``5\times5`` moment PSD (conic only) | no |

4. **Bounds** (`OABounds`, keyed by stable variable indices and channel labels,
   reusable across builds): `:declared` (variable boxes, diagonal convex rows,
   matched magnitude rows), `:propagate` (alternating FBBT on linear rows,
   rotated channel boxes and constant-power device laws), `:obbt`
   (optimization over the current relaxation; optional objective cutoff, global
   scope only). Each stage only intersects intervals, and every endpoint derived
   by arithmetic is widened by an a-priori floating-point error term
   (``\gamma_k\sum|s_j|`` for a sum of ``k`` terms, a few ulps for a quotient,
   square root or trigonometric value). The error model and what it does not
   cover (the network-to-model mapping; transcendental functions are assumed
   accurate to 1 ulp) are stated in `src/relaxations/oa_bounds.jl`.
5. **Presolve and numerics before lifting.** Variables whose bound interval
   collapsed exactly (`lo == hi`) are fixed. A narrow interval is not a point:
   behind a stiff ground a neutral voltage is 1e-13, not zero. Variables the
   equality rows determine are fixed only after an exact check in rational
   arithmetic (a sparse-QR solve proposes the certificate). One- and two-term
   equality rows are eliminated (`aliasing`; `alias_max_terms`/`alias_max_fill`
   allow deeper sparse elimination). After substitution, a coefficient is
   dropped as round-off only when it is below 1e-14 of the magnitudes that
   cancelled to form it, never because it is small next to the rest of its row.
   This elimination is floating-point arithmetic and is not verified: it is one
   of the unverified steps of the IVROA safe bound, with the box provenance and
   the network-to-model mapping. Moments
   are formed between representatives only. Lifting proportional coordinates
   makes their minors tight at every feasible point. `moment_scaling` (default `:nominal`) lifts
   ``X_{ab}=s_as_bY_{ab}`` with magnitudes from the bound store. Every cone row is
   normalized using the invariance ``(a,b,v)\mapsto(\alpha a,\beta b,\sqrt{\alpha\beta}v)``.
   The exact model uses `ground_scaling=:voltage` by default (`IVRNLPOptions`):
   free voltages behind stiff one-terminal shunts are rescaled, an invertible
   change of coordinates that keeps the finite ground. Near-ideal grounds can
   instead be replaced by perfect ones, which changes the model (see *Stiff
   grounds* below).
6. **Frames.** Each channel has reference angles (from the exact model's start
   point by default). Boxes are taken in the rotated coordinates
   ``e^{-j\theta}u``, so a phase near −120° gets a thin box rather than a
   wide one.

## Evidence

The design choices and their measured effect (scaling, minors, RLT basis, PSD
blocks, OBBT variants, solver settings) are recorded with dates in the findings
log (`oa_findings.md`, added with the benchmark harness). The defaults of
`OAOptions` are the best tested setup.

## Stiff grounds

`oa_exact_grounds(net; threshold=1e6)` returns a copy of the network in which
every one-terminal shunt with ``\lvert Y\rvert\ge`` `threshold` siemens is
replaced by a perfect ground, plus a report of the converted shunts. A
1e10 S earth shunt leaves the neutral at ``I/Y\approx10^{-11}`` per unit, which
couples voltage and current by 1e10 and makes the lifted relaxation ill-posed.

This is a **model change, not a relaxation**: the grounded network has
``V_n=0`` instead of ``V_n=I/Y`` and no shunt loss, so its optimum differs, and a
bound on the converted network is not a bound on the original one. Use it only
when both the exact reference and the relaxation are built from the converted
network. Only one-terminal shunts are converted; the threshold is absolute (in
siemens, on ``\lvert G_{11}+jB_{11}\rvert``).

## Cones and solvers

`cones=:auto` uses rotated cones and PSD blocks with a conic solver (Clarabel).
With an NLP solver (Ipopt) it uses ε-smoothed convex rows
``\sqrt{\lVert v\rVert^2+\varepsilon^2}\le t+\varepsilon``. They are implied by
``\lVert v\rVert\le t``, so the model remains an outer approximation, but it has
no degenerate apex. The plain quadratic form ``\lVert v\rVert^2\le wl``
(`cones=:quadratic`) vanishes in gradient at rank-one points and made Ipopt hit
its time limit on a 5-bus case.

Only `oa_safe_bound` (attached to every conic result as `diagnostics[:safe_bound]`)
is a safe lower bound: a Neumaier–Shcherbina bound from projected conic
duals over the model box (`oa_model_safe_bound` does the same for any JuMP
model with a box, e.g. IVRSDP). A conic dual objective is valid only at a genuinely
converged solve, and on ill-posed instances even an OPTIMAL status can be wrong.
An Ipopt objective is a numerical estimate.

## Usage

```julia
using FormulationLab, Clarabel
# Defaults are the best tested setup (finding 32): network RLT, drop-basis
# minors, McCormick, power cones incl. line terminals, 5×5 PSD blocks on
# line terminals, nominal moment scales, row conditioning.
f = IVROA(s_base=sb, objective=:source_import)
build = build_opf(net, f; optimizer=Clarabel.Optimizer)
result = solve_ivr_oa_opf(build; solver_options=oa_solver_options(:clarabel))
result.diagnostics[:safe_bound].bound   # safe lower bound (W)
# Mosek: oa_solver_options(:mosek) (dual form, 4 threads); its safe bounds are
# weaker than Clarabel's once PSD blocks are present.

# Optional OBBT (cheap: dual-ranked local OBBT on 10% of the targets):
f2 = IVROA(s_base=sb, objective=:source_import, bounds=[:declared, :propagate, :obbt],
           obbt_families=[:network_rlt, :minor], obbt_scope=:local, obbt_max_rows=4000,
           obbt_depth=1000, obbt_rounds=3, obbt_rank=:dual, obbt_fraction=0.1, obbt_rerank=false,
           obbt_solver_options=oa_solver_options(:clarabel))
build2 = build_opf(net, f2; optimizer=Clarabel.Optimizer)
```

`oa_containment_report(build, oa_point(exact_model))` checks that an exact point
(with ``X=xx^T``) satisfies every relaxation row and stored bound, and that
every presolve fix matches it. The tests use it for every family combination.
`oa_safe_bound(build)` returns the safe bound of a solved build;
`repair_optimizer` (an LP solver, e.g. `Clarabel.Optimizer`) repairs its linear
multipliers first, also available through `solve_ivr_oa_opf`.
`OAOptions(minor_basis=:drop)` writes minors of short-line voltage pairs on
the drop coordinate.

## Scope

Quadratic exact models only. Use `oa_safe_bound` for bounds; solver objectives
are numerical estimates, not bounds. Voltage-dependent load laws (ZIP, exponential,
constant current) are refused. The default exact options (no linear
elimination) are assumed by `:network_rlt`. Rows eliminated by the exact
compiler are skipped.

## Experiments

`examples/oa/oa_configs.jl` names configurations, each with the option knobs
of its date pinned explicitly (the file header lists the knob history);
`examples/oa/run_oa_panel.jl` and `examples/oa/run_sdp_panel.jl` run a manifest
of cases (reduced ENWL feeders, the 907-bus lvtestcase) against the local
`IVRNLP` solution (Ipopt, not verified); `examples/oa/global_bracket.jl` runs
the post-solve bracket. Manifest paths are written as `${BMOPF_DATA}/...`
(default `~/Documents/GitHub/BMOPFDraftData`) and `${DTC_DATA}/...` (default
`~/Documents/GitHub/DistributionTestCases.jl/src/data`); set these variables to
your checkouts. MosekTools is loaded only for `/mosek` configurations.

Stress scenarios come from `prepare_case` in `examples/benchmark_nlp_soc.jl`:
`BENCH_LOAD_SCALE`, `BENCH_DER_SCALE` (generator `p_min`/`p_max` only),
`BENCH_IMAX_SCALE`, and `BENCH_Q_PF` (default 0.9: EN 50549-1 reactive limits
on DERs without Q limits; `0` = unlimited Q). Results committed under
`examples/results/` before December 2026, and findings 1–29 of the
[findings log](oa_findings.md), used unlimited DER Q: reproduce them with
`BENCH_Q_PF=0`. See `examples/README_nlp_soc_experiments.md`.

```sh
export BMOPF_DATA=~/Documents/GitHub/BMOPFDraftData
# The current default configuration (line PSD, regularised Clarabel):
julia --project=test/integration examples/oa/run_oa_panel.jl \
    examples/oa/manifest_enwl_small.json /tmp/panel.json \
    default+linecone+psd/nominal/drop/rltcomb/clarreg 150
julia --project=test/integration examples/oa/run_sdp_panel.jl \
    examples/oa/manifest_enwl_small.json /tmp/sdp.json 150
# Safe-bound gaps, failed/skipped cases, and wins (largest safe bound per case):
python3 examples/oa/summarize_oa_panel.py /tmp/panel.json /tmp/sdp.json /tmp/panel.md
DS=2 julia --project=test/integration examples/oa/global_bracket.jl network_2_Feeder_4
```

An empty configuration argument (`""`) runs `OA_DEFAULT_PANEL`, the
ablation panel of findings 1–6 (mostly Mosek configurations).
