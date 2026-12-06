# IVROA panel: examples/oa/results/oa_panel_large_obbt_drop_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.28 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.482 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.597 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.00679 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0808 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.28 | default+linecone/obbt-v/nominal/drop/mosek | 629.0 |
| network_2_Feeder_4.json | 241 | 0.482 | default+linecone/obbt-v/nominal/drop/mosek | 651.2 |
| Network_8_Feeder_2.json | 538 | 0.597 | default+linecone/obbt-v/nominal/drop/mosek | 759.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.00679 | default+linecone/obbt-v/nominal/drop/mosek | 633.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.0808 | default+linecone/obbt-v/nominal/drop/mosek | 637.1 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.965* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.479* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.546* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.00653* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0803* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 614.44+14.55 |
| network_2_Feeder_4.json | 241 | -13140.9 | 618.96+32.20 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 652.83+106.57 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 617.80+15.58 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 619.73+17.42 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
