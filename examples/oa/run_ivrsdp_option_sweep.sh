#!/bin/sh
# Run the IVRSDP option sweep (examples/oa/ivrsdp_option_sweep.jl) on the five
# ablation feeders, base case and DER x2, appending to OUTPUT.jsonl.
#
#   sh examples/oa/run_ivrsdp_option_sweep.sh OUTPUT.jsonl REFERENCE_DIR
#
# REFERENCE_DIR holds the run_ivrsdp_note_panel.sh outputs ({small,large}_{base,der2}.json).
set -eu
out=${1:?output file}
refdir=${2:?reference directory}
here=$(cd "$(dirname "$0")" && pwd)
: > "$out"
for scen in base:1 der2:2; do
    name=${scen%%:*}; der=${scen#*:}
    for case in network_13_Feeder_1 network_18_Feeder_9 network_2_Feeder_4 network_13_Feeder_4 Network_8_Feeder_2; do
        set_=small
        case $case in network_2_Feeder_4|network_13_Feeder_4|Network_8_Feeder_2) set_=large;; esac
        BENCH_Q_PF=0.9 BENCH_DER_SCALE=$der julia --project="$here/../../test/integration" \
            "$here/ivrsdp_option_sweep.jl" "$case" "$refdir/${set_}_$name.json" "$out" ${VARIANTS:-} || true
    done
done
