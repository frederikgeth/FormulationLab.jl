# Duplicate-row merging and Mosek form (2026-12-06)

`examples/oa/compare_row_merging.jl network_13_Feeder_1,network_18_Feeder_9`, exact
grounds, 1 thread, 120 s. raw = Mosek primal objective; safe = certified bound;
viol = rows violated by > 1e-6 (count / max). Gaps in % of the local IVRNLP optimum.

| Feeder | Config | merge | form | status | raw % | certified % | viol |
|---|---|---|---|---|---|---|---|
| 13_1 | default | no | 1 | OPTIMAL | 7.596 | 7.596 | 645 / 1.5 |
| 13_1 | default | no | 2 | SLOW_PROGRESS | 6.555 | 8.414 | 0 |
| 13_1 | default | yes | 1 | OPTIMAL | 7.493 | 7.495 | 532 / 1.0 |
| 13_1 | default | yes | 2 | SLOW_PROGRESS | 6.501 | 8.558 | 0 |
| 13_1 | line-cone | no | 1 | SLOW_PROGRESS | 2.490 | 2.518 | 156 / 1.0 |
| 13_1 | line-cone | no | 2 | SLOW_PROGRESS | 2.372 | 6.643 | 4 / 1.6e-5 |
| 13_1 | line-cone | yes | 1 | SLOW_PROGRESS | 3.003 | 3.013 | 2848 / 2.9 |
| 13_1 | line-cone | yes | 2 | SLOW_PROGRESS | 2.349 | 5.658 | 2 / 1.4e-5 |
| 18_9 | default | no | 1 | OPTIMAL | 3.257 | 3.259 | 450 / 0.19 |
| 18_9 | default | no | 2 | SLOW_PROGRESS | 1.859 | 10.277 | 0 |
| 18_9 | default | yes | 1 | OPTIMAL | 3.679 | 3.680 | 478 / 0.44 |
| 18_9 | default | yes | 2 | SLOW_PROGRESS | 1.308 | 11.523 | 0 |
| 18_9 | line-cone | no | 1 | SLOW_PROGRESS | 1.280 | 1.285 | 385 / 2.8 |
| 18_9 | line-cone | no | 2 | SLOW_PROGRESS | 1.231 | 3.488 | 0 |
| 18_9 | line-cone | yes | 1 | SLOW_PROGRESS | 1.555 | 1.557 | 3921 / 5.8 |
| 18_9 | line-cone | yes | 2 | SLOW_PROGRESS | 1.214 | 3.834 | 0 |

Merging removed 1087–2332 rows (953–1728 groups); the exact optimum stays
contained. Form-2 points with no violations bound the relaxation optimum from
above, so the true relaxation gap is bracketed by (best feasible raw, best
certified): 13_1 line-cone [2.35, 2.52], 18_9 line-cone [1.21, 1.29].
The form-2 raw values are taken to 1e-6 feasibility, not certified.
