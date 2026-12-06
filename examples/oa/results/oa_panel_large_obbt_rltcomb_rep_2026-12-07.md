# IVROA panel: examples/oa/results/oa_panel_large_obbt_rltcomb_rep_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.979 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.357 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.66 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.00667 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0788 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.979 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 626.6 |
| network_2_Feeder_4.json | 241 | 0.357 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 612.4 |
| Network_8_Feeder_2.json | 538 | 0.66 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 687.1 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.00667 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 615.7 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.0788 | default+linecone/obbt-v/nominal/drop/rltcomb/mosek | 611.8 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 0.965* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.346* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.544* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.00646* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0787* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/obbt-v/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 605.53+21.10 |
| network_2_Feeder_4.json | 241 | -13140.9 | 605.44+6.97 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 614.81+72.30 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 606.79+8.86 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 607.26+4.55 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none

