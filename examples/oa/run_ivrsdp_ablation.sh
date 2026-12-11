#!/bin/sh
# Run the IVRSDP ablation ladder of docs/src/ivrsdp_method.md, Section 5.
#
#   sh examples/oa/run_ivrsdp_ablation.sh OUTPUT.jsonl
#
# One Julia process per (case, rung) so that peak memory is per run. Run it on
# an otherwise idle machine: it records wall-clock times. The dense rung is
# solved only on the two smallest feeders (13 and 23 minutes there); on the
# others it is built and measured (dense_size). APPEND=1 keeps OUTPUT.jsonl.
set -eu
out=${1:?output file}
here=$(cd "$(dirname "$0")" && pwd)
[ "${APPEND:-0}" = 1 ] || : > "$out"
cases=${CASES:-"network_13_Feeder_1 network_18_Feeder_9 network_2_Feeder_4 network_13_Feeder_4 Network_8_Feeder_2"}
for case in $cases; do
    dense=dense_size
    case $case in network_13_Feeder_1|network_18_Feeder_9) dense=dense;; esac
    for rung in $dense chordal_nosplit default branch_flow; do
        julia --project="$here/../../test/integration" "$here/ivrsdp_ablation.jl" "$case" "$rung" "$out" || true
    done
done
