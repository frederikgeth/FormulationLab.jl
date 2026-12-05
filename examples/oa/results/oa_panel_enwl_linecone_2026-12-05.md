# IVROA panel: examples/oa/results/oa_panel_enwl_linecone_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.3e-05 | 1.73e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.0367 | 0.157 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0883 | 0.318 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.257 | 0.381 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.134 | 0.27 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.56 | 8.18 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.31 | 3.65 |
| network_19_Feeder_4.json | 110 | -3917.78 | 1.56 | 0.909 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.639 | 1.12 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.73e-05 | default/mosek | 0.2 |
| network_9_Feeder_4.json | 24 | 0.0367 | default+linecone/mosek | 1.5 |
| network_5_Feeder_6.json | 36 | 0.0883 | default+linecone/mosek | 6.4 |
| network_18_Feeder_6.json | 45 | 0.257 | default+linecone/mosek | 6.0 |
| network_22_Feeder_4.json | 54 | 0.134 | default+linecone/mosek | 10.4 |
| network_13_Feeder_1.json | 77 | 2.56 | default+linecone/mosek | 13.4 |
| network_18_Feeder_9.json | 96 | 1.31 | default+linecone/mosek | 18.4 |
| network_19_Feeder_4.json | 110 | 0.909 | default/mosek | 22.3 |
| network_3_Feeder_2.json | 140 | 0.639 | default+linecone/mosek | 102.2 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -5.43e-06 | -4.24e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | -0.00337* | 0.157 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0868* | 0.318 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.142* | 0.381 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.134* | 0.269 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.54* | 8.18 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.31* | 3.65 |
| network_19_Feeder_4.json | 110 | -3917.78 | 1.56 | 0.907 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.639* | 1.12 |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek | default/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.12 | 0.01+0.07 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.06+0.78 | 0.05+0.65 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.09+4.70 | 0.07+1.57 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.10+3.90 | 0.08+1.90 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.13+7.28 | 0.11+2.86 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.21+10.12 | 0.18+2.88 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.24+13.19 | 0.18+4.79 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.30+15.76 | 0.20+6.02 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.38+92.79 | 0.31+8.71 |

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
