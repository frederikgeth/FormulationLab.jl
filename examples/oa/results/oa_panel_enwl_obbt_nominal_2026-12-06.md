# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_nominal_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/obbt-v/nominal/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.12e-05 | 3.42e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 5.25e-05 | 4.92e-05 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.124 | 0.194 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.2 | 0.109 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.107 | 0.0192 |
| network_13_Feeder_1.json | 77 | 1524.42 | 3.32 | 1.84 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.54 | 0.747 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0861 | 0.0535 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.562 | 0.376 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 2.12e-05 | default+linecone/nominal/mosek | 0.8 |
| network_9_Feeder_4.json | 24 | 4.92e-05 | default+linecone/obbt-v/nominal/mosek | 16.1 |
| network_5_Feeder_6.json | 36 | 0.124 | default+linecone/nominal/mosek | 101.5 |
| network_18_Feeder_6.json | 45 | 0.109 | default+linecone/obbt-v/nominal/mosek | 238.1 |
| network_22_Feeder_4.json | 54 | 0.0192 | default+linecone/obbt-v/nominal/mosek | 297.8 |
| network_13_Feeder_1.json | 77 | 1.84 | default+linecone/obbt-v/nominal/mosek | 641.3 |
| network_18_Feeder_9.json | 96 | 0.747 | default+linecone/obbt-v/nominal/mosek | 697.5 |
| network_19_Feeder_4.json | 110 | 0.0535 | default+linecone/obbt-v/nominal/mosek | 632.1 |
| network_3_Feeder_2.json | 140 | 0.376 | default+linecone/obbt-v/nominal/mosek | 682.9 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/obbt-v/nominal/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 3.36e-06 | 2.09e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 5.64e-07* | 7.96e-06* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.103* | 0.148* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.141* | 0.0988* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0873* | 0.0173* |
| network_13_Feeder_1.json | 77 | 1524.42 | 3.03* | 1.77* |
| network_18_Feeder_9.json | 96 | -1309.54 | ITERATIO | 0.551* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0389* | 0.0286* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.462* | 0.311* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/obbt-v/nominal/mosek |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.06 | 0.51+0.17 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.09+1.16 | 13.62+1.24 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.16+2.39 | 94.96+4.02 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.19+3.62 | 230.54+3.73 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.21+4.80 | 288.85+3.94 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.35+11.38 | 616.88+12.67 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.39+64.37 | 613.71+18.98 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.45+11.70 | 607.48+12.52 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.57+26.09 | 636.03+20.19 |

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
