# IVROA panel: examples/oa/results/oa_panel_large_drop_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/mosek | default+linecone/floor1/drop/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.09 | 1.04 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.5 | 0.506 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.662 | 0.59 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.059 | 0.0712 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.172 | 0.225 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.04 | default+linecone/floor1/drop/mosek | 33.6 |
| network_2_Feeder_4.json | 241 | 0.5 | default+linecone/nominal/drop/mosek | 50.7 |
| Network_8_Feeder_2.json | 538 | 0.59 | default+linecone/floor1/drop/mosek | 221.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.059 | default+linecone/nominal/drop/mosek | 36.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.172 | default+linecone/nominal/drop/mosek | 28.8 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/mosek | default+linecone/floor1/drop/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.02* | 1.02* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.494* | 0.493* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.55* | 0.55* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0353* | 0.0489* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.16* | 0.17* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/mosek | default+linecone/floor1/drop/mosek |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.81+16.20 | 0.61+15.96 |
| network_2_Feeder_4.json | 241 | -13140.9 | 1.24+25.34 | 0.94+23.18 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 3.10+81.17 | 2.28+135.06 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.37+13.67 | 2.15+18.21 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.40+11.60 | 1.83+12.92 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
