# IVROA panel: oa_panel_enwl_rltcomb_f2rep_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.00015 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.00045 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0315 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0339 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0798 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.11 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.18 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0442 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.364 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 0.00015 | default+linecone/nominal/drop/rltcomb/mosek | 0.1 |
| network_9_Feeder_4.json | 24 | 0.00045 | default+linecone/nominal/drop/rltcomb/mosek | 1.1 |
| network_5_Feeder_6.json | 36 | 0.0315 | default+linecone/nominal/drop/rltcomb/mosek | 3.1 |
| network_18_Feeder_6.json | 45 | 0.0339 | default+linecone/nominal/drop/rltcomb/mosek | 2.9 |
| network_22_Feeder_4.json | 54 | 0.0798 | default+linecone/nominal/drop/rltcomb/mosek | 4.0 |
| network_13_Feeder_1.json | 77 | 2.11 | default+linecone/nominal/drop/rltcomb/mosek | 14.6 |
| network_18_Feeder_9.json | 96 | 1.18 | default+linecone/nominal/drop/rltcomb/mosek | 12.7 |
| network_19_Feeder_4.json | 110 | 0.0442 | default+linecone/nominal/drop/rltcomb/mosek | 15.2 |
| network_3_Feeder_2.json | 140 | 0.364 | default+linecone/nominal/drop/rltcomb/mosek | 22.2 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 3.76e-06 |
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
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.03 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.13+0.96 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.21+2.89 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.28+2.64 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.29+3.70 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.45+14.14 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.54+12.17 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.63+14.60 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.83+21.33 |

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
