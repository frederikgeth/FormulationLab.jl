# IVROA panel: examples/oa/results/oa_panel_large_obbt_nominal_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/obbt-v/nominal/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.05 | 1.02 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.606 | 0.603 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.807 | 0.845 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.64 | 0.0712 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.489 | 0.141 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.02 | default+linecone/obbt-v/nominal/mosek | 646.6 |
| network_2_Feeder_4.json | 241 | 0.603 | default+linecone/obbt-v/nominal/mosek | 773.9 |
| Network_8_Feeder_2.json | 538 | 0.807 | default+linecone/nominal/mosek | 826.3 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0712 | default+linecone/obbt-v/nominal/mosek | 686.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.141 | default+linecone/obbt-v/nominal/mosek | 691.9 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/obbt-v/nominal/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.03* | 0.97* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.529* | 0.509* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.574* | 0.571* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0869* | 0.0704* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.23* | 0.133* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/mosek | default+linecone/obbt-v/nominal/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.69+17.14 | 608.00+20.72 |
| network_2_Feeder_4.json | 241 | -13140.9 | 1.08+28.95 | 619.81+124.04 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 2.53+96.37 | 636.27+91.15 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 1.96+24.99 | 644.49+15.35 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.07+18.14 | 645.14+26.52 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
