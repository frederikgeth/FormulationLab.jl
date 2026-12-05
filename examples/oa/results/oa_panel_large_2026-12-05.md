# IVROA panel: examples/oa/results/oa_panel_large_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | net+minor/mosek | net+minor+local/mosek | default/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 2.83 | 2.71 | 2.72 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.874 | 2.38 | 0.863 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 8 | 112 | 21.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 1.24 | 6.86e+03 | 0.29 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 1.38 | 2.85e+03 | 0.351 |

## Solver gap (%)

| Case | Buses | NLP W | net+minor/mosek | net+minor+local/mosek | default/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 2.83 | 2.71 | 2.72 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.873 | 2.38 | 0.863 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 8 | 112 | -2.38* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | -0.458* | 1.91e+03* | 0.24 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | -0.35* | -358* | 0.291 |

## Build + solve seconds

| Case | Buses | NLP W | net+minor/mosek | net+minor+local/mosek | default/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.28+4.24 | 0.36+7.71 | 0.35+6.70 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.50+10.40 | 0.53+18.30 | 0.52+16.36 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 1.21+68.40 | 1.35+120.16 | 1.30+87.06 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.85+10.31 | 0.86+10.74 | 0.96+10.74 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.88+9.72 | 0.87+9.63 | 0.93+9.92 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
