#!/bin/sh
# Rerun the IVRSDP safe-bound panel quoted in docs/src/ivrsdp_method.md.
#
#   sh examples/oa/run_ivrsdp_note_panel.sh OUTPUT_DIR [small|large]
#
# Four scenarios on the reduced ENWL feeders of manifest_enwl_small.json and
# manifest_large.json (which adds two snapshots of the 907-bus lvtestcase):
# base (DER reactive capability at power factor 0.9), DER x2, DER x2 with line
# ratings x0.8, and load x1.2. LP dual repair uses Clarabel (no licence needed).
# Each scenario also runs multiplier_gap_panel.jl with the same settings.
# Data paths: see run_oa_panel.jl (BMOPF_DATA, DTC_DATA). The table and figure
# are written at the end by examples/oa/ivrsdp_note_figures.py.
set -eu
out=${1:?output directory}
sets=${2:-"small large"}
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
run() { # name, DER scale, i_max scale, load scale
    for set in $sets; do
        manifest=$here/manifest_enwl_small.json
        [ "$set" = large ] && manifest=$here/manifest_large.json
        BENCH_Q_PF=0.9 BENCH_DER_SCALE=$2 BENCH_IMAX_SCALE=$3 BENCH_LOAD_SCALE=$4 SDP_REPAIR=clarabel \
            julia --project="$here/../../test/integration" "$here/run_sdp_panel.jl" "$manifest" "$out/${set}_$1.json"
        BENCH_Q_PF=0.9 BENCH_DER_SCALE=$2 BENCH_IMAX_SCALE=$3 BENCH_LOAD_SCALE=$4 \
            julia --project="$here/../../test/integration" "$here/multiplier_gap_panel.jl" "$manifest" "$out/multiplier_${set}_$1.json"
    done
}
run base 1 1 1
run der2 2 1 1
run der2_imax08 2 0.8 1
run load12 1 1 1.2
[ "$sets" = "small large" ] && python3 "$here/ivrsdp_note_figures.py" "$out"
exit 0
