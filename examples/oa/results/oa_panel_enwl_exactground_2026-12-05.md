# IVROA panel: examples/oa/results/oa_panel_enwl_exactground_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek | IVRSOC |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.18e-05 | 1.71e-05 | -3.05e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.0475 | 0.0366 | 0.00278 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.165 | 0.21 | 0.885 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.34 | 0.406 | 0.718 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.113 | 0.269 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.52 | 7.6 | ALMOST_O |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.29 | 3.26 | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.187 | 0.86 | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.598 | 1.14 | 0.291 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.71e-05 | default/mosek | 0.2 |
| network_9_Feeder_4.json | 24 | 0.0366 | default/mosek | 2.2 |
| network_5_Feeder_6.json | 36 | 0.165 | default+linecone/mosek | 4.8 |
| network_18_Feeder_6.json | 45 | 0.34 | default+linecone/mosek | 6.2 |
| network_22_Feeder_4.json | 54 | 0.113 | default+linecone/mosek | 9.6 |
| network_13_Feeder_1.json | 77 | 2.52 | default+linecone/mosek | 12.3 |
| network_18_Feeder_9.json | 96 | 1.29 | default+linecone/mosek | 26.6 |
| network_19_Feeder_4.json | 110 | 0.187 | default+linecone/mosek | 18.0 |
| network_3_Feeder_2.json | 140 | 0.598 | default+linecone/mosek | 31.9 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek | IVRSOC |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -2.46e-06 | -4.24e-06 | -3.05e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | -0.00507* | -0.00529* | 0.00278 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0635* | 0.21 | 0.885 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.292* | 0.406 | 0.718 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.111* | 0.269 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.49* | 7.6 | ALMOST_O |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.28* | 3.26 | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.187 | 0.848* | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.597* | 1.14 | 0.291 |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek | default/mosek | IVRSOC |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.13 | 0.01+0.09 | 3.39+3.13 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.05+1.64 | 0.05+0.48 | 0.07+0.14 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.09+3.18 | 0.07+1.43 | 0.18+0.61 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.09+4.21 | 0.08+1.82 | 0.23+0.61 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.12+6.60 | 0.10+2.78 | 0.47+0.55 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.21+8.68 | 0.20+3.19 | 0.30+0.48 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.22+21.03 | 0.20+5.13 | 0.44+1.35 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.28+10.41 | 0.23+7.10 | 0.48+0.68 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.38+22.62 | 0.29+8.64 | 0.73+1.02 |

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
