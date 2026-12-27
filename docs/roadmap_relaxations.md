# Roadmap: cheap, reliable, scalable convex relaxations

Working document (not part of the rendered docs). Update it whenever a finding
changes the plan. Last updated: 2026-12-26 (findings 1–56). Terminology:
"safe bound" replaces "certified" for conic bounds; see the errata in
`docs/src/oa_findings.md`.

## Goal

Root-node outer approximations of exact multiconductor (4-wire, explicit
neutral) AC OPF for spatial branch and bound, MINLP and OBBT. The priorities,
in order:

1. **Valid**: every reported lower bound is a safe bound (`oa_safe_bound`,
   `oa_model_safe_bound`), whatever the solver status, with its evidence level
   stated (numerical, rounding-aware, fully verified).
2. **Reliable**: the same model gives the same bound, and tighter boxes or more
   cuts never make it worse. Node-bound noise is now 0.002–0.008 pt (line PSD,
   Clarabel); every formulation needs an end-to-end soundness test.
3. **Fast and scalable**: seconds at hundreds of buses, near-linear growth;
   warm-startable and re-solvable after box changes (inside B&B / OBBT loops).
4. **Tight enough**: within ~1% of the local optimum on typical feeders. We do
   not chase SDP-level gaps, because SDP is too slow.
5. **Solver-portable**: usable through conic IPMs (Mosek, Clarabel) and, where
   possible, NLP-style solvers (Ipopt and similar) that branch-and-bound codes
   embed.

## Where we are (PR frederikgeth/FormulationLab.jl#17)

- **Two relaxations with safe bounds** (a-priori rounding error terms; box
  provenance and network-to-model mapping not verified).
  - **IVRSDP** (`build_sdp_opf`, chordal cliques, Clarabel with
    `oa_solver_options(:clarabel)`): safe bound since finding 39 (coordinate
    magnitude bounds give a box for every PSD block entry;
    `numerical_diagnostics[:safe_bound]`). Tightest on most cases (46 of 54
    safe-bound comparisons, finding 41) and usually fastest: safe-bound gaps
    0.0003–0.05% on base ENWL and the 907-bus case; 0.179% / 0.412% on
    2_4 / 8_2 under DER ×2 (thermal limits binding; finding 41, and 0.408% for
    8_2 in the bracket run of finding 53). It is the **primary root relaxation**.
  - **IVROA** (`OAOptions()` defaults: line-terminal PSD blocks): safe-bound
    gaps ≤0.04% on base ENWL, 7 s on 13_4, with OBBT, ranking, node rebuilds,
    `repair_cutoff`. Tighter than IVRSDP on 13_4 (all scenarios) and 8_2 base,
    narrowly on 18_9 / 19_4 under DER ×2 and 19_4 under load ×1.2 (finding 41);
    weak under thermal stress (3% on 2_4 / 8_2 DER ×2).
- **Bracketing the global optimum (findings 52–55; not fully verified)**:
  `global_optimality_bracket` pairs an upper bound verified relative to the
  stored JuMP model with the NLP-multiplier lower bound (some error terms
  estimated, not verified; finding 48 and the 2026-12-08 review). It closes 15 of 17 reduced ENWL cases to ≤ 1.7e-5 %
  from one Ipopt solve; the two negative-curvature DER ×2 cases fall back to
  IVRSDP's safe bound (0.179% / 0.408%). A fully verified design is
  frederikgeth/BMOPFTools.jl#590.
- **Infeasible stressed cases** are detected by both relaxations in seconds
  (solver status only; no infeasibility proof is checked).
- **Generic safe bound**: `oa_model_safe_bound` gives a safe bound for any
  conic model with a formulation-supplied box (`model.ext[:oa_entry_box]`).

Details: `docs/src/oa.md`, `docs/src/oa_findings.md` (findings 1–55, with
errata). Panel result files are not in the repository; they are in the history
of branch `local-oa-relaxation` (frederikgeth/FormulationLab.jl#17). Rerun
them with the scripts in `examples/oa/`.

## Principles learnt

- Judge everything by safe bounds, and test the safe bound end to end:
  lift a known feasible point and check rows, objective and box (findings 28,
  32, 38–40 each found a silent gap in the safe bound that hid strength or
  faked results). State the evidence level of every bound.
- Benchmark against the best existing formulation early, under the same
  safe-bound metric (IVRSDP was in the repo all along; finding 37).
- Strength comes from tying lifted moments to coordinates, with coupling
  scope matching the binding physics: per-terminal blocks for voltage
  limits, multi-coordinate (clique) coupling for thermal limits under
  reverse flow.
- Coordinates, scaling and conditioning first: physics-based scales, no
  near-dependent or degenerate rows, structural choices independent of boxes.
- Stress the benchmark: base ENWL is mostly easy; DER ×2, derated currents
  and heavy load separate methods. Use tight upper bounds (tol 1e-10) and
  report absolute gaps for near-zero objectives.
- Match the model form to the solver: Mosek on the explicit dual with shared
  clique entries, Clarabel (regularised) on linked cliques (finding 56). The
  earlier preference for Clarabel came from giving Mosek the primal form.

## Open problems

- ~~IVRSDP's safe bound is weaker than IVROA's on 13_4 and 8_2 base~~: with
  Mosek's explicit dual it is ≤ 6e-4 % on their base cases, in 1–10 s (finding 56).
- Building the model takes as long as solving it on 8_2 (11 s), and reusing
  multipliers on another scenario still rebuilds it.
- Scale: largest case 907 buses; 8_2 (538) solves in 8–11 s with Mosek after an 11 s build; growth
  unmeasured.
- Network variety: no MV/LV multi-zone or meshed cases; one objective.
- Discrete decisions (taps, switching) untested; IVRSDP has no node/OBBT
  machinery.
- Relaxation infeasibility is a solver status; no infeasibility proof is checked.
- Two relaxations with duplicated machinery; IVROA option sprawl.

## Plan (ordered by expected value)

### A. Soundness and measurement (standing)

1. Lifted-point soundness test for every formulation with a safe bound (IVRSDP done,
   IVROA via `oa_containment_report`; add BranchFlowSDP, SOC).
2. Checked infeasibility (verify a Farkas ray from the dual, with rounding).
3. Tight upper bounds everywhere (done in panels); report absolute gaps.

### B. IVRSDP performance (now)

4. ~~13_4 slowness~~ done (finding 41: `kcl_split_size=6`, 206 → 34 s). The
   remaining gap to IVROA there is closed (finding 56).
5. ~~8_2 safe-bound loss~~ largely done (finding 41: LP dual repair,
   0.79 → 0.16%). Rebuilt multipliers
   made the box nearly irrelevant (finding 56); tighter magnitudes would now
   help the secants instead.
6. Scaling on harder *reduced* cases and stress scenarios (not the unreduced
   originals); Clarabel's multithreaded linear-solver backends.

### B2. Lower bounds from NLP multipliers (finding 42)

- ~~Rounding-aware Lagrangian bound~~ done (finding 43; not fully verified, finding 48);
  ~~sparse~~ done (findings 44, 46); ~~bespoke cuts~~ tried (findings 49–51):
  converged diagonal box-product cuts reach 1.03% on 2_4 DER ×2, between
  IVROA (3.08%) and IVRSDP (0.179%), at minutes per node; pair cuts are
  unresolved (finding 51 withdrew finding 50's conclusion); use IVRSDP where
  λ_min < 0. Augmented-Lagrangian LB without a null space (finding 55):
  verified except the box, 10–30× looser. Fully verified implementation:
  BMOPFTools#590.

### B3. Relaxation-only reductions (finding 45)

- Done: `:exact_circuit` series merges with relaxed intermediate bounds.
- Next: exact merges across linecode changes (inline Z sum), exact two-port
  equivalents for π-shunt chains, zero-injection Kron reduction (degree ≥ 3),
  neutral elimination at ideal grounds, dropping inactive rows for the
  multiplier bound, structure-aware sparse null space. Transferring a bound to
  the original needs a verified mapping (the merge is not bit-exact, finding 48).

### C. Benchmarks

7. Multi-zone MV/LV (IEEE 13/123, IEEE 9500 snapshot), meshed cases, stress
   scenarios as standard, a second objective (curtailment cost).

### D. Integration

8. Safe-bound portfolio (max of IVRSDP and IVROA safe bounds; `safe_bound_portfolio`,
   to be renamed `safe_bound_portfolio`).
9. Node rebuild, `repair_cutoff` and bound tightening for IVRSDP.
10. A small MINLP with taps or switching.

### E. Consolidation

11. Decide IVROA's role (fast node relaxation / OBBT engine / fallback);
    remove dead options; presets.
12. Move panel scripts into a benchmark harness; write up the near-global
    optimality evidence (bracket: UB verified relative to the stored model,
    multiplier LB with partly estimated error terms; not fully verified).

## Log

- 2026-12-27: Missing magnitude bounds (finding 59, issue 31): when propagation
  stalls, a left inverse of all limit rows bounds the state. The IT feeder with
  charging now has a finite safe bound. A zone without a path to earth gets one
  terminal as reference where nothing sees its voltage to ground; `missing_limits` names what stays free.

- 2026-12-26: Cheaper bounds (finding 56): `multiplier_bound` rebuilds PSD
  multipliers instead of repairing linear ones, `sdp_lower_bound` solves the
  explicit dual in Mosek, `dispatch_secants` cut the thermal gaps
  (2_4 / 8_2 DER ×2: 0.044% / 0.129%), and BranchFlowSDP has a bound of its own.
  Next: update a built model in place across scenarios; faster assembly on 8_2.

- 2026-12-08: Augmented-Lagrangian LB (finding 55, `augmented_lagrangian_lower_bound`): a
  sparse Cholesky convexity check (no QR) makes it verified except for the box
  (IVROA's, from network metadata). It reaches
  9e-6 – 2e-4% on 10 base feeders, 10–30× looser than the multiplier bound,
  and fails on 13_4 and the 907-bus cases (the uniform shift's cost grows with
  ρ·box²). The bracket evaluates both bounds and reports the winner's evidence.
  Consolidation of PR #17 next.
- 2026-12-08: Sparse verified UB (finding 54): the comparison-matrix LU
  Krawczyk diverges (exponential overestimation), but a norm-based contraction
  test works (verified σmin from a sparse Cholesky of J̃ᵀJ̃, quadratic Lipschitz
  constant; the UB stays verified relative to the stored JuMP model). The UB
  takes ≤ 1.1 s on the base cases and the 907-bus case (8_2: 95 s → 0.8 s);
  1.5 s and 5.8 s on the two DER ×2 cases, which need the inward-shift fallback
  (δ 1e-9 / 1e-8); a fallback bug was found and fixed. Next: verify the
  network-to-model mapping; a tighter LB on negative-curvature cases.
- 2026-12-08: `global_optimality_bracket` (finding 53): verified UB plus
  multiplier LB, escalating to IVRSDP's safe LB only when needed. It closes
  15/17 reduced ENWL cases (base and DER ×2) to ≤ 1.7e-5%. 2_4 / 8_2 DER ×2
  (negative curvature) are bracketed at 0.179% / 0.408%. Next: sparse Krawczyk
  (the UB dominates time on 8_2); tighter LB on negative-curvature cases.
- 2026-12-08: Verified upper bound (finding 52): `verified_upper_bound` pins
  controls, Newton-refines and runs a Krawczyk existence test with a-priori
  rounding bounds, then bounds the inequalities and objective over the box.
  Verified (relative to the stored JuMP model; mapping not verified) on all
  12 reduced ENWL base feeders and 2_4/8_2 DER ×2 (≤ 95 s; UB 1e-10 – 2e-8
  above Ipopt). With the multiplier LB the base feeders are
  bracketed within 2e-5%. Next: sparse Krawczyk beyond about 12k dependent
  variables; pair the UB with IVRSDP's safe LB under stress; verify the
  network-to-model mapping.
- 2026-12-08: Finding 51 (numerical): findings 49–50 were under-converged. A
  log-barrier interior point gives the diagonal box-product bound 1.03% on 2_4
  DER ×2 (not 3.04%), at 4–6 min/node. Curvature-guided midpoint branching on
  1–3 coordinates leaves the global bound at 1.03–1.07% (widest-box control
  1.05–1.14%); not monotone, because child multipliers differ. IVRSDP (0.179%,
  8 s) remains the tool for negative-curvature cases; pair cuts are unresolved.
- 2026-12-08: Pair cuts (finding 50; conclusion withdrawn by finding 51): from
  the projected-gradient diagonal point, which sat on the PSD boundary
  (λmin(M) ≈ 2e-14), no pair cut activated. That point was under-converged, so
  whether pair cuts help is unresolved. Working rule: multiplier bound where
  ZᵀHZ ⪰ 0, IVRSDP otherwise.
- 2026-12-08: Bespoke box-product cuts (finding 49, numerical): on reduced 2_4
  DER ×2, projected-gradient multipliers for (xᵢ−lᵢ)(uᵢ−xᵢ) ≥ 0 cuts give a 3.04%
  gap in 3 s (plain multiplier bound useless; IVROA 3.08%; IVRSDP 0.179%). Next:
  off-diagonal bound products on negative-direction pairs, or chordal clique duals.
- 2026-12-08: Correction (finding 48): the NLP-multiplier "certificates" are
  rounding-aware lower bounds compared with an unverified candidate objective,
  not certificates of global optimality; `rigorous` replaced by `verified=false`,
  `upper_bound_verified=false`; `:exact_circuit` is not bit-exact. Docs, PR text
  and API docstrings corrected. Fully verified design: BMOPFTools#590 (verified
  LB + verified feasible witness UB).
- 2026-12-08: Benchmark policy: profile only on the reduced ENWL feeders (plus the
  907-bus test case). The unreduced originals carry easily fixed data artefacts
  (series chains, dangling lines) and are dropped from further studies; the
  scaling ladder on them (findings 44–46) is not pursued further.
- 2026-12-08: Sparse multiplier bound tightened (finding 46; rounding-aware,
  not fully verified, finding 48): comparison-matrix bound on ‖R₁₁⁻¹‖ (two
  triangular solves) instead of an estimate, true null-space residual,
  Weyl-based eigenvalue margin. Factors modest (‖R₁₁⁻¹‖ ≤ 1180 on 8_2); gaps
  to the unverified candidate unchanged or smaller (8_2 1.5e-5 %; unreduced
  7023-bus original 1.46e-5 %).
- 2026-12-08: Multiplier bound packaged: `nlp_multiplier_lower_bound(build; method)` (then `nlp_global_certificate`) and
  `reduced_multiplier_lower_bound(input, optimizer; options, reduction=:exact_circuit)` (then `certify_global_optimality`)
  in `src/certificates/nlp_certificate.jl` (to be renamed
  `nlp_multiplier_lower_bound` / `reduced_multiplier_lower_bound`), with tests
  (IVROA test file: validity vs IVRSDP's safe bound; reduction tests: pipeline
  through a relaxation-only reduction). Unreduced 7023-bus original: 1.45e-5 %
  in 5 s (bound) / 50 s total with the estimated ‖R₁₁⁻¹‖, which changes run to
  run; finding 46's norm bound gives 1.46e-5 % (5.7 s / 50 s).
- 2026-12-08: Relaxation-only reduction (finding 45): new `:exact_circuit` series-merge
  policy (exact circuit, intermediate bounds dropped = relaxation;
  `reduction_report.relaxation_only`). A lower bound on the reduced model is
  valid for the original in exact arithmetic (the merge is not bit-exact,
  finding 48): unreduced 7023-bus original lower-bounded to 0.00023% of its
  candidate in 3 s (direct: 0.016%, 242 s); all 8 unreduced feeders ≤ 2.3e-4 %
  (rounding-aware bounds vs unverified candidates). ENWL reduced files are
  likely relaxations too (correction). Many exact reductions remain unimplemented.
- 2026-12-08: Sparse NLP-multiplier bound (finding 44): SPQR null space
  (explicit basis, nonbasic radius), standard rounding margin. On all reduced
  ENWL feeders the lower bound is within 2.3e-4 % of the unverified candidate
  in ≤3 s; unreduced up to 7023 buses ≤0.016 % in ≤4 min. Null-space margin
  uses an estimated ‖R₁₁⁻¹‖ (rounding-aware, not verified). Next: norm bound;
  bespoke cuts where λ_min < 0.
- 2026-12-08: Rounding-aware NLP-multiplier lower bound (finding 43): on every
  base ENWL feeder it lies within 1e-8–8e-5 % of the candidate's objective
  (8_2: 8.1e-5 %), without a conic solve. Numerical evidence of global
  optimality, not a certificate: the candidate is unverified and some rounding
  steps are not covered (finding 48). Useless where the reduced Hessian has
  negative curvature (2_4 DER ×2). Cost is the dense equality-Jacobian SVD (8_2 26 min).
  Next: sparse null space / KKT inertia.
- 2026-12-08: NLP-multiplier global optimality test (finding 42): the reduced
  Lagrangian Hessian ZᵀHZ from Ipopt's multipliers is PSD on every base ENWL
  feeder (and 13_4 DER ×2) to roundoff: numerical evidence of global
  optimality in seconds without any relaxation (not a certificate; finding
  48). Fails on 2_4 DER ×2 (38 negative eigenvalues; SDP gap 0.18%).
  Next: rounding-aware version, sparse KKT inertia for scale, cut selection from
  negative directions where it fails.
- 2026-12-07: IVRSDP weak spots (finding 41): a 145-coordinate KCL row made
  13_4 slow; `kcl_split_size=6` (default) gives 206 → 34 s. LP dual repair for
  IVRSDP (`repair_optimizer`) cuts 8_2 load ×1.2 safe-bound loss 0.79 →
  0.16%. IVRSDP's safe bound now wins 46/54 vs IVROA's; no negative gaps with
  tight NLP bounds. Next: safe-bound portfolio, scaling ladder, multi-zone benchmarks.
- 2026-12-07: Roadmap rewritten after findings 1–40: IVRSDP (with a safe bound) is the
  primary root relaxation, IVROA the fallback and B&B machinery; plan
  reorganised into soundness, IVRSDP performance, benchmarks, integration,
  consolidation.
- 2026-12-07: Negative safe-bound gaps explained (finding 40): Ipopt's default
  tolerance left upper bounds optimistic by ~1e-5 relative (9_4 load ×1.2:
  −38.10560 vs −38.10525 W). The lifted tight NLP optimum satisfies every IVRSDP
  row, matches its objective and lies in the safe-bound box: no defect in the
  safe bound was found. Panels now use tol=constr_viol_tol=1e-10; regression test added.
- 2026-12-07: IVRSDP safe bound (findings 38–39): per-coordinate magnitude bounds
  give a box for every PSD block entry; `solve_sdp_opf` reports a safe bound.
  IVRSDP's safe bound beats IVROA's in 45/54 cases (2_4 DER ×2 0.179 vs
  3.08%); IVROA wins on 13_4 (all scenarios) and 8_2 base/load ×1.2 (large
  IVRSDP safe-bound loss). Open: slightly negative safe-bound gaps on small
  cases (up to −0.00083%): NLP tolerance, model mismatch, or a safe-bound defect.
- 2026-12-07: A safe bound for IVRSDP (finding 38): `oa_model_safe_bound` (generic
  conic safe bound with a model-derived box) works on toy SDPs but boxes only
  760/3941 IVRSDP variables (reduced basis z = N·y). Next: emit a valid trace
  or diagonal bound per PSD block inside IVRSDP from the physical z-bounds.
- 2026-12-07: IVRSDP vs IVROA on base + 3 stress scenarios (finding 37):
  chordal IVRSDP is 10–1000× tighter everywhere (2_4 DER ×2 0.18 vs 3.08%),
  faster on 12/14 feeders (slow on 13_4 ~215 s), but by solver dual objectives
  only (no safe bound): several exceed the local optimum (down to −0.0025%,
  primal −0.025%). Safe bounds later reversed 13_4 and 8_2 base (findings 39, 41).
  Strategic decision needed: give IVRSDP a safe bound and IVROA's OBBT/B&B
  machinery, or carry chordal coupling into IVROA.
- 2026-12-07: Chordal IVRSDP on 2_4 (finding 36): DER ×2 gap 0.178% (solver
  dual objective, converged, no safe bound) against IVROA's safe bound 3.08%, in 15 s; base
  0.0008%. The 2_4 gap is closable; IVROA lacks multi-coordinate (clique)
  coupling. Next: IVRSDP across stress panels incl. 8_2; give it a safe bound or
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
  PSD-free Mosek model with OBBT still gives a better safe bound there (0.0002 /
  0.008%). Root bound = max of both (safe-bound portfolio). Next: B&B node
  probe on the default setup.
- 2026-12-07: Defaults switched to the best setup: `OAOptions()` = network
  RLT, drop minors, McCormick, power cones incl. line terminals, line-terminal
  PSD blocks, nominal moment scales, row conditioning, re-based RLT rows;
  `:local_psd` is skipped without an SDP-capable optimizer;
  `oa_solver_options(:clarabel)` exported. `IVROA(s_base, objective)` with
  Clarabel reproduces the panel (13_4 0.0065%, 13_1 0.0175%, 18_9 0.040%).
- 2026-12-07: Q-limit leak found (finding 32): moment–coordinate decoupling at
  power channels (DER P 3.00 pu by moments vs 1.90 by coordinates). Fix:
  `:local_psd` 5×5 blocks, which never helped the safe bound because PSD duals
  got zero multipliers there; now projected (MOI triangle convention).
  Line-terminal blocks carry the strength, load blocks hurt (ill-posed on
  lightly loaded cases); default `psd_channels=[:line_from,:line_to]`, blocks
  scaled by channel caps. Clarabel: safe-bound gaps ≤0.04% on every ENWL feeder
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
  iterative refinement Clarabel gives usable safe bounds on all 14 feeders, within ±0.03 pt
  of Mosek on most, tighter on 8_2/2_4/19_4 and the 907-bus cases, looser on
  18_6; 2–7× slower on the largest. Default Clarabel fails on 6/14. So Mosek
  is a speed preference, not a requirement. All ENWL DERs lacked reactive
  limits (frederikgeth/BMOPFTools.jl#560); panels now apply the EN 50549-1
  rule |q| ≤ p_max·tan(acos 0.9) in `prepare_case` (`BENCH_Q_PF=0` restores
  the old data). Earlier results are for unlimited DER reactive power.
- 2026-12-07: SLOW_PROGRESS diagnosis (finding 28). Ruled out: interval rows
  (none), exact dependencies (Mosek handles them; removing hurts), strict
  complementarity, explicit moment boxes, tolerances (only relabel). The
  stall needs network RLT coupled with minors or RLT. Safe-bound loss is
  about 1e-7 residuals on ~6700 free off-diagonal moments charged against
  ±2 factor boxes. Bug: 13 DER q variables had no box (any residual gave
  −∞); `_oa_close_box!` derives boxes from equality rows. Clarabel (with
  regularisation and refinement) now gives usable safe bounds: 13_4 1.03 vs Mosek 1.025%,
  similar time, loss 0.003 vs 0.06 pts. Next: Clarabel panel (portability),
  tighter current boxes.
- 2026-12-07: Roadmap rewritten after findings 1–27. Formulation settled;
  the top priority is now well-posedness (every solve ends at SLOW_PROGRESS,
  and the workarounds manage its consequences), then consolidation
  (defaults, presets, broader benchmarks), then speed and portability.
- 2026-12-07: B&B node readiness (finding 27): node rebuild 1–4 s, node
  solve 5–15 s (Mosek 4 threads, no fallback; 4 threads are 2× faster and
  tighter than 1). Children valid, and infeasible children are pruned by
  their safe bounds. Node bounds carry about 0.1 pt of safe-bound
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
  rounds; each box still comes from a safe bound. `obbt_scope=:auto` picks global below 28k OBBT-model
  rows. Safe-bound gaps 13_4 0.98 → 0.43%, 8_2 0.66 → 0.44%, 2_4 0.36 → 0.29%,
  t1000 0.079 → 0.0003%, in 18–55% of global OBBT time. Repair threshold 2e-4.
  Small feeders stay on global OBBT (tighter there). Next: rank targets
  by sensitivity, reduced-cost tightening from the root solve.
- 2026-12-07: The post-OBBT loss was mostly run-to-run variance: time-limited
  threaded OBBT gives different boxes each run. 3_2 safe-bound gap 0.375 / 0.143 /
  0.139 / 0.142% with dual objective 0.129% every time. Tighter tolerances,
  presolve off and form 1 don't help; LP dual repair does on 13_4 (1.16 →
  0.98%, 3 s). `repair_threshold` (panel `OA_REPAIR=auto`: 5e-4, 60 s): repair
  runs only where the safe bound trails the dual objective. Now every
  feeder except 8_2 improves with OBBT (8_2: 406/12016 OBBT solves, repair LP
  too big). Next: cheaper OBBT for 500+ buses (target selection, reduced-cost
  tightening), a cheaper repair for big models.
- 2026-12-06: OBBT with re-based rows and form 2 (subproblems and final solve):
  OBBT 3–5× faster, completes on all feeders ≤110 buses; monotone there
  (5_6 0.007%, 18_9 0.187%, 13_1 0.84%). On 3_2/13_4/8_2 the dual objective
  improves, but the final solve stops at a relative gap of 3e-5 to 2e-4, and
  the safe bound loses ~0.2 pts (8_2 0.776 vs 0.646 without OBBT). Next:
  recover that safe-bound loss on the final post-OBBT solve (dual repair
  or a polished re-solve); reduced-cost tightening.
- 2026-12-06: `converged_gap=1e-5` (relative primal–dual gap) skips the fallback
  form: identical bounds, fallback skipped on 9/14, panel solve time 282 → 190 s.
  Next: OBBT on re-based rows with form 2; reduced-cost tightening.
- 2026-12-06: Remaining stall: not dense columns (splitting has no effect). With
  re-based rows Mosek form 2 reaches a duality gap of 1e-5 to 1e-6 (benign
  SLOW_PROGRESS) and beats form 1 everywhere, 2–6× faster → panel tries form 2
  first. 13_1's 2.1% is relaxation strength (revised by finding 32: line PSD
  blocks reach 0.018%). Remaining loss is between the safe bound and the dual
  objective (≤0.16 pts); dual repair recovers 13_4 1.18 → 1.04% but can hit 120 s. Next:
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
  boxes still sometimes weaken the safe bound (5_6), so 2b (implicit
  equalities) is confirmed as the next step. On large feeders, a scale floor of
  1 alone fixes the catastrophic box-scale failures (8_2, t500).

- 2026-12-06: Line-cone convergence under nominal scales diagnosed: no strict
  interior in any configuration (probe margin ≈ 0); the binding minors are not
  over linearly dependent coordinates. Next: implicit-equality detection (2b).
  Floor-1 OBBT improves all small feeders, even when cut short.

- 2026-12-06: Threaded OBBT with safe-bound boxes (5× faster). Box-derived moment scales
  explained the "OBBT makes it worse" cases. A1–A2 implemented opt-in
  (`:nominal`, `:clean_equilibrate`): a gain on most feeders, mixed on the hard
  ones. No single scaling dominates yet, so keep a safe-bound portfolio.

- 2026-12-06: Roadmap created. Dual repair: negligible. OBBT with safe bounds:
  threaded, effective, but needs scale floor 1. Duplicate-row merging: no
  effect. Scaling inventory done (table above).
