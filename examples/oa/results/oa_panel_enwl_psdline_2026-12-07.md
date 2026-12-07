# IVROA panel: examples/oa/results/oa_panel_enwl_psdline_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 6.11e-07 | 0.000133 |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.00256 | 0.00141 |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.0344 | 0.00211 |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.0244 | 0.00174 |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.0511 | 0.00554 |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.0483 | 0.0175 |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.11 | 0.0399 |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.0597 | 0.0156 |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.444 | 0.0288 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 6.11e-07 | default+linecone+psd/nominal/drop/rltcomb/mosek | 0.2 |
| network_9_Feeder_4.json | 24 | 0.00141 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 2.8 |
| network_5_Feeder_6.json | 36 | 0.00211 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 9.6 |
| network_18_Feeder_6.json | 45 | 0.00174 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 10.2 |
| network_22_Feeder_4.json | 54 | 0.00554 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 17.2 |
| network_13_Feeder_1.json | 77 | 0.0175 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 24.5 |
| network_18_Feeder_9.json | 96 | 0.0399 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 34.6 |
| network_19_Feeder_4.json | 110 | 0.0156 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 26.5 |
| network_3_Feeder_2.json | 140 | 0.0288 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 38.8 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -1.05e-06 | 0.000104* |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.000923* | 0.000704* |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.0174* | 0.000997* |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.00901* | 0.000618* |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.019* | 0.00184* |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.0162* | 0.00628* |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.0241* | 0.0122* |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.0157* | 0.00457* |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.125* | 0.0118* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.13 | 0.03+0.04 |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.14+2.18 | 0.12+0.32 |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.23+5.52 | 0.21+3.67 |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.28+7.45 | 0.25+2.18 |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.34+9.07 | 0.33+7.49 |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.49+18.49 | 0.49+5.01 |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.60+20.35 | 0.57+13.08 |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.64+18.33 | 0.63+6.87 |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.86+22.03 | 0.85+15.09 |

## Containment violations (exact optimum with X = xxᵀ)

- network_23_Feeder_3.json: none
- network_9_Feeder_4.json: none
- network_5_Feeder_6.json: none
- network_18_Feeder_6.json: none
- network_22_Feeder_4.json: none
- network_13_Feeder_1.json: none
- network_18_Feeder_9.json: none
- network_19_Feeder_4.json: none
- network_3_Feeder_2.json: none
