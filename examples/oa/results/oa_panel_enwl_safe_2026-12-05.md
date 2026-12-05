# IVROA panel: examples/oa/results/oa_panel_enwl_safe_2026-12-05.json

Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective (Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.

## Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)

| Case | Buses | NLP W | full/declared/mosek | core+local/mosek | core+sec/mosek | core+local/clar | full/noframe/mosek | core/mosek | core+cone/mosek | core+rlt/mosek | net+minor/mosek | full/noalias/mosek | core+sector/mosek | core+local+psd/mosek | IVRSOC |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | −∞ | 1.28e-05 | -4.1e-07 | 2.24e-06 | -1.68e-06 | 1.48e-06 | 4.04e-06 | -1.88e-06 | -5.16e-07 | 9.15e-05 | 1.27e-05 | 6.43 | -2.5e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | −∞ | 8.02 | 1.29 | 2.13e+07 | 0.0566 | 1.46 | 3.36 | 12.5 | 0.089 | 2.46e+03 | 2.12 | 5.3e+03 | 0.00327 |
| network_5_Feeder_6.json | 36 | -2702.47 | −∞ | 2.16 | 0.43 | 5.47e+07 | 0.463 | 0.9 | 0.895 | 2.77 | 0.725 | 64.5 | 0.926 | 56 | 0.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | −∞ | 13.8 | 36.9 | 2.62e+07 | 25.7 | 25.9 | 14.9 | 13.8 | 0.313 | 74.9 | 26.6 | 2.45e+04 | 0.704 |
| network_22_Feeder_4.json | 54 | -4156.58 | −∞ | 5.07 | 61 | 3.12e+07 | 32.5 | 56 | 84.3 | 8.81 | 0.319 | 251 | 16.2 | 175 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | −∞ | 430 | 56.3 | 3.32e+08 | 213 | 52.7 | 53 | 372 | 8.34 | 2.31e+03 | 53.1 | 4.24e+04 | 2.17 |
| network_18_Feeder_9.json | 96 | -1309.54 | −∞ | 1.23e+03 | 1.56e+03 | 8.05e+08 | 564 | 1.08e+03 | 1.58e+03 | 320 | 16.3 | 2.47e+03 | 2.05e+03 | 6.23e+04 | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | −∞ | 3.03e+03 | 2.95e+03 | 5.71e+08 | 1.03e+03 | 1.74e+03 | 2e+03 | 3.37e+03 | 21.9 | 3.37e+03 | 985 | 4.69e+06 | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | −∞ | 1e+03 | 609 | 1.95e+08 | 195 | 578 | 460 | 1.48e+03 | 2.54 | 3.86e+03 | 2.15e+03 | 7.4e+04 | ALMOST_O |

## Solver gap (%)

| Case | Buses | NLP W | full/declared/mosek | core+local/mosek | core+sec/mosek | core+local/clar | full/noframe/mosek | core/mosek | core+cone/mosek | core+rlt/mosek | net+minor/mosek | full/noalias/mosek | core+sector/mosek | core+local+psd/mosek | IVRSOC |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | -2e-06 | -2.27e-06 | -2.11e-06 | 2.38e-06* | -2.13e-06 | -1.51e-06 | -1.05e-06 | -2.14e-06 | -2.18e-06 | -3.97e-07 | -9e-07 | 0.0626 | -2.5e-06 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.00287* | -0.0029* | -0.00937* | NUMERICA | 0.00141* | -0.0783* | -0.111* | -0.00396* | -0.022* | -0.415* | -0.0275* | 415* | 0.00327 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.617* | 0.184* | 0.245* | NUMERICA | 0.256* | 0.386* | 0.396* | 0.195* | 0.533* | -24.6* | 0.387* | 5.3 | 0.75 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.345* | -2.29* | -0.877* | NUMERICA | -4.3* | -0.0335* | 0.332* | -1.4* | 0.214* | -13.6* | -0.701* | 1.97e+03* | 0.704 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.255* | -0.544* | -3.73* | NUMERICA | -2.35* | -2.9* | -5.28* | -1.83* | 0.23* | -5.92* | -0.33* | 3.79 | ALMOST_O |
| network_13_Feeder_1.json | 77 | 1524.42 | 7.13* | -62.4* | 5.85* | NUMERICA | -53.6* | 6.13* | 4.69* | -25.8* | 6.51* | -189* | 1.85* | 3.2e+03* | 2.17 |
| network_18_Feeder_9.json | 96 | -1309.54 | 3.34* | -165* | -125* | NUMERICA | -152* | -85.1* | -117* | -160* | 0.313* | -305* | -191* | 8.2e+03* | ALMOST_O |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.135* | -202* | -91.2* | NUMERICA | -133* | -91.4* | -127* | -147* | -9.97* | -203* | -108* | 6.91e+03* | ALMOST_O |
| network_3_Feeder_2.json | 140 | -7257.7 | 1.06* | -11* | -17.3* | NUMERICA | -10.6* | -18* | -8.05* | -15.5* | 0.653* | -149* | -7.44* | 316* | ALMOST_O |

## Build + solve seconds

| Case | Buses | NLP W | full/declared/mosek | core+local/mosek | core+sec/mosek | core+local/clar | full/noframe/mosek | core/mosek | core+cone/mosek | core+rlt/mosek | net+minor/mosek | full/noalias/mosek | core+sector/mosek | core+local+psd/mosek | IVRSOC |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| network_23_Feeder_3.json | 5 | -1705.61 | 0.01+0.01 | 0.01+0.01 | 0.01+0.01 | 0.01+0.02 | 0.01+0.01 | 0.01+0.01 | 0.01+0.01 | 0.01+0.01 | 0.01+0.01 | 0.01+0.03 | 0.01+0.01 | 0.01+0.03 | 2.56+0.60 |
| network_9_Feeder_4.json | 24 | -4025.3 | 0.03+0.11 | 0.04+0.18 | 0.04+0.09 | 0.04+0.04 | 0.04+0.17 | 0.04+0.08 | 0.04+0.09 | 0.04+0.19 | 0.05+0.13 | 0.04+0.23 | 0.04+0.09 | 0.04+0.22 | 0.10+0.29 |
| network_5_Feeder_6.json | 36 | -2702.47 | 0.06+0.27 | 0.07+0.45 | 0.06+0.29 | 0.07+0.09 | 0.06+0.35 | 0.06+0.25 | 0.06+0.27 | 0.07+0.36 | 0.07+0.69 | 0.07+0.44 | 0.06+0.30 | 0.07+0.93 | 0.15+0.46 |
| network_18_Feeder_6.json | 45 | -2942.11 | 0.07+0.34 | 0.08+0.40 | 0.07+0.33 | 0.08+0.09 | 0.07+0.37 | 0.07+0.28 | 0.07+0.34 | 0.08+0.36 | 0.08+0.47 | 0.07+0.41 | 0.07+0.27 | 0.08+0.94 | 0.21+0.60 |
| network_22_Feeder_4.json | 54 | -4156.58 | 0.08+0.55 | 0.10+0.47 | 0.09+0.44 | 0.10+0.14 | 0.09+0.48 | 0.09+0.36 | 0.09+0.40 | 0.10+0.56 | 0.11+0.57 | 0.10+0.58 | 0.09+0.42 | 0.10+1.07 | 0.44+0.40 |
| network_13_Feeder_1.json | 77 | 1524.42 | 0.12+0.78 | 0.16+0.63 | 0.15+0.56 | 0.17+0.18 | 0.14+0.50 | 0.15+0.52 | 0.15+0.59 | 0.16+0.73 | 0.22+0.72 | 0.16+0.84 | 0.15+0.48 | 0.17+1.19 | 0.36+0.57 |
| network_18_Feeder_9.json | 96 | -1309.54 | 0.15+0.71 | 0.18+0.92 | 0.16+0.60 | 0.18+0.23 | 0.17+0.75 | 0.16+0.73 | 0.17+0.66 | 0.17+1.04 | 0.17+1.10 | 0.17+1.05 | 0.17+0.59 | 0.18+2.78 | 0.44+1.57 |
| network_19_Feeder_4.json | 110 | -3917.78 | 0.17+0.73 | 0.20+0.85 | 0.19+0.72 | 0.21+0.22 | 0.19+0.83 | 0.19+0.66 | 0.19+0.72 | 0.20+0.84 | 0.24+0.98 | 0.19+0.98 | 0.19+0.72 | 0.20+0.81 | 0.47+1.01 |
| network_3_Feeder_2.json | 140 | -7257.7 | 0.22+1.30 | 0.27+1.43 | 0.25+1.03 | 0.27+0.33 | 0.26+1.29 | 0.25+0.99 | 0.25+1.14 | 0.26+1.59 | 0.25+1.76 | 0.27+2.02 | 0.25+1.04 | 0.27+1.86 | 0.73+1.23 |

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
