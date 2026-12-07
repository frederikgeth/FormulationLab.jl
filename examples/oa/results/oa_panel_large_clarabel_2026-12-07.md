# IVROA panel: examples/oa/results/oa_panel_large_clarabel_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/clar |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.04 | 1.05 | 1.03 |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.508 | 0.498 | 2.05e+03 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.646 | 0.557 | 3e+07 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0413 | 0.0393 | 0.0398 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.172 | 0.16 | 0.168 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 1.03 | default+linecone/nominal/drop/rltcomb/clar | 36.3 |
| network_2_Feeder_4.json | 241 | 0.498 | default+linecone/nominal/drop/rltcomb/clarreg | 68.9 |
| Network_8_Feeder_2.json | 538 | 0.557 | default+linecone/nominal/drop/rltcomb/clarreg | 335.6 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0393 | default+linecone/nominal/drop/rltcomb/clarreg | 39.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.16 | default+linecone/nominal/drop/rltcomb/clarreg | 36.7 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/clar |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.02* | 1.05* | 1.03* |
| network_2_Feeder_4.json | 241 | -13140.9 | 0.494* | 0.494* | NUMERICA |
| Network_8_Feeder_2.json | 538 | -44160.6 | 0.549* | 0.552* | NUMERICA |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0353* | 0.0377* | 0.0374* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.16* | 0.16* | 0.163* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/nominal/drop/rltcomb/clar |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -24017.6 | 1.01+20.54 | 1.04+6.28 | 0.97+6.42 |
| network_2_Feeder_4.json | 241 | -13140.9 | 1.47+6.54 | 1.48+43.38 | 1.45+14.63 |
| Network_8_Feeder_2.json | 538 | -44160.6 | 3.38+107.51 | 3.71+211.79 | 3.66+5.54 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.56+14.03 | 2.59+9.32 | 2.53+8.33 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.62+11.88 | 2.48+9.91 | 2.45+7.38 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
