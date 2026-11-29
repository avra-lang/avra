#!/bin/sh
# tool-witness: run by the gate's edit-planted slice
# THE EDIT WITNESS SHOWN TO REFUSE: each case of witness_program_edit run by a compiler that carries a
# planted stale answer (tools/edit-plants/stale-answer.patch — a question of a query AVRA_PLANTED_STALE
# names stands on its kept answer unchecked), that query named, must refuse, and its words must name
# its case. The whole witness run by the same compiler with nothing planted must hold, so the plant is
# no fault until named. Every planted case runs at once, as the cores and memory slots allow, its words
# said in the cases' order. A case no stale answer can move is said as one this witness cannot see.
#
#   sh tools/witness_edit_planted.sh [compiler]   the planted compiler (default build/avra-planted)
#   sh tools/witness_edit_planted.sh --build      that compiler made: HEAD in a worktree, the patch laid
#                                                 on, one `make try` by build/avra over the builder's
#                                                 stores where the gate laid them
. "$(dirname "$0")/lib/scratch.sh"
. "$(dirname "$0")/lib/slots.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

# case|the query its plant leaves stale|the words its refusal holds
PLANTED='check|lowered_under|after the held fn'"'"'s edit
embed|const_settlement|after the embedded file'"'"'s edit
infer|lowered_under|after a reached fn gains a failure
derived|file_items|after a derived record'"'"'s edit
lawed|law_findings|the lawed edit was not refused
composed|file_items|after a composition'"'"'s body edit
gathered|lowered_gathered|the gathered program printed
1|lowered_under|after the edit of app/src/cache.av
2|lowered_under|after the edit of lib/src/queries.av
3|lowered_under|after the edit of app/src/cache.av
4|lowered_under|after the edit of lib/src/time.av
5|file_items|after the edit of app/src/fmt.av
6|lowered_under|after the edit of app/src/fmt.av
7|file_items|after the edit of app/src/baseline.av
8|file_items|after the edit of app/src/baseline.av
9|file_items|after the edit of app/src/checking.av
11|lowered_under|after the edit of app/src/cache.av
12|lowered_under|after the edit of app/src/cache.av
13|lowered_under|after the edit of app/src/cache.av
rename|file_items|after a defaulted seat renamed twice'

# each case no stale answer moves, and why: no edit, or an edit that moves no product
UNSEEN='10|the manifest line moves no product, so warm == cold cannot see a fault in it
modes-whole-1|it makes no edit, so a stale answer is the answer; a key blind to the mode is the fault it guards
modes-whole-2|it makes no edit, so a stale answer is the answer; a key blind to the mode is the fault it guards
modes-layered-1|it makes no edit, so a stale answer is the answer; a key blind to the mode is the fault it guards
modes-layered-2|it makes no edit, so a stale answer is the answer; a key blind to the mode is the fault it guards'

if [ "${1:-}" = --build ]; then
    scratch_dir tmp
    tree="$tmp/tree"
    ended() { git -C "$root" worktree remove --force "$tree" >/dev/null 2>&1 || :; git -C "$root" worktree prune >/dev/null 2>&1 || :; }
    scratch_also ended
    git worktree add -q --detach "$tree" HEAD || { echo "witness_edit_planted: no worktree of HEAD"; exit 1; }
    (cd "$tree" && git apply "$root/tools/edit-plants/stale-answer.patch") || { echo "witness_edit_planted: the plant no longer lays on this tree — renew it"; exit 1; }
    mkdir -p "$tree/build" "$tmp/machine"
    cp -p build/avra build/.avra-built-from "$tree/build/"
    for d in build/gate/builder-store/packages/cli/.avra-cache; do [ ! -d "$d" ] || { mkdir -p "$tree/packages/cli/.avra-cache" && cp -R "$d/." "$tree/packages/cli/.avra-cache/"; }; done
    for d in build/gate/builder-store/build/gate/*/machine; do [ ! -d "$d" ] || cp -R "$d/." "$tmp/machine/"; done
    t0=$(date +%s)
    (cd "$tree" && AVRA_CACHE_DIR="$tmp/machine" AVRA_STORE_KEPT_HERE=1 make -s try) >"$tmp/try.log" 2>&1 || { tail -20 "$tmp/try.log"; echo "witness_edit_planted: the planted compiler did not build"; exit 1; }
    cp -p "$tree/build/avra-try" build/avra-planted
    echo "witness_edit_planted: build/avra-planted made in $(( $(date +%s) - t0 )) s"
    exit 0
fi

planted=${1:-build/avra-planted}
[ -x "$planted" ] || { echo "witness_edit_planted: no planted compiler at $planted — \`sh tools/witness_edit_planted.sh --build\`"; exit 1; }
scratch_dir tmp

# the case `$1` (a PLANTED line) run with its plant: it holds only where the witness refuses in its words
one() {
    c=${1%%|*}; rest=${1#*|}; q=${rest%%|*}; words=${rest#*|}
    out=$(AVRA_PLANTED_STALE="$q" WITNESS_ONLY="$c" sh tools/witness_program_edit.sh "$planted" 2>&1)
    if [ $? = 0 ]; then echo "witness_edit_planted: $c PASSED with $q stale — the witness cannot see that fault"; return 1; fi
    printf '%s\n' "$out" | grep -qF -- "$words" || { echo "witness_edit_planted: $c refused with $q stale, but not in its words (\`$words\`):"; printf '%s\n' "$out" | tail -n 4; return 1; }
    echo "witness_edit_planted: $c refused with $q stale, naming it"
}
if [ "${2:-}" = --one ]; then one "$3"; exit $?; fi

sh tools/witness_program_edit.sh "$planted" >"$tmp/unplanted.log" 2>&1 || { tail -n 8 "$tmp/unplanted.log"; echo "witness_edit_planted: with nothing planted the witness did not hold"; exit 1; }
echo "witness_edit_planted: nothing planted — the witness holds"
printf '%s\n' "$PLANTED" | slots_run "$tmp/cases" "${WITNESS_SLOT_MB:-800}" sh "$0" "$planted" --one
said=$?
printf '%s\n' "$UNSEEN" | while IFS='|' read -r c why; do echo "witness_edit_planted: $c — no stale answer moves it: $why"; done
[ "$said" = 0 ] && echo "witness_edit_planted: $(printf '%s\n' "$PLANTED" | wc -l | tr -d ' ') case(s) refused their planted fault, each naming it"
exit "$said"
