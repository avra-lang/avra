#!/bin/sh
# THE VOUCH, WITNESSED (@std/program's vouch.av): a cold check of the cli, over a machine store that
# holds only the toolchain's laid std answers, stands records by the vouch; a fn added to a cli file
# then stands fewer by it than that cold check did, since the frontier the cold check kept holds what
# stood by the vouch; one std file edited, the verdict no longer holds and no record stands by the
# vouch, every one read by read, and the check finds the same. The answers are laid beside the
# compiler first where they aren't (std_answers.sh, keyed, so laid ones stand), and taken away after
# where none stood before.
#   sh tools/witness_program_vouch.sh [<avra>]
. "$(dirname "$0")/lib/scratch.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
avra=${1:-build/avra}
[ -x "$avra" ] || { echo "witness_program_vouch: no compiler at $avra"; exit 1; }
laid_before=$([ -e build/answers ] && echo yes || echo no)
unlay() { [ "$laid_before" = yes ] || rm -rf build/answers; }
scratch_also unlay
STD_ANSWERS_COMPILER=1 STD_ANSWERS_REFUSED=skip sh tools/std_answers.sh "$root/$avra" "$root/packages" "$root/build/answers" > /dev/null ||
    { echo "witness_program_vouch: the std answers were not laid beside $avra"; exit 1; }
edited=packages/std-text/src/text.av
added=packages/cli/src/commands/cache.av
scratch_dir work
cp "$edited" "$work/kept.av"
cp "$added" "$work/kept_added.av"
put_back() { cp "$work/kept.av" "$edited"; cp "$work/kept_added.av" "$added"; }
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
# the check of `$1` run again over the stores it left, a fn added to a cli file: how many records stood
# by the vouch
warm_added() {
    printf '\nfn vouch_witness_added() -> int { 3 }\n' >> "$added"
    AVRA_PROGRAM_NET=0 AVRA_MACHINE_STORE_DIR="$work/$1.machine" "$avra" check --counts packages/cli > /dev/null 2> "$work/$1.added.err"
    cp "$work/kept_added.av" "$added"
    sed -n 's/^vouch: \([0-9][0-9]*\) records stood by the vouch.*/\1/p' "$work/$1.added.err" | tail -1
}
fails=0
check() { # <got> <want> <claim>
    if [ "$1" = "$2" ]; then echo "witness_program_vouch: ok — $3"; else echo "witness_program_vouch: FAIL — $3 (got $1, want $2)"; fails=$((fails + 1)); fi
}
held=$(checked held)
check "$([ "${held:-0}" -gt 0 ] && echo stood || echo none)" stood "an unchanged tree stands records by the vouch (${held:-0}; none where build/answers holds another compiler's answers — \`make avra\` lays this one's)"
after=$(warm_added held)
check "$([ "${after:-${held:-0}}" -lt "${held:-0}" ] && echo fewer || echo more)" fewer "a fn added to a cli file stands fewer records by the vouch than the cold check did (${after:-?} against ${held:-0}): the frontier holds what stood by it"
printf '\n// the vouch witness edit\n' >> "$edited"
moved=$(checked moved)
put_back
check "${moved:-?}" 0 "one std file edited, no record stands by the vouch"
check "$(cmp -s "$work/held.out" "$work/moved.out" && echo same || echo apart)" same "the check finds the same either way"
[ "$fails" = 0 ] || exit 1
