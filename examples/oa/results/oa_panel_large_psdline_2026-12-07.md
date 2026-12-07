# IVROA panel: examples/oa/results/oa_panel_large_psdline_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 0.118 | 0.00645 |
| network_2_Feeder_4.json | 241 | -13116 | 0.0416 | 0.0142 |
| Network_8_Feeder_2.json | 538 | -44124.8 | 0.378 | 0.0124 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.395 | 0.0328 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.571 | 0.128 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.00645 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 37.4 |
| network_2_Feeder_4.json | 241 | 0.0142 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 137.6 |
| Network_8_Feeder_2.json | 538 | 0.0124 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 464.2 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0328 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 46.5 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.128 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 53.2 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 0.0778* | 0.00334* |
| network_2_Feeder_4.json | 241 | -13116 | 0.014* | 0.00679* |
| Network_8_Feeder_2.json | 538 | -44124.8 | 0.0686* | 0.00785* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0947* | 0.0324* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.287* | 0.128* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 1.09+29.37 | 1.08+5.88 |
| network_2_Feeder_4.json | 241 | -13116 | 1.57+86.20 | 1.57+48.22 |
| Network_8_Feeder_2.json | 538 | -44124.8 | 4.07+213.04 | 4.01+243.04 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.93+29.67 | 2.95+10.96 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.91+31.85 | 2.89+15.50 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
