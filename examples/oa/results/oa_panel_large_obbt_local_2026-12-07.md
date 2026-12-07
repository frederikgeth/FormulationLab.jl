# IVROA panel: examples/oa/results/oa_panel_large_obbt_local_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-local/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.432 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.279 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.448 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.000401 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.000348 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.432 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 107.6 |
| network_2_Feeder_4.json | 241 | 0.279 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 241.6 |
| Network_8_Feeder_2.json | 538 | 0.448 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 493.7 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.000401 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 115.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.000348 | default+linecone/obbt-local/nominal/drop/rltcomb/mosek | 109.1 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-local/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.421* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.271* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.438* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.000192* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.000292* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-local/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 92.85+14.77 |
| network_2_Feeder_4.json | 241 | -13140.9 | 228.61+13.04 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 409.27+84.45 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 111.56+4.28 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 103.95+5.20 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
