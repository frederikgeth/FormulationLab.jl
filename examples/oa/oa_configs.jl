# Named IVROA configurations for ablation experiments.
#
# Each entry is (families, bounds, solver, extra OAOptions keywords). Solver
# suffix: /mosek, /clar (Clarabel), /clarreg (Clarabel with
# `oa_solver_options(:clarabel)`-style regularisation), /ipopt (ε-smoothed
# cones, ε = 1e-2; smaller ε did not converge in the first probes).
#
# Every configuration sets the option knobs whose defaults changed during the
# experiments explicitly, so a name keeps the meaning it had when the findings
# (docs/src/oa_findings.md) were written, whatever the current OAOptions
# defaults are. The knobs and their values:
#
#   knob               until 2026-12-07 (findings 1–32)    current default (commit acba080)
#   moment_scaling     true (= :bounds), floor 1e-4        :nominal (floor ignored)
#   row_conditioning   :none                               :clean_equilibrate
#   minor_basis        :plain                              :drop
#   rlt_basis          :plain                              :combine
#   power_cone_xlink   false (from finding 11)             true
#   power_channels     devices only (OA_CH_DEVICE)         devices + line terminals (OA_CH_LINE)
#   psd_channels       every power channel (before 085c911) line terminals
#
# Name tokens switch one knob each: `linecone` = line-terminal channels with
# power_cone_xlink, `floor1` = moment_scale_floor 1 under :bounds scaling,
# `nominal` = :nominal scaling + :clean_equilibrate rows, `drop` = drop-basis
# minors, `rltcomb` = re-based network RLT rows, `psd` (with linecone) = line-
# terminal PSD blocks. Names without a token use the left column.
#
# Comparability: result files written before 2026-12-08 ran these names with
# the defaults of their date. After acba080 (2026-12-07 17:00), names without
# explicit knobs silently picked up the new defaults until this file pinned
# them; such files are not comparable to earlier ones. Known limits of the
# pinning, which cannot be restored by options:
#   - findings 1–6 ran before moment scaling existed (now :bounds);
#   - findings 1–10 ran with the power-cone x–X rows always on (now
#     power_cone_xlink=false for non-linecone names, as from finding 11 on);
#   - PSD blocks are congruence-scaled by channel caps since 085c911;
#   - bound propagation, presolve and the safe bound itself changed over time.
# Removed names (their options were removed): full/homog/mosek (homogenize),
# default+linecone/nominal/drop/small05/mosek and .../small20/mosek
# (small_scale_ratio). Add entries rather than editing existing ones.

const OA_LOCAL=[:rlt,:power_cone,:cp_secant,:sector]
const OA_CORE=[:network_rlt,:complex_minor]
const OA_PROP=[:declared,:propagate]
const OA_IPOPT=(cone_smoothing=1e-2,)
const OA_CH_DEVICE=[:load,:generator,:voltage_source,:ibr,:ibr_internal]
const OA_CH_LINE=[OA_CH_DEVICE;[:line_from,:line_to]]

# Knob baselines (see the table above) and the switches of the name tokens.
const OA_OLD=(moment_scaling=:bounds,moment_scale_floor=1e-4,row_conditioning=:none,minor_basis=:plain,
    rlt_basis=:plain,power_cone_xlink=false,power_channels=OA_CH_DEVICE,psd_channels=OA_CH_DEVICE)
const OA_LINECONE=(power_channels=OA_CH_LINE,power_cone_xlink=true)
const OA_FLOOR1=(moment_scale_floor=1.0,)
const OA_NOMINAL=(moment_scaling=:nominal,row_conditioning=:clean_equilibrate)
const OA_DROP=(minor_basis=:drop,)
const OA_RLTCOMB=(rlt_basis=:combine,)
const OA_PSDLINE=(psd_channels=[:line_from,:line_to],)
const OA_OBBT_V=(obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads())
const OA_OBBT_LOCAL=(obbt_scope=:local,obbt_depth=1000,obbt_max_rows=4000,obbt_rounds=3)

# `extra` is merged over OA_OLD, so every knob above is explicit in each entry.
_cfg(families,solver;bounds=OA_PROP,extra=(;))=(;families,bounds,solver,extra=merge(OA_OLD,extra))
const _LC=OA_LINECONE
const _LC_NDR=merge(OA_LINECONE,OA_NOMINAL,OA_DROP,OA_RLTCOMB)   # linecone/nominal/drop/rltcomb

const OA_CONFIGS=Dict{String,NamedTuple}(
    # Lifting only: nonconvex rows replaced by moment images, no cuts.
    "lift/ipopt"               => _cfg(Symbol[],:ipopt;bounds=[:declared],extra=OA_IPOPT),
    # Device-local cuts without network consistency.
    "local/mosek"              => _cfg(OA_LOCAL,:mosek),
    # Network consistency, then minors (real or complex), then local families.
    "net/mosek"                => _cfg([:network_rlt],:mosek),
    "net+minor/mosek"          => _cfg([:network_rlt,:minor],:mosek),
    "core/mosek"               => _cfg(OA_CORE,:mosek),
    "core+cone/mosek"          => _cfg([OA_CORE;:power_cone],:mosek),
    "core+sec/mosek"           => _cfg([OA_CORE;:cp_secant],:mosek),
    "core+sector/mosek"        => _cfg([OA_CORE;:sector],:mosek),
    "core+rlt/mosek"           => _cfg([OA_CORE;:rlt],:mosek),
    "core+local/mosek"         => _cfg([OA_CORE;OA_LOCAL],:mosek),
    "core+local/clar"          => _cfg([OA_CORE;OA_LOCAL],:clarabel),
    "core+local/ipopt"         => _cfg([OA_CORE;OA_LOCAL],:ipopt;extra=OA_IPOPT),
    "core+local+mcc/mosek"     => _cfg([OA_CORE;OA_LOCAL;:mccormick],:mosek),
    # PSD blocks on every (device) power channel, as before psd_channels existed.
    "core+local+psd/mosek"     => _cfg([OA_CORE;OA_LOCAL;:local_psd],:mosek),
    # Real-minor core plus each family.
    "net+minor+cminor/mosek"   => _cfg([:network_rlt,:minor,:complex_minor],:mosek),
    "net+minor+cone/mosek"     => _cfg([:network_rlt,:minor,:power_cone],:mosek),
    "net+minor+sec/mosek"      => _cfg([:network_rlt,:minor,:cp_secant],:mosek),
    "net+minor+sector/mosek"   => _cfg([:network_rlt,:minor,:sector],:mosek),
    "net+minor+rlt/mosek"      => _cfg([:network_rlt,:minor,:rlt],:mosek),
    "net+minor+local/mosek"    => _cfg([:network_rlt,:minor,OA_LOCAL...],:mosek),
    "net+minor+psd/mosek"      => _cfg([:network_rlt,:minor,:local_psd],:mosek),
    "net+minor/obbt-v-cut/mosek" => _cfg([:network_rlt,:minor],:mosek;bounds=[OA_PROP;:obbt],
                                       extra=(obbt_targets=:voltage,obbt_time_limit=300.0,obbt_cutoff=:nlp)),
    # Intended alias: "default" was the name of net+minor+rlt, the default family set of findings 7–32.
    "default/mosek"            => _cfg([:network_rlt,:minor,:rlt],:mosek),
    "default/clar"             => _cfg([:network_rlt,:minor,:rlt],:clarabel),
    # Physical voltage–current cones on every line end (IVRSOC's "physical projections").
    "default+linecone/mosek"   => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=_LC),
    # Safe-bound feasibility OBBT of voltage coordinates on the cheap net+minor
    # relaxation, then the line-cone model (no cutoff: with Mosek a cutoff row
    # left OBBT duals too inaccurate to give a safe bound for any tightening).
    # Uses every Julia thread (julia -t N); 600 s OBBT budget, widest boxes first.
    "default+linecone/obbt-v/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC,OA_OBBT_V,OA_FLOOR1)),
    # Line cones with moment scaling only for magnitudes above 1 (needed after
    # OBBT; without OBBT it is a portfolio member, better on some feeders).
    "default+linecone/floor1/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=merge(_LC,OA_FLOOR1)),
    # Physics-based scaling (roadmap A1–A2): moment scales from declared per-unit
    # magnitudes (fixed under OBBT), tiny-coefficient cleanup, row equilibration.
    "default/nominal/mosek"    => _cfg([:network_rlt,:minor,:rlt],:mosek;extra=OA_NOMINAL),
    "default+linecone/nominal/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=merge(_LC,OA_NOMINAL)),
    "default+linecone/obbt-v/nominal/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC,OA_OBBT_V,OA_NOMINAL)),
    # Drop-basis minors (roadmap 2b): minors of nearly equal voltages across
    # short lines are written on (V, Z·I/δ), restoring a strict interior.
    "net+minor/drop/mosek"     => _cfg([:network_rlt,:minor],:mosek;extra=OA_DROP),
    "default/drop/mosek"       => _cfg([:network_rlt,:minor,:rlt],:mosek;extra=OA_DROP),
    "default+linecone/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=merge(_LC,OA_DROP)),
    "default+linecone/floor1/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=merge(_LC,OA_FLOOR1,OA_DROP)),
    "default+linecone/nominal/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=merge(_LC,OA_NOMINAL,OA_DROP)),
    "default+linecone/obbt-v/nominal/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC,OA_OBBT_V,OA_NOMINAL,OA_DROP)),
    "default+linecone/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;extra=_LC_NDR),
    "default+linecone/obbt-v/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC_NDR,OA_OBBT_V)),
    # Local OBBT: each subproblem over the 4000 rows nearest its target, 3 rounds.
    "default+linecone/obbt-local/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC_NDR,OA_OBBT_V,OA_OBBT_LOCAL)),
    # Portability: the no-OBBT best configuration on Clarabel (finding 28).
    "default+linecone/nominal/drop/rltcomb/clar" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:clarabel;extra=_LC_NDR),
    "default+linecone/nominal/drop/rltcomb/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:clarabel_reg;extra=_LC_NDR),
    # Local 5x5 PSD blocks [1 x'; x X] on line terminals (finding 32). The
    # clarreg entry is the current OAOptions default (commit acba080).
    "default+linecone+psd/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:mosek;
        extra=merge(_LC_NDR,OA_PSDLINE)),
    "default+linecone+psd/nominal/drop/rltcomb/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:clarabel_reg;
        extra=merge(_LC_NDR,OA_PSDLINE)),
    # Default (line PSD) + dual-ranked local OBBT, Clarabel throughout (finding 33).
    "default+psd/obbt-rank10/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:clarabel_reg;bounds=[OA_PROP;:obbt],
        extra=merge(_LC_NDR,OA_PSDLINE,OA_OBBT_V,OA_OBBT_LOCAL,(obbt_rank=:dual,obbt_fraction=0.1,obbt_rerank=false))),
    "default+psd/obbt-rank25/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:clarabel_reg;bounds=[OA_PROP;:obbt],
        extra=merge(_LC_NDR,OA_PSDLINE,OA_OBBT_V,OA_OBBT_LOCAL,(obbt_rank=:dual,obbt_fraction=0.25,obbt_rerank=false))),
    # Dual-ranked local OBBT: one ranking solve, then the top 10% of targets, 3 rounds.
    "default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC_NDR,OA_OBBT_V,OA_OBBT_LOCAL,(obbt_rank=:dual,obbt_fraction=0.1,obbt_rerank=false))),
    # Auto OBBT scope: one global round on small OBBT models, else 3 local rounds.
    "default+linecone/obbt-auto/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=merge(_LC_NDR,OA_OBBT_V,OA_OBBT_LOCAL,(obbt_scope=:auto,))),
    # Presolve / coordinate ablations on core+local.
    "full/declared/mosek"      => _cfg([OA_CORE;OA_LOCAL],:mosek;bounds=[:declared]),
    "full/noframe/mosek"       => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(frames=:none,)),
    "full/noalias/mosek"       => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(aliasing=false,)),
    "full/elim8/mosek"         => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(alias_max_terms=8,alias_max_fill=24)),
    "full/currents-rows/mosek" => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(row_multipliers=:currents,)),
    # OBBT (the runner substitutes the NLP objective for obbt_cutoff=:nlp).
    "full/obbt-all/mosek"      => _cfg([OA_CORE;OA_LOCAL],:mosek;bounds=[OA_PROP;:obbt],
                                       extra=(obbt_targets=:all,obbt_time_limit=300.0)),
    "full/obbt-all-cut/mosek"  => _cfg([OA_CORE;OA_LOCAL],:mosek;bounds=[OA_PROP;:obbt],
                                       extra=(obbt_targets=:all,obbt_time_limit=300.0,obbt_cutoff=:nlp)),
)

# The ablation panel of findings 1–6 (full/homog/mosek removed with `homogenize`).
const OA_DEFAULT_PANEL=["lift/ipopt","local/mosek","net/mosek","net+minor/mosek","core/mosek",
    "core+cone/mosek","core+sec/mosek","core+sector/mosek","core+rlt/mosek",
    "core+local/mosek","core+local/clar","core+local/ipopt","core+local+mcc/mosek","core+local+psd/mosek",
    "full/declared/mosek","full/noframe/mosek","full/noalias/mosek"]
# The current OAOptions default (line PSD, regularised Clarabel; no Mosek needed).
const OA_CURRENT_DEFAULT="default+linecone+psd/nominal/drop/rltcomb/clarreg"
