# IVROA panel: examples/oa/results/oa_panel_enwl_psd_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.00396 | 9.38e-05 |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.00701 | 0.00269 |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.0942 | 0.00244 |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.0369 | 0.00164 |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.0672 | 0.00396 |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.526 | 0.00635 |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.0541 | 0.0326 |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.04 | 0.00621 |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.118 | 0.0154 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 9.38e-05 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 0.3 |
| network_9_Feeder_4.json | 24 | 0.00269 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 2.9 |
| network_5_Feeder_6.json | 36 | 0.00244 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 9.6 |
| network_18_Feeder_6.json | 45 | 0.00164 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 8.3 |
| network_22_Feeder_4.json | 54 | 0.00396 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 21.3 |
| network_13_Feeder_1.json | 77 | 0.00635 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 23.8 |
| network_18_Feeder_9.json | 96 | 0.0326 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 41.5 |
| network_19_Feeder_4.json | 110 | 0.00621 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 27.1 |
| network_3_Feeder_2.json | 140 | 0.0154 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 56.8 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.00043* | -5.45e-05* |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.00255* | 0.00162* |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.0435* | 0.00138* |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.0123* | 0.000635* |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.0239* | 0.00163* |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.185* | 0.00195* |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.00943* | 0.0114* |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.0107* | 0.00216* |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.0328* | 0.00729* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/mosek | default+linecone+psd/nominal/drop/rltcomb/clarreg |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.23 | 0.03+0.05 |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.15+2.27 | 0.13+0.31 |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.22+5.49 | 0.22+3.68 |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.28+4.95 | 0.26+2.79 |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.34+11.92 | 0.35+8.65 |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.48+17.24 | 0.48+5.62 |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.56+25.27 | 0.58+15.07 |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.64+17.84 | 0.63+7.96 |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.85+35.71 | 0.84+19.35 |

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
