# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_drop_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 1.45e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.000395 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.108 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0755 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0176 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.849 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.403 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.156 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.176 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.45e-05 | default+linecone/obbt-v/nominal/drop/mosek | 0.7 |
| network_9_Feeder_4.json | 24 | 0.000395 | default+linecone/obbt-v/nominal/drop/mosek | 13.9 |
| network_5_Feeder_6.json | 36 | 0.108 | default+linecone/obbt-v/nominal/drop/mosek | 102.2 |
| network_18_Feeder_6.json | 45 | 0.0755 | default+linecone/obbt-v/nominal/drop/mosek | 120.9 |
| network_22_Feeder_4.json | 54 | 0.0176 | default+linecone/obbt-v/nominal/drop/mosek | 288.8 |
| network_13_Feeder_1.json | 77 | 0.849 | default+linecone/obbt-v/nominal/drop/mosek | 441.7 |
| network_18_Feeder_9.json | 96 | 0.403 | default+linecone/obbt-v/nominal/drop/mosek | 615.6 |
| network_19_Feeder_4.json | 110 | 0.156 | default+linecone/obbt-v/nominal/drop/mosek | 617.1 |
| network_3_Feeder_2.json | 140 | 0.176 | default+linecone/obbt-v/nominal/drop/mosek | 622.8 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -2.6e-07 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.00012* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0341* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0405* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.016* |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.828* |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.393* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0305* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.162* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.51+0.18 |
| network_9_Feeder_4.json | 24 | -4025.3 | 13.04+0.84 |
| network_5_Feeder_6.json | 36 | -2702.47 | 98.96+3.20 |
| network_18_Feeder_6.json | 45 | -2942.11 | 116.67+4.23 |
| network_22_Feeder_4.json | 54 | -4156.58 | 284.96+3.84 |
| network_13_Feeder_1.json | 77 | 1524.42 | 431.00+10.74 |
| network_18_Feeder_9.json | 96 | -1309.54 | 604.93+10.67 |
| network_19_Feeder_4.json | 110 | -3917.78 | 604.64+12.48 |
| network_3_Feeder_2.json | 140 | -7257.7 | 606.29+16.53 |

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
