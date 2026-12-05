# IVROA panel: examples/oa/results/oa_panel_large_linecone_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.39 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.574 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 11.3 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 3.93e+03 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.193 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.39 | default+linecone/mosek | 20.6 |
| network_2_Feeder_4.json | 241 | 0.574 | default+linecone/mosek | 34.5 |
| Network_8_Feeder_2.json | 538 | 11.3 | default+linecone/mosek | 145.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 3.93e+03 | default+linecone/mosek | 23.2 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.193 | default+linecone/mosek | 38.3 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.15* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.573* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.193* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | -556* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.174* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.47+20.16 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.72+33.83 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 1.97+143.59 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.07+21.17 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 1.99+36.28 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
