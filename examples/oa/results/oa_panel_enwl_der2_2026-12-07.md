# IVROA panel: examples/oa/results/oa_panel_enwl_der2_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -5654.99 | 2.02e-05 | 6.1e-06 |
| network_9_Feeder_4.json | 24 | -27767.6 | 0.000486 | 1.64e-05 |
| network_5_Feeder_6.json | 36 | -21924.5 | 0.000534 | 0.0109 |
| network_18_Feeder_6.json | 45 | -26363.5 | 0.000503 | 0.00308 |
| network_22_Feeder_4.json | 54 | -31483.6 | 0.000905 | 0.0332 |
| network_13_Feeder_1.json | 77 | -45110.7 | 0.00217 | 0.151 |
| network_18_Feeder_9.json | 96 | -51701.9 | 0.00168 | 0.0462 |
| network_19_Feeder_4.json | 110 | -58663.2 | 0.000924 | 0.0216 |
| network_3_Feeder_2.json | 140 | -61615.5 | 0.00548 | 0.138 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 6.1e-06 | default+linecone/nominal/drop/rltcomb/mosek | 0.1 |
| network_9_Feeder_4.json | 24 | 1.64e-05 | default+linecone/nominal/drop/rltcomb/mosek | 0.9 |
| network_5_Feeder_6.json | 36 | 0.000534 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 6.8 |
| network_18_Feeder_6.json | 45 | 0.000503 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 4.2 |
| network_22_Feeder_4.json | 54 | 0.000905 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 11.0 |
| network_13_Feeder_1.json | 77 | 0.00217 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 14.8 |
| network_18_Feeder_9.json | 96 | 0.00168 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 17.0 |
| network_19_Feeder_4.json | 110 | 0.000924 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 22.1 |
| network_3_Feeder_2.json | 140 | 0.00548 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 21.0 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -5654.99 | 1.2e-05* | 2.23e-06 |
| network_9_Feeder_4.json | 24 | -27767.6 | 0.000211* | 4.47e-06* |
| network_5_Feeder_6.json | 36 | -21924.5 | 0.000405* | 0.0107* |
| network_18_Feeder_6.json | 45 | -26363.5 | 0.00013* | 0.00266* |
| network_22_Feeder_4.json | 54 | -31483.6 | 0.000257* | 0.0317* |
| network_13_Feeder_1.json | 77 | -45110.7 | 0.000764* | 0.133* |
| network_18_Feeder_9.json | 96 | -51701.9 | 0.000533* | 0.0455* |
| network_19_Feeder_4.json | 110 | -58663.2 | 0.000216* | 0.0153* |
| network_3_Feeder_2.json | 140 | -61615.5 | 0.00195* | 0.135* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -5654.99 | 0.03+0.04 | 0.02+0.02 |
| network_9_Feeder_4.json | 24 | -27767.6 | 0.15+0.37 | 0.12+0.30 |
| network_5_Feeder_6.json | 36 | -21924.5 | 0.22+4.00 | 0.20+2.38 |
| network_18_Feeder_6.json | 45 | -26363.5 | 0.28+2.29 | 0.23+1.37 |
| network_22_Feeder_4.json | 54 | -31483.6 | 0.33+8.11 | 0.32+2.25 |
| network_13_Feeder_1.json | 77 | -45110.7 | 0.52+4.37 | 0.45+9.44 |
| network_18_Feeder_9.json | 96 | -51701.9 | 0.58+14.34 | 0.52+1.53 |
| network_19_Feeder_4.json | 110 | -58663.2 | 0.63+6.75 | 0.59+14.16 |
| network_3_Feeder_2.json | 140 | -61615.5 | 0.86+16.83 | 0.80+2.53 |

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
