# IVROA panel: examples/oa/results/oa_panel_enwl_repair_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 8.22e-06 | 1.71e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.0264 | 0.0276 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.12 | 0.21 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.322 | 0.406 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.113 | 0.269 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.52 | 7.6 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.29 | 3.26 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.186 | 0.86 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.598 | 1.14 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 8.22e-06 | default+linecone/mosek | 0.2 |
| network_9_Feeder_4.json | 24 | 0.0264 | default+linecone/mosek | 2.2 |
| network_5_Feeder_6.json | 36 | 0.12 | default+linecone/mosek | 4.6 |
| network_18_Feeder_6.json | 45 | 0.322 | default+linecone/mosek | 6.1 |
| network_22_Feeder_4.json | 54 | 0.113 | default+linecone/mosek | 9.3 |
| network_13_Feeder_1.json | 77 | 2.52 | default+linecone/mosek | 11.9 |
| network_18_Feeder_9.json | 96 | 1.29 | default+linecone/mosek | 26.1 |
| network_19_Feeder_4.json | 110 | 0.186 | default+linecone/mosek | 17.8 |
| network_3_Feeder_2.json | 140 | 0.598 | default+linecone/mosek | 31.7 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -2.46e-06 | -4.24e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | -0.00507* | -0.00529* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0635* | 0.21 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.292* | 0.406 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.111* | 0.269 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.49* | 7.6 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.28* | 3.26 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.187 | 0.848* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.597* | 1.14 |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.12 | 0.01+0.08 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.05+1.60 | 0.05+0.46 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.08+3.11 | 0.06+1.38 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.09+4.11 | 0.07+1.79 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.12+6.40 | 0.09+2.69 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.20+8.46 | 0.16+3.11 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.24+20.68 | 0.17+5.02 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.27+10.29 | 0.22+7.00 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.35+22.44 | 0.29+8.58 |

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
