# IVROA panel: examples/oa/results/oa_panel_enwl_qpf09_2026-12-07.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 5.5e-07 | 5.99e-05 | 8.85e-06 |
| network_9_Feeder_4.json | 24 | -4020.2 | 6.7e-05 | 0.00201 | 4.39e-05 |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.0676 | 0.0253 | 0.0189 |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.0323 | 0.136 | 0.0161 |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.0747 | 0.0752 | 0.0104 |
| network_13_Feeder_1.json | 77 | 1531.45 | 2.34 | 2.12 | 1.32 |
| network_18_Feeder_9.json | 96 | -1296.87 | 1.39 | 1.41 | 0.38 |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.0325 | 0.0377 | 0.0292 |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.335 | 0.361 | 0.148 |

## Best certified gap over configurations (portfolio)

| Case | Buses | best % | from | total build+solve s |
|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | 5.5e-07 | default+linecone/nominal/drop/rltcomb/mosek | 0.6 |
| network_9_Feeder_4.json | 24 | 4.39e-05 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 3.8 |
| network_5_Feeder_6.json | 36 | 0.0189 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 20.6 |
| network_18_Feeder_6.json | 45 | 0.0161 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 16.2 |
| network_22_Feeder_4.json | 54 | 0.0104 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 35.0 |
| network_13_Feeder_1.json | 77 | 1.32 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 66.2 |
| network_18_Feeder_9.json | 96 | 0.38 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 61.8 |
| network_19_Feeder_4.json | 110 | 0.0292 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 65.3 |
| network_3_Feeder_2.json | 140 | 0.148 | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek | 73.9 |

## Solver gap (%)

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -1.54e-06 | 4.21e-05* | 2.24e-06 |
| network_9_Feeder_4.json | 24 | -4020.2 | 1.87e-05* | 0.000965* | 8.13e-06* |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.0385* | 0.0259* | 0.0144* |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.0295* | 0.135* | 0.0148* |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.0734* | 0.0749* | 0.0099* |
| network_13_Feeder_1.json | 77 | 1531.45 | ITERATIO | 2.12* | 1.31* |
| network_18_Feeder_9.json | 96 | -1296.87 | 1.37* | 1.41* | 0.372* |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.0259* | 0.0302* | 0.0166* |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.328* | 0.357* | 0.134* |

## Build + solve seconds

| Case | Buses | NLP W | default+linecone/nominal/drop/rltcomb/mosek | default+linecone/nominal/drop/rltcomb/clarreg | default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek |
|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.02+0.03 | 0.02+0.04 | 0.47+0.03 |
| network_9_Feeder_4.json | 24 | -4020.2 | 0.13+0.21 | 0.11+0.32 | 2.82+0.21 |
| network_5_Feeder_6.json | 36 | -2692.97 | 0.20+3.28 | 0.20+5.02 | 9.32+2.61 |
| network_18_Feeder_6.json | 45 | -2941.99 | 0.29+1.61 | 0.24+3.17 | 9.64+1.21 |
| network_22_Feeder_4.json | 54 | -4156.42 | 0.34+6.35 | 0.30+11.21 | 16.07+0.74 |
| network_13_Feeder_1.json | 77 | 1531.45 | 0.45+18.21 | 0.45+6.25 | 24.82+15.97 |
| network_18_Feeder_9.json | 96 | -1296.87 | 0.57+10.71 | 0.54+17.39 | 19.95+12.64 |
| network_19_Feeder_4.json | 110 | -3917.12 | 0.62+14.96 | 0.62+6.61 | 23.13+19.38 |
| network_3_Feeder_2.json | 140 | -7254.71 | 0.82+5.13 | 0.81+26.45 | 31.19+9.51 |

## Containment violations (exact optimum with X = xxᵀ)

- network_23_Feeder_3.json: none
- network_9_Feeder_4.json: none
- network_5_Feeder_6.json: none
- network_18_Feeder_6.json: none
- network_22_Feeder_4.json: none
- network_13_Feeder_1.json: none
- network_18_Feeder_9.json: none
- network_19_Feeder_4.json: none
- network_3_Feeder_2.json: none
