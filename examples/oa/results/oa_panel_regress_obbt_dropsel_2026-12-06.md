# IVROA panel: oa_panel_regress_obbt_dropsel_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_5_Feeder_6.json | 36 | -2702.47 | 0.0777 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0251 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.909 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0286 |
| network_13_Feeder_4.json | 178 | -24017.6 | 1.02 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_5_Feeder_6.json | 36 | 0.0777 | default+linecone/obbt-v/nominal/drop/mosek | 121.3 |
| network_18_Feeder_6.json | 45 | 0.0251 | default+linecone/obbt-v/nominal/drop/mosek | 142.9 |
| network_13_Feeder_1.json | 77 | 0.909 | default+linecone/obbt-v/nominal/drop/mosek | 598.2 |
| network_19_Feeder_4.json | 110 | 0.0286 | default+linecone/obbt-v/nominal/drop/mosek | 620.2 |
| network_13_Feeder_4.json | 178 | 1.02 | default+linecone/obbt-v/nominal/drop/mosek | 636.8 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_5_Feeder_6.json | 36 | -2702.47 | 0.016* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0205* |
| network_13_Feeder_1.json | 77 | 1524.42 | ITERATIO |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0149* |
| network_13_Feeder_4.json | 178 | -24017.6 | 0.962* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_5_Feeder_6.json | 36 | -2702.47 | 118.20+3.12 |
| network_18_Feeder_6.json | 45 | -2942.11 | 138.77+4.13 |
| network_13_Feeder_1.json | 77 | 1524.42 | 579.28+18.95 |
| network_19_Feeder_4.json | 110 | -3917.78 | 605.16+15.09 |
| network_13_Feeder_4.json | 178 | -24017.6 | 613.28+23.54 |

## Containment violations (exact optimum with X = xxᵀ)

- network_5_Feeder_6.json: none
- network_18_Feeder_6.json: none
- network_13_Feeder_1.json: none
- network_19_Feeder_4.json: none
- network_13_Feeder_4.json: none
