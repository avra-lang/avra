#!/bin/bash
# tool-witness: --self-test
# A CHILD COMPILER, KEPT: `AVRA_BIN` for a suite whose cases run `<tree>/avra`. Each child runs
# `AVRA_CHILD_BIN` as it would have, its words passed through as they come, and leaves under
# `$AVRA_CHILDREN/<case>/` (the case the suite's runner names in `AVRA_CASE`) its arguments, what it
# said on each stream and how it ended, a file each, named by its pid. A child is stopped by its
# group, as std-process and tools/watch.sh stop one, so a signal reaches the compiler beside this script.
set -u
# waited <pid>: the child's status, its wait waited again only while a signal interrupted it and the child
# lives. WAIT'S OWN ANSWER ENDS THE LOOP: a pid this shell no longer owns answers "not a child" (127) at
# once, though `kill -0` still finds a live process there, and asking again would spin until it ends.
waited() {
    while :; do
        wait "$1"
        w_st=$?
        [ "$w_st" -gt 128 ] && [ "$w_st" -ne 127 ] && kill -0 "$1" 2>/dev/null || return "$w_st"
    done
}
if [ "${1:-}" = --self-test ]; then
    # A LIVE PID THAT IS NO CHILD, by construction: a sleep whose parent left, so this shell cannot wait on it
    alien=$( (sleep 3 > /dev/null 2>&1 & echo $!) )
    t0=$(date +%s)
    waited "$alien" 2> /dev/null
    st=$?
    took=$(( $(date +%s) - t0 ))
    kill "$alien" 2> /dev/null
    [ "$st" = 127 ] && [ "$took" -lt 2 ] || { echo "child_kept: self-test: a live pid that is no child was waited $took s (status $st) — the wait spins"; exit 1; }
    # A CHILD THAT ENDS: its own status comes back
    (exit 7) &
    waited $!
    st=$?
    [ "$st" = 7 ] || { echo "child_kept: self-test: a child that exited 7 was waited as $st"; exit 1; }
    echo "child_kept: self-test passed — 2 fixtures"
    exit 0
fi
real=${AVRA_CHILD_BIN:?AVRA_CHILD_BIN names the compiler a child runs}
case=${AVRA_CASE:-no case}
dir=${AVRA_CHILDREN:?AVRA_CHILDREN names where children are kept}/$(printf '%s' "$case" | cksum | cut -d' ' -f1)
mkdir -p "$dir"
[ -f "$dir/case" ] || printf '%s\n' "$case" >"$dir/case"
at=$dir/$$
printf '%s\n' "$@" >"$at.args"
# THE TEES OUTLIVE THE GROUP'S SIGNALS: a stop signals the group, and a tee it ended would cut the
# compiler's words off at the signal — what it says while it stops is the part a red row needs.
# An ignored signal stays ignored across `exec`, so each tee lives until the compiler's end closes it.
"$real" "$@" > >(trap '' TERM INT HUP; exec tee "$at.out") 2> >(trap '' TERM INT HUP; exec tee "$at.err" >&2) &
child=$!
# a signal to the child's group reaches the compiler once, as it would unwrapped; this script's own
# copy is absorbed, and its wait, interrupted, is waited again, so the status is the compiler's own
# LICENSED scratch_law: a fixture child that must outlive the signals its parent's kill sends
trap ':' TERM INT HUP
waited "$child"
status=$?
# an interrupted wait answers the signal, and the child may end before `kill -0` asks: the wait that
# reaps it, if one is left to, answers its own status
wait "$child" 2>/dev/null
last=$?
[ "$last" -eq 127 ] || status=$last
wait
printf '%s\n' "$status" >"$at.exit"
exit "$status"
