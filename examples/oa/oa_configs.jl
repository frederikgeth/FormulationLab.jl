# Named IVROA configurations for ablation experiments.
#
# Each entry is (families, bounds, solver, extra OAOptions keywords). Names are
# stable so result files can be compared across runs: add entries rather than
# editing existing ones. Solver suffix: /mosek, /clar (Clarabel), /ipopt
# (ε-smoothed cones, ε = 1e-2; smaller ε did not converge in the first probes).

const OA_LOCAL=[:rlt,:power_cone,:cp_secant,:sector]
const OA_CORE=[:network_rlt,:complex_minor]
const OA_PROP=[:declared,:propagate]
const OA_IPOPT=(cone_smoothing=1e-2,)

_cfg(families,solver;bounds=OA_PROP,extra=(;))=(;families,bounds,solver,extra)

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
    "core+local+psd/mosek"     => _cfg([OA_CORE;OA_LOCAL;:local_psd],:mosek),
    # Real-minor core (most reliable on certified bounds) plus each family.
    "net+minor+cminor/mosek"   => _cfg([:network_rlt,:minor,:complex_minor],:mosek),
    "net+minor+cone/mosek"     => _cfg([:network_rlt,:minor,:power_cone],:mosek),
    "net+minor+sec/mosek"      => _cfg([:network_rlt,:minor,:cp_secant],:mosek),
    "net+minor+sector/mosek"   => _cfg([:network_rlt,:minor,:sector],:mosek),
    "net+minor+rlt/mosek"      => _cfg([:network_rlt,:minor,:rlt],:mosek),
    "net+minor+local/mosek"    => _cfg([:network_rlt,:minor,OA_LOCAL...],:mosek),
    "net+minor+psd/mosek"      => _cfg([:network_rlt,:minor,:local_psd],:mosek),
    "net+minor/obbt-v-cut/mosek" => _cfg([:network_rlt,:minor],:mosek;bounds=[OA_PROP;:obbt],
                                       extra=(obbt_targets=:voltage,obbt_time_limit=300.0,obbt_cutoff=:nlp)),
    "default/mosek"            => _cfg([:network_rlt,:minor,:rlt],:mosek),
    "default/clar"             => _cfg([:network_rlt,:minor,:rlt],:clarabel),
    # Physical voltage–current cones on every line end (IVRSOC's "physical projections").
    "default+linecone/mosek"   => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true)),
    # Certified feasibility OBBT of voltage coordinates on the cheap net+minor
    # relaxation, then the line-cone model (no cutoff: with Mosek a cutoff row
    # left OBBT duals too inaccurate to certify any tightening). Uses every Julia
    # thread (julia -t N); 600 s OBBT budget, widest boxes first.
    "default+linecone/obbt-v/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               moment_scale_floor=1.0)),
    # Line cones with moment scaling only for magnitudes above 1 (needed after
    # OBBT; without OBBT it is a portfolio member, better on some feeders).
    "default+linecone/floor1/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scale_floor=1.0)),
    # Physics-based scaling (roadmap A1–A2): moment scales from declared per-unit
    # magnitudes (fixed under OBBT), tiny-coefficient cleanup, row equilibration.
    "default/nominal/mosek"    => _cfg([:network_rlt,:minor,:rlt],:mosek;
        extra=(moment_scaling=:nominal,row_conditioning=:clean_equilibrate)),
    "default+linecone/nominal/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate)),
    "default+linecone/obbt-v/nominal/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate)),
    # Drop-basis minors (roadmap 2b): minors of nearly equal voltages across
    # short lines are written on (V, Z·I/δ), restoring a strict interior.
    "net+minor/drop/mosek"     => _cfg([:network_rlt,:minor],:mosek;extra=(minor_basis=:drop,)),
    "default/drop/mosek"       => _cfg([:network_rlt,:minor,:rlt],:mosek;extra=(minor_basis=:drop,)),
    "default+linecone/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               minor_basis=:drop)),
    "default+linecone/floor1/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scale_floor=1.0,minor_basis=:drop)),
    "default+linecone/nominal/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop)),
    "default+linecone/obbt-v/nominal/drop/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop)),
    "default+linecone/nominal/drop/small05/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,small_scale_ratio=0.05)),
    "default+linecone/nominal/drop/small20/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,small_scale_ratio=0.2)),
    "default+linecone/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    "default+linecone/obbt-v/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    # Local OBBT: each subproblem over the 4000 rows nearest its target, 3 rounds.
    "default+linecone/obbt-local/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               obbt_scope=:local,obbt_depth=1000,obbt_max_rows=4000,obbt_rounds=3,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    # Auto OBBT scope: one global round on small OBBT models, else 3 local rounds.
    # Portability: the no-OBBT best configuration on Clarabel (finding 28).
    "default+linecone/nominal/drop/rltcomb/clar" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:clarabel;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    "default+linecone/nominal/drop/rltcomb/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:clarabel_reg;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    # Local 5x5 PSD blocks [1 x'; x X] per power channel (finding 32).
    "default+linecone+psd/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:mosek;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    "default+linecone+psd/nominal/drop/rltcomb/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:clarabel_reg;
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    # Default (line PSD) + dual-ranked local OBBT, Clarabel throughout (finding 33).
    "default+psd/obbt-rank10/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:clarabel_reg;bounds=[OA_PROP;:obbt],
        extra=(obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               obbt_scope=:local,obbt_depth=1000,obbt_max_rows=4000,obbt_rounds=3,obbt_rank=:dual,obbt_fraction=0.1,obbt_rerank=false)),
    "default+psd/obbt-rank25/clarreg" => _cfg([:network_rlt,:minor,:rlt,:power_cone,:local_psd],:clarabel_reg;bounds=[OA_PROP;:obbt],
        extra=(obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               obbt_scope=:local,obbt_depth=1000,obbt_max_rows=4000,obbt_rounds=3,obbt_rank=:dual,obbt_fraction=0.25,obbt_rerank=false)),
    # Dual-ranked local OBBT: one ranking solve, then the top 10% of targets, 3 rounds.
    "default+linecone/obbt-rank10/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               obbt_scope=:local,obbt_depth=1000,obbt_max_rows=4000,obbt_rounds=3,obbt_rank=:dual,obbt_fraction=0.1,obbt_rerank=false,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    "default+linecone/obbt-auto/nominal/drop/rltcomb/mosek" => _cfg([:network_rlt,:minor,:rlt,:power_cone],:mosek;bounds=[OA_PROP;:obbt],
        extra=(power_channels=[:load,:generator,:voltage_source,:ibr,:ibr_internal,:line_from,:line_to],power_cone_xlink=true,
               obbt_targets=:voltage,obbt_families=[:network_rlt,:minor],obbt_time_limit=600.0,obbt_threads=Threads.nthreads(),
               obbt_scope=:auto,obbt_depth=1000,obbt_max_rows=4000,obbt_rounds=3,
               moment_scaling=:nominal,row_conditioning=:clean_equilibrate,minor_basis=:drop,rlt_basis=:combine)),
    # Presolve / coordinate ablations on core+local.
    "full/declared/mosek"      => _cfg([OA_CORE;OA_LOCAL],:mosek;bounds=[:declared]),
    "full/noframe/mosek"       => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(frames=:none,)),
    "full/noalias/mosek"       => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(aliasing=false,)),
    "full/homog/mosek"         => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(homogenize=true,)),
    "full/elim8/mosek"         => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(alias_max_terms=8,alias_max_fill=24)),
    "full/currents-rows/mosek" => _cfg([OA_CORE;OA_LOCAL],:mosek;extra=(row_multipliers=:currents,)),
    # OBBT (the runner substitutes the NLP objective for obbt_cutoff=:nlp).
    "full/obbt-all/mosek"      => _cfg([OA_CORE;OA_LOCAL],:mosek;bounds=[OA_PROP;:obbt],
                                       extra=(obbt_targets=:all,obbt_time_limit=300.0)),
    "full/obbt-all-cut/mosek"  => _cfg([OA_CORE;OA_LOCAL],:mosek;bounds=[OA_PROP;:obbt],
                                       extra=(obbt_targets=:all,obbt_time_limit=300.0,obbt_cutoff=:nlp)),
)

const OA_DEFAULT_PANEL=["lift/ipopt","local/mosek","net/mosek","net+minor/mosek","core/mosek",
    "core+cone/mosek","core+sec/mosek","core+sector/mosek","core+rlt/mosek",
    "core+local/mosek","core+local/clar","core+local/ipopt","core+local+mcc/mosek","core+local+psd/mosek",
    "full/declared/mosek","full/noframe/mosek","full/noalias/mosek","full/homog/mosek"]
