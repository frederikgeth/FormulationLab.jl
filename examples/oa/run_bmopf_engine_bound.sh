#!/bin/sh
# Compare the IVRSDP safe bound with BMOPFTools' IVR engine on the note's panel.
#
#   sh examples/oa/run_bmopf_engine_bound.sh OUTPUT_DIR
#
# Four scenarios as in run_ivrsdp_note_panel.sh, on the unmodified networks
# (OA_EXACT_GROUNDS=0). Writes engine_{small,large}_{scenario}.json.
set -eu
out=${1:?output directory}
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
run() { # name, DER scale, i_max scale, load scale
    for set in small large; do
        manifest=$here/manifest_enwl_small.json
        [ "$set" = large ] && manifest=$here/manifest_large.json
        OA_EXACT_GROUNDS=0 BENCH_Q_PF=0.9 BENCH_DER_SCALE=$2 BENCH_IMAX_SCALE=$3 BENCH_LOAD_SCALE=$4 \
            julia --project="$here/../../test/integration" "$here/bmopf_engine_bound.jl" "$manifest" "$out/engine_${set}_$1.json"
    done
}
run base 1 1 1
run der2 2 1 1
run der2_imax08 2 0.8 1
run load12 1 1 1.2
