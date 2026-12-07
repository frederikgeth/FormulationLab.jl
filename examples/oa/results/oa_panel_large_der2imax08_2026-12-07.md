# IVROA panel: examples/oa/results/oa_panel_large_der2imax08_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -36482.4 | 0.00854 | 0.0598 |
| network_2_Feeder_4.json | 241 | -70742.8 | 1.37 | 2.25 |
| Network_8_Feeder_2.json | 538 | -213272 | 2.04 | 2.39 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0275 | 0.027 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.121 | 0.149 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.00854 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 11.9 |
| network_2_Feeder_4.json | 241 | 1.37 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 91.9 |
| Network_8_Feeder_2.json | 538 | 2.04 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 385.2 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.027 | default+linecone/nominal/drop/rltcomb/mosek | 44.0 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.121 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 36.5 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -36482.4 | 0.00499* | 0.0591* |
| network_2_Feeder_4.json | 241 | -70742.8 | 1.36* | 2.24* |
| Network_8_Feeder_2.json | 538 | -213272 | 2.04* | TIME_LIM |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0271* | 0.0258* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.121* | 0.146* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -36482.4 | 1.05+4.82 | 1.05+4.93 |
| network_2_Feeder_4.json | 241 | -70742.8 | 1.58+45.13 | 1.45+43.73 |
| Network_8_Feeder_2.json | 538 | -213272 | 4.10+238.50 | 3.62+138.96 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 3.12+13.82 | 2.70+24.41 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 3.10+17.08 | 2.74+13.62 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
