# IVROA panel: examples/oa/results/oa_panel_enwl_portfolio_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default/mosek | net+minor/mosek | default+linecone/mosek | IVRSOC |
|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.0162 | 0.000315 | 2.3e-05 | -2.5e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.157 | 1.25e+03 | 0.0367 | 0.00327 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.318 | 0.93 | 0.0883 | 0.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.381 | 0.799 | 0.257 | 0.704 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.27 | 0.267 | 0.134 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 8.18 | 9.72 | 2.56 | 2.17 |
| network_18_Feeder_9.json | 96 | -1309.54 | 3.65 | 5.13 | 1.31 | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.909 | 1.58 | 1.56 | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.12 | 1.11 | 0.639 | ALMOST_O |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 2.3e-05 | default+linecone/mosek | 0.2 |
| network_9_Feeder_4.json | 24 | 0.0367 | default+linecone/mosek | 1.8 |
| network_5_Feeder_6.json | 36 | 0.0883 | default+linecone/mosek | 7.5 |
| network_18_Feeder_6.json | 45 | 0.257 | default+linecone/mosek | 7.3 |
| network_22_Feeder_4.json | 54 | 0.134 | default+linecone/mosek | 12.1 |
| network_13_Feeder_1.json | 77 | 2.56 | default+linecone/mosek | 15.7 |
| network_18_Feeder_9.json | 96 | 1.31 | default+linecone/mosek | 21.5 |
| network_19_Feeder_4.json | 110 | 0.909 | default/mosek | 26.0 |
| network_3_Feeder_2.json | 140 | 0.639 | default+linecone/mosek | 107.3 |

## Solver gap (%)

| Case | Buses | NLP W | default/mosek | net+minor/mosek | default+linecone/mosek | IVRSOC |
|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.0152* | 0.000293 | -5.43e-06 | -2.5e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.157 | 1.23e+03* | -0.00337* | 0.00327 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.318 | 0.929 | 0.0868* | 0.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.381 | 0.799 | 0.142* | 0.704 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.269 | 0.267 | 0.134* | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 8.18 | 9.71 | 2.54* | 2.17 |
| network_18_Feeder_9.json | 96 | -1309.54 | 3.65 | 5.13 | 1.31* | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.907 | 1.57 | 1.56 | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.12 | 1.11 | 0.639* | ALMOST_O |

## Build + solve seconds

| Case | Buses | NLP W | default/mosek | net+minor/mosek | default+linecone/mosek | IVRSOC |
|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.04 | 0.01+0.03 | 0.01+0.12 | 2.98+2.93 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.04+0.62 | 0.04+0.23 | 0.06+0.78 | 0.10+0.29 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.07+1.43 | 0.06+1.14 | 0.09+4.70 | 0.15+0.45 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.07+1.78 | 0.10+1.40 | 0.10+3.90 | 0.21+0.63 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.10+2.67 | 0.11+1.79 | 0.13+7.28 | 0.45+0.39 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.16+2.76 | 0.16+2.29 | 0.21+10.12 | 0.33+0.56 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.18+4.44 | 0.17+3.30 | 0.24+13.19 | 0.45+1.53 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.20+5.66 | 0.23+3.82 | 0.30+15.76 | 0.48+0.99 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.26+8.32 | 0.33+5.21 | 0.38+92.79 | 0.72+0.98 |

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
