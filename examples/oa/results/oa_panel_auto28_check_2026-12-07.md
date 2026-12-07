# IVROA panel: examples/oa/results/oa_panel_auto28_check_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_3_Feeder_2.json | 140 | -7257.7 | 0.134 |
| network_13_Feeder_4.json | 178 | -24017.6 | 0.427 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_3_Feeder_2.json | 140 | 0.134 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 233.6 |
| network_13_Feeder_4.json | 178 | 0.427 | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek | 111.5 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_3_Feeder_2.json | 140 | -7257.7 | 0.116* |
| network_13_Feeder_4.json | 178 | -24017.6 | 0.421* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-auto/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_3_Feeder_2.json | 140 | -7257.7 | 210.54+23.02 |
| network_13_Feeder_4.json | 178 | -24017.6 | 91.36+20.12 |

## Containment violations (exact optimum with X = xxᵀ)

- network_3_Feeder_2.json: none
- network_13_Feeder_4.json: none
