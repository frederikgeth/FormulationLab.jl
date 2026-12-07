# IVROA panel: examples/oa/results/oa_panel_enwl_load12_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1249.14 | 7.69e-05 | 5.9e-06 |
| network_9_Feeder_4.json | 24 | -38.1056 | 0.295 | 0.00336 |
| network_5_Feeder_6.json | 36 | 731.498 | 0.00794 | 0.377 |
| network_18_Feeder_6.json | 45 | 1254.87 | 0.0035 | 0.112 |
| network_22_Feeder_4.json | 54 | 586.886 | 0.0164 | 0.484 |
| network_13_Feeder_1.json | 77 | — | −∞ | err |
| network_18_Feeder_9.json | 96 | 8864.8 | 0.00745 | 0.305 |
| network_19_Feeder_4.json | 110 | 6559.77 | 0.00528 | 0.0428 |
| network_3_Feeder_2.json | 140 | 4743.42 | 0.0404 | 0.577 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 5.9e-06 | default+linecone/nominal/drop/rltcomb/mosek | 0.1 |
| network_9_Feeder_4.json | 24 | 0.00336 | default+linecone/nominal/drop/rltcomb/mosek | 1.4 |
| network_5_Feeder_6.json | 36 | 0.00794 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 6.6 |
| network_18_Feeder_6.json | 45 | 0.0035 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 6.0 |
| network_22_Feeder_4.json | 54 | 0.0164 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 16.3 |
| network_13_Feeder_1.json | 77 | — | — | 3.0 |
| network_18_Feeder_9.json | 96 | 0.00745 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 18.8 |
| network_19_Feeder_4.json | 110 | 0.00528 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 29.7 |
| network_3_Feeder_2.json | 140 | 0.0404 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 19.7 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1249.14 | 2.25e-05* | 2.33e-06 |
| network_9_Feeder_4.json | 24 | -38.1056 | 0.146* | 0.000482* |
| network_5_Feeder_6.json | 36 | 731.498 | 0.00347* | 0.35* |
| network_18_Feeder_6.json | 45 | 1254.87 | 0.00125* | 0.103* |
| network_22_Feeder_4.json | 54 | 586.886 | 0.00561* | 0.457* |
| network_13_Feeder_1.json | 77 | — | INFEASIB | err |
| network_18_Feeder_9.json | 96 | 8864.8 | 0.00219* | 0.302* |
| network_19_Feeder_4.json | 110 | 6559.77 | 0.0015* | 0.0211* |
| network_3_Feeder_2.json | 140 | 4743.42 | 0.0157* | 0.57* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1249.14 | 0.03+0.04 | 0.02+0.02 |
| network_9_Feeder_4.json | 24 | -38.1056 | 0.15+0.31 | 0.12+0.85 |
| network_5_Feeder_6.json | 36 | 731.498 | 0.23+3.87 | 0.21+2.25 |
| network_18_Feeder_6.json | 45 | 1254.87 | 0.28+2.24 | 0.25+3.19 |
| network_22_Feeder_4.json | 54 | 586.886 | 0.34+9.70 | 0.31+5.99 |
| network_13_Feeder_1.json | 77 | — | 0.49+2.04 | — |
| network_18_Feeder_9.json | 96 | 8864.8 | 0.61+13.27 | 0.56+4.31 |
| network_19_Feeder_4.json | 110 | 6559.77 | 0.65+8.71 | 0.59+19.74 |
| network_3_Feeder_2.json | 140 | 4743.42 | 0.91+15.53 | 0.84+2.41 |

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
