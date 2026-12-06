# IVROA panel: examples/oa/results/oa_panel_enwl_obbt_rltcomb_rep_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 5.3e-05 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.000317 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.00516 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0182 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0177 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.823 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.207 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0257 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.142 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 5.3e-05 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 0.3 |
| network_9_Feeder_4.json | 24 | 0.000317 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 7.9 |
| network_5_Feeder_6.json | 36 | 0.00516 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 42.1 |
| network_18_Feeder_6.json | 45 | 0.0182 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 45.5 |
| network_22_Feeder_4.json | 54 | 0.0177 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 102.1 |
| network_13_Feeder_1.json | 77 | 0.823 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 168.6 |
| network_18_Feeder_9.json | 96 | 0.207 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 285.3 |
| network_19_Feeder_4.json | 110 | 0.0257 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 418.9 |
| network_3_Feeder_2.json | 140 | 0.142 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 611.4 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 2.78e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 5.87e-05* |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.00452* |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.0143* |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.0155* |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.813* |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.178* |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.0139* |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.129* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.32+0.02 |
| network_9_Feeder_4.json | 24 | -4025.3 | 7.70+0.22 |
| network_5_Feeder_6.json | 36 | -2702.47 | 41.38+0.76 |
| network_18_Feeder_6.json | 45 | -2942.11 | 44.56+0.89 |
| network_22_Feeder_4.json | 54 | -4156.58 | 101.29+0.83 |
| network_13_Feeder_1.json | 77 | 1524.42 | 147.85+20.76 |
| network_18_Feeder_9.json | 96 | -1309.54 | 283.29+2.02 |
| network_19_Feeder_4.json | 110 | -3917.78 | 351.75+67.18 |
| network_3_Feeder_2.json | 140 | -7257.7 | 603.31+8.09 |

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

