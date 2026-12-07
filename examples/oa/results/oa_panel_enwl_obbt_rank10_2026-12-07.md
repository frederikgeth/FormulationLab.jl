# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_rank10_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 4.16e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.000167 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.013 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0221 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0151 |
| network_13_Feeder_1.json | 77 | 1524.42 | 1.34 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.322 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0369 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.171 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 4.16e-05 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 0.5 |
| network_9_Feeder_4.json | 24 | 0.000167 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 3.2 |
| network_5_Feeder_6.json | 36 | 0.013 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 13.3 |
| network_18_Feeder_6.json | 45 | 0.0221 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 10.0 |
| network_22_Feeder_4.json | 54 | 0.0151 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 12.7 |
| network_13_Feeder_1.json | 77 | 1.34 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 38.7 |
| network_18_Feeder_9.json | 96 | 0.322 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 31.9 |
| network_19_Feeder_4.json | 110 | 0.0369 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 39.6 |
| network_3_Feeder_2.json | 140 | 0.171 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 41.7 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.12e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 3.93e-05* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.00662* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0188* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0141* |
| network_13_Feeder_1.json | 77 | 1524.42 | ITERATIO |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.317* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0155* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.163* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.48+0.03 |
| network_9_Feeder_4.json | 24 | -4025.3 | 3.02+0.20 |
| network_5_Feeder_6.json | 36 | -2702.47 | 9.05+4.28 |
| network_18_Feeder_6.json | 45 | -2942.11 | 9.25+0.77 |
| network_22_Feeder_4.json | 54 | -4156.58 | 11.94+0.76 |
| network_13_Feeder_1.json | 77 | 1524.42 | 18.80+19.89 |
| network_18_Feeder_9.json | 96 | -1309.54 | 19.99+11.93 |
| network_19_Feeder_4.json | 110 | -3917.78 | 24.68+14.91 |
| network_3_Feeder_2.json | 140 | -7257.7 | 33.23+8.51 |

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
