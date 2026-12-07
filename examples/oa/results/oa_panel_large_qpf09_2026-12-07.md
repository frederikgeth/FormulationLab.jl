# IVROA panel: examples/oa/results/oa_panel_large_qpf09_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 1.95 | 1.97 | 0.827 |
| network_2_Feeder_4.json | 241 | -13116 | 0.577 | 0.573 | 0.336 |
| Network_8_Feeder_2.json | 538 | -44124.8 | 0.572 | 0.502 | 0.441 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0413 | 0.0393 | 0.000163 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.172 | 0.16 | 0.00814 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | 0.827 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 38.6 |
| network_2_Feeder_4.json | 241 | 0.336 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 173.3 |
| Network_8_Feeder_2.json | 538 | 0.441 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 461.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.000163 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 60.4 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.00814 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 65.5 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 1.94* | 1.97* | 0.823* |
| network_2_Feeder_4.json | 241 | -13116 | 0.566* | 0.566* | 0.33* |
| Network_8_Feeder_2.json | 538 | -44124.8 | 0.487* | 0.494* | 0.386* |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0353* | 0.0377* | 4.99e-05* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.16* | 0.16* | 0.00804* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|---|
| network_13_Feeder_4.json | 178 | -23581.7 | 0.99+5.10 | 0.99+7.63 | 18.73+5.12 |
| network_2_Feeder_4.json | 241 | -13116 | 1.45+78.50 | 1.47+40.18 | 46.53+5.16 |
| Network_8_Feeder_2.json | 538 | -44124.8 | 3.68+118.13 | 3.74+176.46 | 77.49+81.91 |
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 2.73+13.94 | 2.59+9.47 | 28.40+3.28 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 2.77+12.19 | 2.69+10.31 | 27.22+10.36 |

## Containment violations (exact optimum with X = xxᵀ)

- network_13_Feeder_4.json: none
- network_2_Feeder_4.json: none
- Network_8_Feeder_2.json: none
- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
