# IVROA panel: examples/oa/results/oa_panel_large_psd_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 0.105 | 0.00226 |
| network_2_Feeder_4.json | 241 | -13116 | 0.0443 | 0.0134 |
| Network_8_Feeder_2.json | 538 | -44124.8 | 0.327 | 0.0777 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 3.57e+04 | 1.48e+04 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 1.95e+04 | 214 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.00226 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 41.1 |
| network_2_Feeder_4.json | 241 | 0.0134 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 134.9 |
| Network_8_Feeder_2.json | 538 | 0.0777 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 427.3 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 1.48e+04 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 65.5 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 214 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 73.3 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 0.0648* | 0.000898* |
| network_2_Feeder_4.json | 241 | -13116 | 0.0165* | 0.0064* |
| Network_8_Feeder_2.json | 538 | -44124.8 | 0.058* | NUMERICA |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 1.65* | 0.424* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.09* | 0.0662* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 1.11+32.86 | 1.07+6.07 |
| network_2_Feeder_4.json | 241 | -13116 | 1.56+83.10 | 1.49+48.76 |
| Network_8_Feeder_2.json | 538 | -44124.8 | 3.91+212.61 | 4.10+206.73 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 3.06+42.25 | 2.94+17.30 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.99+42.28 | 3.01+24.99 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
