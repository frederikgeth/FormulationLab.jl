# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek | default+linecone/floor1/mosek | default+linecone/obbt-v/mosek |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.18e-05 | 9.48e-06 | 7.39e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.0475 | 0.000281 | 1.24e-05 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.165 | 0.195 | 0.101 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.34 | 0.171 | 0.126 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.113 | 0.109 | 0.0247 |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.52 | 2.88 | 1.69 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.29 | 1.61 | 0.759 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.187 | 0.0814 | 0.0732 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.598 | 0.688 | 0.457 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 9.48e-06 | default+linecone/floor1/mosek | 0.9 |
| network_9_Feeder_4.json | 24 | 1.24e-05 | default+linecone/obbt-v/mosek | 17.7 |
| network_5_Feeder_6.json | 36 | 0.101 | default+linecone/obbt-v/mosek | 159.2 |
| network_18_Feeder_6.json | 45 | 0.126 | default+linecone/obbt-v/mosek | 180.1 |
| network_22_Feeder_4.json | 54 | 0.0247 | default+linecone/obbt-v/mosek | 390.3 |
| network_13_Feeder_1.json | 77 | 1.69 | default+linecone/obbt-v/mosek | 636.7 |
| network_18_Feeder_9.json | 96 | 0.759 | default+linecone/obbt-v/mosek | 673.2 |
| network_19_Feeder_4.json | 110 | 0.0732 | default+linecone/obbt-v/mosek | 661.5 |
| network_3_Feeder_2.json | 140 | 0.457 | default+linecone/obbt-v/mosek | 683.3 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek | default+linecone/floor1/mosek | default+linecone/obbt-v/mosek |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -2.46e-06 | -2.61e-06 | 7.26e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | -0.00507* | -5.1e-06* | -4.49e-06* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0635* | 0.138* | 0.0479* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.292* | 0.144* | 0.0977* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.111* | 0.0891* | 0.0189* |
| network_13_Feeder_1.json | 77 | 1524.42 | 2.49* | 2.88* | 1.68* |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.28* | 1.33* | 0.588* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.187 | 0.0766* | 0.0345* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.597* | 0.563* | 0.395* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek | default+linecone/floor1/mosek | default+linecone/obbt-v/mosek |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.13 | 0.01+0.16 | 0.50+0.12 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.07+1.70 | 0.05+1.19 | 13.55+1.13 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.11+3.26 | 0.09+3.54 | 148.42+3.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.12+4.45 | 0.12+3.73 | 167.58+4.06 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.15+7.37 | 0.15+8.09 | 369.08+5.47 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.26+9.44 | 0.24+11.13 | 603.22+12.43 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.27+23.15 | 0.29+10.60 | 621.50+17.41 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.32+11.08 | 0.28+13.44 | 624.51+11.83 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.39+22.60 | 0.37+22.93 | 608.70+28.30 |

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
