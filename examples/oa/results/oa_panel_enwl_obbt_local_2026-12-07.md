# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_local_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-local/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 6.95e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.000261 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0576 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0784 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0124 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.835 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.262 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0355 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.136 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 6.95e-05 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 0.9 |
| network_9_Feeder_4.json | 24 | 0.000261 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 22.8 |
| network_5_Feeder_6.json | 36 | 0.0576 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 62.6 |
| network_18_Feeder_6.json | 45 | 0.0784 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 61.8 |
| network_22_Feeder_4.json | 54 | 0.0124 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 83.5 |
| network_13_Feeder_1.json | 77 | 0.835 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 92.1 |
| network_18_Feeder_9.json | 96 | 0.262 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 146.3 |
| network_19_Feeder_4.json | 110 | 0.0355 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 176.7 |
| network_3_Feeder_2.json | 140 | 0.136 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 288.6 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-local/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.68e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 6.08e-05* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.011* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0523* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0115* |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.831* |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.24* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0139* |
| network_3_Feeder_2.json | 140 | -7257.7 | ITERATIO |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-local/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.86+0.02 |
| network_9_Feeder_4.json | 24 | -4025.3 | 22.64+0.19 |
| network_5_Feeder_6.json | 36 | -2702.47 | 59.76+2.83 |
| network_18_Feeder_6.json | 45 | -2942.11 | 58.60+3.20 |
| network_22_Feeder_4.json | 54 | -4156.58 | 82.65+0.82 |
| network_13_Feeder_1.json | 77 | 1524.42 | 79.08+13.03 |
| network_18_Feeder_9.json | 96 | -1309.54 | 134.58+11.72 |
| network_19_Feeder_4.json | 110 | -3917.78 | 159.82+16.85 |
| network_3_Feeder_2.json | 140 | -7257.7 | 250.46+38.17 |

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
