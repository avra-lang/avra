#!/bin/sh
# EACH STORE BUG THE FUZZER EXISTS FOR IS FOUND BY IT WITH ITS FIX TAKEN BACK. Every patch under
# tools/store-fuzz/ takes one fix back out of this tree; for each, a copy of the tree with the patch
# laid on, a compiler built from it, and the fuzzer run over that regression's seeds — which must
# FAIL. A patch that no longer lays on is refused by name: renew it against the tree, never drop it.
#   1 an unrecorded read whose key doesn't cover its miss: faced_signature, the machine store poisoned
#   2 orphans kept by a write: a new answer nothing reaches, written standing
#   3 a directory listing that names the store beside its sources: a neighbour's save works again
#   4 the stale-reader meet: what a reader that stands no more read, asked and written back — taken
#     back WITH 5, which makes any place that comes back a root and so leaves the meet's ask
#     harmless; the fuzzer's seat, seat, seat (a method's defaulted seat added, renamed twice) holds
#     with 4 alone taken back and fails with both
#   5 a place that comes back not made a root: a record checked read by read works a lost answer out
#     again, written standing where no root reaches it
#   6 a rebased chain's roots: a root a delta made, rewritten as no root, lost over the base alone
#   7 an answer held for one process judged kept: a question answering what an input held never keeps
#     its own, so a later process works it out again — and a warm check said what a cold one does not
# Each compiler build is the long part (minutes); the builds run side by side, then every seed. `--laid`
# builds nothing: it says whether every patch still lays on this tree, and names each that doesn't.
#
#   sh tools/store_fuzz_regressions.sh [<n>…]      (default: every patch)
#   sh tools/store_fuzz_regressions.sh --laid
. "$(dirname "$0")/lib/scratch.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
if [ "${1:-}" = --laid ]; then
    looked=0
    stale=""
    for patch in tools/store-fuzz/regress-*.patch; do
        [ -f "$patch" ] || continue
        looked=$((looked + 1))
        git apply --check "$patch" 2>/dev/null || stale="$stale $patch"
    done
    [ "$looked" -gt 0 ] || { echo "store_fuzz_regressions: no patch under tools/store-fuzz/ to lay on" >&2; exit 1; }
    [ -z "$stale" ] || { echo "store_fuzz_regressions: of $looked patches, these no longer lay on this tree — renew each against it:$stale" >&2; exit 1; }
    echo "store_fuzz_regressions: $looked patches lay on this tree"
    exit 0
fi
# the seeds, the steps and the fixture each regression is held to: a draw that reaches its shape (the
# unrecorded read's is the board's, a dev loop's half-typed declaration, as its own witness has it)
seeds_of() {
    case $1 in
        1) echo "1-5 2 board" ;;
        2) echo "2-7 12 packages" ;;
        3) echo "4-6 13 packages" ;;
        4) echo "1-2 3 packages" ;;
        5) echo "1-2 3 packages" ;;
        6) echo "14-15 8 packages" ;;
        7) echo "1-16 12 packages" ;;
    esac
}
# THE REGRESSIONS RUN SIDE BY SIDE: every patch's compiler built at once, then every patch's every
# seed fuzzed as a process of its own, each phase as wide as `wisp slots` says the machine holds jobs
# of its size (`@std/process`'s `memory_slots`, the one rule), and said in patch order, then seed
# order, however the jobs ended. A job writes its own log and status, read back in the order asked.
slotted_pids=
# how many jobs of $1 MB run at once, as `wisp slots` answers; one at a time where it answers nothing
slots() {
    w=$("$fuzzer" slots "$1" 2>/dev/null | tail -1)
    case $w in
        ''|*[!0-9]*|0) echo "store_fuzz_regressions: \`wisp slots\` answered no width — one job at a time" >&2; echo 1 ;;
        *) echo "$w" ;;
    esac
}
# the slotted jobs still running
running() {
    n=0
    for p in $slotted_pids; do if kill -0 "$p" 2>/dev/null; then n=$((n + 1)); fi; done
    echo "$n"
}
# $2… started once fewer than $1 slotted jobs run
slotted() {
    width=$1
    shift
    while [ "$(running)" -ge "$width" ]; do sleep 1; done
    "$@" &
    slotted_pids="$slotted_pids $!"
}
# every slotted job ended
slotted_wait() {
    for p in $slotted_pids; do wait "$p" 2>/dev/null || :; done
    slotted_pids=
}
only=${*:-1 2 3 4 5 6 7}
# what one compiler build and one seed's fuzz hold at most, in MB
BUILD_MB=4000
FUZZ_MB=1500
fuzzer=$(./wisp --compiler "$root/build/avra" --path) || { echo "store_fuzz_regressions: no wisp to fuzz with" >&2; exit 2; }
works=
for n in $only; do
    patch=$(ls tools/store-fuzz/regress-"$n"-*.patch 2>/dev/null | head -1)
    [ -n "$patch" ] || { echo "store_fuzz_regressions: no patch numbered $n" >&2; exit 2; }
    scratch_dir work
    git worktree add -q --detach "$work" HEAD || exit 2
    scratch_also "git worktree remove --force '$work'"
    git diff HEAD | (cd "$work" && git apply --allow-empty) || { echo "store_fuzz_regressions: this tree's own edits don't lay on a copy" >&2; exit 2; }
    (cd "$work" && git apply "$root/$patch") || { echo "store_fuzz_regressions: $patch no longer lays on this tree — renew it against the tree" >&2; exit 2; }
    works="$works $n:$work"
done
width=$(slots "$BUILD_MB")
echo "store_fuzz_regressions: building $(set -- $only; echo $#) compiler(s), $width at once"
for nw in $works; do
    work=${nw#*:}
    slotted "$width" sh -c 'cd "$1" && mkdir -p build && cp -p "$2"/build/avra "$2"/build/.avra-built-from "$2"/build/*.o "$2"/build/*.a build/ 2>/dev/null; AVRA_PROGRAM_NET=0 make avra build/sqlite3.o build/sqlite_sentinel.o >make.log 2>&1; echo $? > make.status' built "$work" "$root"
done
slotted_wait
for nw in $works; do
    n=${nw%%:*} work=${nw#*:}
    [ "$(cat "$work/make.status" 2>/dev/null)" = 0 ] || { echo "store_fuzz_regressions: regression $n's compiler didn't build:" >&2; tail -20 "$work/make.log" >&2; exit 2; }
done
# the seeds a range `<lo>-<hi>` or `<n>` names, one a line
seeds_in() { lo=${1%-*} hi=${1#*-}; seq "$lo" "$hi"; }
width=$(slots "$FUZZ_MB")
echo "store_fuzz_regressions: fuzzing, $width seed(s) at once"
# each seed's compiles take the same slots the seeds do, so the two widths never multiply
AVRA_MAX_COMPILES=$width
export AVRA_MAX_COMPILES
for nw in $works; do
    n=${nw%%:*} work=${nw#*:}
    set -- $(seeds_of "$n")
    for s in $(seeds_in "$1"); do
        slotted "$width" sh -c '"$1" store_fuzz --compiler "$2/build/avra" --fixture "$3" --seeds "$4" --steps "$5" --no-shrink > "$2/fuzz-$4.log" 2>&1; echo $? > "$2/fuzz-$4.status"' fuzzed "$fuzzer" "$work" "$3" "$s" "$2"
    done
done
slotted_wait
missed=""
for nw in $works; do
    n=${nw%%:*} work=${nw#*:}
    patch=$(ls tools/store-fuzz/regress-"$n"-*.patch | head -1)
    set -- $(seeds_of "$n")
    broke="" found=""
    for s in $(seeds_in "$1"); do
        case $(cat "$work/fuzz-$s.status" 2>/dev/null) in
            0) ;;
            1) found="$found $s" ;;
            *) broke="$broke $s" ;;
        esac
    done
    if [ -n "$broke" ]; then
        echo "store_fuzz_regressions: $patch — the harness failed on seed(s)$broke, which finds nothing:" >&2
        for s in $broke; do grep "harness failed" "$work/fuzz-$s.log" | head -2 >&2; done
        exit 2
    elif [ -z "$found" ]; then
        echo "store_fuzz_regressions: $patch — NOT FOUND over seeds $1, $2 steps each, on the $3 fixture"
        missed="$missed $n"
    else
        echo "store_fuzz_regressions: $patch — found by seed(s)$found:"
        for s in $found; do grep "FAILS\|replay with" "$work/fuzz-$s.log" | sed 's/^/    /'; done
    fi
done
[ -z "$missed" ] || { echo "store_fuzz_regressions: the fuzzer missed:$missed" >&2; exit 1; }
echo "store_fuzz_regressions: every regression found"
