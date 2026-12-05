# IVROA panel: examples/oa/results/oa_panel_large_exactground_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.26 | 2.72 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.587 | 0.894 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 4.69 | 27.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 3.93e+03 | 0.29 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.193 | 0.351 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.26 | default+linecone/mosek | 39.2 |
| network_2_Feeder_4.json | 241 | 0.587 | default+linecone/mosek | 52.0 |
| Network_8_Feeder_2.json | 538 | 4.69 | default+linecone/mosek | 277.1 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.29 | default/mosek | 31.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.193 | default+linecone/mosek | 45.2 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.14* | 2.72 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.586* | 0.894 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.514* | -5.78* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | -556* | 0.24 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.174* | 0.291 |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.42+32.09 | 0.34+6.35 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.66+33.03 | 0.56+17.77 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 1.70+137.91 | 1.53+135.96 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 1.41+18.37 | 0.99+10.83 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 1.42+32.85 | 0.93+10.02 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
