# IVROA panel: examples/oa/results/oa_panel_large_der2_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -44521.3 | 0.0034 | 0.0714 |
| network_2_Feeder_4.json | 241 | -85593.8 | 3.08 | 3.53 |
| Network_8_Feeder_2.json | 538 | -244417 | 3.4 | 3.86 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0328 | 0.0413 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.128 | 0.172 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.0034 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 14.8 |
| network_2_Feeder_4.json | 241 | 3.08 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 54.8 |
| Network_8_Feeder_2.json | 538 | 3.4 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 405.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0328 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 31.3 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.128 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 33.4 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -44521.3 | 0.00184* | 0.0642* |
| network_2_Feeder_4.json | 241 | -85593.8 | 3.08* | 3.52* |
| Network_8_Feeder_2.json | 538 | -244417 | 3.4* | 3.76* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0324* | 0.0353* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.128* | 0.16* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -44521.3 | 1.10+5.77 | 1.02+6.91 |
| network_2_Feeder_4.json | 241 | -85593.8 | 1.59+45.48 | 1.48+6.27 |
| Network_8_Feeder_2.json | 538 | -244417 | 4.11+262.98 | 4.19+134.34 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.88+11.19 | 2.58+14.67 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.96+15.06 | 2.84+12.56 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
