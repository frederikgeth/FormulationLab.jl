# IVROA panel: examples/oa/results/oa_panel_lv907_psdobbt_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+psd/obbt-rank10/clarreg | default+psd/obbt-rank25/clarreg |
|---|---|---|---|---|
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0228 | 0.0131 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0369 | 0.037 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 0.0131 | default+psd/obbt-rank25/clarreg | 120.8 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 0.0369 | default+psd/obbt-rank10/clarreg | 130.9 |

## Solver gap (%)

| Case | Buses | NLP W | default+psd/obbt-rank10/clarreg | default+psd/obbt-rank25/clarreg |
|---|---|---|---|---|
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 0.0201* | 0.013* |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 0.0365* | 0.0364* |

## Build + solve seconds

| Case | Buses | NLP W | default+psd/obbt-rank10/clarreg | default+psd/obbt-rank25/clarreg |
|---|---|---|---|---|
| lvtestcase/snapshots/lvtestcase_pmd_t500.dss | 907 | 22418.5 | 40.29+8.20 | 63.01+9.33 |
| lvtestcase/snapshots/lvtestcase_pmd_t1000.dss | 907 | 48869.9 | 42.92+11.24 | 65.42+11.34 |

## Containment violations (exact optimum with X = xxᵀ)

- lvtestcase/snapshots/lvtestcase_pmd_t500.dss: none
- lvtestcase/snapshots/lvtestcase_pmd_t1000.dss: none
