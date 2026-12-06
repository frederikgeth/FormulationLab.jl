# IVROA panel: examples/oa/results/oa_panel_large_obbt_rltcomb_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.17 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.365 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.776 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.00777 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0789 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.17 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 623.9 |
| network_2_Feeder_4.json | 241 | 0.365 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 652.0 |
| Network_8_Feeder_2.json | 538 | 0.776 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 703.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.00777 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 610.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.0789 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 612.6 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.966* |
| network_2_Feeder_4.json | 241 | -13140.9 | ITERATIO |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.545* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.00678* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0786* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 605.18+18.70 |
| network_2_Feeder_4.json | 241 | -13140.9 | 605.48+46.49 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 616.46+87.10 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 605.70+4.92 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 606.73+5.86 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none

