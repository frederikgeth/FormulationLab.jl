# IVROA panel: examples/oa/results/oa_panel_enwl_der2imax08_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -5654.99 | 7.07e-05 | 8.45e-06 |
| network_9_Feeder_4.json | 24 | -27767.6 | 0.000446 | 1.62e-05 |
| network_5_Feeder_6.json | 36 | -21924.5 | 0.000275 | 0.0106 |
| network_18_Feeder_6.json | 45 | -24658.2 | 0.000743 | 0.0686 |
| network_22_Feeder_4.json | 54 | -31483.6 | 0.000719 | 0.0328 |
| network_13_Feeder_1.json | 77 | — | −∞ | err |
| network_18_Feeder_9.json | 96 | -51153.7 | 0.00107 | 0.101 |
| network_19_Feeder_4.json | 110 | -58663.2 | 0.001 | 0.0241 |
| network_3_Feeder_2.json | 140 | -58027.8 | 0.00346 | 0.119 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 8.45e-06 | default+linecone/nominal/drop/rltcomb/mosek | 0.1 |
| network_9_Feeder_4.json | 24 | 1.62e-05 | default+linecone/nominal/drop/rltcomb/mosek | 0.9 |
| network_5_Feeder_6.json | 36 | 0.000275 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 6.5 |
| network_18_Feeder_6.json | 45 | 0.000743 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 7.4 |
| network_22_Feeder_4.json | 54 | 0.000719 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 12.8 |
| network_13_Feeder_1.json | 77 | — | — | 3.0 |
| network_18_Feeder_9.json | 96 | 0.00107 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 16.9 |
| network_19_Feeder_4.json | 110 | 0.001 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 21.6 |
| network_3_Feeder_2.json | 140 | 0.00346 | default+linecone+psd/nominal/drop/rltcomb/clarreg | 24.1 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -5654.99 | 3.01e-07* | 8.37e-07 |
| network_9_Feeder_4.json | 24 | -27767.6 | 9.63e-05* | 4.51e-06* |
| network_5_Feeder_6.json | 36 | -21924.5 | 9.43e-05* | 0.0101* |
| network_18_Feeder_6.json | 45 | -24658.2 | 0.000236* | 0.0618* |
| network_22_Feeder_4.json | 54 | -31483.6 | 0.00016* | 0.0313* |
| network_13_Feeder_1.json | 77 | — | INFEASIB | err |
| network_18_Feeder_9.json | 96 | -51153.7 | 0.000355* | 0.0979* |
| network_19_Feeder_4.json | 110 | -58663.2 | 0.000263* | 0.0183* |
| network_3_Feeder_2.json | 140 | -58027.8 | 0.00133* | 0.117* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone+psd/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -5654.99 | 0.03+0.05 | 0.02+0.03 |
| network_9_Feeder_4.json | 24 | -27767.6 | 0.14+0.33 | 0.11+0.36 |
| network_5_Feeder_6.json | 36 | -21924.5 | 0.22+3.97 | 0.19+2.12 |
| network_18_Feeder_6.json | 45 | -24658.2 | 0.28+2.65 | 0.23+4.20 |
| network_22_Feeder_4.json | 54 | -31483.6 | 0.33+10.23 | 0.31+1.93 |
| network_13_Feeder_1.json | 77 | — | 0.48+2.06 | — |
| network_18_Feeder_9.json | 96 | -51153.7 | 0.60+13.38 | 0.54+2.39 |
| network_19_Feeder_4.json | 110 | -58663.2 | 0.64+6.65 | 0.57+13.69 |
| network_3_Feeder_2.json | 140 | -58027.8 | 0.85+19.12 | 0.79+3.30 |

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
