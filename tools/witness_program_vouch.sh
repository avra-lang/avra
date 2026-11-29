#!/bin/sh
# THE VOUCH, WITNESSED (@std/program's vouch.av): a cold check of the cli, over a machine store that
# holds only the toolchain's laid std answers, stands records by the vouch; one std file edited, the
# verdict no longer holds and no record stands by the vouch, every one read by read, and the check
# finds the same.
#   sh tools/witness_program_vouch.sh [<avra>]
. "$(dirname "$0")/lib/scratch.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
avra=${1:-build/avra}
[ -x "$avra" ] || { echo "witness_program_vouch: no compiler at $avra"; exit 1; }
ls build/answers/vouch-* > /dev/null 2>&1 || { echo "witness_program_vouch: no vouch in build/answers — \`make avra\` lays one beside the std answers"; exit 1; }
edited=packages/std-text/src/text.av
scratch_dir work
cp "$edited" "$work/kept.av"
put_back() { cp "$work/kept.av" "$edited"; }
scratch_also put_back
# a check of the cli from an empty package store over a machine store a first such check filled, so
# the main process stands what it reuses (a first check's work-ahead processes stand theirs, uncounted):
# its findings to `$1.out`, how many records stood by the vouch on stdout
checked() {
    mkdir -p "$work/$1.machine"
    for pass in first counted; do
        [ ! -d packages/cli/.avra-cache ] || mv packages/cli/.avra-cache "$work/$1.$pass.store"
        AVRA_PROGRAM_NET=0 AVRA_MACHINE_STORE_DIR="$work/$1.machine" "$avra" check --counts packages/cli > "$work/$1.out" 2> "$work/$1.err"
    done
    sed -n 's/^vouch: \([0-9][0-9]*\) records stood by the vouch.*/\1/p' "$work/$1.err" | tail -1
}
fails=0
check() { # <got> <want> <claim>
    if [ "$1" = "$2" ]; then echo "witness_program_vouch: ok — $3"; else echo "witness_program_vouch: FAIL — $3 (got $1, want $2)"; fails=$((fails + 1)); fi
}
held=$(checked held)
check "$([ "${held:-0}" -gt 0 ] && echo stood || echo none)" stood "an unchanged tree stands records by the vouch (${held:-0}; none where build/answers holds another compiler's answers — \`make avra\` lays this one's)"
printf '\n// the vouch witness edit\n' >> "$edited"
moved=$(checked moved)
put_back
check "${moved:-?}" 0 "one std file edited, no record stands by the vouch"
check "$(cmp -s "$work/held.out" "$work/moved.out" && echo same || echo apart)" same "the check finds the same either way"
[ "$fails" = 0 ] || exit 1
