# IVROA panel: examples/oa/results/oa_panel_large_obbt_rank10_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.508 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.302 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.465 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.000154 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.00823 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.508 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 43.7 |
| network_2_Feeder_4.json | 241 | 0.302 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 47.2 |
| Network_8_Feeder_2.json | 538 | 0.465 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 198.5 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.000154 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 32.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.00823 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 34.3 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.497* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.288* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.446* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 5.29e-05* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.00804* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 21.87+21.79 |
| network_2_Feeder_4.json | 241 | -13140.9 | 39.15+8.04 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 80.44+118.07 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 28.08+4.71 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 26.52+7.77 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
