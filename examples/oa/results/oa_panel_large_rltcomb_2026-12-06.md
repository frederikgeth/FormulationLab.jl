# IVROA panel: oa_panel_large_rltcomb_2026-12-06.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek |
|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.18 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.508 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.646 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.059 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.172 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.18 | default+linecone/nominal/drop/rltcomb/mosek | 21.1 |
| network_2_Feeder_4.json | 241 | 0.508 | default+linecone/nominal/drop/rltcomb/mosek | 60.5 |
| Network_8_Feeder_2.json | 538 | 0.646 | default+linecone/nominal/drop/rltcomb/mosek | 109.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.059 | default+linecone/nominal/drop/rltcomb/mosek | 16.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.172 | default+linecone/nominal/drop/rltcomb/mosek | 14.5 |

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
| network_13_Feeder_4.json | 178 | -24017.6 | 1.05+20.07 |
| network_2_Feeder_4.json | 241 | -13140.9 | 1.49+58.98 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 3.49+106.28 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.65+13.95 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.70+11.76 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
