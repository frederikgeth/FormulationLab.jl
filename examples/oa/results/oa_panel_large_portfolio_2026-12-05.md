# IVROA panel: examples/oa/results/oa_panel_large_portfolio_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | net+minor/mosek | default/mosek | default+linecone/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 2.83 | 2.72 | 1.39 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.874 | 0.863 | 0.574 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 8 | 21.6 | 11.3 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 1.24 | 0.29 | 3.93e+03 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 1.38 | 0.351 | 0.193 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.39 | default+linecone/mosek | 32.2 |
| network_2_Feeder_4.json | 241 | 0.574 | default+linecone/mosek | 62.3 |
| Network_8_Feeder_2.json | 538 | 8 | net+minor/mosek | 303.5 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.29 | default/mosek | 46.1 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.193 | default+linecone/mosek | 59.7 |

## Solver gap (%)

| Case | Buses | NLP W | net+minor/mosek | default/mosek | default+linecone/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 2.83 | 2.72 | 1.15* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.873 | 0.863 | 0.573* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 8 | -2.38* | 0.193* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | -0.458* | 0.24 | -556* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | -0.35* | 0.291 | 0.174* |

## Build + solve seconds

| Case | Buses | NLP W | net+minor/mosek | default/mosek | default+linecone/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.28+4.24 | 0.35+6.70 | 0.47+20.16 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.50+10.40 | 0.52+16.36 | 0.72+33.83 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 1.21+68.40 | 1.30+87.06 | 1.97+143.59 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.85+10.31 | 0.96+10.74 | 2.07+21.17 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.88+9.72 | 0.93+9.92 | 1.99+36.28 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
