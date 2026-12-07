# IVROA panel: examples/oa/results/oa_panel_large_obbt_auto_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.973 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.294 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.444 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.000221 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.000349 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.973 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 624.5 |
| network_2_Feeder_4.json | 241 | 0.294 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 269.4 |
| Network_8_Feeder_2.json | 538 | 0.444 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 565.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.000221 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 122.5 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.000349 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 109.7 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.963* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.272* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.439* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.000109* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.000294* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 605.72+18.77 |
| network_2_Feeder_4.json | 241 | -13140.9 | 240.04+29.32 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 434.74+131.08 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 117.56+4.92 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 104.93+4.77 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
