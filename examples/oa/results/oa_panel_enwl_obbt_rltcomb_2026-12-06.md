# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_rltcomb_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 1.02e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.000268 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.00698 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0156 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0186 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.84 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.187 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0252 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.375 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.02e-05 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 0.3 |
| network_9_Feeder_4.json | 24 | 0.000268 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 7.7 |
| network_5_Feeder_6.json | 36 | 0.00698 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 38.4 |
| network_18_Feeder_6.json | 45 | 0.0156 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 38.5 |
| network_22_Feeder_4.json | 54 | 0.0186 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 84.3 |
| network_13_Feeder_1.json | 77 | 0.84 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 138.4 |
| network_18_Feeder_9.json | 96 | 0.187 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 237.5 |
| network_19_Feeder_4.json | 110 | 0.0252 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 259.8 |
| network_3_Feeder_2.json | 140 | 0.375 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 623.0 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -1.03e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 5.6e-05* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.00467* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0138* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0153* |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.819* |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.179* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0134* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.152* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.31+0.03 |
| network_9_Feeder_4.json | 24 | -4025.3 | 7.52+0.18 |
| network_5_Feeder_6.json | 36 | -2702.47 | 37.55+0.80 |
| network_18_Feeder_6.json | 45 | -2942.11 | 37.79+0.71 |
| network_22_Feeder_4.json | 54 | -4156.58 | 82.24+2.06 |
| network_13_Feeder_1.json | 77 | 1524.42 | 118.49+19.90 |
| network_18_Feeder_9.json | 96 | -1309.54 | 218.70+18.83 |
| network_19_Feeder_4.json | 110 | -3917.78 | 257.88+1.93 |
| network_3_Feeder_2.json | 140 | -7257.7 | 602.68+20.33 |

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

