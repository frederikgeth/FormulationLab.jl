# IVROA panel: examples/oa/results/oa_panel_large_load12_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 2423.96 | 0.0242 | 0.26 |
| network_2_Feeder_4.json | 241 | 7142.15 | 0.035 | 1.34 |
| Network_8_Feeder_2.json | 538 | 7544.5 | 0.279 | 4.1 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 26944.3 | 0.0338 | 0.0575 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 58848.6 | 0.156 | 0.216 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.0242 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 28.2 |
| network_2_Feeder_4.json | 241 | 0.035 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 83.9 |
| Network_8_Feeder_2.json | 538 | 0.279 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 364.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0338 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 31.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.156 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 23.6 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 2423.96 | 0.00975* | 0.174* |
| network_2_Feeder_4.json | 241 | 7142.15 | 0.0185* | 1.28* |
| Network_8_Feeder_2.json | 538 | 7544.5 | NUMERICA | 3.04* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 26944.3 | 0.0336* | 0.0423* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 58848.6 | 0.155* | 0.194* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 2423.96 | 1.12+6.03 | 1.01+20.04 |
| network_2_Feeder_4.json | 241 | 7142.15 | 1.65+47.91 | 1.52+32.82 |
| Network_8_Feeder_2.json | 538 | 7544.5 | 4.30+220.07 | 3.85+136.13 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 26944.3 | 3.09+12.18 | 2.76+13.38 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 58848.6 | 2.97+13.89 | 2.83+3.90 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
