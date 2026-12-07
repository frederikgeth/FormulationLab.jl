# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_auto_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 5.28e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.000322 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0393 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0156 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0167 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.813 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.188 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.024 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.145 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 5.28e-05 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 0.4 |
| network_9_Feeder_4.json | 24 | 0.000322 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 8.5 |
| network_5_Feeder_6.json | 36 | 0.0393 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 44.3 |
| network_18_Feeder_6.json | 45 | 0.0156 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 53.1 |
| network_22_Feeder_4.json | 54 | 0.0167 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 94.5 |
| network_13_Feeder_1.json | 77 | 0.813 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 187.5 |
| network_18_Feeder_9.json | 96 | 0.188 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 245.8 |
| network_19_Feeder_4.json | 110 | 0.024 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 288.7 |
| network_3_Feeder_2.json | 140 | 0.145 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 583.5 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 3.24e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 8e-05* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0153* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0138* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0156* |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.807* |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.179* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0137* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.13* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.34+0.03 |
| network_9_Feeder_4.json | 24 | -4025.3 | 8.28+0.20 |
| network_5_Feeder_6.json | 36 | -2702.47 | 41.36+2.98 |
| network_18_Feeder_6.json | 45 | -2942.11 | 52.30+0.81 |
| network_22_Feeder_4.json | 54 | -4156.58 | 93.56+0.97 |
| network_13_Feeder_1.json | 77 | 1524.42 | 167.86+19.69 |
| network_18_Feeder_9.json | 96 | -1309.54 | 232.41+13.36 |
| network_19_Feeder_4.json | 110 | -3917.78 | 283.47+5.19 |
| network_3_Feeder_2.json | 140 | -7257.7 | 559.87+23.64 |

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
