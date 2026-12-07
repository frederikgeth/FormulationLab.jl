# Roadmap: cheap, reliable, scalable convex relaxations

Working document (not part of the rendered docs). Update it whenever a finding
changes the plan. Last updated: 2026-12-07 (B&B node readiness).

## Goal

Root-node outer approximations of exact multiconductor (4-wire, explicit
neutral) AC OPF for spatial branch and bound, MINLP and OBBT. The priorities,
in order:

1. **Valid**: every reported bound is certified (`oa_safe_bound`), whatever
   the solver status.
2. **Reliable**: the same model gives the same bound, and tighter boxes or more
   cuts never make it worse. Today Mosek's noise violates this.
3. **Fast and scalable**: seconds at hundreds of buses, near-linear growth;
   warm-startable and re-solvable after box changes (inside B&B / OBBT loops).
4. **Tight enough**: within ~1% of the local optimum on typical feeders. We do
   not chase SDP-level gaps, because SDP is too slow.
5. **Solver-portable**: usable through conic IPMs (Mosek, Clarabel) and, where
   possible, NLP-style solvers (Ipopt and similar) that branch-and-bound codes
   embed.

## Where we are (IVROA, PR frederikgeth/FormulationLab.jl#17)

- **Formulation**: the exact IVR QCQP is lifted into moments, with network RLT
  (Tellegen in moment space) and minors, plus line-terminal power cones as the
  strength step. Every result is certified. Exact grounds replace stiff
  earthing shunts.
- **Certified gaps**: portfolio ≤0.6% on most ENWL feeders up to 907 buses;
  hard cases are `network_13_Feeder_1` (2.5%) and `network_18_Feeder_9` (1.3%).
- **Certified OBBT**: certified per subproblem, threaded, widest boxes first.
  It roughly halves gaps (13_1: 2.5 → 1.3%) but costs minutes.
- **Error budget**: the certified bound tracks Mosek's dual objective, so dual
  repair is not needed. Dual-form feasible points bracket the true relaxation
  optimum: with line cones, solver error is ≤0.2 points on the hard feeders,
  and the rest is relaxation strength.
- **Reliability is still the weak link**. Mosek's "OPTIMAL" points violate
  hundreds of rows, and bounds move by points with presolve settings or moment
  scaling. Box-derived moment scales broke OBBT (9.7% vs 0.08% with a scale
  floor of 1).

Details: `docs/src/oa.md`, findings 1–14; results in `examples/oa/results/`.

## Principles learnt

- Judge everything by certified bounds. Raw, dual and Ipopt objectives are not
  bounds.
- Coordinates matter more than cut families. Redundant or stiff coordinates
  (pinned variables, stiff grounds, duplicated lifted rows) break Slater and
  wreck interior-point solvers.
- **Scaling must come from physics (per-unit zone bases), not from current
  boxes.** Boxes change during OBBT and B&B, and box-derived scales then change
  the conditioning (finding from 2026-12-06).
- Network consistency (RLT on KCL) is the core. Device-local cuts are useless
  without it.

## Scaling: what the NLP has and the relaxations lack (inventory 2026-12-06)

| Technique | IVRNLP | IVROA | IVRSOC | IVRSDP | BranchFlowSDP |
|---|---|---|---|---|---|
| Global per-unit (`s_base`) | yes | yes | yes | yes | yes |
| Per-zone bases across transformers (`transformer_scaling=:nominal`) | yes | inherited | **no** (forced `:global`) | basis preconditioning only | **no** |
| Ground scaling | opt-in | default `:voltage` | no | partly (clique normalisation) | no |
| Circuit/KCL row normalisation (`row_scaling`, `kcl_row_max_base`) | yes | exact rows, network-RLT rows | n/a (eliminated) | n/a | opt-in, scales down only |
| Limit rows normalised by their bound | yes | cones normalised | **no** | **no** | **no** |
| Separate power bases (lifted, generator, load, current) | yes | inherited | no | no | no |
| Lifted-row normalisation | n/a | **McCormick and lifted exact rows not normalised** | — | — | — |
| Moment scaling | n/a | from boxes: fragile | n/a | congruence `D W D` | n/a |

BMOPFTools also has user-specified per-bus bases (`ConsistentPerUnitScaling`,
`ZonePerUnitScaling`) and n-winding base propagation by default. Neither code
base sets Ipopt's `nlp_scaling_method` or `obj_scaling_factor`.

## Plan (ordered by expected value)

### A. Reliability and scaling (now)

1. ~~Physics-based moment scales~~ **done (opt-in)**: `moment_scaling=:nominal`
   (declared per-unit magnitudes, floor 1). Better on 7 of 9 small feeders;
   worse with line cones on 13_1 and 18_9, where Mosek converges worse.
   **Open:** understand that convergence loss, e.g. cone normalisation with
   unit scales, or current coordinates whose per-unit magnitude ≪ 1.
2. ~~Normalise every lifted row~~ **done (opt-in)**:
   `row_conditioning=:clean_equilibrate`. Safe tiny-coefficient removal plus
   power-of-two equilibration. Helps with nominal scales (13_1 line-cone
   3.65 → 3.32%).
2b. ~~Implicit-equality detection~~ **done**: `oa_implicit_equalities`.
   The always-tight rows are minors over short lines, not linear rows;
   `minor_basis=:drop` fixes most of them (finding 19). Open: the remaining
   tight cones on neutral coordinates (magnitude ~5e-3) and narrow boxes,
   which likely need per-coordinate (neutral) bases, and making the drop
   basis work with box-derived scales. (Drop pairs are now chosen on the
   pre-OBBT boxes, so OBBT only adds rows: finding 20.) Original plan: The interior probe shows zero cone margin in every IVROA
   configuration, so no scaling can make the IPM well posed. Detect linear
   implicit equalities (an LP maximising a common slack on the inequality rows,
   e.g. McCormick/RLT) and either write them as equalities or remove the
   coordinates they pin; then re-probe and rerun the scaling comparison.
3. **Bring zone bases and bound-normalised limits to IVRSOC and IVRSDP**
   (`transformer_scaling`, `_ivrn_upper!`-style rows). Measure on MV/LV cases;
   ENWL is mostly single-zone LV, so add multi-zone benchmarks (IEEE 13/123,
   the IEEE 9500 static snapshot).
4. **Measure reliability directly.** Per configuration, record the spread of
   the certified bound over solver settings (form 1/2, presolve) and the
   dual-form feasible bracket. A change counts as a reliability gain if the
   spread shrinks.

### B. Strength per second

5. **Cheaper OBBT**: local OBBT (`obbt_scope=:local/:auto`, finding 25) and
   dual-ranked targets (`obbt_rank=:dual`, finding 26) done; reduced-cost
   tightening tried and useless (duals sit on rows, not boxes). Remaining
   ideas:
   - targets ranked by sensitivity (reduced costs of box rows), not width;
   - re-use the factorisation or warm start between subproblems;
   - LP-only OBBT on a linear outer approximation;
   - reduced-cost (dual-based) bound tightening from the root solve, which
     costs nothing.
6. **Line cones without the x–X coupling problem**: understand why cones
   sometimes lower the reported bound (now suspected to be scaling, recheck
   after A1–A2).
7. **Per-bus PSD blocks** (small, chordal) as an optional strength step,
   certified like everything else.

### C. Solver portability (for B&B / MINLP use)

8. **NLP-solver compatible form.** Cones in Ipopt need ε-smoothing (≈1e-2,
   weak). Options:
   - the polynomial/QC form (convex quadratic rows written to have
     non-degenerate gradients at the optimum);
   - outer-approximation cuts only, as an LP/QP that any solver handles, with
     cut-and-resolve;
   - a certified bound from Ipopt multipliers through `oa_safe_bound`, which
     works for any multipliers.

   Evaluate Ipopt and similar NLP solvers on the same certified metric.
9. **First-order conic solvers** (SCS, COSMO, cuPDLP-style) plus the certified
   bound: they are cheap and warm-startable, and low accuracy is fine because
   the certificate absorbs it.
10. **Clarabel parity**: Clarabel fails on larger feeders. Find out why
    (scaling? presolve?), so we do not depend on Mosek.

### D. Integration

11. An API for re-solving after box changes (B&B node), returning
    certified bound, duals and box sensitivities.
12. Broaden the benchmark beyond ENWL (multi-zone, meshed, many DERs).

## Open questions

- Is Mosek's row-violation pathology caused by scaling (A1–A2) or by
  degeneracy (implicit equalities)? Facial reduction remains untried
  (literature review: nobody has applied it to OPF).
- How much of the line-cone gain survives in an Ipopt-friendly form?

## Log

- 2026-12-07: B&B node readiness (finding 27): node rebuild 1–4 s, node
  solve 5–15 s (Mosek 4 threads, no fallback; 4 threads are 2× faster and
  tighter than 1). Children valid, and infeasible children are pruned by
  their certified bounds. Node bounds carry about 0.1 pt of certification
  noise (dual infeasibility about 1e-5 spread over 15k variables) that
  comes from 3e-6 box perturbations. New `repair_cutoff` repairs only when
  that decides pruning; children inherit max(parent, child). Fixed-fraction
  OBBT is reproducible. Next: a real B&B or MINLP driver on a small
  switching problem; reduce the per-node solve (smaller node models, a
  first-order warm start).
- 2026-12-07: Dual-ranked OBBT (finding 26): McCormick rows record their box
  owners; one ranking solve weights targets by |dual|·coefficient·width;
  local OBBT on the top 10% (`obbt-rank10`) is 3–8× faster than auto
  (8_2 199 s vs 566 s, 0.465 vs 0.444%; 13_4 0.51 vs 0.43%), worse on 13_1
  (1.34 vs 0.81%). Width-ranked 10% is useless (13_4 0.97%). Reduced-cost
  tightening: 8/2139 variables shrink, dropped. Next: B&B re-solve
  readiness; deterministic budgets.
- 2026-12-07: Local OBBT (finding 25): each target is bounded over the rows
  near it in the variable–row graph (row budget 4000), boxes elsewhere, 3
  rounds; still certified. `obbt_scope=:auto` picks global below 28k OBBT-model
  rows. Certified gaps 13_4 0.98 → 0.43%, 8_2 0.66 → 0.44%, 2_4 0.36 → 0.29%,
  t1000 0.079 → 0.0003%, in 18–55% of global OBBT time. Repair threshold 2e-4.
  Small feeders stay on global OBBT (tighter there). Next: rank targets
  by sensitivity, reduced-cost tightening from the root solve.
- 2026-12-07: The post-OBBT loss was mostly run-to-run variance: time-limited
  threaded OBBT gives different boxes each run. 3_2 certified 0.375 / 0.143 /
  0.139 / 0.142% with dual objective 0.129% every time. Tighter tolerances,
  presolve off and form 1 don't help; LP dual repair does on 13_4 (1.16 →
  0.98%, 3 s). `repair_threshold` (panel `OA_REPAIR=auto`: 5e-4, 60 s): repair
  runs only where the certified bound trails the dual objective. Now every
  feeder except 8_2 improves with OBBT (8_2: 406/12016 OBBT solves, repair LP
  too big). Next: cheaper OBBT for 500+ buses (target selection, reduced-cost
  tightening), a cheaper repair for big models.
- 2026-12-06: OBBT with re-based rows and form 2 (subproblems and final solve):
  OBBT 3–5× faster, completes on all feeders ≤110 buses; monotone there
  (5_6 0.007%, 18_9 0.187%, 13_1 0.84%). On 3_2/13_4/8_2 the dual objective
  improves, but the final solve stops at a relative gap of 3e-5 to 2e-4, and
  the certified bound loses ~0.2 pts (8_2 0.776 vs 0.646 without OBBT). Next:
  recover that certification loss on the final post-OBBT solve (dual repair
  or a polished re-solve); reduced-cost tightening.
- 2026-12-06: `converged_gap=1e-5` (relative primal–dual gap) skips the fallback
  form: identical bounds, fallback skipped on 9/14, panel solve time 282 → 190 s.
  Next: OBBT on re-based rows with form 2; reduced-cost tightening.
- 2026-12-06: Remaining stall: not dense columns (splitting has no effect). With
  re-based rows Mosek form 2 reaches a duality gap of 1e-5 to 1e-6 (benign
  SLOW_PROGRESS) and beats form 1 everywhere, 2–6× faster → panel tries form 2
  first. 13_1's 2.1% is relaxation strength. Remaining loss is certification
  (≤0.16 pts); dual repair recovers 13_4 1.18 → 1.04% but can hit 120 s. Next:
  accept small relative duality gaps as converged (skip the fallback).
- 2026-12-06: Option 1 (interior) probe: no always-tight cones on 5_6; thin
  neutral cones on 13_1. Neutral moment scales (`small_scale_ratio`): negative.
  Real cause of the form/presolve spread: near-dependent network RLT groups
  (g₁·D₂ vs g₂·D₁ cancel; duals ~3.5e4). `rlt_basis=:combine` re-bases them
  (same relaxation): duals ≤660, spread 0.03–5.9% → 0.03–0.17% on 5_6,
  13_1 2.40 → 2.12%, 19_4 0.095 → 0.045%; still SLOW_PROGRESS everywhere.
- 2026-12-06: Drop pairs chosen on the pre-OBBT boxes (`OABounds.selection`).
  OBBT now helps on 18_6 (0.025%), 19_4 (0.029%) and 13_4 (1.02%). 5_6 is
  still worse than without OBBT (0.078 vs 0.031) although its model is a
  superset, so the loss is IPM accuracy (SLOW_PROGRESS).
- 2026-12-06: OBBT on top of nominal + drop minors: 13_1 0.85% (was 1.69%
  best overall), 18_9 0.40%; all 14 feeders ≤1.3%. Still not monotone on
  5_6/18_6/19_4/13_4: the solver stops at SLOW_PROGRESS, and the drop-pair
  selection depends on the boxes (OBBT removes 5–15% of the drop minors).
  Next: box-independent drop selection.
- 2026-12-06: 2b done. The no-interior cause is minors of nearly equal
  voltages across short lines (drop/|V| ~5e-4), not linear implicit
  equalities. Drop-basis minors (`minor_basis=:drop`, with nominal scales)
  restore a positive interior margin on 13_1 and, without OBBT, beat every
  earlier configuration without OBBT on most small feeders (13_1 2.40%,
  18_9 1.17%, 5_6 0.03%), and on large feeders match or beat 600 s OBBT
  (8_2 0.59%, t500 0.06%). Next: neutral-coordinate bases for the remaining
  tight cones; then retest OBBT monotonicity with drop minors.

- 2026-12-06: Nominal-scale OBBT: best on 8 of 14 feeders (13_1
  1.84% vs 1.69% floor-1); floor-1 OBBT is best on the others. Taking the best
  configuration per feeder gives ≤1% everywhere except 13_1 (1.69%). Tighter
  boxes still sometimes weaken the certified bound (5_6), so 2b (implicit
  equalities) is confirmed as the next step. On large feeders, a scale floor of
  1 alone fixes the catastrophic box-scale failures (8_2, t500).

- 2026-12-06: Line-cone convergence under nominal scales diagnosed: no strict
  interior in any configuration (probe margin ≈ 0); the binding minors are not
  over linearly dependent coordinates. Next: implicit-equality detection (2b).
  Floor-1 OBBT improves all small feeders, even when cut short.

- 2026-12-06: Threaded certified OBBT (5× faster). Box-derived moment scales
  explained the "OBBT makes it worse" cases. A1–A2 implemented opt-in
  (`:nominal`, `:clean_equilibrate`): a gain on most feeders, mixed on the hard
  ones. No single scaling dominates yet, so keep a certified portfolio.

- 2026-12-06: Roadmap created. Dual repair: negligible. Certified OBBT:
  threaded, effective, but needs scale floor 1. Duplicate-row merging: no
  effect. Scaling inventory done (table above).
