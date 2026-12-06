# IVROA panel: examples/oa/results/oa_panel_enwl_nominal_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/mosek | default/mosek | default/nominal/mosek |
|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.12e-05 | 2.18e-05 | 1.71e-05 | 0.0102 |
| network_9_Feeder_4.json | 24 | -4025.3 | 5.25e-05 | 0.0475 | 0.0366 | 0.000811 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.124 | 0.165 | 0.21 | 0.219 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.2 | 0.34 | 0.406 | 0.244 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.107 | 0.113 | 0.269 | 0.258 |
| network_13_Feeder_1.json | 77 | 1524.42 | 3.32 | 2.52 | 7.6 | 6.92 |
| network_18_Feeder_9.json | 96 | -1309.54 | 1.54 | 1.29 | 3.26 | 3.11 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0861 | 0.187 | 0.86 | 0.212 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.562 | 0.598 | 1.14 | 1.05 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 1.71e-05 | default/mosek | 0.6 |
| network_9_Feeder_4.json | 24 | 5.25e-05 | default+linecone/nominal/mosek | 8.0 |
| network_5_Feeder_6.json | 36 | 0.124 | default+linecone/nominal/mosek | 15.8 |
| network_18_Feeder_6.json | 45 | 0.2 | default+linecone/nominal/mosek | 19.0 |
| network_22_Feeder_4.json | 54 | 0.107 | default+linecone/nominal/mosek | 29.1 |
| network_13_Feeder_1.json | 77 | 2.52 | default+linecone/mosek | 44.4 |
| network_18_Feeder_9.json | 96 | 1.29 | default+linecone/mosek | 137.6 |
| network_19_Feeder_4.json | 110 | 0.0861 | default+linecone/nominal/mosek | 41.2 |
| network_3_Feeder_2.json | 140 | 0.562 | default+linecone/nominal/mosek | 108.4 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/mosek | default/mosek | default/nominal/mosek |
|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 3.36e-06 | -2.46e-06 | -4.24e-06 | 0.0102 |
| network_9_Feeder_4.json | 24 | -4025.3 | 5.64e-07* | -0.00507* | -0.00529* | 0.000139* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.103* | 0.0635* | 0.21 | 0.174* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.141* | 0.292* | 0.406 | 0.244 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0873* | 0.111* | 0.269 | 0.242* |
| network_13_Feeder_1.json | 77 | 1524.42 | 3.03* | 2.49* | 7.6 | 6.78* |
| network_18_Feeder_9.json | 96 | -1309.54 | ITERATIO | 1.28* | 3.26 | 3.03* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0389* | 0.187 | 0.848* | 0.157* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.462* | 0.597* | 1.14 | 0.961* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/mosek | default/mosek | default/nominal/mosek |
|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.09 | 0.02+0.19 | 0.02+0.14 | 0.02+0.07 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.12+2.16 | 0.09+2.84 | 0.08+0.92 | 0.09+1.68 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.21+3.94 | 0.17+5.23 | 0.11+2.27 | 0.14+3.79 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.19+5.12 | 0.21+7.11 | 0.11+2.78 | 0.20+3.23 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.26+8.19 | 0.13+11.87 | 0.14+4.30 | 0.22+4.03 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.43+17.87 | 0.31+13.77 | 0.25+5.26 | 0.35+6.18 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.49+82.17 | 0.36+35.10 | 0.27+8.77 | 0.37+10.06 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.49+14.50 | 0.31+11.27 | 0.25+7.91 | 0.34+6.17 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.78+41.25 | 0.55+37.99 | 0.34+13.52 | 0.51+13.43 |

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
