# IVROA panel: oa_panel_enwl_rltcomb_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 1.45e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.00045 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0315 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0365 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.081 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.12 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.18 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0451 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.375 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.45e-05 | default+linecone/nominal/drop/rltcomb/mosek | 0.1 |
| network_9_Feeder_4.json | 24 | 0.00045 | default+linecone/nominal/drop/rltcomb/mosek | 1.0 |
| network_5_Feeder_6.json | 36 | 0.0315 | default+linecone/nominal/drop/rltcomb/mosek | 3.0 |
| network_18_Feeder_6.json | 45 | 0.0365 | default+linecone/nominal/drop/rltcomb/mosek | 2.9 |
| network_22_Feeder_4.json | 54 | 0.081 | default+linecone/nominal/drop/rltcomb/mosek | 3.9 |
| network_13_Feeder_1.json | 77 | 2.12 | default+linecone/nominal/drop/rltcomb/mosek | 14.2 |
| network_18_Feeder_9.json | 96 | 1.18 | default+linecone/nominal/drop/rltcomb/mosek | 12.3 |
| network_19_Feeder_4.json | 110 | 0.0451 | default+linecone/nominal/drop/rltcomb/mosek | 14.5 |
| network_3_Feeder_2.json | 140 | 0.375 | default+linecone/nominal/drop/rltcomb/mosek | 22.1 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -1.53e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 8.39e-05* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0299* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0327* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0778* |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.07* |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.11* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0212* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.345* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.12+0.92 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.21+2.80 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.27+2.59 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.29+3.62 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.45+13.77 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.51+11.77 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.58+13.90 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.80+21.32 |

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
