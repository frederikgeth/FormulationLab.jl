# IVROA and safe bounds: findings log (December 2026)

Dated record of the experiments behind the IVROA defaults, the IVRSDP safe
bounds and the post-solve bracket (findings 1–59). Read the method pages first
(`oa.md`, `certificates.md`). The finding bodies are kept as written, with a few
later cross-references marked in findings 42, 43, 45, 46 and 49 (e.g. "see
finding 48", "under-converged: … finding 51"). They therefore use words the
project no longer uses: read them through the errata below.

## Errata and reading guide (added 2026-12-08)

**Terminology.** The log says "certified", "certificate", "rigorous" and
"verified" where the evidence is weaker. The project now uses three levels:
*numerical* (plain floating point); *rounding-aware* (a-priori rounding error
terms, with named unverified steps); *fully verified* (the whole chain:
rounding, box, network-to-model mapping and a verified upper bound). No result
in this log is fully verified.

- **Conic bounds, findings 7–41.** Every "certified bound", "certified gap",
  "certifies x%", "certification loss" and "certified portfolio" for IVROA or
  IVRSDP means the *safe bound* (`oa_safe_bound` / `oa_model_safe_bound`,
  weak duality with projected multipliers over a box). At the time it was
  numerical: plain floating point, no rounding control, and boxes from the
  bound pipeline that were not verified. Today it is a safe bound with
  a-priori rounding error terms; box provenance and mapping are still not
  verified. "Certified OBBT" (e.g. findings 13, 25) means each
  tightened box comes from a safe bound of the OBBT subproblem, at the same
  level. Every "gap" is against the local Ipopt objective, an unverified
  candidate.
- **Findings 42–46: "certified globally optimal", "rigorous", "certified gap".**
  Corrected by finding 48: the NLP-multiplier bound is a lower bound whose
  rounding is accounted for but with some error terms only estimated (the
  2026-12-08 review: eigensolver and formation errors, dense inverse norm,
  summation term), and not verified (QR-coordinate residual, assembly
  cancellation, box),
  compared with an unverified candidate, and the `:exact_circuit` reduction
  is not bit-exact. Findings 52–53 later add an upper bound verified relative
  to the stored JuMP model, which brackets the optimum; the lower bound keeps
  that evidence level.
- **Finding 44:** the title "Sparse NLP-multiplier certificate" and the
  "certified gap %" table read as "rounding-aware lower bound vs unverified
  candidate, gap %" (finding 48).
- **Finding 47:** the candidate contribution "a rounding-safe certified lower
  bound with verified margins" is not supported: by finding 48 the margins are
  rounding-aware, not verified (finding 48 names findings 42–46; it applies
  to 47 as well). The other candidate contributions stand as stated, pending a
  literature review.
- **Finding 50:** "pair cuts add nothing" is withdrawn. Finding 51 shows the
  3.04% starting point was under-converged (true diagonal optimum 1.03%), so
  the effect of pair cuts is unresolved.
- **Finding 52:** the heading's "rigorous objective bound" means an objective
  bound verified relative to the stored JuMP model (a-priori IEEE error
  bounds; mapping and implementation not verified), as its own "Evidence
  level" bullet says. Its last bullet's "certificate of global optimality" is
  a bracket from a verified-relative upper bound and a rounding-aware lower
  bound, not a certificate.
- **Finding 55:** "verified LB" (`verified_lower_bound`, now
  `augmented_lagrangian_lower_bound`) is rounding-aware, but its box comes
  from IVROA's bound pipeline (not verified); it is not fully verified.
- **Function names used in the log** were renamed on 2026-12-08:
  `certified_portfolio` → `safe_bound_portfolio`, `nlp_global_certificate` →
  `nlp_multiplier_lower_bound`, `certify_global_optimality` →
  `reduced_multiplier_lower_bound`, `verified_lower_bound` →
  `augmented_lagrangian_lower_bound` (bracket lower method `:verified` →
  `:augmented_lagrangian`).
- **Findings 37 vs 39/41:** "IVRSDP is tighter than IVROA on every case"
  (finding 37) compares solver dual objectives. With safe bounds, IVROA is
  tighter on 13_4 in every scenario and on 8_2 base (findings 39, 41).
  IVRSDP wins 45 of 54 comparisons in finding 39 and 46 of 54 in finding 41
  (the later count).

**Stale settings.**

- Findings 1–29 used ENWL data with unlimited DER reactive power. EN 50549-1
  limits (pf 0.9, `BENCH_Q_PF=0.9`) apply from finding 30 on; finding 30's
  table shows both.
- Panels before finding 40 used Ipopt's default tolerances, so their upper
  bounds are optimistic by up to about 1e-5 relative; the small negative
  safe-bound gaps of finding 39 came from this (finding 40).
- Findings 44–46 also report unreduced ENWL originals (309–7023 buses). Those
  files carry data artefacts and are no longer benchmarked; benchmarks use the
  reduced feeders only.
- Configuration names refer to `examples/oa/oa_configs.jl`. The OAOptions
  defaults changed on 2026-12-07 (commit acba080); the file now pins each
  name's knobs to their values at the time (see its header).

**Removed code.** The log mentions options that were later removed
(`homogenize`, `merge_duplicate_rows`, `small_scale_ratio`, `rlt_presolve`,
`cone_slacks` of `oa_implicit_equalities` (finding 19), and the
interior / facial-reduction diagnostics `oa_interior_probe` and
`oa_implicit_equalities`)
and scripts that were removed or consolidated into
`examples/oa/global_bracket.jl`: `nlp_lagrangian_certificate.jl` (finding 42),
`nlp_safe_certificate.jl` (findings 43–44), `reduced_certificate.jl` (finding
45), `verified_upper_bound.jl` (the script; the function remains), and
`facial_probe.jl`, `compare_row_merging.jl`, `obbt_probe.jl`. Their code, and
the panel result files cited by name (`oa_panel_*`, `sdp_panel_*`), are in the
history of branch `local-oa-relaxation` (frederikgeth/FormulationLab.jl#17),
not in the repository.

## Log

Measured on small ENWL feeders (5–140 buses, minimum source import, DER at
zero cost) and the four-wire `linivr_case` fixtures, against the local
`IVRNLP` optimum. The panel result files are in the history of branch
`local-oa-relaxation` (see above).

1. **Device-local relaxation on an exact linear network does not work on its
   own.** With the circuit exact in ``x`` and only device products lifted,
   gaps were 800–4000%. The lifted device powers are not tied to the network.
   Energy conservation (Tellegen) does not hold in moment space, so DER
   power can be "produced" in ``X`` without the matching currents in ``x``.
2. **Network consistency is the core.** `:network_rlt` plus pairwise minors
   brings the gap to 0.1–1%, comparable to `IVRSOC`. Multiplying Ohm rows by
   *voltages* matters: with currents only, ``W`` is not carried from bus
   to bus and gaps stay at 1–10%.
3. **Local families matter where ``x``–``X`` coupling is weak.** On ENWL they
   add little once the core is present. On the four-wire fixtures (neutral
   voltage limit binding) they take the gap from about 535% to 10–20%.
4. **Interior-point solvers struggle on the lifted model (Slater).** Redundant
   coordinates make minors tight on whole faces: pinned variables, and
   currents equal up to scale through two-term KCL rows. RLT products of linear
   equalities are also dependent (lifted Tellegen identities). Mosek and
   Clarabel then report SLOW_PROGRESS or ALMOST_OPTIMAL with accurate
   objectives. Presolve (pinning, two-term aliasing) helps in part. Deeper
   elimination removes the redundancy but worsens conditioning. Adding
   monomial McCormick on near-degenerate boxes makes Mosek return
   `PRIM_ILLPOSED_CER`, a certificate that the primal problem is ill-posed.
   This is the main open problem for reliability.
5. **Panel (9 ENWL feeders, 5–140 buses, `oa_panel_enwl_2026-12-05.md`).**
   The exact optimum lies in every configuration on every case.
   `core+local/mosek` solves in 0.03–1.7 s. IVRSOC solved cleanly on five
   feeders. Against those: 0.05% vs 0.00%, 0.14% vs 0.003%, 0.79% vs 0.75%, an
   invalid near-optimal value (−2.4%) vs 0.70%, and 8.4% vs 2.2%. On the four
   where IVRSOC stops ALMOST_OPTIMAL, `core+local` reports 0.32%, 3.6%, −1.4%
   (invalid) and 1.15%. Lifting only and local-only give 800–16000%. Mosek ends nearly every run SLOW_PROGRESS,
   and on 3 feeders the reported dual objective exceeds the local optimum (negative
   "gap"). Near-optimal dual objectives are therefore **not** safe bounds yet.
   Clarabel reports NUMERICAL_ERROR on the larger feeders. Monomial McCormick
   makes Mosek report INFEASIBLE although the exact point is contained, i.e. a
   numerical misclassification of an ill-posed problem.
6. **Ipopt and cones.** The plain quadratic cone rows stall. ε-smoothed rows
   converge only for ε ≈ 1e-2. That costs bound strength (12–377% on the
   panel) and takes 1–100 s, so Ipopt is not competitive here.

7. **Reliability follow-up: certified bounds and the stiff-ground root cause.**
   - `oa_interior_probe` shifts every (normalized) cone by a margin and
     maximizes it. On ENWL the margin is ≈ 0, i.e. no strictly feasible point.
   - The binding minors all involve a source-bus neutral grounded through an
     admittance of ~3.7e11. Its voltage is I/Y ≈ 1e-11 per unit: not
     determined by the rows, but FBBT and a loose determinacy test treated it as
     zero.
   - With the 3.7e11 coupling, a 1e-11 error moved the bound by 4000 W.
     Mosek even reported **OPTIMAL** at an objective 240% above a feasible
     point. No solver status, OPTIMAL included, is trustworthy on such a
     model.
   - `oa_safe_bound` therefore computes a certified bound by weak duality.
     The solver's multipliers are projected onto the dual cones, and the
     Lagrangian is minimized over finite boxes (x from the bound store,
     moments from factor intervals). It is valid for any status.
   - After the fixes (strict determinacy test, snapping, ground scaling,
     moment and cone scaling), certified bounds never exceeded the local
     optimum on the tested cases. The 5-bus feeder is OPTIMAL with a certified
     gap of 1e-5%.
   - **Certified panel** (`oa_panel_enwl_safe_2026-12-05.md`): `net+minor/mosek`
     (network RLT plus real pairwise minors) is the most reliable configuration.
     Certified gaps are 0.09, 0.73, 0.31, 0.32 and 2.5% on five feeders and 8.3,
     16 and 22% on the three hardest; IVRSOC reaches 2.2% on one of those and
     stops ALMOST_OPTIMAL on the others. Complex minors and the local families
     looked better on raw objectives, but they degrade conditioning. Their
     duals are poor and their certified bounds weak (often 100–3000%), so
     several earlier "good" raw numbers were invalid. Without `:propagate`
     the certified bound is −∞ (unboxed variables). The default family set is
     then `[:network_rlt, :minor]` (superseded by item 8).

8. **Solve form and portfolio.** Mosek dualizes this model by default and
   then often stalls. Solving it in primal form (`MSK_IPAR_INTPNT_SOLVE_FORM=1`)
   usually reaches OPTIMAL, and the certified bound then matches the solver's
   value: 16.7% → 5.3% and 21.7% → 1.4% on two hard feeders. Neither form wins
   everywhere, so `solve_ivr_oa_opf(...; fallback_solver_options=...)`
   re-solves after a non-OPTIMAL attempt and keeps the larger certified bound,
   which is still certified. With primal form the rotated-frame RLT
   family pays off: `[:network_rlt, :minor, :rlt]` (now the default) gives
   certified gaps of 0.016, 0.16, 0.32, 0.38, 0.27, 8.2, 3.7, 0.91 and 1.1% on the
   9 ENWL feeders (`oa_panel_enwl_primal_2026-12-05.md`). That beats IVRSOC
   on the 36- and 45-bus feeders (0.32 vs 0.75%, 0.38 vs 0.70%) and trails it
   on `network_13_Feeder_1` (8.2 vs 2.2%), the main remaining strength gap.

9. **Scaling** (`oa_panel_large_2026-12-05.md`, Mosek primal form with dual-form
   fallback, one thread). IVRSOC exceeded its construction budget on all of these
   cases in the September panel. The default configuration gives certified gaps of:
   - 2.7% at 178 buses (0.4 s build, 6.7 s solve);
   - 0.86% at 241 buses (0.5 + 16 s);
   - 0.29% and 0.35% on the 907-bus LV test case snapshots (1 + 10 s).

   At 538 buses both forms stall, giving a 21.6% certified gap; `net+minor`
   solves OPTIMAL there at 8.0% (68 s). The local families did not scale
   (112% to thousands of percent).

10. **Line-terminal cones and a certified portfolio.** Adding `:power_cone` on
    every line end (`power_channels` including `:line_from`, `:line_to`, as in
    IVRSOC's physical projections) closes most of the remaining strength gap.
    Certified results: `network_13_Feeder_1` 8.2% → 2.6% (IVRSOC 2.2%),
    `network_18_Feeder_9` 3.7% → 1.3%, 178 buses 2.7% → 1.4%, 241 buses
    0.86% → 0.57%. It costs 2–10× the solve time and does not dominate: on two
    cases its duals are poor. Every configuration relaxes the same problem, so
    the best certified bound over configurations is certified (the summarizer's
    "portfolio" table). The portfolio of the default and line-cone configurations
    (`oa_panel_*_portfolio_2026-12-05.md`) certifies:
    - 0.00002–0.64% on 7 of 9 small ENWL feeders, 2.6% and 1.3% on the other two;
    - 1.4%, 0.57%, 0.29% and 0.19% on the 178-, 241- and 907-bus cases.

    For comparison, IVRSOC reaches 0.003% and 2.2% where we have 0.037% and
    2.6%, 0.75% and 0.70% where we have 0.088% and 0.26%, and no clean bound
    on the other five.

    The 538-bus feeder needs more solver time: the line-cone configuration with
    8 threads and a 900 s limit certifies 1.8% in 137 s (single-threaded with a
    120 s limit: 11%). The default configuration stalls there.

11. **Exact grounds and the cone paradox** (after the literature review).
    ENWL feeders earth the source neutral through a shunt of B = −1e10 S.
    `oa_exact_grounds(net)` replaces such shunts with perfect grounds, so the
    coordinate and its KCL row disappear. It is a preprocessing step, so the
    exact reference and the relaxation see the same network. It speeds up
    and slightly tightens the line-cone runs (e.g. 0.55% → 0.25% certified,
    54 s → 13 s on `network_19_Feeder_4`).

    It does **not** explain why adding cones can lower the reported bound.
    In those runs Mosek returns OPTIMAL points that violate hundreds of lifted
    RLT equalities by O(1). These are duplicated (anti-parallel) rows that
    Mosek's presolve mishandles. Removing dependent rows by QR made things
    worse (it also drops nearly-but-not-exactly dependent rows: 1554% on one
    feeder), so it stays off. The x–X coupling rows of `:power_cone` are now
    optional (`power_cone_xlink`, default off). They add real strength with line
    cones (2.5% vs 4.1% on `network_13_Feeder_1`) and are kept in that
    configuration. The certified bound remains the safeguard: these OPTIMAL
    results are weak but still valid bounds.

    Panels with exact grounds (`oa_panel_*_exactground_2026-12-05.md`, one thread,
    120 s): the portfolio certifies 0.00002–0.6% on 8 of 9 small feeders (2.5% on
    `network_13_Feeder_1`), plus:
    - 1.3% at 178 buses, 0.59% at 241, 0.29% and 0.19% at 907;
    - 4.7% at 538 buses, single-threaded (was 11–22%).

    `network_19_Feeder_4` improved from 0.91% to 0.19%. Two small feeders lost a
    little: 0.088% → 0.17% and 0.26% → 0.34%. IVRSOC also changes with exact
    grounds: it now solves the 140-bus feeder cleanly at 0.29% (ours 0.60%),
    and stays weaker at 36 and 45 buses (0.89% and 0.72% vs our 0.17% and
    0.34%).

12. **Dual repair: certification is no longer the bottleneck.**
    `oa_safe_bound(build; repair_optimizer)` keeps the projected conic
    multipliers fixed and re-optimizes the linear multipliers by an LP over the
    same rows and box. The solver's multipliers are feasible for that LP, so the
    repaired bound is never worse, and the LP's duals are evaluated like any
    others, so LP accuracy affects only strength. On the small ENWL panel with
    exact grounds (`oa_panel_enwl_repair_2026-12-06.md`) it gained at most 0.05
    points (0.165% → 0.120% on `network_5_Feeder_6`, 0.047% → 0.026% on
    `network_9_Feeder_4`, nothing on the four largest feeders), and its LP often took longer than the conic solve
    (up to 120 s at 96–140 buses). It is opt-in (`OA_REPAIR=1` in the panel).

    The reason: with exact grounds and Mosek's primal form, the certified bound
    is already within 0.03 points of Mosek's own dual objective on the hard cases.
    The remaining gaps (2.5% on `network_13_Feeder_1`, 1.3% on
    `network_18_Feeder_9`) are relaxation strength and solver convergence
    (SLOW_PROGRESS), not certification loss.

13. **Certified OBBT** (`oa_obbt_2026-12-06.md`). Every OBBT bound is now the
    safe bound of its subproblem (posed as a minimization), so tightening is
    certified for any solver status. Feasibility OBBT of voltage coordinates on
    the cheap `[:network_rlt, :minor]` relaxation (`obbt_families`), then the
    line-cone model: 2.52% → 1.33% on `network_13_Feeder_1` and 1.29% → 0.60%
    on `network_18_Feeder_9`, with the exact optimum still contained. It is
    slow (900 subproblems, 40 min single-threaded at 77 buses).

    The objective cutoff did not work with Mosek: with it, subproblems stall
    and their certified values are useless (0 of 604 bounds improved). The
    certificate itself is not the problem. With the cutoff moved into the
    objective as a Lagrangian term, certificates are tight to 1e-6, and show
    the cutoff adds little here. The apparently tighter constrained values came
    from infeasible points.

    Mosek remains the weak link: for the same model, "OPTIMAL" objectives move
    by 2.5 points with presolve settings, and tighter boxes can give a lower
    OPTIMAL objective (default configuration: 7.6% → 9.3%) while the point
    violates hundreds of rows. Certified bounds stay valid but are noisy.

14. **Duplicate rows are not the cause; Mosek's error is bounded.**
    The largest violations in Mosek's "OPTIMAL" points are exactly opposite
    pairs of network RLT equalities with noise coefficients (1e-9). Merging
    exactly proportional rows (`merge_duplicate_rows`, scaled by the largest
    coefficient) removes 1000–2300 rows per feeder and keeps containment. But
    about 500 rows stay violated, and the certified gaps do not improve:
    7.6 → 7.5% and 2.5 → 3.0% on `network_13_Feeder_1`, 3.3 → 3.7% and
    1.3 → 1.6% on `network_18_Feeder_9`. It is off by default.

    Mosek's dual form (`MSK_IPAR_INTPNT_SOLVE_FORM=2`) returns primal points
    that satisfy every row to 1e-6. Their objective is an upper limit on the
    relaxation optimum, and the certified bound is a lower limit. So the true
    relaxation gap of the line-cone configuration lies in [2.35%, 2.52%] on
    `network_13_Feeder_1` and [1.21%, 1.29%] on `network_18_Feeder_9`
    (default configuration: [6.5%, 7.6%] and [1.3%, 3.3%]). With line cones,
    solver error costs at most 0.2 points; the rest is relaxation strength.

15. **Threaded OBBT and box-derived scaling.** OBBT subproblems run on
    `obbt_threads` worker threads, each with its own model, widest boxes first.
    The result does not depend on the thread count. `network_13_Feeder_1` with
    8 threads: all 912 subproblems in 7.4 min (serial: 900 in 40 min), certified
    1.28%. A panel run then showed that OBBT cut short by the time limit can
    make the certified bound much *worse* (`network_19_Feeder_4`: 0.19% →
    9.97%). The cause was moment scaling from the current boxes
    (`s = clamp(max|bound|, 1e-4, 100)`): coordinates such as neutral voltages
    got scales around 0.01, and the lifted rows reached coefficient ratios of
    1e10. Without scaling, or with a floor of 1 (`moment_scale_floor`), the
    same OBBT boxes certify 0.08–0.14%.

16. **Physics-based scaling (roadmap A1–A2,
    `oa_panel_enwl_nominal_2026-12-06.md`).**
    - `moment_scaling=:nominal` takes scales from the declared-stage
      magnitudes (`OABounds.nominal`, per-unit ratings, never tightened),
      clamped to [1, 100].
    - `row_conditioning=:clean_equilibrate` moves terms below 1e-9 of the
      row's largest coefficient into its bounds using their boxes (a valid
      relaxation), then scales each row by a power of two.

    With nominal scales there is almost nothing left to clean (0–9 terms), so
    the 1e10 spread was created by box scaling, not by the network. The best
    certified gap improves on 7 of 9 small feeders: 0.19 → 0.086% at 110
    buses, 0.34 → 0.20% at 45, 0.04 → 0% at 24, and 7.6 → 6.9% for the
    default configuration on `network_13_Feeder_1`. It is worse with line
    cones on the two hard feeders: 2.52 → 3.32% and 1.29 → 1.54%. There,
    Mosek converges worse, although its points are much closer to feasible.
    Both are certified, so they are portfolio members; defaults are unchanged.

17. **Why scaling changes results: no strict interior.** With line cones,
    Mosek stalls (SLOW_PROGRESS) at a fixed iteration (65 with box scales, 80
    with nominal) whatever the iteration limit or tolerances, so different
    scalings only change where it stalls. `oa_interior_probe` gives a cone
    margin of about 0 (−1e-6 to −3e-4) in every configuration and scaling on
    `network_13_Feeder_1` and `network_19_Feeder_4`, with 600–1000 minors
    binding. The no-interior certificate rests on a few minors over coordinates
    with wide boxes that are *not* linearly dependent on the circuit equations
    (23 of 639 binding minors are; tested by random projection onto the
    equality nullspace). The likely cause is implicit equalities among the
    linear inequality rows (McCormick, RLT), which pin moments and put every
    feasible point on a face. Detecting them (an LP maximising a common slack,
    i.e. cheap facial reduction) is the next reliability step.

    The floor-1 OBBT configuration improves every small feeder, even when
    OBBT is cut short at 600 s: 13_1 2.52 → 1.69%, 18_9 1.29 → 0.76%,
    3_2 0.60 → 0.46%, 22_4 0.113 → 0.025%, 19_4 0.19 → 0.073%
    (`oa_panel_enwl_obbt_2026-12-06.md`).

    On the large feeders (`oa_panel_large_obbt_2026-12-06.md`) a scale floor
    of 1 alone removes the two failures of box-derived scales:
    `Network_8_Feeder_2` 4.69 → 0.86% and `lvtestcase_t500` 3929 → 0.33%.
    It is worse on `lvtestcase_t1000` (0.19 → 0.68%). OBBT is cut short at
    600 s, after 2–12% of the solves, and its gain is small: t500 0.33 → 0.12%,
    13_4 1.04 → 0.99%; `network_2_Feeder_4` gets worse (0.588 → 0.669%). A
    tighter box should never weaken a relaxation, so this is solver noise from
    the missing interior. The portfolio is ≤1% on every large feeder.

18. **OBBT with nominal scales** (`default+linecone/obbt-v/nominal/mosek`,
    `oa_panel_{enwl,large}_obbt_nominal_2026-12-06.md`). Certified gaps (%):

    | Feeder | floor 1 | floor 1 + OBBT | nominal | nominal + OBBT |
    |---|---|---|---|---|
    | 5_6 | 0.195 | **0.101** | 0.124 | 0.194 |
    | 18_6 | 0.171 | 0.126 | 0.200 | **0.109** |
    | 22_4 | 0.109 | 0.025 | 0.107 | **0.019** |
    | 13_1 | 2.884 | **1.691** | 3.321 | 1.841 |
    | 18_9 | 1.609 | 0.759 | 1.540 | **0.747** |
    | 19_4 | 0.081 | 0.073 | 0.086 | **0.054** |
    | 3_2 | 0.688 | 0.457 | 0.562 | **0.376** |
    | 13_4 | 1.045 | **0.990** | 1.055 | 1.020 |
    | 2_4 | **0.588** | 0.669 | 0.606 | 0.603 |
    | 8_2 | 0.858 | 0.822 | **0.807** | 0.845 |
    | t500 | 0.328 | 0.121 | 0.640 | **0.071** |
    | t1000 | 0.682 | 0.454 | 0.489 | **0.141** |

    Nominal + OBBT is best on 8 of 14 feeders (two trivial ones are 0 in every
    configuration) and recovers t1000 (0.141%, against 0.193% for box-scaled
    line cones). Containment holds everywhere. Neither scaling dominates, and
    monotonicity still fails: on 5_6, OBBT completes all 792 solves, yet the
    certified gap rises from 0.124% to 0.194%. Scaling cannot fix this. The
    cause is the missing strict interior (finding 17).

19. **The missing interior comes from short lines (roadmap 2b).**
    `oa_implicit_equalities` gives every inequality side (and, with
    `cone_slacks=true`, every cone) its own slack and maximises the sum over
    rounds. Sides that can never move by more than `tol` are reported with the
    family that added them. On `network_13_Feeder_1`:
    - **Linear rows: no implicit equalities.** With network RLT plus minors,
      every linear row can be strict at once. With McCormick (`:rlt`) the
      slack LP itself becomes numerically infeasible: a very thin polyhedron,
      not exact equalities.
    - **Cones: 364 minors are always tight** (633 cones with line cones). All
      are minors of two voltage coordinates at the ends of a line whose box
      drop bound is a median 5·10⁻⁴ of the voltage magnitude. Such a minor
      is within O(δ²) of singular at every feasible point.
    - Writing it as (X_aa − 2X_ab + X_bb)/δ² cancels catastrophically at
      solver accuracy, and the detector still flags the cones.

    `minor_basis=:drop` writes the minor of such a pair on `(a, d)`, with
    `d = (a − b)/δ` expressed through the circuit row's other terms (the
    line's Z·I). At an exact point both minors are rank-one identities, so
    containment is unchanged, and no new lifted products appear. On 13_1, with
    network RLT plus minors: always-tight cones 364 → 0, interior margin
    −1.2·10⁻⁴ → +2.1·10⁻⁵, certified gap 11.5 → 7.8%. With line cones: 633 → 196
    (the rest: neutral coordinates of magnitude ~5·10⁻³ and narrow boxes), and
    the margin becomes positive.

    Small ENWL panel (`oa_panel_enwl_drop_2026-12-06.md`), certified %, line
    cones:

    | Feeder | floor 1 | floor 1 + drop | nominal | nominal + drop |
    |---|---|---|---|---|
    | 5_6 | 0.195 | 0.232 | 0.124 | **0.031** |
    | 18_6 | 0.171 | 0.039 | 0.200 | **0.036** |
    | 22_4 | 0.109 | **0.081** | 0.107 | 0.082 |
    | 13_1 | 2.884 | 2.888 | 3.321 | **2.399** |
    | 18_9 | 1.609 | **1.132** | 1.540 | 1.165 |
    | 19_4 | 0.081 | **0.068** | 0.086 | 0.095 |
    | 3_2 | 0.688 | 0.373 | 0.562 | **0.357** |

    Without OBBT and at similar solve times, nominal + drop beats every earlier
    configuration without OBBT on most feeders. It beats the 600 s OBBT results
    on 5_6, 18_6 and 3_2. With box-derived moment scales, drop minors can fail
    badly (`default/drop` on 5_6: 13.5%; `net+minor/drop` on 18_6: 632%): the
    1/δ coefficients need scales that do not shrink with the boxes. Use drop
    minors with `moment_scaling=:nominal` or a scale floor of 1.

    Large feeders (`oa_panel_large_drop_2026-12-06.md`), certified %, line
    cones, 12–135 s per solve, containment intact:

    | Feeder | floor 1 | floor 1 + drop | nominal | nominal + drop | best 600 s OBBT |
    |---|---|---|---|---|---|
    | 13_4 | 1.045 | **1.041** | 1.055 | 1.094 | 0.990 |
    | 2_4 | 0.588 | 0.506 | 0.606 | **0.500** | 0.603 |
    | 8_2 | 0.858 | **0.590** | 0.807 | 0.662 | 0.822 |
    | t500 | 0.328 | 0.071 | 0.640 | **0.059** | 0.071 |
    | t1000 | 0.682 | 0.225 | 0.489 | **0.172** | 0.141 |

    Drop minors in seconds now match or beat 10 minutes of OBBT on most large
    feeders.

20. **OBBT on top of drop minors** (`default+linecone/obbt-v/nominal/drop/mosek`,
    voltage targets, 600 s, 12 threads; `oa_panel_{enwl,large}_obbt_drop_2026-12-06.md`).
    Certified %, containment intact everywhere, no failed OBBT solves:

    | Feeder | nominal + drop | + OBBT | earlier nominal + OBBT (no drop) | OBBT solves done |
    |---|---|---|---|---|
    | 5_6 | **0.031** | 0.108 | 0.194 | 792/792 |
    | 18_6 | **0.036** | 0.075 | 0.109 | 936/936 |
    | 22_4 | 0.082 | **0.018** | 0.019 | 1188/1188 |
    | 13_1 | 2.399 | **0.849** | 1.841 | 1616/1616 |
    | 18_9 | 1.165 | **0.403** | 0.747 | 1220/2072 |
    | 19_4 | 0.095 | 0.156 | **0.054** | 1944/2264 |
    | 3_2 | 0.357 | **0.176** | 0.376 | 1106/3020 |
    | 13_4 | 1.094 | 1.282 | **1.020** | 859/3572 |
    | 2_4 | 0.500 | **0.482** | 0.603 | 346/5344 |
    | 8_2 | 0.662 | **0.597** | 0.845 | 111/12016 |
    | t500 | 0.059 | **0.007** | 0.071 | 441/4332 |
    | t1000 | 0.172 | **0.081** | 0.141 | 397/4332 |

    The hard feeders gain the most: 13_1 falls to 0.85% (from 1.69%, the
    previous best over all configurations), and 18_9 to 0.40%. Every
    feeder in the panel is now at or below 1.3%, and all but 13_4 are below 1%.

    OBBT still sometimes makes the certified bound worse (5_6, 18_6, 19_4,
    13_4). Two causes:
    - **Solver accuracy.** Every solve ends at SLOW_PROGRESS, and the certified
      bound tracks the dual objective to within 0.001 pts, so the loss sits in
      the dual Mosek returns, not in the certification.
    - **The relaxation itself changes with the boxes.** `_oa_short_drops` picks
      short-line pairs from the box magnitudes, and after OBBT it keeps 5–15%
      fewer drop minors on 5_6 (269 → 227), 18_6 and 19_4. So the tightened
      model is not a subset of the untightened one.

    On 13_4 the drop set is unchanged, so only the first cause applies there.

    **Decoupled selection.** `OABounds.selection` now snapshots the boxes before
    OBBT. Drop pairs, with their δ and circuit row, come from that snapshot,
    plus any pairs that become short only after tightening. OBBT therefore adds
    to the relaxation and never removes from it. Rerun
    (`oa_panel_regress_obbt_dropsel_2026-12-06.md`), certified %, containment
    intact:

    | Feeder | no OBBT | OBBT, old selection | OBBT, decoupled |
    |---|---|---|---|
    | 5_6 | **0.031** | 0.108 | 0.078 |
    | 18_6 | 0.036 | 0.075 | **0.025** |
    | 19_4 | 0.095 | 0.156 | **0.029** |
    | 13_4 | 1.094 | 1.282 | **1.021** |
    | 13_1 | 2.399 | **0.849** | 0.909 (ITERATION_LIMIT) |

    18_6, 19_4 and 13_4 now improve with OBBT. 5_6 is still worse than without
    OBBT. Its model contains every row of the run without OBBT, so the
    remaining loss is the SLOW_PROGRESS dual: interior-point accuracy, not
    the relaxation. On 13_1 the solver hit its iteration limit and gave up
    0.06 pts. Keep the runs with and without OBBT as a portfolio until the
    solver reliably reaches OPTIMAL.

21. **Where SLOW_PROGRESS comes from: near-dependent network RLT rows.**
    - **Probe.** With nominal scales and drop minors, 5_6 has no always-tight
      cones. On 13_1 no cone is exactly tight at an absolute tolerance of 1e-9;
      about 110 have tiny relative slack, mostly on neutral coordinates.
    - **Neutral scaling is a negative result.** Giving neutral coordinates
      their own moment scale (`small_scale_ratio`, opt-in) made the certified
      gap worse on most small feeders and left the status at SLOW_PROGRESS.
    - **Spread across Mosek settings.** For the same model, the certified gap
      ranges over 0.03–5.9% on 5_6 and 2.4–9.1% on 13_1 (solve form, presolve,
      threads). Form 1's loss is in the *dual objective*, not the
      certification: its primal violates rows by about 3e-6 and gains 5.5% in
      objective.
    - **Cause.** The large multipliers (up to about 3.5e4) sit on groups of
      four network RLT rows: circuit row g₁ times the other row's end
      coordinates, and g₂ times g₁'s. Their leading voltage–voltage moments
      cancel exactly, and only the Z·I coefficients (about 1e-3) keep them
      independent. This occurs on every line, for neutral conductors, and
      next to fixed ends (source, grounded neutral), regardless of line
      length.
    - **Fix: `rlt_basis=:combine` (opt-in).** Each group's cancelled
      combination replaces one of its rows. This is an elementary row
      operation, so the row space and the relaxation are unchanged and the
      row count is the same. The group order is deterministic, so the model
      is reproducible. The largest multiplier falls to about 660. The
      spread across settings shrinks to 0.03–0.17% (5_6) and 2.12–2.6%
      (13_1).

    Panel, best of forms 1 and 2, certified % (`oa_panel_{enwl,large}_rltcomb_2026-12-06.md`):

    | Feeder | nominal + drop | + `rlt_basis=:combine` |
    |---|---|---|
    | 5_6 | 0.031 | 0.031 |
    | 18_6 | 0.036 | 0.037 |
    | 22_4 | 0.082 | 0.081 |
    | 13_1 | 2.399 | **2.123** |
    | 18_9 | 1.165 | 1.180 |
    | 19_4 | 0.095 | **0.045** |
    | 3_2 | 0.357 | 0.375 |
    | 13_4 | 1.094 | 1.183 |
    | 2_4 | 0.500 | 0.508 |
    | 8_2 | 0.662 | 0.646 |
    | t500 / t1000 | 0.059 / 0.172 | unchanged (no groups) |

    Taking the best of forms 1 and 2 already hid form 1's failures, so the
    portfolio gains only on 13_1 and 19_4, and loses up to 0.09 pts on 13_4.
    The gain is reliability: one solve, in either form, is now close to the
    best. Every solve still ends at SLOW_PROGRESS, so near-dependent rows are
    one cause of the stall but not the only one. Containment is intact
    everywhere.

22. **After re-basing, the rest of the "stall" is benign; certification loss
    remains.**
    - **Dense columns ruled out.** Splitting the 514 columns in more than 40
      rows (hub-bus diagonal moments, up to 323 rows) into 1748 copies changes
      neither status nor objective.
    - **Form 2 is accurate.** With `rlt_basis=:combine`, Mosek's dual form
      (form 2) stops at a relative duality gap of 6e-7 (5_6) and 1e-5 (13_1):
      SLOW_PROGRESS only means feasibility did not reach 1e-8. 13_1's ≈2.1% is
      therefore relaxation strength, not solver error.
    - **Form 1 stalls.** It sticks at a gap of about 1e-3. On the panel, form
      2 is better on every feeder and 2–6× faster, so the panel runner now
      tries form 2 first (`OA_MOSEK_FORM`, form 1 as fallback). Before
      re-basing it was the other way round.
    - **Certification loss.** What remains is the difference between the
      certified bound and the dual objective: up to 0.16 pts on 13_4 and 0.1
      pts on 8_2. LP dual repair (`OA_REPAIR=1`) on form-2 duals recovers
      13_4 (1.183 → 1.035%) and t500 (0.059 → 0.041%), and gains ≤0.02 pts
      elsewhere. Its LP hits the 120 s limit on 18_6, 19_4, 2_4 and 8_2, so
      it stays opt-in. Run it when the certified bound and the dual objective
      differ by more than a few hundredths of a point.

    Certified %, `oa_panel_{enwl,large}_rltcomb_f2rep_2026-12-06.md`: 5_6
    0.031, 18_6 0.034, 22_4 0.080, 13_1 2.112, 18_9 1.180, 19_4 0.044, 3_2
    0.364, 13_4 1.035, 2_4 0.508, 8_2 0.646, t500 0.041, t1000 0.164.
    Containment intact. Because SLOW_PROGRESS is never "optimal", the fallback
    form still runs every time.

    **Convergence rule.** `solve_ivr_oa_opf` now treats an attempt as
    converged when it is OPTIMAL or its primal and dual objectives agree to
    `converged_gap=1e-5` (relative). Only an unconverged attempt triggers the
    fallback. On the panel (`oa_panel_{enwl,large}_rltcomb_conv_2026-12-06.md`)
    every certified bound is identical, and the fallback is skipped on 9 of 14
    feeders. Total solve time falls from 282 s to 190 s (2_4: 59 → 6 s; 3_2:
    21 → 3 s). The other 5 feeders stop at a gap of 1e-5 to 4e-5, and their
    form-1 fallback (gap of 3e-4 to 2e-3) never wins.

23. **OBBT on re-based rows with form 2: 3–5× faster OBBT; monotone on the
    small feeders; certification loss on three large ones.** Config
    `default+linecone/obbt-v/nominal/drop/rltcomb/mosek`: drop minors chosen
    on the pre-OBBT boxes, `rlt_basis=:combine`, and form 2 for both the OBBT
    subproblems and the final solve. Certified %, against the same model
    without OBBT (`rltcomb_conv`) and the earlier OBBT run (form 1, plain
    rows, decoupled selection where it was rerun):

    | Feeder | no OBBT | old OBBT | new OBBT | OBBT s old → new | solves done |
    |---|---|---|---|---|---|
    | 5_6 | 0.031 | 0.078 | **0.007** | 118 → 37 | all |
    | 18_6 | 0.037 | 0.025 | **0.016** | 138 → 38 | all |
    | 22_4 | 0.081 | 0.018 | 0.019 | 285 → 82 | all |
    | 13_1 | 2.123 | 0.909 | **0.840** | 579 → 118 | all |
    | 18_9 | 1.180 | 0.403 | **0.187** | 604* → 218 | 1220 → 2071 of 2072 |
    | 19_4 | 0.045 | 0.029 | **0.025** | 604* → 257 | 1736 → all 2264 |
    | 3_2 | 0.375 | 0.176 | 0.375 | 605* → 602* | 1106 → 2813 of 3020 |
    | 13_4 | 1.183 | 1.021 | 1.167 | 612* → 604* | 675 → 1229 of 3572 |
    | 2_4 | 0.508 | 0.482 | **0.365** | 617* → 604* | 346 → 1871 of 5344 |
    | 8_2 | 0.646 | 0.597 | 0.776 | 649* → 613* | 111 → 415 of 12016 |
    | t500 | 0.059 | 0.007 | 0.008 | 614* → 602* | 441 → 2239 of 4332 |
    | t1000 | 0.172 | 0.081 | **0.079** | 616* → 603* | 397 → 2082 of 4332 |

    `*` = 600 s OBBT limit reached. Files:
    `oa_panel_{enwl,large}_obbt_rltcomb_2026-12-06.md`.

    - **Faster OBBT.** Each subproblem converges in form 2 within the
      `converged_gap` rule, so OBBT finishes on every feeder up to 110 buses
      (it used to time out on 18_9 and 19_4) and does 2–5× more solves in
      600 s on the large ones.
    - **Monotone on the small feeders.** OBBT now improves on the bound
      without OBBT on every feeder up to 110 buses, including 5_6 (0.031 →
      0.007), the case where tighter boxes used to give a worse bound. 18_9
      halves (0.403 → 0.187).
    - **Certification loss on 3_2, 13_4 and 8_2.** Here the relaxation itself
      is tighter after OBBT. The dual objective gives 0.152 vs 0.345 (3_2),
      0.966 vs 1.020 (13_4) and 0.545 vs 0.549 (8_2). But the final solve
      stops at a relative gap of 3e-5 to 2.4e-4, against about 1e-5 without
      OBBT. The certified bound then loses 0.2 pts (3_2: 0.152 → 0.375; 8_2:
      0.545 → 0.776; 13_4: 0.966 → 1.167). The form-1 fallback is worse
      (gap about 2e-3). So on these feeders the shrunken boxes make the final
      IPM solve less accurate, and the lost bound is certification, not
      strength. The earlier form-1 run certified 3_2 at 0.176, so a different
      solve of the same final model can recover it.
    - 13_1 run to run: 0.819 in a single-feeder run, 0.840 here (threaded
      OBBT finishes subproblems in a different order, which changes the boxes
      slightly).

24. **The post-OBBT loss is run-to-run variance plus a certification loss
    that repair recovers.**
    - **Variance, not a systematic loss.** OBBT is time-limited and threaded,
      so each run ends with slightly different boxes, and the final solve's
      accuracy depends on them. Rebuilding from one run's boxes reproduces
      that run exactly. Across separate runs, 3_2 certified at 0.375% (2813
      OBBT solves; final relative gap 2.4e-4), 0.143% (2936 solves), 0.139%
      (all 3020) and 0.142% (2574). Its dual objective is 0.129% every time,
      so the 0.375% run was an inaccurate final solve. Doing more OBBT solves
      does not make the result better.
    - **Final-solve variants**, run on fixed post-OBBT boxes for 3_2, 13_4 and
      8_2. Tighter Mosek tolerances: no change, or 0.003 pts. Presolve off:
      worse, and the unrepaired bound becomes unboxed. Form 1: worse
      (relative gap about 1e-3). Only LP dual repair helps, and only on 13_4:
      0.988 → 0.725%, in 4 s.
    - **`repair_threshold`.** `solve_ivr_oa_opf` runs the repair LP only when
      the certified bound trails the conic dual objective by more than that
      fraction of it. The panel now defaults to `OA_REPAIR=auto` (threshold
      5e-4, LP limit 60 s). `OA_REPAIR=1` always repairs; `OA_REPAIR=0`
      never does.

    Panel with auto repair (`oa_panel_{enwl,large}_obbt_rltcomb_rep_2026-12-07.md`),
    certified %:

    | Feeder | finding 23 run | this run |
    |---|---|---|
    | 5_6 | 0.007 | 0.005 |
    | 18_6 | 0.016 | 0.018 |
    | 22_4 | 0.019 | 0.018 |
    | 13_1 | 0.840 | 0.823 |
    | 18_9 | 0.187 | 0.207 |
    | 19_4 | 0.025 | 0.026 |
    | 3_2 | 0.375 | 0.142 |
    | 13_4 | 1.167 | 0.979 (repaired from 1.162 in 3 s) |
    | 2_4 | 0.365 | 0.357 |
    | 8_2 | 0.776 | 0.660 (repair: 60 s LP limit, no gain) |
    | t500 | 0.008 | 0.007 |
    | t1000 | 0.079 | 0.079 |

    Repair runs on 2 of 14 feeders and costs 3 s and 65 s. With OBBT, every
    feeder except 8_2 now beats the same model without OBBT. 8_2 completes
    only 406 of 12016 OBBT solves in 600 s, so its dual objective barely
    moves (0.544 vs 0.549%), and 0.12 pts of certification loss remain
    because the repair LP is too large. Run to run, the certified bounds vary
    by about ±0.02 pts on feeders whose OBBT finishes.

25. **Local OBBT: certified, 2–6× cheaper per round on large feeders, and
    tighter where global OBBT runs out of time.**
    - **Method** (`obbt_scope=:local`, `src/relaxations/oa_obbt_local.jl`).
      Each target is bounded over the rows within `obbt_depth` hops of its
      coordinates in the variable–row graph (breadth-first, capped at
      `obbt_max_rows`). Every variable those rows touch keeps its current
      box; lifted moments get boxes from their factor boxes. Dropping rows
      only enlarges the feasible set, so the bound stays valid, and the safe
      bound of the submodel certifies it. Local OBBT runs for `obbt_rounds`
      rounds with propagation in between: neighbouring boxes carry the rest
      of the network, as in neighbourhood bound tightening (Chen, Atamtürk
      and Oren).
    - **Why local.** A global subproblem's cost is the cost of the whole
      model: 2.9 s on 13_4 and 9.6 s on 8_2 for net+minor. Dropping families
      doesn't help enough (net only: 0.2 s and 4.4 s). net+rlt is not local:
      about 17.7k rows are already within 3 hops, and at depth 6 it broke the
      final solve (13.8%, 1635 s). Local OBBT uses net+minor.
    - **Depth vs row budget** (certified %, 3 rounds):

      | Feeder | setting | rows/subproblem | build s | certified % |
      |---|---|---|---|---|
      | 13_4 | depth 3 | 2449 | 39 | 0.604 |
      | 13_4 | depth 5 | 3527 | 73 | 0.441 |
      | 13_4 | depth 8 | 7676 | 342 | 0.436 |
      | 8_2 | depth 3 | 198 | 34 | 0.641 |
      | 8_2 | depth 12 | 3591 | 649 | 0.558 |
      | 8_2 | 2500-row budget | 2500 | 278 | 0.543 |
      | 8_2 | 6000-row budget | 6000 | 778 | 0.394 |

      Fixed depth gives very different row counts on different feeders, so
      the panel uses a row budget (depth 1000, 4000 rows). More rounds help
      little (13_4 depth 3: 0.604 with 3 rounds, 0.592 with 6).
    - **`obbt_scope=:auto`** uses global OBBT (one round) when the OBBT
      model has at most `obbt_auto_rows` rows (default 28000), and local
      OBBT otherwise. The OBBT model (net+minor) is about 55% of the final
      model: 19_4 23.3k rows, 3_2 31.0k, 13_4 33.7k. The first auto run used
      50000, picked global everywhere at or below 178 buses, and 13_4 again
      hit the 600 s limit at 0.97%. The new log fields are `scope`,
      `model_rows` and `mean_rows`.
    - **Repair threshold** lowered to 2e-4. With local OBBT, 5_6 had a dual
      objective of 0.011% but a certified gap of 0.058%, and 5e-4 did not
      trigger repair.

    Panel, certified % (total build+solve s). Auto = `obbt-auto` run
    (`oa_panel_{enwl,large}_obbt_auto_2026-12-07.md`), with 3_2 and 13_4
    from the 28k re-run (`oa_panel_auto28_check_2026-12-07.json`):

    | Feeder | auto | global OBBT | local OBBT | no OBBT |
    |---|---|---|---|---|
    | 5_6 | 0.039 (44) | 0.005 (42) | 0.058 (63) | 0.031 (1) |
    | 18_6 | 0.016 (53) | 0.018 (45) | 0.078 (62) | 0.037 (1) |
    | 22_4 | 0.017 (95) | 0.018 (102) | 0.012 (83) | 0.081 (1) |
    | 13_1 | 0.813 (188) | 0.823 (169) | 0.835 (92) | 2.12 (7) |
    | 18_9 | 0.188 (246) | 0.207 (285) | 0.262 (146) | 1.18 (12) |
    | 19_4 | 0.024 (289) | 0.026 (419) | 0.036 (177) | 0.045 (14) |
    | 3_2 | 0.134 (234) | 0.142 (611) | 0.136 (289) | 0.375 (4) |
    | 13_4 | **0.427** (111) | 0.979 (627) | 0.432 (108) | 1.18 (20) |
    | 2_4 | **0.294** (269) | 0.357 (612) | 0.279 (242) | 0.508 (8) |
    | 8_2 | **0.444** (566) | 0.660 (687) | 0.448 (494) | 0.646 (105) |
    | t500 | 0.0002 (122) | 0.0067 (616) | 0.0004 (116) | 0.059 (16) |
    | t1000 | 0.0003 (110) | 0.079 (612) | 0.0003 (109) | 0.172 (14) |

    No containment violations anywhere. On small feeders, global OBBT
    (which finishes) is tighter than local. On 3_2 and larger, local is as
    tight or much tighter, in 18–55% of the time, because global OBBT stops
    at the time limit (8_2: 406 of 12016 solves). OBBT now beats no-OBBT on
    every feeder except 5_6. Its auto (global) run certified 0.039 against
    0.005 in the earlier global run, with a dual objective of 0.015. This is
    the same ±0.03 pt run-to-run variance as in finding 24.

26. **Reduced-cost tightening doesn't help. Ranking targets by dual does:
    OBBT on 10% of targets keeps most of the gain at 3–8× less build time.**
    - **Reduced-cost tightening** uses the certified Lagrangian from the
      safe bound. For x with objective ≤ UB, each variable satisfies
      x_v ≤ lo_v + (UB − LB)/r_v (and the mirror case for r_v < 0). After
      the root solve without OBBT, almost every reduced coefficient is about
      zero, because the duals sit on rows, not on boxes. Only 8 of 2139
      boxed variables shrink on 13_4, 13 of 1134 on 18_9, and no moments on
      either. Not implemented.
    - **Dual ranking** (`obbt_rank=:dual`, `obbt_fraction`, `obbt_rerank`).
      Every rotated McCormick row records the channel boxes it is built from
      (`model.ext[:oa_row_owners]`; row conditioning carries this over). One
      solve of the full relaxation ranks each target by
      width × Σ |y|·max|coefficient| over its rows, which does not change
      when rows are rescaled. Local OBBT then bounds only the top fraction.
      The ranking solve's certified bound is logged (`stage=:rank`).
    - **Probe, 13_4**, local OBBT with 3 rounds, certified % (build s):

      | Targets | dual rank, re-ranked | dual rank, once | width rank |
      |---|---|---|---|
      | 100% | 0.429 (129) | — | 0.432 (93) |
      | 50% | 0.443 (81) | — | — |
      | 25% | 0.450 (52) | 0.461 (36) | 0.545 (27) |
      | 10% | 0.477 (39) | 0.504 (34) | 0.967 (23) |

      The duals pick the right 10%: the widest 10% gets almost nothing.
      Ranking once loses little. On 8_2, ranking once (a 24 s solve) with
      10% of targets certifies 0.470% in an 88 s build, against 0.448% in
      409 s with all targets.

    Panel `obbt-rank10` (rank once, 10% of targets, 3 local rounds;
    `oa_panel_{enwl,large}_obbt_rank10_2026-12-07.md`), certified %
    (build+solve s):

    | Feeder | rank10 | auto (finding 25) | no OBBT |
    |---|---|---|---|
    | 5_6 | 0.013 (13) | 0.039 (44) | 0.031 (1) |
    | 18_6 | 0.022 (10) | 0.016 (53) | 0.037 (1) |
    | 22_4 | 0.015 (13) | 0.017 (95) | 0.081 (1) |
    | 13_1 | 1.34 (39) | 0.813 (188) | 2.12 (7) |
    | 18_9 | 0.322 (32) | 0.188 (246) | 1.18 (12) |
    | 19_4 | 0.037 (40) | 0.024 (289) | 0.045 (14) |
    | 3_2 | 0.171 (42) | 0.134 (234) | 0.375 (4) |
    | 13_4 | 0.508 (44) | 0.427 (111) | 1.18 (20) |
    | 2_4 | 0.302 (47) | 0.294 (269) | 0.508 (8) |
    | 8_2 | 0.465 (199) | 0.444 (566) | 0.646 (105) |
    | t500 | 0.0002 (33) | 0.0002 (122) | 0.059 (16) |
    | t1000 | 0.008 (34) | 0.0003 (110) | 0.172 (14) |

    No containment violations, and every feeder improves on no OBBT. rank10
    is 3–8× faster than auto and keeps most of its gain. The exceptions are
    13_1 and 18_9, where the bound depends on many targets (13_1 gets 1.34
    vs 0.81). It could serve as the cheap root setting, with auto or a
    larger fraction as the strong one. In this panel 8_2's total is
    dominated by the final solve (about 85 s) and the ranking solve, not by
    OBBT.

27. **B&B node readiness: rebuilds are cheap, node solves cost 5–15 s, and
    node bounds carry about 0.1 pt of certification noise that a
    cutoff-triggered repair handles** (`examples/oa/bnb_node_probe.jl`).
    - **Rebuild vs solve.** Rebuilding a node from an `OABounds` (exact
      model, lifting, families, conditioning) takes 1.1 s on 13_4 and 3.6 s
      on 8_2. The node solve takes 5–7 s and 9–15 s with Mosek on 4 threads.
      Updating the model in place would save little, and interior-point
      solvers can't warm-start, so the solve is the cost.
    - **Mosek threads.** On the 13_4 root, 4 threads take 5 s for 72
      iterations and certify 1.025%. 1 thread takes 9–10 s for 96
      iterations and certifies 1.183%. 12 threads behave like 4. The B&B
      setting is 4 threads without the fallback solve.
    - **Children** (branch at the midpoint of the rotated real part of the
      voltage boxes with the largest McCormick duals). No containment
      violations in the child that holds the local optimum. Children
      without it certify bounds far above the incumbent (13_4: +29.7%;
      8_2: dual rays, about 1e22%), so they are pruned. Children that hold
      it move the bound by −0.10 to +0.25 pts.
    - **Certification noise.** Rebuilding the root from its own bounds, with
      declared and propagation stages re-run, moves every box by about 3e-6
      and changes the certified gap from 1.025 to 1.124–1.151% (13_4). The
      dual objective stays at 1.017–1.020%. The loss is dual infeasibility
      of about 1e-5 spread over about 15k variables (top 100: 37% of the
      loss), not a few bad boxes. Rebuilding without re-running the stages
      reproduces the root exactly. LP repair recovers the loss (gains of
      0.03–0.10 pts per node) but costs 3–9 s.
    - **`repair_cutoff`** (`solve_ivr_oa_opf`, SI units, e.g. the
      incumbent). Repair runs only when it can decide pruning: the dual
      objective is at least the cutoff and the certified bound is below
      it. In the probe it skipped every node (none was undecided), so a
      node costs about 5–7 s on 13_4 and 9–15 s on 8_2. In a B&B tree,
      children should inherit `max(parent, child)` as their bound (still
      certified), which absorbs the noise.
    - **Deterministic budgets.** Without a time limit, OBBT with a fixed
      `obbt_fraction` gives the same boxes across thread schedules, up to
      solver tolerance (≤ 6e-7 relative in the test). Only time-limited
      OBBT depends on the schedule (finding 24).

28. **SLOW_PROGRESS: what it is not, where the certification loss lives, and
    a latent unboxed-variable bug that kept Clarabel from certifying.**
    Diagnosis on 18_9 (and 13_4), configuration
    `default+linecone/nominal/drop/rltcomb`, Mosek with 4 threads.
    - **Not the suspects we built ourselves.** There are no interval rows (row
      cleaning made none on 18_9). The 1250 exactly dependent equalities (956
      network RLT, 294 exact; near-dependence is gone after
      `rlt_basis=:combine`) are handled by Mosek, and removing them makes the
      solve worse (dual violation 1e-4). Strict complementarity holds: no
      cone is both on the boundary and dual-zero at 1e-6. Dropping minor
      cones with zero duals breaks certification, because the minors bound
      the moments.
    - **The status label is not the problem.** Looser tolerances (feasibility
      1e-6) give OPTIMAL with the same residual and the same certification
      loss. Each family alone (network RLT, minors, RLT) solves to OPTIMAL in
      11–30 iterations. Only network RLT coupled with minors or RLT stalls,
      with the dual violation on variables at about 3e-7 to 7e-7 while
      primal violations are about 1e-9.
    - **Where the loss lives.** About 70% of the certification loss is
      reduced-cost residuals of about 1e-7 on about 6700 free off-diagonal
      moments. The safe bound charges each against its implied box (about
      ±2 from the factor boxes) while the values are about 0.03. Giving
      Mosek those boxes as explicit variable bounds changes nothing: it
      cannot push the dual residual lower. So the loss scales with the
      widths of the factor boxes (currents), which is why OBBT also cuts
      certification loss.
    - **Latent bug.** 13 DER reactive-power variables (`generator_der_*_q`,
      defined only by q = Im(u ī), with no rating) had no box. Any residual
      on them made the certified bound −∞. Mosek's residuals there happened
      to be below 1e-14, but Clarabel's (about 1e-10) were not, so Clarabel
      never certified. `_oa_safe_box` now closes such boxes from equality
      rows whose other terms are boxed (interval arithmetic, widened for
      rounding; still valid).
    - **Clarabel certifies now**, with 10–100× less certification loss than
      Mosek. Certified % (solve s), full configuration:

      | Feeder | Clarabel default | Clarabel, reg. + refinement¹ | Mosek, 4 threads |
      |---|---|---|---|
      | 18_9 | 1.448 (13.2, NUMERICAL_ERROR) | 1.180 (13.6) | 1.159 (1.4) |
      | 13_4 | 1.031 (6.2) | 1.053 (6.2) | 1.025 (5.0) |

      On net+minor+rlt, 13_4: Clarabel 1.080% (certification loss 0.003)
      against Mosek 1.132% (0.059). On net+minor, 18_9: Clarabel 3.961%
      (0.003) against Mosek 4.003% (0.065). Clarabel's dual objective is
      sometimes weaker (18_9: 1.173 vs 1.111%), but its duals are far more
      consistent. ¹ `static_regularization_constant=1e-7`,
      `iterative_refinement_reltol=1e-14`, `iterative_refinement_max_iter=50`,
      `equilibrate_max_iter=50`.
    - **Open.** Why the coupled model stalls Mosek's dual residual at about
      3e-7 remains unexplained. The practical levers are now tighter factor
      boxes (currents), which shrink the charged widths, and Clarabel as a
      portable, better-certified alternative, which needs a panel run.

29. **Clarabel certifies the whole panel once its regularisation is
    tightened.** The no-OBBT best configuration was run on all 14 feeders
    with three solvers (`oa_panel_{enwl,large}_clarabel_2026-12-07.md`):
    Mosek (1 thread, form 2, auto repair), Clarabel with default settings,
    and `clarabel_reg` (static regularisation 1e-7, iterative refinement to
    1e-14, up to 50 equilibration iterations; no Mosek repair, so the run is
    Mosek-free). Certified % (solve s):

    | Feeder | Mosek | Clarabel default | Clarabel reg |
    |---|---|---|---|
    | 9_4 | 0.0004 (0.2) | 0.0041 | 0.0021 (0.3) |
    | 5_6 | 0.032 (1.2) | 1.19 | 0.042 (4.0) |
    | 18_6 | 0.037 (1.0) | 0.45 (NUM. ERROR) | 0.134 (2.7) |
    | 22_4 | 0.081 (0.8) | 1.01 (NUM. ERROR) | 0.083 (9.2) |
    | 13_1 | 2.112 (6.8) | 2.111 | 2.139 (6.5) |
    | 18_9 | 1.180 (12.3) | 1.448 (NUM. ERROR) | 1.180 (13.5) |
    | 19_4 | 0.044 (14.4) | 0.039 | **0.033** (7.4) |
    | 3_2 | 0.364 (3.5) | 1.07 (NUM. ERROR) | 0.367 (23.7) |
    | 13_4 | 1.036 (20.5) | 1.031 | 1.053 (6.3) |
    | 2_4 | 0.508 (6.5) | 2055 (NUM. ERROR) | **0.498** (43.4) |
    | 8_2 | 0.646 (107.5) | 3e7 (NUM. ERROR) | **0.557** (211.8) |
    | t500 | 0.041 (14.0) | 0.040 | 0.039 (9.3) |
    | t1000 | 0.172 (11.9) | 0.168 | 0.160 (9.9) |

    With the regularised settings Clarabel certifies on every feeder,
    within ±0.03 pts of Mosek on most. It is tighter on 8_2, 2_4, 19_4 and
    the 907-bus cases, and looser on 18_6 (0.13 vs 0.04). It is 2–7× slower
    on 3_2, 2_4 and 8_2, and faster on 13_4 and 19_4. Default Clarabel is
    not usable (NUMERICAL_ERROR on 6 of 14). The Mosek dependence is
    therefore a speed preference, not a requirement. All earlier panels
    (findings 1–28) ran on ENWL data whose DERs have no reactive limits; see
    finding 30.

30. **With realistic DER reactive limits (EN 50549-1, pf 0.9) the gaps hold on
    most feeders but grow on 13_4 and 18_9.** `prepare_case` now applies
    |q| ≤ p_max·tan(acos 0.9) to every generator without Q limits or `s_max`
    (all ENWL DERs; frederikgeth/BMOPFTools.jl#560). Panels
    `oa_panel_{enwl,large}_qpf09_2026-12-07.md`. Certified %, unlimited Q →
    pf 0.9 (local NLP objective change):

    | Feeder | NLP W | Mosek, no OBBT | Clarabel reg | `obbt-rank10` |
    |---|---|---|---|---|
    | 5_6 | −2702 → −2693 | 0.032 → 0.068 | 0.042 → 0.025 | 0.013 → 0.019 |
    | 18_6 | −2942 → −2942 | 0.037 → 0.032 | 0.134 → 0.136 | 0.022 → 0.016 |
    | 22_4 | −4157 → −4156 | 0.081 → 0.075 | 0.083 → 0.075 | 0.015 → 0.010 |
    | 13_1 | 1524 → 1531 | 2.11 → 2.34 | 2.14 → 2.12 | 1.34 → 1.32 |
    | 18_9 | −1310 → −1297 | 1.18 → 1.39 | 1.18 → 1.41 | 0.32 → 0.38 |
    | 19_4 | −3918 → −3917 | 0.044 → 0.033 | 0.033 → 0.038 | 0.037 → 0.029 |
    | 3_2 | −7258 → −7255 | 0.36 → 0.34 | 0.37 → 0.36 | 0.17 → 0.15 |
    | 13_4 | −24018 → −23582 | 1.04 → **1.95** | 1.05 → **1.97** | 0.51 → **0.83** |
    | 2_4 | −13141 → −13116 | 0.51 → 0.58 | 0.50 → 0.57 | 0.30 → 0.34 |
    | 8_2 | −44161 → −44125 | 0.65 → 0.57 | 0.56 → 0.50 | 0.47 → 0.44 |
    | t500, t1000 | unchanged | unchanged | unchanged | unchanged |

    No containment violations. The limits raise the local optimum by up to
    1.8% (13_4), because DER reactive support was doing real work. On 13_4
    and 18_9 the relaxation captures less of that rise, so the gaps grow:
    the Q limit enters only as a linear bound on a lifted expression of
    moments, which the relaxation can satisfy loosely. On the other feeders
    the gaps barely move. The 907-bus cases are unchanged (their generators
    already carry ratings or no free Q). From here on all panels use pf 0.9.

31. **Generator P/Q boxes now shape the rotated current box. That helps a
    little; the 13_4 gap growth is relaxation strength, not the upper
    bound.**
    - The device law already capped |i| ≤ |s|max/|u|min, which needs all four
      P/Q limits and so became active with the pf 0.9 data. It now also
      encloses the rotated current e^{−jθi} i = conj(s) e^{jβ}/|u| by
      interval arithmetic over p, q, the voltage sector β and |u|, widened
      for rounding. On 13_4 the real part of each DER's rotated current goes
      from [−0.084, 0.084] to about [−0.03, 0.084] pu, and it tightens
      further as OBBT shrinks voltage sectors. A randomized soundness test
      (20k sampled (p, q, u)) checks the enclosure.
    - Certified % (pf 0.9 data, `oa_panel_gensector_2026-12-07.json`),
      before → after: 13_4 1.945 → 1.920 (no OBBT), 0.827 → 0.793 (rank10);
      18_9 1.388 → 1.388, 0.380 → 0.251; 13_1 2.336 → 2.138, 1.321 → 1.552
      (rank10 picks a different 10%); 2_4 0.577 → 0.583, 0.336 → 0.315;
      22_4 unchanged. No containment violations.
    - **The 13_4 gap growth is not a weak upper bound.** Ipopt warm-started
      from the unlimited-Q optimum reaches the same pf 0.9 optimum
      (−23581.68 W). With limits, the local optimum rises by 436 W, but the
      relaxation bound rises by only about 226 W. So the relaxation captures
      half of what the reactive limits cost. Open: where it "cheats" (q is
      bounded only as a lifted moment expression; the generator coordinates
      can differ from what the moments say).

32. **The Q-limit "leak" was moment–coordinate decoupling at the power
    channels. Certified local PSD blocks on line terminals close it: about
    0.01–0.04% certified on every ENWL feeder, without OBBT.**
    - **Diagnosis (13_4, pf 0.9).** The relaxation respects every DER Q limit
      (3 DERs at the limit against 18 in the NLP). What binds in the NLP are
      the phase-to-neutral overvoltage limits (|v_p − v_n| ≤ 1.1 pu) at DER
      buses, and the relaxation satisfies those exactly. The leak is in the
      lifted products: the relaxation's 44 DERs inject P = 3.00 pu by their
      power moments but only 1.90 pu as Re(u(x)·conj(i(x))) of its own
      coordinates. Product moments X_{u,i} decouple from the coordinates, so
      the relaxation gets full DER output without the voltage and reactive
      cost the NLP pays. The Q limits only make that cost larger.
    - **The fix existed but could not certify.** `:local_psd` adds a 5×5 block
      [1 xᵀ; x X] over (u, i) per power channel. `oa_safe_bound` gave PSD cones
      zero multipliers, so the family never certified (finding 2 era). Duals
      are now projected onto the PSD cone: MOI's triangle convention, with
      off-diagonals doubled in the set scalar product, plus eigenvalue
      clipping. This is valid for any solver output (randomized test).
    - **Which blocks.** On 13_4, blocks on all power channels give 0.085%
      (Mosek); on generators only, 2.13%. With Clarabel, line terminals only
      give 0.0065% and loads only 1.69%; on 13_1, lines 0.0175% and loads
      5.06%. On the 907-bus cases, load blocks make the solve ill-posed
      (dual objective 0.04 → 0.8%). Default `psd_channels=[:line_from,
      :line_to]`. Blocks are congruence-scaled by the channel's |u| and |i|
      caps, which fixed the line blocks on t500, and skipped where the
      current box has collapsed.
    - **Panel** (`oa_panel_{enwl,large}_psdline_2026-12-07.md`, pf 0.9 data),
      certified % (build+solve s):

      | Feeder | base (Mosek) | `obbt-rank10` | line PSD, Mosek | line PSD, Clarabel reg |
      |---|---|---|---|---|
      | 5_6 | 0.068 (3) | 0.019 (12) | 0.034 (6) | **0.0021** (4) |
      | 18_6 | 0.032 (2) | 0.016 (11) | 0.024 (8) | **0.0017** (2) |
      | 22_4 | 0.075 (7) | 0.010 (17) | 0.051 (9) | **0.0055** (8) |
      | 13_1 | 2.34 (19) | 1.32 (41) | 0.048 (19) | **0.0175** (5) |
      | 18_9 | 1.39 (11) | 0.38 (33) | 0.110 (21) | **0.040** (14) |
      | 19_4 | 0.033 (16) | 0.029 (43) | 0.060 (19) | **0.016** (8) |
      | 3_2 | 0.335 (6) | 0.148 (41) | 0.444 (23) | **0.029** (16) |
      | 13_4 | 1.95 (6) | 0.827 (24) | 0.118 (30) | **0.0065** (7) |
      | 2_4 | 0.577 (80) | 0.336 (52) | 0.042 (88) | **0.014** (50) |
      | 8_2 | 0.572 (122) | 0.441 (159) | 0.378 (217) | **0.012** (247) |
      | t500 | 0.041 (17) | **0.0002** (32) | 0.395 (33) | 0.033 (14) |
      | t1000 | 0.172 (15) | **0.008** (38) | 0.571 (35) | 0.128 (18) |

      No containment violations. Clarabel (regularised) is the solver of
      choice here: Mosek's certification loss is large with PSD cones. On
      the 907-bus cases OBBT is still stronger. Line PSD plus OBBT is
      untried.
    - Earlier conclusions that need revisiting: "13_1's ~2% is genuine
      strength" (finding 22) and "per-bus PSD blocks" as optional strength
      (roadmap) were both judged with PSD duals uncertified, or without PSD.
      The relaxation was much weaker than it needed to be.

33. **Line PSD + ranked OBBT on the 907-bus cases: better than either alone
    with Clarabel, but capped at about 0.01% by Clarabel's convergence.**
    Default setup (line PSD) plus dual-ranked local OBBT, 3 rounds, Clarabel
    (regularised) throughout (`oa_panel_lv907_psdobbt_2026-12-07.md`).
    Certified % (build+solve s):

    | Case | line PSD | + OBBT 10% | + OBBT 25% | old `obbt-rank10` (Mosek, no PSD) |
    |---|---|---|---|---|
    | t500 | 0.033 (14) | 0.023 (48) | 0.013 (72) | **0.0002** (32) |
    | t1000 | 0.128 (18) | 0.037 (54) | 0.037 (76) | **0.008** (38) |

    Certified and dual gaps agree (0.0131 vs 0.0130), so certification is
    not the limit. Clarabel stops at SLOW_PROGRESS with a relative gap of
    about 1e-4, which on these objectives is about 0.01%. On the t500
    post-OBBT model, tighter tolerances and presolve off change nothing
    (0.0118%), regularisation 1e-8 is worse (0.020%), and Mosek is far worse
    (0.33%, with certification loss on PSD cones). On these two cases the
    PSD-free model with OBBT converges further and certifies better, so the
    best root bound is the larger of the two certified bounds (a certified
    portfolio). No containment violations.

34. **B&B nodes on the default (line PSD, Clarabel): node noise down 20–50×,
    infeasible children detected fast, but large-feeder node solves are
    slow.** `examples/oa/bnb_node_probe.jl` with
    `CFG=default+linecone+psd/nominal/drop/rltcomb/clarreg` (Clarabel
    regularised, no fallback, no Mosek repair), pf 0.9 data.

    | | 13_4 (178 buses) | 8_2 (538 buses) |
    |---|---|---|
    | root certified (dual) | 0.0065% (0.0033) | 0.0124% (0.0079) |
    | root build + solve | 7 + 10 s | 11 + 249 s |
    | rebuild from root bounds | 0.0127%, 1.3 + 6 s | 0.0148%, 4.2 + 230 s |
    | children holding the optimum | 0.0085–0.0142%, about 6 s | 0.0122–0.0148%, 228–247 s |
    | children without it | INFEASIBLE in 2.6 s, certified ≫ incumbent | INFEASIBLE in 43–88 s |

    No containment violations. Node-bound noise (rebuild, children) is about
    0.002–0.008 pts, against about 0.1 pts with Mosek on the old setup
    (finding 27). Clarabel returns INFEASIBLE for empty children, and their
    certified bound is far above the incumbent, so they prune. With the
    root already at about 0.01%, branching on voltage boxes moves the bound
    only within that noise. Rebuilds stay cheap (1–4 s). Large-feeder node
    solves are the bottleneck: Clarabel takes about 230–250 s on 8_2 against
    about 6 s on 13_4. Next: Clarabel's multithreaded direct solvers, smaller
    node models, and warm starts.

35. **Stress scenarios: the default holds when voltage limits dominate, but a
    1.4–3.4% gap opens on the larger feeders once line thermal limits bind
    under reverse flow.**
    - **Data check (correction).** ENWL lines carry thermal limits on their
      linecodes (197–419 A), and the IVR model enforces them (13_4: 1416
      current-limit rows). In the base case, though, 13_1 and 8_2 have no
      active voltage or current limit at all (only DER limits bind), so part
      of the panel was easy.
    - **Stress knobs** in `prepare_case` (`BENCH_LOAD_SCALE`, `BENCH_DER_SCALE`
      before the Q rule, `BENCH_IMAX_SCALE`), recorded in the change log and
      the panel JSON. Load ×1.5 is infeasible on every feeder; 13_1 is
      already infeasible at load ×1.2 or current limits ×0.8.
    - **Panels** (`oa_panel_{enwl,large}_{der2,der2imax08,load12}_2026-12-07.md`),
      certified %, default line PSD with Clarabel (old PSD-free Mosek in
      brackets):

      | Scenario | 12 smaller feeders | 2_4 | 8_2 | t500 / t1000 |
      |---|---|---|---|---|
      | DER ×2 | ≤0.006 | 3.08 (3.53) | 3.40 (3.86) | 0.033 / 0.128 |
      | DER ×2, i_max ×0.8 | ≤0.009; 13_1 infeasible | 1.37 (2.25) | 2.04 (2.39) | 0.028 / 0.121 |
      | load ×1.2 | ≤0.04, except 9_4 0.295 (0.003); 13_1 infeasible | 0.035 (1.34) | 0.279 (4.1) | 0.034 / 0.156 |

      No containment violations. On infeasible cases the relaxation itself
      returns INFEASIBLE in about 3 s.
    - **The 2_4 / 8_2 gap under DER ×2.** Ipopt reaches the same optimum from
      perturbed starts (σ up to 10%). Ten line current limits bind in the
      NLP (Σ dual 0.41). In the relaxation those limits hold only on the
      squared-current moments, which sit exactly at the limit, while the
      relaxation's current coordinates are at 64–100% of it. That is the
      decoupling of finding 32 again, now on thermally limited series
      currents. PSD blocks on generators or the source change nothing
      (3.08%). Dual-ranked OBBT helps little: 3.08 → 2.57% with voltage
      targets at 25%, 2.63% with current targets as well.
    - **Open:** whether a full (chordal) SDP closes the 2_4 gap, which decides
      between stronger coupling (e.g. PSD blocks over both terminal
      voltages and the series current of a line) and branching; the 9_4
      load ×1.2 anomaly (line PSD 0.295% vs 0.003% without PSD).

36. **A chordal IVR SDP closes most of the DER ×2 gap on 2_4, and quickly.**
    The repo's `IVRSDP` (`build_sdp_opf`, default chordal decomposition with
    cliques up to 32, Clarabel with `oa_solver_options(:clarabel)`) on 2_4,
    pf 0.9 data. Bounds are the solver's dual objective (not certified;
    status ALMOST_OPTIMAL, but primal and dual objectives agree to 2e-6
    relative):

    | 2_4 | NLP W | IVRSDP gap (build + solve s) | IVROA line PSD, certified (s) |
    |---|---|---|---|
    | base | −13116 | 0.0008% (22 + 12) | 0.014% (50) |
    | DER ×2 | −85594 | **0.178%** (4 + 11) | 3.08% (47) |

    So the 3% gap is not inherent to convex relaxation, and Ipopt's optimum
    is within about 0.18% of the global optimum. The coupling IVROA lacks is
    multi-coordinate: chordal cliques span the voltages and currents of
    neighbouring buses and lines, while IVROA's PSD blocks cover only one
    terminal's (u, i). Next: run IVRSDP across the stress panels (strength
    and time, including 8_2), and either certify its bound with the same
    safe-bound machinery or carry clique-style blocks (both line terminals
    plus series current) into IVROA.

37. **The chordal IVRSDP is tighter than IVROA on every case and usually
    faster, but its bounds are not certified, and some exceed the local
    optimum.** `examples/oa/run_sdp_panel.jl` (IVRSDP defaults, Clarabel with
    `oa_solver_options(:clarabel)`), same case preparation as the IVROA
    panels; files `sdp_panel_{enwl,large}_{qpf09,der2,der2imax08,load12}_2026-12-07.json`.
    Gap % from the solver's dual objective (IVRSDP), against IVROA line PSD
    certified (total seconds):

    | Scenario / feeder | IVRSDP | IVROA |
    |---|---|---|
    | base: 13_1 / 18_9 / 3_2 | 0.0062 (2) / 0.0072 (3) / 0.0014 (4) | 0.018 (5) / 0.040 (14) / 0.029 (16) |
    | base: 13_4 / 2_4 / 8_2 | 0.0005 (218) / 0.0008 (6) / 0.0104 (91) | 0.0065 (7) / 0.014 (50) / 0.012 (247) |
    | base: t500 / t1000 | 2e-5 (9) / 1e-5 (9) | 0.033 (14) / 0.128 (18) |
    | DER ×2: 2_4 / 8_2 | **0.178** (8) / **0.385** (124) | 3.08 (47) / 3.40 (267) |
    | DER ×2, i_max ×0.8: 2_4 / 8_2 | 0.0078 (8) / 0.329 (117) | 1.37 (47) / 2.04 (243) |
    | load ×1.2: 9_4 / 8_2 | −0.0009 (6) / 0.123 (80) | 0.295 (0) / 0.279 (224) |

    All other cases: IVRSDP ≤0.004%. Both detect the infeasible 13_1
    scenarios.

    - **Strength:** IVRSDP is tighter everywhere, by 10–1000×, and closes
      the thermal-stress gaps that IVROA cannot (2_4 DER ×2: 0.18 vs
      3.08%).
    - **Speed:** IVRSDP is faster on 12 of 14 feeders (1–16 s). The
      exceptions are 13_4 (about 215 s in every scenario, against 7 s for
      IVROA) and 8_2 (80–124 s, against 224–267 s for IVROA).
    - **Validity is not established.** Several IVRSDP dual objectives lie
      above the local NLP optimum: gaps of −2e-6 to −0.0025% (dual) and down
      to −0.025% (primal objective, 13_4 load ×1.2). That is impossible for
      a valid bound, so these are solver-tolerance bounds, not certificates.
      Most solves end at ALMOST_OPTIMAL.
    - **Consequence:** the strongest and often fastest relaxation in the repo
      is IVRSDP, and IVROA's remaining advantages are certification, OBBT and
      B&B machinery. Certifying IVRSDP (safe bound with projected PSD duals,
      boxes) is the obvious next step, followed by a decision on whether
      IVROA adopts IVRSDP's chordal coupling or IVRSDP gains IVROA's
      certification, OBBT and node machinery.

38. **Certifying IVRSDP: generic machinery in place; IVRSDP needs a trace (or
    diagonal) bound in its reduced basis.**
    - `oa_model_safe_bound(model; scale)` certifies any solved minimisation
      over affine rows, SOC, RSOC and PSD cones (PSD rows may be plain
      variables now). Its box (`_oa_model_box`) comes from the model's own
      constraints: variable bounds, FBBT over the affine rows, and PSD
      structure (diagonal ≥ 0, |Xᵢⱼ| ≤ √(XᵢᵢXⱼⱼ)). Unit test: a 2×2 PSD toy
      certifies its optimum −1.
    - On IVRSDP (13_1) it boxes only 760 of 3941 variables, so the certified
      bound stays −∞. The reason is structural: IVRSDP eliminates the circuit
      equations (z = N·y) and imposes H ⪰ 0 on y, so physical magnitude
      limits are rows on diag(N H Nᴴ), each spanning many entries of H, and
      interval propagation cannot bound single entries.
    - **Needed (inside IVRSDP):** a valid trace or diagonal bound on each
      PSD block, derived from the physical z-bounds. With orthonormal N,
      trace(H) = Σₖ (N H Nᴴ)ₖₖ ≤ Σₖ zmaxₖ²; with chordal cliques, per-clique
      bounds. Emitted as a redundant row, it lets `_oa_model_box` bound
      every entry (|Hᵢⱼ| ≤ T), after which the standard safe bound applies.
      Alternatively, a Jansson-style eigenvalue bound per block using the
      same trace bound.

39. **Certified IVRSDP vs certified IVROA: IVRSDP wins 45 of 54
    comparisons. Some certified gaps are slightly negative, which needs
    explaining.** Files: `sdp_panel_{enwl,large}_{qpf09,der2,der2imax08,load12}_cert_2026-12-07.json`
    (no unboxed variables in any case). Certified %, IVRSDP vs IVROA line
    PSD (total s):

    | Case | base | DER ×2 | DER ×2, i_max ×0.8 | load ×1.2 |
    |---|---|---|---|---|
    | 13_1 | 0.013 / 0.018 | 0.0006 / 0.0022 | infeasible | infeasible |
    | 18_9 | 0.031 / 0.040 | 0.0020 / **0.0017** | 0.0005 / 0.0011 | 0.0044 / 0.0075 |
    | 3_2 | 0.0062 / 0.029 | 0.0036 / 0.0055 | 0.0017 / 0.0035 | 0.0068 / 0.040 |
    | 13_4 | 0.0099 (211) / **0.0065** (7) | 0.015 / **0.0034** | 0.017 / **0.0085** | 0.125 / **0.024** |
    | 2_4 | 0.0027 / 0.014 | **0.179** / 3.08 | **0.0087** / 1.37 | 0.0064 / 0.035 |
    | 8_2 | 0.052 (91) / **0.012** (247) | **0.394** / 3.40 | **0.341** / 2.04 | 0.79 / **0.28** |
    | t500 / t1000 | 0.0002 / 1e-5 vs 0.033 / 0.128 | same as base (no DERs) | 0.0002 / 2e-5 | 0.0003 / 3e-5 |

    - IVRSDP closes the thermal-stress gaps with certificates (2_4 DER ×2:
      0.179 vs 3.08%; with derated currents 0.0087 vs 1.37%). IVROA wins
      on 13_4 in every scenario (IVRSDP is also slow there, about 210 s) and
      on 8_2 in the base and load ×1.2 cases. There, IVRSDP's certification
      loss is large (8_2 load ×1.2: dual 0.12%, certified 0.79%). A
      certified portfolio (max of both bounds) is valid.
    - **Open: negative certified gaps.** Small cases certify slightly above
      the local NLP objective: −1e-6 to −2e-5%, and −0.00083% on 9_4 load
      ×1.2. A valid lower bound cannot exceed the objective of a truly
      feasible point. Candidate explanations: Ipopt's solution is slightly
      infeasible (constraint tolerance), so its objective is optimistic;
      the NLP and IVRSDP models differ (load laws, limits), so IVRSDP
      relaxes a different problem; or a certificate defect (rounding margins
      in the magnitude bounds or the box). To be resolved before claiming
      certified global optimality.

40. **The negative certified gaps were Ipopt's tolerance, not the
    certificate.**
    - **9_4, load ×1.2.** With default settings, Ipopt's objective is
      −38.10560 W (max violation 7.5e-9). With `tol=constr_viol_tol=1e-10`
      it is −38.10525 W (violation 9e-11), a 0.0009% rise. The objective is
      a near-zero net import, so absolute errors of 3e-4 W show up as large
      relative gaps. Against the tight optimum the certified gap is
      +0.00008%.
    - **Soundness check.** The tight NLP optimum (voltages and currents) was
      lifted into an audited IVRSDP build (`containment_report`). Every row
      holds (max violation 9e-11). Its IVRSDP objective equals the NLP
      objective (1e-11% difference), so the two models describe the same
      problem. It lies inside the certification box (0 of 1596 variables
      outside), and the certified bound is below it. A regression test on
      the analytical two-bus case now checks exactly this.
    - **Panels.** `run_oa_panel.jl` and `run_sdp_panel.jl` compute the upper
      bound with `tol=constr_viol_tol=1e-10` (`OA_NLP_TOL`, recorded as
      `nlp_tol`). The small-feeder IVRSDP panels (base and load ×1.2) re-run
      this way have every certified gap ≥ 0 (`sdp_panel_enwl_{qpf09,load12}_tight_2026-12-07.json`).
      Earlier panels used Ipopt defaults, so their gaps carry about 1e-5
      relative noise on the upper bound. Gaps on near-zero objectives (9_4
      load ×1.2: 38 W) should be read in watts.

41. **IVRSDP's two weak spots fixed: 13_4 is 5× faster with a finer KCL
    split, and LP dual repair recovers 8_2's certification loss.** IVRSDP
    now wins 46 of 54 certified comparisons.
    - **13_4 slowness.** One bus has a KCL row over 145 coordinates. With
      `kcl_split_size=12` it produced 221 cliques of order up to 25 (real PSD
      blocks up to 50×50, 52k variables; Σ order³ 14× that of similar
      feeders). `kcl_split_size=6` (new default) solves in 34 s instead of
      206 s, at 0.0122% instead of 0.0099% certified. `clique_size=16` and
      `clique_merge=:cost` are slower and weaker. Only buses with KCL rows
      over 6 coordinates are affected.
    - **8_2 certification loss.** Under load ×1.2, about 0.29 of the 0.67-pt
      loss is reduced-cost residuals of about 2e-8 on very many PSD diagonal
      entries (box [0, 1.4], values about 0.5); the rest is multiplier
      projection. `oa_model_safe_bound` / `solve_sdp_opf` now take
      `repair_optimizer` (LP; conic multipliers fixed; never worse): 0.79 →
      0.159% (Mosek LP, 6 s) or 0.198% (Clarabel LP).
    - **Panel** (`sdp_panel_*_cert2_2026-12-07.json`: tight NLP upper
      bounds, repair with threshold 2e-4, `kcl_split_size=6`), certified %
      (total s), IVRSDP vs IVROA line PSD:

      | Case | base | DER ×2 | DER ×2, i_max ×0.8 | load ×1.2 |
      |---|---|---|---|---|
      | 18_9 | 0.0043 / 0.040 | 0.0020 / **0.0017** | 0.0005 / 0.0011 | 0.0045 / 0.0075 |
      | 19_4 | 0.0044 / 0.016 | 0.0011 / **0.0009** | 0.0009 / 0.0010 | 0.0090 / **0.0053** |
      | 13_4 | 0.0122 (41) / **0.0065** (7) | 0.020 / **0.0034** | 0.017 / **0.0085** | 0.054 / **0.024** |
      | 2_4 | 0.0027 / 0.014 | **0.179** / 3.08 | **0.0087** / 1.37 | 0.0065 / 0.035 |
      | 8_2 | 0.028 (61) / **0.012** (247) | **0.412** / 3.40 | **0.331** / 2.04 | **0.096** / 0.279 |

      No certified gap is negative. IVROA still wins on 13_4 in every
      scenario, on 8_2 base, and narrowly on 18_9 and 19_4 under DER ×2 and
      19_4 under load ×1.2. A certified portfolio (max of both bounds) takes
      the better of each.

42. **The local NLP optimum's own multipliers give a tight lower bound (see finding 48 for what is proven) on
    every base ENWL feeder, in seconds, without solving a relaxation.**
    (`examples/oa/nlp_lagrangian_certificate.jl`)
    - **Test.** IVRNLP is a QCQP. With Ipopt's multipliers y (tol 1e-10), the
      Lagrangian L = f − Σ yᵢ gᵢ over the quadratic rows has a constant Hessian
      H. If ZᵀHZ ⪰ 0 on the null space Z of the linear equality rows, then x*
      minimises the convex L over the polyhedron of linear rows (that is
      KKT), and f(x) ≥ L(x, y) ≥ L(x*, y) = f(x*) for every feasible x. This is
      a Shor-dual certificate; cf. Molzahn & Lesieutre's sufficient condition
      for OPF global optimality.
    - **Results (pf 0.9 data).** ZᵀHZ is PSD to roundoff (λ_min ≈ −1e-17 vs
      λ_max 0.001–0.27) on 23_3, 9_4, 5_6, 18_6, 13_1, 18_9, 19_4, 3_2, 13_4
      and 2_4 (78–4192 variables, null spaces 8–522), and on 13_4 under DER
      ×2: lower bound matches the candidate objective, in 0.01–18 s, almost all of it dense
      null-space computation. 13_1's certified SDP gap (0.013%) was therefore
      solver and certification loss, not a relaxation gap.
    - **Where it fails.** 2_4 under DER ×2 has 38 negative eigenvalues
      (λ_min = −0.0011 vs λ_max 0.47), consistent with the chordal SDP's
      genuine 0.18% gap there. The most negative direction lives in the
      voltage/current state coordinates (81% imaginary parts).
    - **Caveats / next.** The certificate is numerical: it relies on tiny KKT
      residuals and PSD-ness to roundoff. A rounding-safe version bounds
      L(x) ≥ L(x*) + ∇L(x*)ᵀ(x − x*) − ½·max(0, −λ_min)·‖x − x*‖² over the box.
      Scaling: replace the dense null space by the inertia of the sparse KKT
      matrix [H Aᵀ; A 0] (what Ipopt already factorises). Where it fails, the
      negative directions are where to add valid cuts: the bespoke-
      relaxation idea, whose multipliers may restore PSD-ness when the
      convex hull is tight.

43. **The NLP-multiplier bound made rounding-aware (not fully verified; finding 48): every base ENWL
    feeder's lower bound is within 1e-8 – 8e-5 % of the candidate's
    objective.** (`examples/oa/nlp_safe_certificate.jl`)
    - **Bound.** For sign-projected multipliers y of the quadratic rows,
      f(x) ≥ L(x, y) for every feasible x. Feasible points satisfy Ax = b
      exactly, so x = x₀ + Zw (x₀ = x* corrected onto Ax = b; Z an orthonormal
      null-space basis). With g₀ = ∇L(x₀) = Σ νₖaₖ + Aᵀμ + r (νₖ the
      sign-projected multipliers of the linear inequalities and bounds kept
      as constraints):
      L(x) ≥ L(x₀) − Σ νₖ(aₖᵀx₀ − rhsₖ) − ‖Zᵀr‖R − ½(max(0, −λ_min(ZᵀHZ)) + ε)R² − δ − ρ.
      R bounds ‖x − x₀‖ over IVROA's declared and propagated box, which is
      valid for every feasible point and aligned by variable index and name
      (checked). ε covers eigenvalue rounding, δ the inexact null space, ρ
      summation rounding. Valid whatever Ipopt returned.
    - **Results** (pf 0.9 data, Ipopt tol 1e-10; all variables boxed):

      | Feeder | certified gap % | λ_min(ZᵀHZ) | s |
      |---|---|---|---|
      | 23_3 / 9_4 / 5_6 | 3.5e-8 / 4.9e-7 / 1.2e-6 | ≈ −1e-18 | <4 |
      | 18_6 / 22_4 / 13_1 | 1.7e-6 / 1.8e-6 / 1.2e-5 | ≈ −3e-18 | 1–4 |
      | 18_9 / 19_4 / 3_2 | 2.5e-5 / 8.8e-6 / 1.0e-5 | ≈ −5e-18 | 8–23 |
      | 13_4 / 2_4 / 8_2 | 7.4e-6 / 2.2e-5 / **8.1e-5** | ≈ −1e-16 | 54 / 133 / 1552 |
      | 13_4 DER ×2 | 1.2e-5 | −1.3e-16 | 57 |
      | 2_4 DER ×2 | 39.9 (not useful) | **−0.0011** | 121 |

      This is far tighter than any relaxation (8_2: IVRSDP 0.028%, IVROA
      0.012%), and needs no conic solve: the local optima are provably
      globally optimal to within solver accuracy, *if* the candidate is feasible (not verified; finding 48). Where the reduced
      Lagrangian Hessian has genuine negative curvature (2_4 DER ×2), the
      −½λ_min R² term makes the bound useless, as expected. That is where
      relaxations or bespoke cuts are needed.
    - **Cost.** Almost all of the time is the dense SVD of the equality
      Jacobian (8_2: 26 min). Next: sparse null-space or KKT-inertia
      computations, and smaller R (OBBT boxes) to shrink the margin terms.

44. **Sparse NLP-multiplier certificate: seconds on every reduced feeder,
    minutes up to 7023 buses.** `examples/oa/nlp_safe_certificate.jl`
    (`METHOD=sparse`, the default; `dense` kept for cross-checks).
    - **Null space.** A SuiteSparse QR with column pivoting gives
      AP = Q[R₁₁ R₁₂; 0 0], with dependent rows handled, and an explicit basis
      Z = P[−R₁₁⁻¹R₁₂; I]. It is not orthonormal, but w is then exactly the
      displacement of the nonbasic variables, so ‖w‖ ≤ R_w over those
      coordinates only: a smaller radius. M = ZᵀHZ is dense, of size
      nullity (8–912). The same factorisation corrects x* onto Ax = b.
      The null-space error margin uses ‖R₁₁⁻¹‖₂ estimated by power
      iteration (×10). That is **rounding-aware, not strictly rigorous**; a
      verified norm bound would close this.
    - **Rounding margin** ρ now uses the standard bound for L(x₀):
      γₙ(|x₀|ᵀ|H||x₀| + |q|ᵀ|x₀| + |c| + Σ|ν|(|a|ᵀ|x₀| + |rhs|)). The first
      version's ‖H‖R² term dominated on large cases.
    - **Results** (pf 0.9; certificate time only):

      | Feeders | certified gap % | time |
      |---|---|---|
      | 12 reduced ENWL feeders (5–538 buses) | 3.5e-8 – 2.3e-4 (8_2) | ≤ 3 s (8_2: 26 min dense) |
      | unreduced 309 / 602 / 991 buses | 1.7e-5 / 2.1e-5 / 2.6e-4 | 1–6 s |
      | unreduced 1491 / 2068 / 2903 / 4080 | 1.4e-3 / 1.1e-3 / 3.9e-3 / 1.1e-3 | 13–85 s |
      | unreduced 7023 (Network_8_Feeder_2) | 0.016 | 242 s |
      | 13_4 DER ×2 | 1.0e-5 | 5 s |
      | 2_4 / 8_2 DER ×2 | 24.9 / 61.7 (useless; λ_min < 0) | 1–3 s |

      On the large cases the null-space margin δ dominates (7023 buses: 6.9e-5
      of the 7.2e-5 gap in model units), so a tighter ‖R₁₁⁻¹‖ bound would help
      further. The certificate is far tighter than IVRSDP on every case
      except the negative-curvature ones, and needs no conic solve. 8_2
      under DER ×2 also has genuine negative curvature, consistent with its
      0.41% SDP gap.

45. **Certifiable network reduction: the 7023-bus original is certified
    lower-bounded to within 0.00023% of its candidate objective in 3 s (not a verified certificate; finding 48).** (`examples/oa/reduced_certificate.jl`)
    - **Soundness rule.** Certify on any model whose feasible set contains the
      projection of the original's, with the same objective:
      LB(reduced) ≤ OPT(reduced) ≤ OPT(original) ≤ f*(original). Mapping the
      original's KKT point exactly is unnecessary; the certificate's residual
      terms absorb any mismatch, and a dropped constraint that was active
      only weakens the bound.
    - **New reduction policy** `series_merge_policy=:exact_circuit` (with
      `allow_drop_bus_constraints=true`). It merges circuit-exact series
      chains (same linecode or inline impedance, no π shunts) and drops
      intermediate bus bounds, logged as `BUS_CONSTRAINT_RELAXED`.
      `reduction_report` now reports `relaxation_only`: true when only
      constraints were dropped, false for approximate merges or shunt and
      switch-limit drops. The existing `:exact` policy refuses every chain
      whose intermediate bus has bounds: almost all of them on ENWL
      (1491 → 1228 buses, versus 1491 → 109 with `:exact_circuit`).
    - **Results** (unreduced ENWL originals, pf 0.9; Ipopt tol 1e-10 on both
      models; certificate time only):

      | Original buses | reduced buses | OPT(reduced) − OPT(orig) | certified gap vs original % | certificate s | (direct, finding 44) |
      |---|---|---|---|---|---|
      | 309 | 51 | 2e-11 % | 1.8e-6 | 4.7 | 1.7e-5 % |
      | 602 | 77 | 4e-13 % | 1.7e-6 | 0.3 | 2.1e-5 % |
      | 991 | 52 | 5e-11 % | 7.7e-6 | 0.1 | 2.6e-4 % (IVRSDP fails here) |
      | 1491 | 109 | 2e-10 % | 2.9e-5 | 5.0 | 1.4e-3 % |
      | 2068 | 105 | −5e-10 % | 2.7e-5 | 0.2 | 1.1e-3 % |
      | 2903 | 315 | −8e-11 % | 7.3e-5 | 0.9 | 3.9e-3 % |
      | 4080 | 302 | 3e-9 % | 2.1e-5 | 0.9 | 1.1e-3 % |
      | 7023 | 538 | 1e-11 % | **2.3e-4** | **3.1** | 0.016 % in 242 s |

      The reduced optima equal the originals to solver tolerance, so the
      dropped intermediate bounds were inactive. The 7023 → 538 reduction
      reproduces the ENWL "reduced" network's size, and the ENWL
      simplification logs show only circuit-exact merges (no approximate
      events). The ENWL reduced files are therefore most likely relaxations
      of the originals too; an earlier remark that they were approximate was
      premature.
    - **Reductions not yet implemented** (all candidates for certification):
      exact merges across linecode changes (sum the impedance matrices into
      an inline Z; 4–25 refusals per feeder); exact two-port (Kron/ABCD)
      equivalents for chains with π shunts; Kron reduction of zero-injection
      buses of degree ≥ 3 (exact, but densifies meshed networks); neutral
      elimination at ideal grounds; and, specific to the certificate,
      dropping inactive inequality rows (zero multipliers, a relaxation) and
      a structure-aware sparse null-space basis instead of the dense
      R₁₁⁻¹R₁₂.


46. **The sparse bound gets a comparison-matrix ‖R₁₁⁻¹‖ bound and a Weyl eigenvalue margin (still not fully verified; finding 48):
    margins.**
    - **‖R₁₁⁻¹‖₂.** For triangular R, |R⁻¹| ≤ M(R)⁻¹ entrywise, with the
      comparison matrix M(R) (Higham, Accuracy and Stability, Thm 8.12), so
      ‖R⁻¹‖₂ ≤ √(‖M⁻ᵀe‖∞‖M⁻¹e‖∞). That is two sparse triangular solves on
      non-negative data (no cancellation; a (1 + 4r·eps) factor). It replaces
      the power-iteration estimate, which varied from run to run (2.3e-4 vs
      1.45e-5 % on the same case). The null-space error now uses the true
      residual ‖R₁₁T − R₁₂‖ in R coordinates (feasible d satisfies
      R₁₁d_B = (Qᵀe₀)₁ − R₁₂w).
    - **Eigenvalue margin.** By Weyl, λ_min(exact ZᵀHZ) ≥ λ_min(computed) −
      (n+2)eps‖|Z|ᵀ|H||Z|‖_F − 10·k·eps·‖M‖.
    - **The bound is not pessimistic on these factors:** ‖R₁₁⁻¹‖ ≤ 7 (23_3),
      116 (13_1), 209 (3_2), 702 (13_4), 362 (2_4), 1180 (8_2). Certified
      gaps: 13_1 9.8e-6 %, 3_2 5.1e-6 %, 13_4 5.8e-6 %, 2_4 8.5e-6 %, 8_2
      1.5e-5 % (the then `rigorous=true` flag overclaimed; finding 48). Through the reduction pipeline:
      7023-bus original 1.46e-5 % (certificate 5.7 s, total 50 s), 991-bus
      original 6.8e-6 % (0.1 s / 1.2 s).

47. **Related work for the NLP-multiplier certificate (quick literature
    check, 2026-12-08).** The core idea is known:
    - Molzahn, Lesieutre and DeMarco, "A Sufficient Condition for Global
      Optimality of Solutions to the Optimal Power Flow Problem"
      (https://molzahn.github.io/pubs/molzahn_lesieutre_demarco-global_optimality_condition.pdf):
      a test from the KKT conditions of the SDP relaxation's dual, fed with a
      local OPF solution's Lagrange multipliers. It is sufficient, not
      necessary, and much faster than solving the SDP.
    - Xu, Ma, Molzahn, Hijazi and Josz, determinant relaxation hierarchy for
      verifying candidate solutions (https://arxiv.org/abs/2101.00621); it
      cites the KKT check as needing only a sparse Cholesky factorisation
      (up to two orders of magnitude faster than the Shor relaxation).
    - Zhou and Low (radial OPF: the exactness condition implies that every
      local optimum is global); Zhou's Caltech thesis extends exactness and
      global optimality to unbalanced multiphase networks.

    Not found in that check, and so candidate contributions here: a
    rounding-safe certified lower bound with verified margins (not a
    pass/fail PSD test) that degrades gracefully; the IVR 4-wire formulation
    with explicit neutrals; certification through relaxation-only network
    reductions (`:exact_circuit`); and 7023-bus multiconductor scale. A
    proper literature review is still needed before claiming novelty.


48. **Correction: what findings 42–46 prove and what they don't.** A review of
    the prototype for a fully verified implementation
    (frederikgeth/BMOPFTools.jl#590) identified overclaims here. The bound
    is correct in exact arithmetic for the stated quantities, but:
    - **The upper bound is unverified.** Every "certified gap" in findings
      42–46 compares the lower bound with the *candidate's* objective. A
      candidate that is infeasible within solver tolerance can show a zero gap
      (e.g. min x on [0, 1] with εx ≥ ε, at x = 0). Certifying global
      optimality needs a verified feasible witness (verified upper bound)
      as well: LB ≤ OPT ≤ UB.
    - **Not fully verified rounding.** The sparse null-space residual is
      measured in approximate QR coordinates (Q's rounding not covered); the
      rounding margin ρ uses magnitudes of the *assembled* coefficients, which
      misses cancellation during assembly; the box comes from IVROA's bound
      pipeline, whose implications from quadratic rows are not proved on the
      stored coefficients (#590 shows a `prevfloat` example where such an
      implication is false). The former `rigorous` flag (true whenever the bound
      was finite) overclaimed; it is now `verified=false`,
      `upper_bound_verified=false`.
    - **The reduction is not bit-exact.** `:exact_circuit` rebuilds merged
      impedances in floating point (`fl(0.1·3)` differs from the sum of two
      stamped segments), so transferring the bound to the original needs a
      verified mapping or a conservative relaxation.
    - **What stands:** the method, the numerical evidence that the local
      optima are (very likely) globally optimal on the base ENWL feeders, the
      speed, and where it fails (negative curvature under heavy DER export).
      Read the reported gaps as high-quality numerical estimates.

49. **Bespoke box-product cuts on the negative-curvature case: from useless
    to 3.0% in 3 s, about IVROA strength, far from the chordal SDP.**
    (Numerical experiment, not verified; reduced 2_4 under DER ×2.)
    - **Idea.** Valid redundant cuts gᵢ(x) = (xᵢ − lᵢ)(uᵢ − xᵢ) ≥ 0 on the box
      enter the Lagrangian with βᵢ ≥ 0. The reduced Hessian becomes
      M(β) = ZᵀHZ + 2Z_Sᵀdiag(β)Z_S, at a price βᵀg(x₀). When M(β) ≻ 0, the
      quadratic is minimised exactly over the affine set:
      LB(β) = L(x₀) − comp − βᵀg − ½r(β)ᵀM(β)⁻¹r(β). That is concave in β, with
      gradient −gᵢ + dgᵢuᵢ + uᵢ² (u = Z_S M⁻¹r).
    - **First attempt** (an SDP over 150 cuts via JuMP): the dense 346×346 PSD
      constraint with about 9M terms never finished (hours). **Second attempt**
      (projected gradient ascent with Cholesky backtracking, all 3504
      finite-box variables as candidates, dense k = 346): converges in 3.2 s.
      Every negative direction is covered by the cuts (‖Z_S v‖ = ‖Z v‖).
    - **Result:** the gap to the candidate drops from 39% (uniform start) to
      **3.04%**, with 1895 active cuts (under-converged: the true optimum is
      1.03%, finding 51). That compares with the plain multiplier
      bound (24.9%, useless), IVROA line PSD (3.08%) and the chordal IVRSDP
      (0.179%).
    - **Reading:** diagonal box-product cuts recover roughly IVROA-level
      strength and miss the multi-coordinate coupling that the chordal SDP's
      cliques provide, the same diagnosis as finding 35. Next candidates for
      bespoke strengthening: off-diagonal bound products
      (xᵢ − lᵢ)(uⱼ − xⱼ) ≥ 0 on pairs from the negative eigen-directions, or
      reusing chordal-SDP clique duals as multipliers.

50. **Bound-product pair cuts add nothing to the first-order bespoke bound:
    its optimum sits on the PSD boundary. Reaching SDP strength means solving
    an SDP, which IVRSDP already does.** (Numerical experiment, reduced 2_4
    under DER ×2.)
    - **Setup.** The four valid products of each pair of boxed variables,
      (xᵢ−lᵢ)(xⱼ−lⱼ), (uᵢ−xᵢ)(uⱼ−xⱼ), (xᵢ−lᵢ)(uⱼ−xⱼ), (uᵢ−xᵢ)(xⱼ−lⱼ) ≥ 0, each
      contribute ±β(zᵢzⱼᵀ + zⱼzᵢᵀ) to M(β), with gradient
      −c + dᵀy − ½yᵀDy (y = Z M⁻¹ r). Pairs are taken among the top K
      variables by negative-direction energy.
    - **From a uniform start** the ascent stalled (15.5% at K=30, 21.4% at
      K=60, worse than diagonal-only), which is an optimiser failure. **Warm-
      started** from the diagonal optimum (3.04%), with a cheap K×K block
      update, no pair ever activates (K = 30, 60, 120; 1740–28560 pair cuts).
    - **Why.** At the diagonal optimum λ_min(M) ≈ 2e-14: the optimum lies on
      the PSD boundary, M⁻¹ is huge, and the analytic gradient (up to +0.39 for
      1734 pairs) holds only for steps ≪ 1e-14. Real steps of 1e-8 – 1e-4 along
      the best pair *lower* the bound. Moving jointly along the boundary needs
      an SDP solve. In the original coordinates that SDP is a Shor relaxation
      with RLT cuts and chordal sparsity, i.e. essentially IVRSDP, which
      certifies 0.179% in about 8 s here.
    - **Conclusion for the bespoke line.** Cheap first-order multipliers on
      single-variable box-product cuts take a useless multiplier bound to
      about IVROA strength (3.04%) in 3 s. Beyond that, the right tool for
      negative-curvature cases is the chordal SDP (IVRSDP, certified). The
      post-solve multiplier bound covers the cases where ZᵀHZ ⪰ 0, and the
      relaxations the rest, as in BMOPFTools#590's `:bounded` path.

51. **Correction to findings 49–50: the bespoke bound was under-converged; the
    true diagonal box-product bound on 2_4 DER ×2 is 1.03%, not 3.04%. Branching
    on the top 1–3 negative-curvature coordinates does not improve it.**
    (Numerical experiment, not verified; reduced 2_4 under DER ×2; scratch
    script, not in the repo.)
    - **Optimiser.** Four first-order/Newton variants of the concave dual
      max_β LB(β) stopped at four different root values (3.04%, 3.73%, 4.07%,
      6.8%). A log-barrier interior point on
      LB(β) + τ(Σ log βᵢ + log det M(β)), with Hessian
      −DKD − τ(4K∘K + diag(β⁻²)), K = Z_S M⁻¹ Z_Sᵀ, D = diag(dg + 2y), τ from
      1e-2 to 1e-13, gives **1.03%** on both the raw and the
      interval-propagated box. The 3.04% of finding 49 sat on the PSD boundary
      because projected gradient cannot move along it, so finding 50's "pairs
      add nothing" was measured from a non-optimal point and is unresolved.
    - **Cost.** Dense K over all ~3500 boxed variables: 4–6 min per node
      (IVRSDP certifies 0.179% in about 8 s).
    - **Branching.** Split the boxes of the top m coordinates at their midpoints
      (m = 1, 2, 3, so 2, 4 and 8 children). In each child: tighten bounds in
      the NLP and re-solve with tight Ipopt, propagate intervals through the
      linear equalities, recompute the bound. Global LB = min over children.
      | m | curvature-ranked | widest boxes |
      |---|---|---|
      | 0 | 1.03% | 1.03% |
      | 1 | 1.05% | 1.05% |
      | 2 | 1.07% | 1.07% |
      | 3 | 1.03% (children 0.79–1.03%) | 1.14% (children 0.89–1.14%) |
      No child was unresolved or pruned. Both rankings pick the same first two
      variables (state[1519], real and imaginary parts).
    - **Reading.** (i) The bound is not monotone under branching: each child
      uses its own NLP solution and multipliers, and those can be worse than
      the parent's (a child could also take the max with the parent's
      multipliers). (ii) Negative-curvature energy is spread out (top
      coordinates 12, 12, 12, 11), so halving 1–3 boxes barely moves the gap;
      only the best children reach 0.8%. (iii) Diagonal box-product cuts
      with properly converged multipliers sit between IVROA (3.08%) and IVRSDP
      (0.179%). At current cost they are not competitive with IVRSDP as a
      bound, and curvature-guided branching on a few coordinates is not a
      shortcut to closing the gap.

52. **Verified upper bound: an exactly feasible point next to Ipopt's candidate,
    with a rigorous objective bound, on every reduced ENWL feeder tested,
    including DER ×2, in ≤ 95 s.** Together with a lower bound this brackets
    the global optimum: LB ≤ OPT ≤ UB. (`verified_upper_bound`,
    `src/certificates/verified_upper_bound.jl`; verified relative to the stored
    JuMP model, see below.)
    - **Method.** Controls (fixed and explicitly bounded variables) are pinned
      at the candidate, clamped exactly into their bounds. On these models that
      leaves a square system: for 2_4, 4134 dependent variables and 3846 linear
      + 288 quadratic equalities, 1-norm condition number about 1.5e3. Newton refinement
      (sparse LU) brings the residual to about 2e-16. A Krawczyk test
      K(X) = x̃ − CF(x̃) + (I − CJ(X))(X − x̃) ⊂ int X then proves a unique zero
      in X. C = J⁻¹ is dense, and J(X) is enclosed exactly for quadratics. Every
      quadratic inequality and the objective are bounded over X by
      f(x̃) + |∇f|ᵀr + Σ|aᵢⱼ|rᵢrⱼ. Rounding uses a-priori γ_k bounds for IEEE
      round-to-nearest (dense products via γ_n|C||J|), with no directed rounding.
      If an inequality has no slack, the limits are shifted inward by δ, the
      NLP is re-solved and the limits restored. That fallback was never needed
      here, so it is untested on real cases.
    - **Results** (reduced ENWL, tight Ipopt):
      | case | n_dep | radius | min slack | UB − cand (rel) | time | [LB, UB] gap |
      |---|---|---|---|---|---|---|
      | 9 base feeders (23_3 … 3_2) | 76–2400 | ≤ 1e-12 | 0.10–0.17 | 7e-11 – 1.6e-8 | ≤ 1.7 s | 4e-8 – 1.7e-5% |
      | 2_4 base | 4134 | 2.4e-13 | 0.076 | 7.7e-9 | 8.2 s | 9.3e-6% |
      | 13_4 base | 3272 | 2.0e-13 | 3.9e-10 | 2.5e-9 | 4.2 s | 6.0e-6% |
      | 8_2 base | 9358 | 4.7e-13 | 0.12 | 1.6e-8 | 95 s | 1.6e-5% |
      | 2_4 DER ×2 | 4134 | 2.7e-13 | 6.6e-11 | 6.3e-10 | 9.1 s | multiplier LB useless; IVRSDP ≈ 0.18% |
      | 8_2 DER ×2 | 9358 | 5.1e-13 | 7.6e-12 | 1.8e-9 | 95 s | multiplier LB useless |
      LB in the [LB, UB] column is the multiplier bound (finding 46: rounding-aware,
      not fully verified). The verified UB lies 1e-10 – 2e-8 (relative) above
      Ipopt's objective, which is the cost of exact feasibility. Active limits
      keep a slack of 7e-12 – 4e-10 because Ipopt stops slightly inside the
      feasible region; the Krawczyk radius (≈ 1e-13) is far smaller.
    - **Evidence level.** `verified=true` means: an exactly feasible point of
      the model *as stored in JuMP* exists in the box, and its objective is
      ≤ UB, assuming a-priori IEEE error bounds and BLAS that obeys the
      classical γ_n bound. Not verified: the network-to-model mapping (incl.
      JuMP's constant normalisation), the SI scale factor, and the
      implementation (not independently audited). The function returns this
      list as `assumptions`.
    - **Limits.** The dense inverse is O(n_dep³) (95 s at 9358). A sparse
      Krawczyk (verified ‖J⁻¹‖ bound without forming C, or block structure)
      would be needed beyond about 12k dependent variables. The square
      structure relies on every bounded variable being a control; a model
      with bounds on state variables would need those bounds checked over the
      box, which is easy, and a different choice of independent set.
    - **What it changes.** On the base feeders, the multiplier LB and the
      verified UB now bracket the optimum within 2e-5% from one Ipopt solve.
      That is the "certificate of global optimality" finding 48 said we did not
      yet have, still with the stated assumptions and the unverified LB steps.
      Under stress the UB is still verified, and the LB has to come from
      IVRSDP's safe bound.

53. **One call brackets the optimum: 15 of 17 reduced ENWL cases close to
    ≤ 1.7e-5% from the multiplier LB alone. The two negative-curvature stress
    cases get a 0.18% / 0.41% bracket from IVRSDP's safe bound.**
    (`global_optimality_bracket`, `src/certificates/bracket.jl`.)
    - **Flow.** Solve IVRNLP. Compute the multiplier LB (it needs the solve's
      duals, so it goes before the UB, which may re-solve). Compute the
      verified UB. Only if the bracket is wider than `gap_tolerance` (default
      1e-4%) and a relaxation optimizer is given, run `certified_portfolio`
      (IVRSDP by default) and keep the larger LB. Every result reports
      `lower_source`, `lower_evidence` (`:rounding_aware` / `:safe_conic`),
      `upper_evidence` (`:verified_model_relative`), `fully_verified=false`
      and the list of unverified steps of both bounds.
    - **Results** (tight Ipopt, Clarabel):
      | cases | status | gap | LB from | time |
      |---|---|---|---|---|
      | 12 base feeders | closed | 4e-8 – 1.7e-5% | multiplier | 0.1–10 s (8_2: 97 s, dense UB) |
      | 13_4, 18_9, 13_1 DER ×2 | closed | 7e-7 – 6.5e-6% | multiplier | 0.6–4.9 s |
      | 2_4 DER ×2 (λmin −0.19) | open | 0.179% | IVRSDP | 52 s |
      | 8_2 DER ×2 (λmin −1.45) | open | 0.408% | IVRSDP | 190 s |
    - **Reading.** Hidden convexity (ZᵀHZ ⪰ 0) holds on most stress cases too,
      so the cheap path covers 15/17. The two open cases are exactly the
      negative-curvature ones of findings 35 and 49–51, and there the gap is
      IVRSDP's relaxation gap. The UB costs more than the LB on large feeders
      (dense Krawczyk, 93 s on 8_2), so a sparse Krawczyk is now the main
      speed item.

54. **Sparse existence test: the verified UB now takes ≤ 1.1 s on every reduced
    ENWL feeder and on the 907-bus lvtestcase (10,994 dependent variables).
    8_2 drops from 95 s to 0.8 s.** (`verified_upper_bound(...; krawczyk=:sparse)`,
    the first choice under the default `:auto`.)
    - **First attempt: failed.** Use the sparse LU implicitly as the Krawczyk
      preconditioner and bound |(LU)⁻¹| by comparison matrices M(U)⁻¹M(L)⁻¹
      (Higham Thm 8.12). UMFPACK's fill and cancellation make that bound grow
      exponentially: on 5_6 the bound on |CF| is already 0.05 (dense: 1e-13), and the
      iteration diverges to Inf.
    - **Norm-based contraction (works).** Scale exactly by powers of two,
      J̃ = Dr J Dc. A sparse Cholesky of fl(J̃ᵀJ̃) − cI that succeeds gives
      λmin(J̃ᵀJ̃) ≥ c − γ_{k+1}‖L‖_F² − (error of forming J̃ᵀJ̃) − (shift
      rounding) (Demmel's backward error; cf. Rump, BIT 2006). Hence
      β ≥ ‖J̃⁻¹‖₂, after subtracting ‖J̃err‖₂. F is quadratic, so the Jacobian
      is Lipschitz with L = √Σ_k Dr_k²‖Dc Q_k Dc‖_F². If 4β²L‖F̃‖ < 1, the
      simplified Newton map contracts the ball of radius ρ = 2β‖F̃‖ (Banach), so
      a unique zero has |x_i − x̃_i| ≤ Dc_i ρ. c comes from 30 steps of inverse
      iteration with the LU. No dense matrix is formed.
    - **Results** (sparse only):
      | case | n_dep | radius | time (dense) |
      |---|---|---|---|
      | 12 reduced base feeders | 76–9358 | 1e-12 – 1.1e-10 | ≤ 0.8 s (≤ 95 s) |
      | lvtestcase t500 / t1000 | 10994 | 1.2e-10 / 1.3e-10 | 1.1 / 0.4 s (–) |
      | 2_4 DER ×2 | 4134 | 6.4e-11 | 1.5 s, fallback δ = 1e-9 |
      | 8_2 DER ×2 | 9358 | 1.9e-10 | 5.8 s, fallback δ = 1e-8 |
      The norm bound gives radii 10–400× larger than dense Krawczyk, still far
      below the slack of inactive limits. On the stress cases it exceeds the
      thin slack of the active limits (7e-12 – 7e-11), so the inward-shift
      fallback runs. That costs a warm re-solve and raises the UB by about
      1e-9 – 6e-9 relative. The [LB, UB] gaps of findings 52–53 are unchanged
      to 3 digits.
    - **Bug found and fixed.** The fallback re-read `JuMP.value` after
      restoring the limits, which drops the solution (`OptimizeNotCalled`).
      Values are now captured before the restore. After a fallback the build's
      model has no solution and must be re-solved (documented, tested).

55. **A lower bound with no null-space basis, partly successful: it is verified
    except for the box, but 10–30× looser than the multiplier bound, and it
    fails on 13_4 and the 907-bus cases.** (`verified_lower_bound`,
    `src/certificates/verified_lower_bound.jl`.)
    - **Construction.** ℓ = f − Σyᵢ(gᵢ − bᵢ) + (ρ/2)‖Ax − b‖² over all rows,
      including bounds and fixed variables, is ≤ f on the feasible set. With
      W = diag(d̂) (powers of 4, d̂ ≥ max(|H_ρ,ii|, 1)) and a shift δ̂ on the
      boxed coordinates, a successful sparse Cholesky of
      fl(S H_ρ S + δ̂D − (δ̂/2)I) certifies λmin ≥ η > 0. It does so after
      subtracting Demmel's γ_{k+1}‖|L||Lᵀ|‖∞, the assembly error and the shift
      rounding. Then OPT ≥ ℓ(x₀) − ½‖S∇ℓ‖²/η − (δ̂/2)Σ d̂ᵢ distᵢ². ℓ and ∇ℓ
      carry a-priori γ_K enclosures. This removes the QR-coordinate and
      assembly gaps of finding 48. The box is still IVROA's, which uses network
      metadata.
    - **Results** (bracket panel, against the verified UB):
      | cases | verified LB gap | multiplier LB gap |
      |---|---|---|
      | 10 base feeders (23_3 … 2_4) | 9e-6 – 2e-4% | 4e-8 – 1.7e-5% |
      | 8_2 base | 3.0e-3% | 1.6e-5% |
      | 13_1, 18_9 DER ×2 | 4–5e-6% | 7–8e-7% |
      | 13_4 base, DER ×2 | no certificate (ρ ≤ 2⁴⁰, δ̂ ≤ 1e-11) | 6e-6% |
      | lvtestcase t500 / t1000 | 1.2e4% / 2.8e3% | 1.7e-6% / 1.0e-6% |
    - **Why.** The rounding margin has to hold in every scaled coordinate, so
      the shift is uniform after scaling. Its cost
      ½δ̂Σ d̂ᵢ distᵢ² grows with ρ‖A_col‖²·(box width)². On t1000, ρ ≈ 2e6 is
      needed, and the shift costs 80 model units against an objective of 2.9.
      The null-space bound pays for curvature only on the nullity-dimensional
      subspace, so it does not have this problem. The box matters less than
      the shift.
    - **Status.** `global_optimality_bracket` now evaluates both post-solve
      bounds by default (`lower_methods=(:verified, :multiplier)`) and reports
      which won and its evidence level. The multiplier bound wins on every case
      here, so `lower_evidence` stays `:rounding_aware`. Ways to reduce the
      shift cost, not tried yet: shift only along an approximate null-space
      directions with verified complement, per-row penalty weights, or verify
      the multiplier bound's QR residual directly.
    - **Verified box (also not done).** Interval propagation on the stored rows
      with outward rounding leaves load currents unboxed (4 on 23_3, 116 on 2_4).
      Boxing them needs the P/Q-pair rule |I| = |S|/|U|min against a matched
      voltage-magnitude row, i.e. structure proposed from metadata and checked
      exactly on the stored coefficients.

56. **Cheaper and tighter IVRSDP bounds: rebuilt multipliers, the explicit dual
    in Mosek, and dispatch-dependent current limits.** (`multiplier_bound`,
    `sdp_lower_bound`, `dispatch_secants`; `examples/oa/sdp_lower_bound_panel.jl`.)
    - **Rebuilt multipliers.** Most of the earlier "safe" loss did not come from
      the relaxation. The solver's PSD multipliers were kept fixed and the
      residual was charged against the box. Absorbing it in the PSD multipliers
      and charging only their negative eigenvalues removes that loss without
      an LP repair, at 0.001–0.05 s per bound. It is evaluated in ordinary
      double precision, without rounding error terms.
    - **Form.** Mosek is accurate on the explicit dual with shared clique
      entries and tolerance 1e-10. On 13_4 base the gap is 5e-4 %, against
      1.7e-2 % for the same model passed as built. Clarabel loses accuracy with shared
      entries on 18_9 and does better on linked cliques.
    - **Dispatch secants.** With binding thermal limits the relaxation let a
      curtailed generator keep a large current. Two linear rows per phase
      limit |I|² by the dispatch and cut the largest gaps by a factor of 2.6 to 7.5.
    - **Results with Mosek**: 12 reduced ENWL feeders, four scenarios (base,
      DER ×2, DER ×2 with i_max ×0.8, load ×1.2). 46 of 48 cases have a local
      reference; no bound lies above it. In 43 of them the gap is at most
      4.5e-3 %. The other three, and their gaps without the secants:
      | case | gap | without secants | solve time |
      |---|---|---|---|
      | 2_4 DER ×2 | 0.044% | 0.177% | 3.6 s |
      | 8_2 DER ×2 | 0.129% | 0.348% | 9.6 s |
      | 8_2 DER ×2, i_max ×0.8 | 0.116% | 0.298% | 11.3 s |
      Model building takes 4 s on 2_4 and 11 s on 8_2, about as long as the solves.
    - **Results with Clarabel** (13_1, 18_9, 19_4, 3_2, 2_4): 0.045% on 2_4
      DER ×2, otherwise 2e-5 to 4.1e-3 %, in 1–12 s. This is with static
      regularization 1e-5; with 1e-7 the worst of the others was 2.4e-2 %.
    - **A solver's dual objective is not a bound.** Mosek's lies above the local
      optimum in 34 of the 46 cases, by up to 2e-4 %. BranchFlowSDP's on 18_9
      base was above it by up to 0.27%, depending on the options.
    - **Why BranchFlowSDP was weaker on 2_4 DER ×2** (1.78% against 0.18%).
      Matrix KCL ties V Iᴴ across a bus but leaves the current Gram of each
      line separate. One PSD block per bus over all incident currents
      (`bus_current_moments=true`) brings the gap to 0.63%, the same as IVRSDP
      without its derived current bounds. The secants alone give 0.25%, both
      0.036% (solver values; safe bounds 0.264% and 0.079% with the secants). The blocks take about three times the solve time, so they
      are off by default; the secants are on.
    - **Reuse across loads.** The multipliers of one solve, evaluated on the
      same network with other loads (12 feeders, base and DER ×2; no solve):
      the median loss is 2 W at ±5 % load and 33 W at ±20 %. The worst cases are
      1.1 kW and 4 kW at −5 % and +5 %, and 21 kW at +20 % (13_4 base).
      Rows must be matched by their coefficients, because their order changes
      with the data: matching by position loses megawatts.
    - **Reference error.** Ipopt relaxes limits by 1e-8 by default
      (`bound_relax_factor`), which put local objectives up to 2.6e-6 % too low.
      The panels now set it to 0. Tiny negative gaps in earlier panels may come
      from this.
    - **Limits of the evidence.** One feeder family without delta devices, one
      objective, one machine under varying load, and local references that are
      not proven feasible.
57. **On earthed four-wire MV/LV networks the sparse basis was wrong, and IVRSDP
    was not a relaxation there.** Earlier panels used low-voltage feeders only.
    - **Fault.** Entries of the sparse QR null-space basis reached 1e20 to 1e27 on
      four earthing variants of an 80-bus feeder and on a 545-bus MV/LV feeder.
      Clique coordinates chosen from it could not represent physical states:
      against a basis refined in 256-bit arithmetic, the worst relative error was
      1.0 or more, in 24 of 70, 20 of 68, 38 of 61, 24 of 37 and 188 of 447
      cliques. Bounds from such a model are not certified. None of those
      seen lay above the local optimum; most were very loose.
    - **Fix.** Sparse LU with partial pivoting when QR entries exceed 10. Entries
      are then at most 2 and the worst error is 1.1e-11 (545 buses) or 2e-14 (the others).
      UMFPACK's singleton elimination is switched off, because it accepts tiny
      pivots. All 128 reduced ENWL feeders have entries of 1 and residuals near
      1e-16. They keep the QR basis, so earlier results on them are unaffected.
    - **Bounds after the fix**, package defaults: SWER 2e-7 % (Mosek) and 5e-7 %
      (Clarabel), before that above 100% in most settings. MEN 0.9% and PME 3.7%
      with Clarabel at the load-based `s_base`, 21% and 20% at 1 MVA; TT 275% and 4.2%.
      Mosek does not solve these three.
    - **Current units.** See finding 58.
    - **Open: missing magnitude bounds.** With line charging, or an isolated
      neutral (IT), only part of the state gets a magnitude bound (142 of 666
      on IT), and the safe bound is then `-Inf` even for an `OPTIMAL` solve.
      Resolved for this feeder in finding 59.
58. **Current units from ampacity help Clarabel on MV/LV networks, except TT.**
    `state_scaling=:ampacity` takes the current unit of a low-voltage zone from
    its line ratings; `s_base` then sets the medium-voltage zone only. Gap in %
    on the 80-bus feeder of finding 57, `:voltage_region` → `:ampacity`:

    | `s_base` | MEN | PME | TT | SWER |
    |---|---|---|---|---|
    | 10 kVA | 83.5 → 83.5 | 100 → 100 | 1710 → 1710 | 1.4e-6 → 1.4e-6 |
    | 21–24 kVA | 0.926 → 0.926 | 3.66 → 3.66 | 275 → 275 | 5.4e-7 → 6.4e-7 |
    | 0.4 MVA | 0.020 → **5.7e-5** | 4.75 → **0.011** | 7.43 → 1.97 | 2.6e-5 → 2.9e-6 |
    | 1 MVA | 20.8 → **2.3e-4** | 20.2 → **3.2e-4** | 4.21 → 3.24 | 2.9e-3 → 2.9e-7 |
    | 2 MVA | not run → 4.7e-4 | not run → 0.031 | **4.1e-5** → 270 | 0.012 → 1.8e-6 |

    - At 24 kVA and below the two scalings nearly coincide, so the gain needs a
      medium-voltage `s_base`.
    - Mosek solves SWER with both scalings and fails on MEN, PME and TT with
      both, at 0.4, 1 and 2 MVA.
    - The current unit is unchanged on all 128 reduced ENWL feeders, because
      each is one zone with the source in it.
    - It stays opt-in: TT is erratic, and this is one feeder in four earthing
      variants with one objective.
59. **The missing magnitude bounds with line charging came from the propagation,
    not from missing limits.** (`_sdp_limit_inverse`; issue 31.)
    - **Cause.** Propagation uses one row at a time and needs all but one of its
      coordinates bounded. With charging, the limit on a line-end current contains
      a series current and several voltages, so on a four-wire zone it never
      starts. Taken together, the same rows do bound every coordinate.
    - **Fix.** When propagation stalls, bound all coordinates with a left inverse
      of the scaled limit rows on the null space of the equations, then propagate
      again. The inverse's error and the rounding are part of the bound.
    - **Result.** The IT feeder of finding 57 (80 buses, with charging) goes from
      142 to 666 of 666 bounded magnitudes, and from `-Inf` to a gap of 9.2e-5 %
      (`s_base` 0.4 MVA) and 7.2e-5 % (1 MVA) with Clarabel and
      `state_scaling=:ampacity`. The local solution lies within all magnitudes.
    - **No change elsewhere.** Magnitudes and entry boxes are identical on the
      other eight earthing variants and on the six reduced ENWL feeders compared.
    - **Trap.** The zero sequence of a balanced source is a cancelled sum: its
      computed value, 1e-16, is rounding error. Used as a limit and inverted, it
      made voltages' bounds up to 4% too small, so the box was invalid. The
      resulting lower bound still looked right. Only lifting an AC point into the
      box showed the fault, so test boxes that way.
    - **Limits of the evidence.** One real feeder and small synthetic ones, one
      objective, and local solutions that are not proven feasible.
    - **An isolated neutral without charging** is a different case: the voltage of
      the whole zone to ground is truly free, so no bound exists. Where no limit,
      power or cost sees it, IVRSDP now sets one terminal of the zone to zero,
      which changes neither currents nor the optimal value
      (`_sdp_floating_zones`). On a synthetic IT feeder with 16 low-voltage sections
      the gap is 2.6e-5 % instead of an infinite one. Otherwise `missing_limits` names the zone.
