# IVROA panel: oa_panel_large_rltcomb_f2rep_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.04 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.508 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.646 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0413 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.164 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.04 | default+linecone/nominal/drop/rltcomb/mosek | 21.5 |
| network_2_Feeder_4.json | 241 | 0.508 | default+linecone/nominal/drop/rltcomb/mosek | 59.9 |
| Network_8_Feeder_2.json | 538 | 0.646 | default+linecone/nominal/drop/rltcomb/mosek | 106.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0413 | default+linecone/nominal/drop/rltcomb/mosek | 16.7 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.164 | default+linecone/nominal/drop/rltcomb/mosek | 14.5 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.02* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.494* |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.549* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0353* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.16* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.02+20.51 |
| network_2_Feeder_4.json | 241 | -13140.9 | 1.52+58.35 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 3.51+103.27 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.70+13.96 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.68+11.82 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
