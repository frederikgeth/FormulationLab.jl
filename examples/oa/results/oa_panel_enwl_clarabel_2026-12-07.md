# IVROA panel: examples/oa/results/oa_panel_enwl_clarabel_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/clar |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.00015 | 5.97e-06 | 4.28e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.00045 | 0.00207 | 0.00412 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0315 | 0.0423 | 1.19 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0365 | 0.134 | 0.45 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.081 | 0.0826 | 1.01 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.11 | 2.14 | 2.11 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.18 | 1.18 | 1.45 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0442 | 0.0333 | 0.0394 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.364 | 0.367 | 1.07 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 4.28e-06 | default+linecone/nominal/drop/rltcomb/clar | 0.2 |
| network_9_Feeder_4.json | 24 | 0.00045 | default+linecone/nominal/drop/rltcomb/mosek | 1.3 |
| network_5_Feeder_6.json | 36 | 0.0315 | default+linecone/nominal/drop/rltcomb/mosek | 8.1 |
| network_18_Feeder_6.json | 45 | 0.0365 | default+linecone/nominal/drop/rltcomb/mosek | 6.2 |
| network_22_Feeder_4.json | 54 | 0.081 | default+linecone/nominal/drop/rltcomb/mosek | 16.0 |
| network_13_Feeder_1.json | 77 | 2.11 | default+linecone/nominal/drop/rltcomb/clar | 20.7 |
| network_18_Feeder_9.json | 96 | 1.18 | default+linecone/nominal/drop/rltcomb/clarreg | 40.7 |
| network_19_Feeder_4.json | 110 | 0.0333 | default+linecone/nominal/drop/rltcomb/clarreg | 30.9 |
| network_3_Feeder_2.json | 140 | 0.364 | default+linecone/nominal/drop/rltcomb/mosek | 46.4 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/clar |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 3.76e-06 | 5.98e-07* | -1.35e-07* |
| network_9_Feeder_4.json | 24 | -4025.3 | 8.39e-05* | 0.000823* | 0.000618* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0299* | 0.0422* | 0.523* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0327* | 0.133* | NUMERICA |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0778* | 0.0802* | NUMERICA |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.07* | 2.13* | 2.1* |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.11* | 1.17* | NUMERICA |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0212* | 0.0279* | 0.0288* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.345* | 0.366* | NUMERICA |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/clar |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.03 | 0.03+0.04 | 0.03+0.04 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.13+0.23 | 0.12+0.30 | 0.12+0.36 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.21+1.16 | 0.20+3.95 | 0.20+2.41 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.27+1.00 | 0.22+2.73 | 0.23+1.78 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.31+0.76 | 0.30+9.19 | 0.31+5.12 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.45+6.81 | 0.46+6.50 | 0.46+6.03 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.55+12.32 | 0.54+13.52 | 0.53+13.23 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.62+14.42 | 0.60+7.42 | 0.59+7.28 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.79+3.51 | 0.78+23.75 | 0.80+16.75 |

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
