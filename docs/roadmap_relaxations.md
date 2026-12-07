# Roadmap: cheap, reliable, scalable convex relaxations

Working document (not part of the rendered docs). Update it whenever a finding
changes the plan. Last updated: 2026-12-07 (finding 32: certified line-terminal PSD blocks, ≤0.04% on ENWL).

## Goal

Root-node outer approximations of exact multiconductor (4-wire, explicit
neutral) AC OPF for spatial branch and bound, MINLP and OBBT. The priorities,
in order:

1. **Valid**: every reported bound is certified (`oa_safe_bound`), whatever
   the solver status.
2. **Reliable**: the same model gives the same bound, and tighter boxes or more
   cuts never make it worse. Today interior-point non-convergence violates
   this (about ±0.03 pt at the root, ±0.1 pt at B&B nodes).
3. **Fast and scalable**: seconds at hundreds of buses, near-linear growth;
   warm-startable and re-solvable after box changes (inside B&B / OBBT loops).
4. **Tight enough**: within ~1% of the local optimum on typical feeders. We do
   not chase SDP-level gaps, because SDP is too slow.
5. **Solver-portable**: usable through conic IPMs (Mosek, Clarabel) and, where
   possible, NLP-style solvers (Ipopt and similar) that branch-and-bound codes
   embed.

## Where we are (IVROA, PR frederikgeth/FormulationLab.jl#17)

- **Formulation (settled)**: the exact IVR QCQP is lifted into moments with
  network RLT (Tellegen in moment space; near-dependent groups re-based,
  `rlt_basis=:combine`), real minors on a drop basis (`minor_basis=:drop`),
  rotated McCormick, and line-terminal power cones. Physics-based moment
  scales (`moment_scaling=:nominal`), row conditioning, exact grounds.
- **Certified gaps, current best** (finding 32, pf 0.9 DER limits): line-
  terminal PSD blocks (`:local_psd`, `psd_channels` default) with Clarabel
  (regularised), no OBBT: 0.002–0.04% on all ENWL feeders up to 538 buses
  (13_1 0.018%, 13_4 0.0065%, 8_2 0.012%) in 2–250 s; 907-bus test case
  0.03–0.13% (OBBT still better there).
- **Earlier certified gaps** (ENWL + 907-bus LV test case, Mosek form 2): no OBBT
  0.03–2.1%; `obbt-rank10` (one ranking solve, local OBBT on 10% of
  targets) 0.0002–0.5% except 13_1 (1.34%), in 10–200 s; `obbt-auto` ≤0.83%
  everywhere, in up to ~10 min. Every bound is certified; there are no
  containment violations.
- **Time**: the 538-bus feeder 8_2 costs about 200 s with `obbt-rank10`. The
  final solve and the ranking solve now dominate, not OBBT.
- **B&B readiness** (finding 27): node rebuild 1–4 s, node solve 5–15 s
  (Mosek 4 threads). Children are valid; infeasible children prune on their
  certified bound. Interior-point solvers can't warm-start.

Details: `docs/src/oa.md`, findings 1–27; results in `examples/oa/results/`.

## Principles learnt

- Judge everything by certified bounds. Raw, dual and Ipopt objectives are not
  bounds; solver statuses lie.
- Coordinates and conditioning matter more than cut families. Redundant,
  stiff or near-dependent coordinates (pinned variables, stiff grounds,
  duplicated or near-dependent lifted rows, minors of nearly equal voltages)
  break Slater and wreck interior-point solvers. Every late gain came from
  re-basing, not from new families.
- **Scaling must come from physics (per-unit zone bases), not from current
  boxes.** Boxes change during OBBT and B&B.
- Network consistency (RLT on KCL) is the core. Device-local cuts are useless
  without it.
- Structural choices must not depend on boxes that later stages change (drop
  pairs on pre-OBBT boxes), so OBBT and branching only ever add rows.
- OBBT must be local and dual-ranked to scale; the widest box is not the
  most useful one, and reduced-cost tightening finds nothing (duals sit on
  rows, not boxes).

## Below the surface: the interior-point solver never converges cleanly

Almost every Mosek solve ends at SLOW_PROGRESS, at the root and at every B&B
node. Much of what has been built since finding 20 manages the consequences:
fallback solves and `converged_gap`, LP dual repair (`repair_threshold`,
`repair_cutoff`), best-of-attempts reporting, ±0.03 pt run-to-run variance,
±0.1 pt node noise, and "tighter boxes make it worse". Finding 27: a 3e-6
perturbation of every box costs 0.1 pt of certified bound through residual
dual infeasibility (~1e-5) spread over ~15k variables, while the dual
objective is unchanged. A well-posed model would not do that. Suspects we
build ourselves:

- row cleaning (`row_conditioning`) turns equalities into narrow intervals,
  i.e. implicit equality pairs;
- McCormick rows on narrow (but not degenerate) boxes, nearly opposite pairs;
- the remaining always-tight cones on neutral coordinates (finding 19);
- near-dependent rows that `rlt_basis=:combine` does not catch.

Fixing the cause would retire most workarounds at once. This is the top
priority.

## Other risks

- **Narrow benchmark**: ENWL radial LV plus one LV test case, single zone,
  source-import objective. No MV/LV transformers, meshed networks, taps or
  switching. Defaults (28k-row threshold, 10% targets, nominal scales) may
  not transfer.
- **Mosek dependence**: all tuning used Mosek form 2. Clarabel (regularised)
  certifies on the whole panel (finding 29), slower on the largest feeders.
- **Benchmark data**: until finding 29 every ENWL DER had unbounded reactive
  power; results before then are for that optimistic problem.
- **Option sprawl**: `OAOptions()` defaults are now the best setup, but
  several options are dead ends and presets are missing.
- **Scaling with size** is unmeasured: about 350 rows per bus; the final
  solve dominates on 8_2.

## Scaling: what the NLP has and the relaxations lack (inventory 2026-12-06)

| Technique | IVRNLP | IVROA | IVRSOC | IVRSDP | BranchFlowSDP |
|---|---|---|---|---|---|
| Global per-unit (`s_base`) | yes | yes | yes | yes | yes |
| Per-zone bases across transformers (`transformer_scaling=:nominal`) | yes | inherited | **no** (forced `:global`) | basis preconditioning only | **no** |
| Ground scaling | opt-in | default `:voltage` | no | partly (clique normalisation) | no |
| Circuit/KCL row normalisation (`row_scaling`, `kcl_row_max_base`) | yes | exact rows, network-RLT rows | n/a (eliminated) | n/a | opt-in, scales down only |
| Limit rows normalised by their bound | yes | cones normalised | **no** | **no** | **no** |
| Separate power bases (lifted, generator, load, current) | yes | inherited | no | no | no |
| Lifted-row normalisation | n/a | `row_conditioning=:clean_equilibrate` | — | — | — |
| Moment scaling | n/a | `moment_scaling=:nominal` (physics) | n/a | congruence `D W D` | n/a |

BMOPFTools also has user-specified per-bus bases (`ConsistentPerUnitScaling`,
`ZonePerUnitScaling`) and n-winding base propagation by default. Neither code
base sets Ipopt's `nlp_scaling_method` or `obj_scaling_factor`.

## Plan (ordered by expected value)

### A. Well-posedness (now)

1. **Root-cause SLOW_PROGRESS.** *Partly done (finding 28)*: not interval
   rows, dependent equalities or complementarity; it arises only when network
   RLT couples with minors or RLT. Loss = dual residual (~1e-7) on ~6700 free
   off-diagonal moments × factor-box widths. Latent unboxed DER q variables
   fixed; Clarabel now certifies with 10–100× less loss. Next: tighter
   current boxes; a Clarabel panel; why Mosek's dual residual floors.
   Original plan: On the best configuration: census of
   narrow-interval rows from cleaning, McCormick rows on narrow boxes,
   always-tight cones (`oa_implicit_equalities`), near-dependent rows;
   remove each suspect in turn (valid: only weakens) and check whether Mosek
   reaches OPTIMAL and whether certification loss and box-perturbation
   sensitivity vanish. Clarabel as an independent second opinion.
2. **Measure reliability directly** as a standing metric: certified-bound
   spread under box perturbations (finding 27's rebuild test) and solver
   settings; a change counts as a gain if the spread shrinks.
3. Then, depending on 1: per-coordinate (neutral) bases, facial reduction of
   the tight cones, or dropping the offending rows.

### B. Consolidation

4. **Defaults and presets**: *defaults done (2026-12-07)*: `OAOptions()` is
   the line-PSD best setup and `oa_solver_options(:clarabel|:mosek)` gives
   the recommended solver settings. Still open: presets and removing dead
   options. Original plan: make `OAOptions` defaults the best setting; named
   presets `:root_cheap` (rank10), `:root_strong` (auto OBBT), `:node`
   (no OBBT, 4 threads, `repair_cutoff`); remove dead options (duplicate-row
   merging, homogenisation, complex minors, box-derived moment scales if
   nothing depends on them).
5. **Broaden the benchmark** before further tuning: multi-zone MV/LV (IEEE
   13/123, IEEE 9500 snapshot), meshed cases, a second objective (losses,
   curtailment). Bring zone bases and bound-normalised limits to IVRSOC and
   IVRSDP for fair baselines.
6. **Scaling study**: build and solve time versus buses on a size ladder.

### C. Strength and speed

7. Final-solve cost: smaller models (fewer RLT rows where duals are zero,
   reuse of the ranking solve as the final bound), threads.
8. ~~Strength (13_1, 18_9)~~ **largely solved by certified line-terminal PSD
   blocks (finding 32)**. Open: why load blocks hurt; line PSD + OBBT on the
   907-bus cases; a cheaper SOC outer approximation of the 5×5 blocks for
   Ipopt-style solvers.
9. OBBT: adaptive fraction (stop when the ranking weight mass is covered),
   rank refresh only when boxes moved.

### D. Solver portability and integration

10. **Clarabel parity**, then first-order conic solvers (SCS, COSMO,
    cuPDLP-style) with the certified bound; warm starts for B&B nodes.
11. NLP-solver compatible form (polynomial/QC form, OA cuts with
    cut-and-resolve, certified bounds from Ipopt multipliers).
12. A small B&B / MINLP driver on a tap or switching problem, using node
    rebuilds, `repair_cutoff` and bound inheritance.

## Open questions

- What makes Mosek stop at SLOW_PROGRESS on every model (A1)?
- Where does the relaxation evade DER reactive limits (13_4 captures only
  half of their cost, finding 31)?
- How much of the remaining 13_1 gap is relaxation strength versus a
  non-global NLP local optimum?
- Do the ENWL-tuned defaults transfer to multi-zone and meshed networks?
- How much of the line-cone gain survives in an Ipopt-friendly form?

## Log

- 2026-12-07: Negative certified gaps explained (finding 40): Ipopt's default
  tolerance left upper bounds optimistic by ~1e-5 relative (9_4 load ×1.2:
  −38.10560 vs −38.10525 W). The lifted tight NLP optimum satisfies every IVRSDP
  row, matches its objective and lies in the certification box: the certificate
  is sound. Panels now use tol=constr_viol_tol=1e-10; regression test added.
- 2026-12-07: IVRSDP certified (findings 38–39): per-coordinate magnitude bounds
  give a box for every PSD block entry; `solve_sdp_opf` reports a certified bound.
  Certified IVRSDP beats certified IVROA in 45/54 cases (2_4 DER ×2 0.179 vs
  3.08%); IVROA wins on 13_4 (all scenarios) and 8_2 base/load ×1.2 (large
  IVRSDP certification loss). Open: slightly negative certified gaps on small
  cases (up to −0.00083%): NLP tolerance, model mismatch, or certificate defect.
- 2026-12-07: Certifying IVRSDP (finding 38): `oa_model_safe_bound` (generic
  conic safe bound with a model-derived box) works on toy SDPs but boxes only
  760/3941 IVRSDP variables (reduced basis z = N·y). Next: emit a valid trace
  or diagonal bound per PSD block inside IVRSDP from the physical z-bounds.
- 2026-12-07: IVRSDP vs IVROA on base + 3 stress scenarios (finding 37):
  chordal IVRSDP is 10–1000× tighter everywhere (2_4 DER ×2 0.18 vs 3.08%),
  faster on 12/14 feeders (slow on 13_4 ~215 s), but uncertified: several dual
  objectives exceed the local optimum (down to −0.0025%, primal −0.025%).
  Strategic decision needed: certify IVRSDP and give it IVROA's OBBT/B&B
  machinery, or carry chordal coupling into IVROA.
- 2026-12-07: Chordal IVRSDP on 2_4 (finding 36): DER ×2 gap 0.178% (uncertified
  dual objective, converged) against IVROA's certified 3.08%, in 15 s; base
  0.0008%. The 2_4 gap is closable; IVROA lacks multi-coordinate (clique)
  coupling. Next: IVRSDP across stress panels incl. 8_2; certify its bound or
  port clique-style blocks into IVROA.
- 2026-12-07: Stress scenarios (finding 35): ENWL does carry linecode thermal
  limits (correction), but base 13_1 and 8_2 have no active voltage or current
  limit. Under DER ×2 a 3.1–3.4% gap opens on 2_4 and 8_2 (1.4–2.0% with
  i_max ×0.8): squared-current moments sit at the thermal limit while the
  coordinates are at 64–100% of it. Generator PSD blocks and OBBT barely help
  (3.08 → 2.57%). Others stay ≤0.04%; infeasible cases are detected by the
  relaxation in ~3 s. Next: full chordal SDP on 2_4 DER ×2 to decide between
  stronger coupling and branching; 9_4 load ×1.2 anomaly.
- 2026-12-07: B&B node probe on the default (finding 34): node-bound noise
  0.002–0.008 pts (was ~0.1 with Mosek); infeasible children reported
  INFEASIBLE and pruned (13_4 2.6 s); child nodes 6 s on 13_4 but 230–250 s on
  8_2. Large-feeder node solve time is now the bottleneck: next try
  Clarabel's multithreaded direct solvers and smaller node models.
- 2026-12-07: Line PSD + ranked OBBT on the 907-bus cases (finding 33):
  t500 0.033 → 0.013%, t1000 0.128 → 0.037% (Clarabel), but capped by
  Clarabel's convergence (SLOW_PROGRESS at relative gap ~1e-4 ≈ 0.01%); the
  PSD-free Mosek model with OBBT still certifies better there (0.0002 /
  0.008%). Root bound = max of both (certified portfolio). Next: B&B node
  probe on the default setup.
- 2026-12-07: Defaults switched to the best setup: `OAOptions()` = network
  RLT, drop minors, McCormick, power cones incl. line terminals, line-terminal
  PSD blocks, nominal moment scales, row conditioning, re-based RLT rows;
  `:local_psd` is skipped without an SDP-capable optimizer;
  `oa_solver_options(:clarabel)` exported. `IVROA(s_base, objective)` with
  Clarabel reproduces the panel (13_4 0.0065%, 13_1 0.0175%, 18_9 0.040%).
- 2026-12-07: Q-limit leak found (finding 32): moment–coordinate decoupling at
  power channels (DER P 3.00 pu by moments vs 1.90 by coordinates). Fix:
  `:local_psd` 5×5 blocks, which never certified because PSD duals got zero
  multipliers in the safe bound; now projected (MOI triangle convention).
  Line-terminal blocks carry the strength, load blocks hurt (ill-posed on
  lightly loaded cases); default `psd_channels=[:line_from,:line_to]`, blocks
  scaled by channel caps. Clarabel: ≤0.04% certified on every ENWL feeder
  (13_1 2.34 → 0.018%, 8_2 0.57 → 0.012%), similar time; Mosek is worse with
  PSD. Next: make this the default, line PSD + OBBT on the 907-bus cases,
  why load blocks hurt, re-check findings that assumed weak strength.
- 2026-12-07: Generator current sectors (finding 31): P/Q box + voltage
  sector -> rotated current box by interval arithmetic (sound, tested).
  Small gains (13_4 rank10 0.83 → 0.79%, 18_9 rank10 0.38 → 0.25%). The 13_4
  gap growth under pf 0.9 is relaxation strength: the NLP optimum is
  confirmed by a warm start, and the relaxation captures only ~half of the
  436 W the limits cost. Next: find where the relaxation evades the Q limit.
- 2026-12-07: Panels on pf 0.9 DER reactive limits (finding 30): local optima
  rise up to 1.8% (13_4); gaps hold on most feeders but grow on 13_4 (no
  OBBT 1.04 → 1.95%, rank10 0.51 → 0.83%) and 18_9 (1.18 → 1.39%); 8_2
  improves. The Q limit is only a linear bound on lifted moments (generator
  channels already have power cones); next step: carry the new P/Q box into
  the generator current boxes (|i| ≤ |s|max/|u|min), which the McCormick rows
  and cones use.
- 2026-12-07: Clarabel panel (finding 29): with regularisation 1e-7 and
  iterative refinement Clarabel certifies on all 14 feeders, within ±0.03 pt
  of Mosek on most, tighter on 8_2/2_4/19_4 and the 907-bus cases, looser on
  18_6; 2–7× slower on the largest. Default Clarabel fails on 6/14. So Mosek
  is a speed preference, not a requirement. All ENWL DERs lacked reactive
  limits (frederikgeth/BMOPFTools.jl#560); panels now apply the EN 50549-1
  rule |q| ≤ p_max·tan(acos 0.9) in `prepare_case` (`BENCH_Q_PF=0` restores
  the old data). Earlier results are for unlimited DER reactive power.
- 2026-12-07: SLOW_PROGRESS diagnosis (finding 28). Ruled out: interval rows
  (none), exact dependencies (Mosek handles them; removing hurts), strict
  complementarity, explicit moment boxes, tolerances (only relabel). The
  stall needs network RLT coupled with minors or RLT. Certification loss is
  about 1e-7 residuals on ~6700 free off-diagonal moments charged against
  ±2 factor boxes. Bug: 13 DER q variables had no box (any residual gave
  −∞); `_oa_close_box!` derives boxes from equality rows. Clarabel (with
  regularisation and refinement) now certifies: 13_4 1.03 vs Mosek 1.025%,
  similar time, loss 0.003 vs 0.06 pts. Next: Clarabel panel (portability),
  tighter current boxes.
- 2026-12-07: Roadmap rewritten after findings 1–27. Formulation settled;
  the top priority is now well-posedness (every solve ends at SLOW_PROGRESS,
  and the workarounds manage its consequences), then consolidation
  (defaults, presets, broader benchmarks), then speed and portability.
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
