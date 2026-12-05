# IVROA panel: examples/oa/results/oa_panel_enwl_primal_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | net+minor+rlt/mosek | net+minor/mosek | net+minor+local/mosek | core+local/mosek | net+minor+cminor/mosek | net+minor+cone/mosek | core/mosek | net+minor+sec/mosek | net+minor+sector/mosek | net+minor+psd/mosek | IVRSOC |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.0162 | 0.000315 | 0.0112 | 0.0793 | 0.0024 | 0.00497 | 0.122 | 0.0015 | 3.63e-06 | 57 | -2.5e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.157 | 1.25e+03 | 1.78 | 607 | 2.44e+03 | 1.09e+03 | 784 | 1.14e+03 | 1.03e+03 | 2.9e+03 | 0.00327 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.318 | 0.93 | 0.255 | 2.06 | 0.393 | 0.582 | 2.8 | 0.192 | 0.628 | 35.5 | 0.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.381 | 0.799 | 1.89 | 613 | 0.361 | 0.58 | 3.91e+04 | 0.817 | 0.408 | 161 | 0.704 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.27 | 0.267 | 0.254 | 15.4 | 0.244 | 0.255 | 0.665 | 0.26 | 0.264 | 19 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 8.18 | 9.72 | 13.8 | 9.32 | 9.85 | 9.03 | 9.96 | 8.61 | 8.93 | 124 | 2.17 |
| network_18_Feeder_9.json | 96 | -1309.54 | 3.65 | 5.13 | 2.54 | 204 | 4.57 | 4.84 | 9.91 | 2.83 | 4.5 | 1.39e+03 | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.909 | 1.58 | 6.34 | 1.07e+05 | 224 | 1.52 | 5.14e+05 | 6.99 | 1.25 | 59.5 | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.12 | 1.11 | 1.07 | 3.91e+03 | 1.01 | 1.17 | 2.46 | 1.12 | 1.15 | 103 | ALMOST_O |

## Solver gap (%)

| Case | Buses | NLP W | net+minor+rlt/mosek | net+minor/mosek | net+minor+local/mosek | core+local/mosek | net+minor+cminor/mosek | net+minor+cone/mosek | core/mosek | net+minor+sec/mosek | net+minor+sector/mosek | net+minor+psd/mosek | IVRSOC |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.0152* | 0.000293 | 0.0103* | 0.0793* | 0.00239 | 0.00484* | 0.122 | 0.00149 | -1.29e-06 | -4e-06 | -2.5e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.157 | 1.23e+03* | 1.78 | 492* | 2.44e+03* | 1.02e+03* | 784* | 991* | 869* | 1.11e+03* | 0.00327 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.318 | 0.929 | 0.255 | 2.06 | 0.393 | 0.582 | 2.8 | 0.191 | 0.628 | 0.677 | 0.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.381 | 0.799 | 1.89 | 612* | 0.361 | 0.58 | 3.14e+03* | 0.817 | 0.408 | 1.11 | 0.704 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.269 | 0.267 | 0.254 | 15.4* | 0.244 | 0.255 | 0.665 | 0.26 | 0.264 | 0.31 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 8.18 | 9.71 | 13.8 | 9.32 | 9.85 | 9.03 | 9.96 | 8.61 | 8.93 | 7.03* | 2.17 |
| network_18_Feeder_9.json | 96 | -1309.54 | 3.65 | 5.13 | 2.54 | 204 | 4.56 | 4.84 | 9.91 | 2.83 | 4.5 | 5.15 | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.907 | 1.57 | 6.34 | 104* | 224 | 1.52 | 370* | 6.99 | 1.25 | 1.43 | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.12 | 1.11 | 1.07 | 1.86e+03* | 1.01 | 1.17 | 2.46 | 1.12 | 1.14 | 1.07 | ALMOST_O |

## Build + solve seconds

| Case | Buses | NLP W | net+minor+rlt/mosek | net+minor/mosek | net+minor+local/mosek | core+local/mosek | net+minor+cminor/mosek | net+minor+cone/mosek | core/mosek | net+minor+sec/mosek | net+minor+sector/mosek | net+minor+psd/mosek | IVRSOC |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.04 | 0.01+0.03 | 0.01+0.05 | 0.01+0.05 | 0.01+0.05 | 0.01+0.05 | 0.01+0.02 | 0.01+0.03 | 0.01+0.03 | 0.01+0.04 | 2.98+2.93 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.04+0.62 | 0.04+0.23 | 0.04+0.58 | 0.04+0.18 | 0.04+0.53 | 0.04+0.24 | 0.04+0.10 | 0.04+0.26 | 0.04+0.25 | 0.04+0.25 | 0.10+0.29 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.07+1.43 | 0.06+1.14 | 0.07+1.57 | 0.07+0.67 | 0.07+1.19 | 0.06+1.00 | 0.06+0.46 | 0.06+1.02 | 0.06+1.05 | 0.06+1.39 | 0.15+0.45 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.07+1.78 | 0.10+1.40 | 0.08+2.00 | 0.08+0.91 | 0.08+1.71 | 0.07+1.40 | 0.07+0.36 | 0.07+1.38 | 0.07+1.44 | 0.07+1.77 | 0.21+0.63 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.10+2.67 | 0.11+1.79 | 0.10+2.50 | 0.10+1.32 | 0.10+2.63 | 0.09+1.83 | 0.09+0.63 | 0.09+1.67 | 0.09+1.61 | 0.09+2.03 | 0.45+0.39 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.16+2.76 | 0.16+2.29 | 0.17+3.46 | 0.16+0.90 | 0.17+3.36 | 0.16+2.58 | 0.15+0.77 | 0.15+2.48 | 0.16+2.65 | 0.15+3.19 | 0.33+0.56 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.18+4.44 | 0.17+3.30 | 0.18+4.52 | 0.18+2.02 | 0.18+5.24 | 0.16+4.04 | 0.17+1.01 | 0.16+3.88 | 0.17+3.27 | 0.17+4.37 | 0.45+1.53 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.20+5.66 | 0.23+3.82 | 0.20+5.18 | 0.20+1.37 | 0.21+8.50 | 0.19+4.64 | 0.18+0.71 | 0.19+3.61 | 0.19+4.07 | 0.19+4.20 | 0.48+0.99 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.26+8.32 | 0.33+5.21 | 0.27+8.71 | 0.27+2.64 | 0.28+9.70 | 0.25+5.78 | 0.25+1.75 | 0.25+5.24 | 0.25+5.55 | 0.25+6.72 | 0.72+0.98 |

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
