# IVROA panel: examples/oa/results/oa_panel_enwl_drop_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | net+minor/mosek | default+linecone/nominal/mosek | default/drop/mosek | default+linecone/mosek | default+linecone/nominal/drop/mosek | net+minor/drop/mosek | default+linecone/floor1/mosek | default+linecone/drop/mosek | default/mosek | default+linecone/floor1/drop/mosek |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.00269 | 2.12e-05 | 1.04e-07 | 2.18e-05 | 7.16e-05 | 3.42e-06 | 9.48e-06 | 2.18e-06 | 1.71e-05 | 6.43e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.0676 | 5.25e-05 | 0.0191 | 0.0475 | 0.000875 | 0.0573 | 0.000281 | 0.0351 | 0.0366 | 0.00121 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.574 | 0.124 | 13.5 | 0.165 | 0.0308 | 0.699 | 0.195 | 0.159 | 0.21 | 0.232 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.412 | 0.2 | 0.256 | 0.34 | 0.0361 | 632 | 0.171 | 0.0745 | 0.406 | 0.0388 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.288 | 0.107 | 0.246 | 0.113 | 0.0815 | 0.28 | 0.109 | 0.13 | 0.269 | 0.0807 |
| network_13_Feeder_1.json | 77 | 1524.42 | 11.5 | 3.32 | 7.38 | 2.52 | 2.4 | 7.76 | 2.88 | 2.43 | 7.6 | 2.89 |
| network_18_Feeder_9.json | 96 | -1309.54 | 5.39 | 1.54 | 3.87 | 1.29 | 1.16 | 5.43 | 1.61 | 1.38 | 3.26 | 1.13 |
| network_19_Feeder_4.json | 110 | -3917.78 | 2.54 | 0.0861 | 5.88 | 0.187 | 0.095 | 2.96 | 0.0814 | 0.231 | 0.86 | 0.0678 |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.18 | 0.562 | 1.43 | 0.598 | 0.357 | 1.61 | 0.688 | 0.61 | 1.14 | 0.373 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.04e-07 | default/drop/mosek | 1.1 |
| network_9_Feeder_4.json | 24 | 5.25e-05 | default+linecone/nominal/mosek | 9.4 |
| network_5_Feeder_6.json | 36 | 0.0308 | default+linecone/nominal/drop/mosek | 23.7 |
| network_18_Feeder_6.json | 45 | 0.0361 | default+linecone/nominal/drop/mosek | 33.4 |
| network_22_Feeder_4.json | 54 | 0.0807 | default+linecone/floor1/drop/mosek | 41.9 |
| network_13_Feeder_1.json | 77 | 2.4 | default+linecone/nominal/drop/mosek | 81.3 |
| network_18_Feeder_9.json | 96 | 1.13 | default+linecone/floor1/drop/mosek | 154.6 |
| network_19_Feeder_4.json | 110 | 0.0678 | default+linecone/floor1/drop/mosek | 89.7 |
| network_3_Feeder_2.json | 140 | 0.357 | default+linecone/nominal/drop/mosek | 164.4 |

## Solver gap (%)

| Case | Buses | NLP W | net+minor/mosek | default+linecone/nominal/mosek | default/drop/mosek | default+linecone/mosek | default+linecone/nominal/drop/mosek | net+minor/drop/mosek | default+linecone/floor1/mosek | default+linecone/drop/mosek | default/mosek | default+linecone/floor1/drop/mosek |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.00269 | 3.36e-06 | -2.65e-06 | -2.46e-06 | 7.44e-06* | -2.62e-06 | -2.61e-06 | -2.74e-06 | -4.24e-06 | -4.84e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | -0.0168* | 5.64e-07* | -0.0039* | -0.00507* | 5.6e-05* | -0.0122* | -5.1e-06* | -0.00333* | -0.00529* | 0.000252* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.573 | 0.103* | 13.5 | 0.0635* | 0.0298* | 0.698 | 0.138* | 0.0285* | 0.21 | 0.0486* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.412 | 0.141* | 0.218* | 0.292* | 0.0328* | 632 | 0.144* | 0.0318* | 0.406 | 0.0328* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.288 | 0.0873* | 0.246 | 0.111* | 0.0779* | 0.28 | 0.0891* | 0.112* | 0.269 | 0.0774* |
| network_13_Feeder_1.json | 77 | 1524.42 | 11.5 | 3.03* | 6.62* | 2.49* | 2.11* | 6.45* | 2.88* | 2.4* | 7.6 | 2.88* |
| network_18_Feeder_9.json | 96 | -1309.54 | 5.38 | ITERATIO | 3.87 | 1.28* | 1.11* | 5.43 | 1.33* | 1.11* | 3.26 | 1.11* |
| network_19_Feeder_4.json | 110 | -3917.78 | 2.53 | 0.0389* | 5.88 | 0.187 | 0.0942* | 2.96 | 0.0766* | 0.0156* | 0.848* | 0.0227* |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.18 | 0.462* | 1.43 | 0.597* | 0.345* | 1.61 | 0.563* | 0.35* | 1.14 | 0.346* |

## Build + solve seconds

| Case | Buses | NLP W | net+minor/mosek | default+linecone/nominal/mosek | default/drop/mosek | default+linecone/mosek | default+linecone/nominal/drop/mosek | net+minor/drop/mosek | default+linecone/floor1/mosek | default+linecone/drop/mosek | default/mosek | default+linecone/floor1/drop/mosek |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.04 | 0.02+0.06 | 0.01+0.07 | 0.01+0.13 | 0.02+0.13 | 0.01+0.03 | 0.01+0.16 | 0.02+0.11 | 0.01+0.08 | 0.02+0.12 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.06+0.40 | 0.10+1.19 | 0.05+0.71 | 0.07+1.66 | 0.10+1.13 | 0.05+0.37 | 0.07+1.17 | 0.07+0.72 | 0.05+0.49 | 0.07+0.88 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.08+0.98 | 0.16+2.41 | 0.09+1.11 | 0.12+3.22 | 0.17+3.14 | 0.09+0.94 | 0.12+3.49 | 0.13+2.51 | 0.08+1.45 | 0.13+3.25 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.09+1.29 | 0.22+3.57 | 0.11+1.42 | 0.13+4.30 | 0.19+5.27 | 0.09+2.05 | 0.13+3.53 | 0.15+3.62 | 0.10+1.85 | 0.14+5.19 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.11+1.51 | 0.24+4.80 | 0.13+1.82 | 0.17+6.61 | 0.26+4.18 | 0.12+1.41 | 0.17+7.25 | 0.18+6.20 | 0.12+2.73 | 0.18+3.71 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.18+2.34 | 0.38+11.13 | 0.21+3.00 | 0.29+8.62 | 0.39+16.44 | 0.19+1.79 | 0.27+10.35 | 0.30+7.98 | 0.20+3.19 | 0.30+13.75 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.20+3.93 | 0.44+61.98 | 0.24+3.29 | 0.32+21.08 | 0.46+11.61 | 0.22+2.53 | 0.30+9.62 | 0.34+21.04 | 0.22+5.13 | 0.34+11.38 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.22+4.09 | 0.48+11.32 | 0.27+3.74 | 0.35+10.39 | 0.50+12.67 | 0.24+2.88 | 0.36+12.31 | 0.38+12.37 | 0.25+7.10 | 0.38+9.42 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.30+5.12 | 0.64+25.85 | 0.37+5.38 | 0.46+22.60 | 0.67+14.59 | 0.33+3.77 | 0.46+22.55 | 0.49+20.03 | 0.34+8.64 | 0.49+31.34 |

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
