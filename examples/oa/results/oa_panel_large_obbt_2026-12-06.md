# IVROA panel: examples/oa/results/oa_panel_large_obbt_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/mosek | default+linecone/floor1/mosek | default+linecone/obbt-v/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.26 | 1.04 | 0.99 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.587 | 0.588 | 0.669 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 4.69 | 0.858 | 0.822 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 3.93e+03 | 0.328 | 0.121 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.193 | 0.682 | 0.454 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.99 | default+linecone/obbt-v/mosek | 670.4 |
| network_2_Feeder_4.json | 241 | 0.587 | default+linecone/mosek | 739.2 |
| Network_8_Feeder_2.json | 538 | 0.822 | default+linecone/obbt-v/mosek | 963.0 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.121 | default+linecone/obbt-v/mosek | 680.1 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.193 | default+linecone/mosek | 707.9 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/mosek | default+linecone/floor1/mosek | default+linecone/obbt-v/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.14* | 1.02* | 0.966* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.586* | 0.534* | 0.543* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.514* | 0.627* | 0.591* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | -556* | 0.322* | 0.0982* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.174* | 0.612* | 0.422* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/mosek | default+linecone/floor1/mosek | default+linecone/obbt-v/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.45+32.62 | 0.43+15.48 | 606.35+15.10 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.74+33.97 | 0.72+28.84 | 643.44+31.45 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 1.86+139.48 | 1.79+89.59 | 639.30+91.01 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 1.53+18.70 | 1.50+20.30 | 612.79+25.30 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 1.49+33.27 | 1.41+18.39 | 629.70+23.67 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
