#!/bin/sh
# tool-witness: --self-test
# THE WATCHDOG AND THE BUILD LOCK: `sh tools/watch.sh <cap_mb> <cmd…>`
# runs one heavy step — a gate, a suite, a whole-package check —
# and polls the footprint of it and every descendant twice a second,
# killing the whole tree past the cap and printing the peak. The
# machine is shared with a loaded desktop; a step that grows past
# its cap is a defect, and a wreck that names its peak beats a
# stall the kernel panics on.
#
# HEAVY STEPS ARE ADMITTED BY MEMORY, MACHINE-WIDE: the lock is a
# set of slot directories in /tmp, so every worktree and every
# session queues on the same ones; a second step starts only while
# the machine has AVRA_SLOT_MB (the measured peak of a cli or compiler-package check) available beyond what the
# steps still ramping are owed, AVRA_BUILD_SLOTS=<n> fixes the count. A waiting step says who holds it. The lock dies with the
# step, however the step dies. `./avra` takes this lock ITSELF for
# any package-scale run, so no path around it exists; a step that
# already runs under the lock (AVRA_WATCH_HELD set) runs its
# children directly.
#
# THE MEMORY FLOOR: a step does not START while the machine has
# less than AVRA_MEM_FLOOR MB available — the belt against heavy work
# another session runs outside the lock. Two compilers beside a loaded
# desktop panicked a 16 GB machine twice.
# AND A RUNNING STEP IS KILLED when the machine falls under AVRA_WATCH_FREE_MB available
# while its tree grows: its own count misses what the compressor or swap holds.
# Every floor reads the one measure of available memory, and every default is the settings'
# declaration's (tools/lib/avra_settings.sh, generated).
#
# AVRA_WATCH_TRACE=1 prints each poll's per-process footprint, so a
# peak's composition can be read. A gate is ~0.3 GB honestly
# measured; the cap is 6000 by default, a wreck-catcher.
# PROFILING runs under the lock too: AVRA_SAMPLE=<seconds> samples
# the step (after AVRA_SAMPLE_AFTER seconds, default 0) into
# AVRA_SAMPLE_FILE (default build/avra-sample.txt, PER-WORKTREE — a
# shared one hands you another lane's profile as your own, and a
# wrong measurement read as yours is this tree's costliest shape).
# The window must
# END before the step does, or `sample` writes nothing.
# Exit status is the command's, or 137 when the cap fired.

# THE TREE WALKERS, DEFINED BEFORE ANY TRAP OR SELF-TEST CAN CALL
# THEM: no state, safe wherever a trap needs them, and callable from
# fixture 3 below.
#
# MEMORY IS COUNTED BY PROCESS GROUP, NEVER A ppid WALK. A pgid is
# assigned once and never goes stale; a ppid does, the instant a
# parent dies and is reparented away — and once that freed pid is
# reused by an unrelated process elsewhere on a loaded machine, a
# walk matching on ppid attributes the reused pid's whole subtree to
# the wrong root. `tree_pids` takes a `ps -eo pid=,pgid=` snapshot on
# stdin so a hand-built one can prove this by construction.
. "$(dirname "$0")/lib/scratch.sh"
. "$(dirname "$0")/lib/avra_settings.sh"
tree_pids() {
    awk -v root="$1" '$2 == root { print $1 }'
}
tree_mem() {
    pids=$(ps -eo pid=,pgid= | tree_pids "$1")
    [ -n "$AVRA_WATCH_TRACE" ] && footprint $pids 2>/dev/null | awk '/\[[0-9]+\]:.*Footprint:/ { for (i=1; i<=NF; i++) if ($i=="Footprint:") printf "%s %s%s  ", $1, $(i+1), $(i+2) } END { print "" }' >&2
    # a per-process header reads `name [pid]: … Footprint: N MB`; the
    # Summary that follows several pids repeats their total
    footprint $pids 2>/dev/null | awk '
        /\[[0-9]+\]:.*Footprint:/ {
            for (i=1; i<=NF; i++) if ($i=="Footprint:") {
                v=$(i+1)+0; u=$(i+2)
                if (u=="GB") v*=1024; else if (u=="KB") v/=1024; else if (u=="B") v=0
                s+=v
            }
        }
        END { print int(s) }'
}
# WHETHER A SLOT OR A TICKET HAS NO LIVE HOLDER. A holder writes its pid a moment after it
# makes the directory, so a process killed in between (a machine's OOM kill) leaves a directory
# with an EMPTY pid, and reading "no pid" as "alive" stalled every later build until someone
# moved it by hand. A dead pid is gone; an empty or missing one is gone once the directory has
# stood a minute, far longer than the moment it is written in.
holder_gone() {
    h=$(cat "$1/pid" 2>/dev/null)
    if [ -n "$h" ]; then
        ! kill -0 "$h" 2>/dev/null
        return
    fi
    [ -n "$(find "$1" -maxdepth 0 -mmin +1 2>/dev/null)" ]
}
# THE KILL REACHES MORE THAN THE GROUP: a process that left it (a grandchild that made a group
# of its own, a child whose group was never set) is the tree's still, and once its parent is
# killed it lives on under init. So the kill takes the group AND every descendant of the root,
# each judged by walking up its parent links in ONE `pid ppid pgid` snapshot — read at one
# instant, no link in it is stale, which is the ppid hazard above.
tree_kill() {
    ps -eo pid=,ppid=,pgid= | tree_reached "$1" | xargs kill -9 2>/dev/null
}
tree_reached() {
    awk -v root="$1" '
        { parent[$1] = $2; group[$1] = $3 }
        END {
            for (p in parent) {
                if (group[p] == root) { print p; continue }
                q = p
                for (i = 0; i < 64 && q != root && (q in parent) && parent[q] != q; i++) q = parent[q]
                if (q == root) print p
            }
        }'
}
# THE TRIPWIRE IS RSS (PSS where the kernel has it), read in milliseconds; the footprint —
# `footprint` walks the process's whole map, seconds on a big one —
# is read every fourth poll for the honest peak. A process once grew
# from 7 GB to 16 GB between two footprint polls.
# A CHILD BETWEEN SPAWN AND EXEC SHARES ITS PARENT'S ADDRESS SPACE and `ps` reports the parent's RSS
# for it: summed, one heap reads as two, and a 3.5 GB parent trips a 6 GB cap for the half second
# of a spawn. A big process whose RSS equals its parent's to the kilobyte is that same memory,
# counted once. Input: `pid pgid rss ppid` per line, rss in KB.
rss_sum() {
    awk -v root="$1" '
        $2 == root { rss[$1] = $3; parent[$1] = $4 }
        END {
            for (p in rss) {
                if (parent[p] != p && (parent[p] in rss) && rss[p] == rss[parent[p]] && rss[p] > 102400) continue
                s += rss[p]
            }
            print int(s / 1024)
        }'
}
# WHERE THE KERNEL SAYS WHAT A PROCESS REALLY HOLDS, RSS IS THE WRONG SUM: a forked tree (the
# evaluator's `run(8)`, a test that forks workers) shares its copy-on-write pages, and each
# process's RSS counts every shared page again — eight workers over a 500 MB parent read as
# 4 GB and trip a cap nothing came near. PSS gives each shared page to its sharers in
# proportion, so the tree's sum is the memory it takes, and a real allocation counts in full; a
# clean mapped page the kernel takes back counts not at all (memcap.sh --charged).
# Linux only (smaps_rollup); macOS keeps ps's RSS, whose footprint poll is the honest number.
tree_pss() {
    pids=$(ps -eo pid=,pgid= | tree_pids "$1")
    for p in $pids; do echo "/proc/$p/smaps_rollup"; done | xargs cat 2>/dev/null | sh "$(dirname "$0")/memcap.sh" --charged
}
tree_rss() {
    if [ -r /proc/self/smaps_rollup ]; then
        tree_pss "$1"
    else
        ps -eo pid=,pgid=,rss=,ppid= | rss_sum "$1"
    fi
}
# THE MACHINE FLOOR IS THE TRIPWIRE RSS CANNOT BE: on macOS a page the compressor holds or swap
# took is in no process's RSS, so a forked burst copying a 5 GB parent's pages read as 2 GB while
# the machine went to 22 GB. What the MACHINE has left is read instead, by the runtime's one
# definition of available memory (runtime/avra_pool_size.c, the row a program sizes its processes by),
# built once into build/avra-memory beside the tree's other tools: rebuilt only where it is missing
# or older than its C, and built under a fresh name and moved into place, so two steps starting
# together never read half a binary.
memory_c="$(cd "$(dirname "$0")/.." && pwd)/runtime/avra_pool_size.c"
memory_bin="$(cd "$(dirname "$0")/.." && pwd)/build/avra-memory"
memory_built() {
    [ -x "$memory_bin" ] && [ "$memory_bin" -nt "$memory_c" ] && return 0
    command -v cc >/dev/null 2>&1 || return 1
    mkdir -p "$(dirname "$memory_bin")" &&
        cc -O1 -DAVRA_MEMORY_MAIN -I "$(dirname "$memory_c")" -o "$memory_bin.$$" "$memory_c" &&
        mv -f "$memory_bin.$$" "$memory_bin"
}
# The MB the page counts `<page> <free> <inactive> <speculative>` make available, by the one definition.
memory_mb() { memory_built && "$memory_bin" "$@"; }
# THE TREE'S VIRTUAL SIZE IN MB: what it has mapped, counted whether a page is resident, compressed
# or swapped, and a forked child brings its parent's whole map. Cheap as RSS, and the one growth
# signal a compressed or forked burst cannot hide from.
tree_vsz() {
    ps -eo pid=,pgid=,vsz= | awk -v root="$1" '$2 == root { s += $3 } END { print int(s / 1024) }'
}
# `<available MB> <compressor MB>` of the machine; nothing where it cannot be read.
machine_free() { memory_built && "$memory_bin" 2>/dev/null; }
# The machine's available MB, 0 where it cannot be read.
available_mb() { set -- $(machine_free); echo "${1:-0}"; }
# What a step waiting on the start floor says; nothing once the machine has the floor available, or
# where it cannot be read.
start_floor_said() {
    set -- $(machine_free)
    [ -z "$1" ] || [ "$1" -ge "$floor" ] && return 0
    echo "watch: the machine has $1 MB available, under the ${floor} MB floor — waiting"
}
# THE GUARDED COMMAND BECOMES A PROCESS-GROUP LEADER, WITH OR WITHOUT A
# TTY: its own pgid, equal to its own pid, is what the tree walkers
# above key on for memory. `setsid` is preferred, because it gives the
# child a group with no terminal at all. On macOS (no `setsid`) the child
# makes its own group BEFORE it execs, through perl's `setpgrp`: job
# control is a race there — bash's `set -m` has the child call setpgid
# into a group the shell chose, and where that group belongs to another
# session the call fails ("child setpgid (…): Operation not permitted")
# and the child stays in the watcher's own group, counted by nobody and
# killed by nobody. `set -m` is the last fallback, its stderr shut
# because dash without a tty answers it with "can't access tty; job
# control turned off" — a line a caller's output diff reads as content.
if command -v setsid >/dev/null 2>&1; then
    leader() { setsid "$@" & }
elif command -v perl >/dev/null 2>&1; then
    leader() { perl -e 'setpgrp(0, 0) or die "watch: setpgrp: $!\n"; exec { $ARGV[0] } @ARGV or die "watch: exec $ARGV[0]: $!\n"' "$@" & }
else
    set -m 2>/dev/null
    leader() { "$@" & }
fi

# FOUR FIXTURES. Fixtures 1 and 2 each take a LOCK OF THEIR OWN
# (AVRA_BUILD_LOCK), so a self-test never contends the real
# machine-wide queue every other session on this box is standing in.
# Fixture 1 proves a QUEUED waiter's ticket is dropped and the process
# actually exits on TERM, never just detouring through the trap and
# looping on. Fixture 2 proves a HOLDING watcher's TERM kills the
# guarded child before releasing the lock, rather than orphaning it
# unwatched. Fixture 3 takes no lock at all — it feeds `tree_pids` a
# hand-built snapshot and proves a decoy sharing a coincidental pid or
# ppid with the watched tree is never counted, by construction rather
# than by winning a real pid-reuse race. Fixture 4 needs no lock
# either: it proves the GUARDED TREE GETS A PROCESS GROUP OF ITS OWN
# with no tty, the property the memory cap and both TERM traps rest on,
# by launching a leader with a grandchild and tree-killing it.
self_test() {
    # A self-test run FROM INSIDE a held lock (`make gate` under this
    # very watchdog) inherits AVRA_WATCH_HELD, and the re-entrancy
    # check at the top of the file would exec every fixture straight
    # through with no lock, no ticket, no "waiting" line at all —
    # not a failure of the fix, a self-test that never exercised it.
    unset AVRA_WATCH_HELD
    here="$(cd "$(dirname "$0")" && pwd)"
    watch="$here/$(basename "$0")"
    scratch_dir tmp

    lock1="$tmp/lock1"
    mkdir -p "$lock1"
    echo $$ > "$lock1/pid"
    AVRA_BUILD_LOCK="$lock1" AVRA_BUILD_SLOTS=1 sh "$watch" 6000 sleep 30 \
        > "$tmp/waiter.out" 2>&1 &
    waiter=$!
    i=0
    while [ $i -lt 40 ] && ! grep -q "busy — waiting" "$tmp/waiter.out" 2>/dev/null; do
        sleep 0.25; i=$((i + 1))
    done
    if ! grep -q "busy — waiting" "$tmp/waiter.out" 2>/dev/null; then
        echo "watch: self-test: fixture 1 never reported waiting"; kill -9 "$waiter" 2>/dev/null
        return 1
    fi
    kill -TERM "$waiter"
    i=0
    while [ $i -lt 40 ] && kill -0 "$waiter" 2>/dev/null; do sleep 0.25; i=$((i + 1)); done
    if kill -0 "$waiter" 2>/dev/null; then
        echo "watch: self-test: a QUEUED waiter ignored TERM"; kill -9 "$waiter" 2>/dev/null
        return 1
    fi
    if [ -n "$(ls "$lock1.q" 2>/dev/null)" ]; then
        echo "watch: self-test: a TERM'd waiter's ticket was not dropped"
        return 1
    fi

    lock2="$tmp/lock2"
    AVRA_BUILD_LOCK="$lock2" AVRA_BUILD_SLOTS=1 sh "$watch" 6000 sleep 30 \
        > "$tmp/holder.out" 2>&1 &
    holder=$!
    i=0
    while [ $i -lt 40 ] && [ ! -f "$lock2/pid" ]; do sleep 0.25; i=$((i + 1)); done
    if [ ! -f "$lock2/pid" ]; then
        echo "watch: self-test: fixture 2 never acquired the lock"; kill -9 "$holder" 2>/dev/null
        return 1
    fi
    child=$(ps -eo pid=,ppid=,comm= | awk -v p="$holder" '$2==p && $3=="sleep"{print $1; exit}')
    if [ -z "$child" ]; then
        echo "watch: self-test: fixture 2's guarded child was never found"; kill -9 "$holder" 2>/dev/null
        return 1
    fi
    kill -TERM "$holder"
    i=0
    while [ $i -lt 40 ] && kill -0 "$holder" 2>/dev/null; do sleep 0.25; i=$((i + 1)); done
    if kill -0 "$holder" 2>/dev/null; then
        echo "watch: self-test: a HOLDING watcher ignored TERM"; kill -9 "$holder" 2>/dev/null
        return 1
    fi
    if [ -d "$lock2" ]; then
        echo "watch: self-test: a TERM'd holder left the lock in place"
        return 1
    fi
    i=0
    while [ $i -lt 40 ] && kill -0 "$child" 2>/dev/null; do sleep 0.25; i=$((i + 1)); done
    if kill -0 "$child" 2>/dev/null; then
        echo "watch: self-test: a TERM'd holder orphaned its guarded child"; kill -9 "$child" 2>/dev/null
        return 1
    fi

    # A REUSED pid IS A DECOY'S ppid field STILL NAMING A NUMBER THAT
    # NOW BELONGS TO A LIVE TREE MEMBER. 501 is a genuine child of root
    # 500; the decoy at 777 is an unrelated process, in an unrelated
    # group, whose own ppid happens to equal 501 (as an exited child's
    # freed pid, reused elsewhere, would) and whose rss dwarfs the real
    # tree's. A ppid-chain walk would follow 501 straight to it; pgid
    # membership cannot, because pgid is never consulted from a stale
    # number.
    snapshot="500 500 500 1024
501 500 500 2048
777 501 9999 999999"
    got=$(printf '%s\n' "$snapshot" | awk '{print $1, $3}' | tree_pids 500 | sort -n | tr '\n' ' ')
    if [ "$got" != "500 501 " ]; then
        echo "watch: self-test: fixture 3 wanted pids '500 501 ', got '$got'"
        return 1
    fi
    rss=$(printf '%s\n' "$snapshot" | awk '{print $1, $3, $4, $2}' | rss_sum 500)
    if [ "$rss" != 3 ]; then
        echo "watch: self-test: fixture 3 wanted 3 MB, the decoy's rss leaked in as $rss MB"
        return 1
    fi
    # A SPAWN TWIN is its parent's memory: counted once. A child of its own size is a real one.
    twins="500 500 500 3500000
501 500 500 3500000
502 500 500 2048"
    rss=$(printf '%s\n' "$twins" | awk '{print $1, $3, $4, $2}' | rss_sum 500)
    if [ "$rss" != 3419 ]; then
        echo "watch: self-test: fixture 3 wanted 3419 MB (a spawn twin counted once), got $rss MB"
        return 1
    fi
    apart="500 500 500 3500000
501 500 500 3400000"
    rss=$(printf '%s\n' "$apart" | awk '{print $1, $3, $4, $2}' | rss_sum 500)
    if [ "$rss" != 6738 ]; then
        echo "watch: self-test: fixture 3 wanted 6738 MB (two real processes both counted), got $rss MB"
        return 1
    fi

    # Fixture 4: a leader and the grandchild it spawns share one pgid,
    # and tree_kill on the leader's pid takes both. Without a group of
    # its own the root pgid matches no process, so tree_kill reaches
    # nothing and the cap never fires — the exact weakening dash's
    # refused `set -m` left behind.
    leader sh -c 'sleep 30 & wait' >/dev/null 2>&1
    lead=$!
    i=0
    n=0
    while [ $i -lt 40 ]; do
        n=$(ps -eo pid=,pgid= | tree_pids "$lead" | wc -l | tr -d ' ')
        [ "$n" -ge 2 ] && break
        sleep 0.25; i=$((i + 1))
    done
    if [ "$n" -lt 2 ]; then
        echo "watch: self-test: fixture 4 — the guarded tree has no process group of its own (pgid $lead holds $n pid(s))"
        tree_kill "$lead"; kill -9 "$lead" 2>/dev/null
        return 1
    fi
    tree_kill "$lead"
    sleep 0.3
    # A ZOMBIE IS DEAD: a killed grandchild stays in the table until its
    # new parent reaps it, and a container's first process may never.
    if ps -eo pid=,pgid=,stat= | awk -v root="$lead" '$2 == root && $3 !~ /^Z/ { found=1 } END { exit !found }'; then
        echo "watch: self-test: fixture 4 — tree_kill left the guarded tree alive"
        kill -9 "$lead" 2>/dev/null
        return 1
    fi
    # fixture 5: the empty-pid slot a killed holder leaves. Reaped once it is old, never while
    # it is young (a holder may be about to write), and a live or dead pid is judged by the pid.
    held_dir="$tmp/slot"
    mkdir "$held_dir"
    holder_gone "$held_dir" && { echo "watch: self-test: fixture 5 — a young empty slot was reaped"; return 1; }
    touch -t 200001010000 "$held_dir"
    holder_gone "$held_dir" || { echo "watch: self-test: fixture 5 — an old empty slot was held forever"; return 1; }
    echo "$$" > "$held_dir/pid"
    holder_gone "$held_dir" && { echo "watch: self-test: fixture 5 — a live holder's slot was reaped"; return 1; }
    sleep 0 & dead=$!
    wait "$dead"
    echo "$dead" > "$held_dir/pid"
    holder_gone "$held_dir" || { echo "watch: self-test: fixture 5 — a dead holder's slot was kept"; return 1; }
    # fixture 6 (Linux): the tripwire reads the memory a tree TAKES. Eight forked workers over one
    # parent share its pages, so their RSS sums past the cap while the tree holds a fraction of it
    # and is left to finish; one process really holding more than the cap is still killed.
    fixtures=6
    if [ -r /proc/self/smaps_rollup ] && command -v cc >/dev/null 2>&1; then
        lock6="$tmp/lock6"
        # held <mb> <forks> <seconds>: <mb> MB written, then <forks> children sharing it that sleep,
        # or, with none, this process sleeping
        cat > "$tmp/held.c" <<'C'
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
int main(int argc, char** argv) {
    if (argc != 4) return 2;
    size_t bytes = strtoul(argv[1], NULL, 10) << 20;
    int forks = atoi(argv[2]);
    unsigned seconds = (unsigned)atoi(argv[3]);
    char* block = malloc(bytes);
    if (!block) return 1;
    memset(block, 'x', bytes);
    for (int i = 0; i < forks; i++)
        if (fork() == 0) { sleep(seconds); _exit(block[bytes / 2] == 'x' ? 0 : 1); }
    if (forks == 0) sleep(seconds);
    while (wait(NULL) > 0) {}
    return block[bytes / 2] == 'x' ? 0 : 1;
}
C
        cc -O1 -o "$tmp/held" "$tmp/held.c" || { echo "watch: self-test: fixture 6 — its memory holder did not build"; return 1; }
        AVRA_BUILD_LOCK="$lock6" sh "$watch" 600 "$tmp/held" 150 8 4 > "$tmp/forked.out" 2>&1
        forked=$?
        if [ "$forked" -ne 0 ]; then
            echo "watch: self-test: fixture 6 — eight forked workers sharing one 150 MB parent were killed under a 600 MB cap (status $forked): $(cat "$tmp/forked.out")"
            return 1
        fi
        AVRA_BUILD_LOCK="$lock6" sh "$watch" 600 "$tmp/held" 900 0 10 > "$tmp/hog.out" 2>&1
        hog=$?
        if [ "$hog" -ne 137 ]; then
            echo "watch: self-test: fixture 6 — a process really holding 900 MB was not killed by a 600 MB cap (status $hog): $(cat "$tmp/hog.out")"
            return 1
        fi
    else
        fixtures=5
        echo "watch: self-test: fixture 6 not run — it reads /proc/self/smaps_rollup and builds its holder with cc"
    fi
    # fixture 7: the machine floor. The free, inactive and speculative pages are what is available, by the one
    # definition the runtime's row answers (runtime/avra_pool_size.c), and the machine answers it live. Then, live, with the floor above
    # anything a machine has: a tree that grows is killed and says why, and one that holds steady
    # finishes — so a floor read from the machine fires on growth that no count of the tree sees.
    got=$(memory_mb 16384 6400 3200 6400)
    if [ "$got" != "250" ]; then
        echo "watch: self-test: fixture 7 wanted '250' (MB available of 16000 pages of 16 KB), got '$got'"
        return 1
    fi
    set -- $(machine_free)
    if [ -z "$1" ] || [ "$1" -le 0 ]; then
        echo "watch: self-test: fixture 7 — the machine's available memory read as '$*'"
        return 1
    fi
    # both rules, the slot count and the floor, read the one helper
    : > "$tmp/memory.c"
    printf '#!/bin/sh\necho 1234 56\n' > "$tmp/avra-memory"
    chmod +x "$tmp/avra-memory"
    touch -t 203001010000 "$tmp/avra-memory"
    got=$(memory_c="$tmp/memory.c"; memory_bin="$tmp/avra-memory"; echo "$(available_mb) $(machine_free)")
    if [ "$got" != "1234 1234 56" ]; then
        echo "watch: self-test: fixture 7 wanted the slot count and the floor both read from the helper ('1234 1234 56'), got '$got'"
        return 1
    fi
    # the start floor too, in MB: under it a step waits and says so, over it a step starts
    got=$(memory_c="$tmp/memory.c"; memory_bin="$tmp/avra-memory"; floor=2000; start_floor_said)
    if [ "$got" != "watch: the machine has 1234 MB available, under the 2000 MB floor — waiting" ]; then
        echo "watch: self-test: fixture 7 wanted the start floor to wait at 1234 MB under 2000, got '$got'"
        return 1
    fi
    got=$(memory_c="$tmp/memory.c"; memory_bin="$tmp/avra-memory"; floor=1000; start_floor_said)
    if [ -n "$got" ]; then
        echo "watch: self-test: fixture 7 wanted the start floor to let a step start at 1234 MB over 1000, got '$got'"
        return 1
    fi
    fixtures=$((fixtures + 1))
    if command -v cc >/dev/null 2>&1; then
        lock7="$tmp/lock7"
        # grown <steps>: 20 MB more written every tenth of a second, <steps> times
        cat > "$tmp/grown.c" <<'C'
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
char* held[1000];
int main(int argc, char** argv) {
    int steps = argc > 1 ? atoi(argv[1]) : 40;
    for (int i = 0; i < steps && i < 1000; i++) {
        held[i] = malloc(20u << 20);
        if (!held[i]) return 1;
        for (size_t j = 0; j < (20u << 20); j += 4096) held[i][j] = (char)(i + j);
        usleep(100000);
    }
    return held[steps / 2][4096] == 0 ? 2 : 0;
}
C
        cc -O1 -o "$tmp/grown" "$tmp/grown.c" || { echo "watch: self-test: fixture 7 — its grower did not build"; return 1; }
        AVRA_BUILD_LOCK="$lock7" AVRA_WATCH_FREE_MB=999999999 sh "$watch" 600000 "$tmp/grown" 40 > "$tmp/grown.out" 2>&1
        grew=$?
        if [ "$grew" -ne 137 ] || ! grep -q "the machine floor fired" "$tmp/grown.out"; then
            echo "watch: self-test: fixture 7 — a tree growing while the machine is under its floor was not killed (status $grew): $(cat "$tmp/grown.out")"
            return 1
        fi
        AVRA_BUILD_LOCK="$lock7" AVRA_WATCH_FREE_MB=999999999 sh "$watch" 600000 sleep 2 > "$tmp/steady.out" 2>&1
        steady=$?
        if [ "$steady" -ne 0 ]; then
            echo "watch: self-test: fixture 7 — a tree holding steady was killed by the machine floor (status $steady): $(cat "$tmp/steady.out")"
            return 1
        fi
    fi
    # fixture 8: a grandchild that leaves the guarded group is still the tree's. The cap fires on
    # a tree whose child spawns one into a group of its own, and the kill must reach it too.
    lock8="$tmp/lock8"
    AVRA_BUILD_LOCK="$lock8" sh "$watch" 1 sh -c "perl -e 'setpgrp(0, 0); exec \"sleep\", \"30\"' & echo \$! > '$tmp/left.pid'; sleep 30" > "$tmp/left.out" 2>&1
    left=$(cat "$tmp/left.pid" 2>/dev/null)
    sleep 0.3
    if [ -z "$left" ]; then
        echo "watch: self-test: fixture 8 — its grandchild never started: $(cat "$tmp/left.out")"
        return 1
    fi
    if ps -o stat= -p "$left" 2>/dev/null | grep -qv '^Z'; then
        echo "watch: self-test: fixture 8 — the cap's kill left a grandchild that left the group alive (pid $left)"
        kill -9 "$left" 2>/dev/null
        return 1
    fi
    fixtures=$((fixtures + 1))
    echo "watch: self-test passed — $fixtures fixtures"
}
if [ "$1" = "--self-test" ]; then
    self_test
    exit $?
fi
cap_mb="$1"; shift
# WHAT IS WATCHED KNOWS ITS CAP: a run that shares itself out across processes admits them against
# the cap it will be killed at, not the machine's free memory alone
export AVRA_CAP_MB="$cap_mb"
if [ -n "$AVRA_WATCH_HELD" ]; then
    exec "$@"
fi
# The guarded command becomes a process-group leader through `leader`,
# defined with the tree walkers above; the tree walkers key on that
# pgid, never on a ppid chain.
slots="${AVRA_BUILD_SLOTS:-}"
slot_mb="${AVRA_SLOT_MB:-$unset_AVRA_SLOT_MB}"
slots_max="${AVRA_SLOTS_MAX:-$unset_AVRA_SLOTS_MAX}"
ramp_s="${AVRA_RAMP_S:-$unset_AVRA_RAMP_S}"
lock="${AVRA_BUILD_LOCK:-/tmp/avra-build.lock}"
floor="${AVRA_MEM_FLOOR:-$unset_AVRA_MEM_FLOOR}"

# A LINK THAT RUNS OUT OF DISK DELETES `build/avra`. `make bootstrap`
# links straight at it (`-o build/avra`), so an ENOSPC there leaves the
# tree with NO COMPILER — the same class this file's memory floor
# exists to prevent, on the other resource, with a worse ending.
# AND DISK DOES NOT FREE ITSELF, so under the floor this FREES it — the
# regenerable caches, by tools/free_disk.sh — and refuses only when
# nothing regenerable is left. A wait loop would spin forever while
# looking like patience. Checked BEFORE the lock, so a refusal does
# not queue behind someone else's build.
disk_floor="${AVRA_DISK_FLOOR_MB:-$unset_AVRA_DISK_FLOOR_MB}"
free_mb=$(df -Pm . 2>/dev/null | awk 'NR==2 {print $4}')
if [ -n "$free_mb" ] && [ "$free_mb" -lt "$disk_floor" ]; then
    sh "$(dirname "$0")/free_disk.sh" "$((disk_floor * 2))"
    free_mb=$(df -Pm . 2>/dev/null | awk 'NR==2 {print $4}')
fi
if [ -n "$free_mb" ] && [ "$free_mb" -lt "$disk_floor" ]; then
    echo "watch: ${free_mb} MB free, under the ${disk_floor} MB floor — refusing to start" >&2
    echo "watch:   a link that runs out of disk DELETES build/avra, and \`make bootstrap\`" >&2
    echo "watch:   links straight at it. Free space first; AVRA_DISK_FLOOR_MB moves the floor." >&2
    exit 2
fi
# THE SLOTS, AND THE QUEUE IN FRONT OF THEM. The lock is N
# directories, not one: a gate peaks at ~0.83 GB on a 16 GB machine,
# so serialising every heavy step was a cap set for a tree whose gate
# cost 2.4 GB and leaked, and the guard outlived its reason. SLOT 1
# KEEPS THE OLD PATH, so a worktree still running the one-slot script
# contends for it and the two exclude each other during a rollout.
# AND THE SLOTS ARE ENTERED IN ARRIVAL ORDER, because N slots taken by
# `mkdir` alone is still a race: a lane running back-to-back steps
# re-takes a slot before a waiting lane's next poll, and one lane lost
# 161 times while queueing correctly. A waiter takes a TICKET above
# every ticket outstanding and tries the slots only when no older
# ticket is WAITING — a ticket is dropped the moment a slot is taken,
# or the queue would serve one lane at a time and the slots would buy
# nothing. A ticket or a slot whose holder died is reaped, or it
# blocks the queue forever.
#
# THE SLOT COUNT IS MEMORY'S TO SAY. Slot 1 is always open; slot n > 1
# is taken only while the machine has AVRA_SLOT_MB available beyond
# what the holders still ramping toward their peak (started under
# AVRA_RAMP_S ago) are owed. AVRA_BUILD_SLOTS=<n> fixes the count
# instead. A waiting caller is told who holds each slot — its pid and
# its command.
mtime_s() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }
# how many held slots are younger than the ramp
ramping() {
    now=$(date +%s)
    r=0
    for cand in "$lock" "$lock".[0-9]*; do
        [ -d "$cand" ] || continue
        holder_gone "$cand" && continue
        [ $((now - $(mtime_s "$cand/pid"))) -lt "$ramp_s" ] 2>/dev/null && r=$((r + 1))
    done
    echo "$r"
}
# whether one more slot beyond the first may open
memory_admits() {
    [ $(( $(available_mb) - $(ramping) * slot_mb )) -ge "$slot_mb" ]
}
qdir=$lock.q
mkdir -p "$qdir"
last=$(ls "$qdir" 2>/dev/null | sort -n | tail -1)
mine=$(( ${last:--1} + 1 ))
while ! mkdir "$qdir/$mine" 2>/dev/null; do mine=$(( mine + 1 )); done
echo $$ > "$qdir/$mine/pid"
# Until a slot is held, the trap clears the TICKET alone: `$lock` still
# names slot 1, and removing it here would free another lane's slot.
# A SIGNAL TRAP THAT NEVER EXITS IS NOT A HANDLER, IT IS A DETOUR: a
# bare `trap 'cleanup' EXIT INT TERM` runs `cleanup` on a signal and
# then RESUMES the script at the next statement, because nothing in
# that body says to stop. Ctrl-C on a queued waiter dropped its
# ticket and kept polling forever, invisibly — proven live (a
# `sleep`-loop orphan survived its own TERM). EXIT gets its own
# cleanup-only trap; INT and TERM get the same cleanup AND an exit,
# so a queued wait actually stops when told to.
scratch_also 'rm -rf "$qdir/$mine"'
# LICENSED scratch_law: the machine lock's own release and words before the exit
trap 'rm -rf "$qdir/$mine"; echo "watch: signalled while queued (ticket $mine) — ticket dropped, exiting" >&2; exit 143' INT TERM
# WHO HOLDS WHAT, so a caller told to wait sees the cost rather than
# a bare ticket number. Scans every held slot that exists, not only
# 1..$slots — a caller running fewer slots than another's still sees
# the slots that other one holds.
slot_holders() {
    for cand in "$lock" "$lock".[0-9]*; do
        [ -d "$cand" ] || continue
        case "$cand" in
            "$lock") n=1 ;;
            *) n="${cand##*.}" ;;
        esac
        h=$(cat "$cand/pid" 2>/dev/null)
        if ! holder_gone "$cand"; then
            c=$(cat "$cand/cmd" 2>/dev/null)
            echo "watch:   slot $n: pid $h — ${c:-?}" >&2
        fi
    done
}
held=""
said=no
while [ -z "$held" ]; do
    ahead=no
    for t in "$qdir"/*; do
        [ -d "$t" ] || continue
        if holder_gone "$t"; then
            rm -rf "$t"
            continue
        fi
        n=${t##*/}
        [ "$n" -lt "$mine" ] 2>/dev/null && ahead=yes
    done
    if [ "$ahead" = no ]; then
        n=1
        limit=${slots:-$slots_max}
        while [ "$n" -le "$limit" ]; do
            [ "$n" = 1 ] && cand="$lock" || cand="$lock.$n"
            if [ "$n" -gt 1 ] && [ -z "$slots" ] && ! memory_admits; then break; fi
            if mkdir "$cand" 2>/dev/null; then held="$cand"; break; fi
            if holder_gone "$cand"; then
                rm -rf "$cand"
                continue
            fi
            n=$(( n + 1 ))
        done
    fi
    [ -n "$held" ] && break
    if [ "$said" = no ]; then
        echo "watch: build slots busy — waiting (${slots:-memory-sized, $(available_mb) MB available}; ticket $mine)" >&2
        slot_holders
        said=yes
    fi
    sleep 5
done
lock="$held"
# A TICKET MEANS "WAITING", NOT "RUNNING". Dropping it at the moment a
# slot is taken is what lets the other slots fill: a ticket held for
# the whole run would make every later arrival wait behind THIS one,
# and N slots would serve one lane at a time — the queue defeating the
# capacity it was put in front of (witnessed: four runs, no overlap).
rm -rf "$qdir/$mine"
# THE SAME DETOUR, ONE STAGE LATER, AND WORSE: a bare EXIT INT TERM
# trap here only released the LOCK on a signal and fell through to
# keep running — the memory floor wait, then `"$@" &` regardless of
# whether the lock was still this process's to hold. Proven live in
# an isolated repro of this exact shape: TERM during `wait "$pid"`
# freed the lock while the backgrounded child kept running, unkilled
# and unwatched — ONE HEAVY PROCESS AT A TIME held only as long as
# nobody presses Ctrl-C. `pid` is unset until `"$@" &` runs below, so
# the INT/TERM handler kills the tree only once there is one.
scratch_also 'rm -rf "$lock"'
# LICENSED scratch_law: the machine lock's own release and words before the exit
trap '[ -n "$pid" ] && tree_kill "$pid"; rm -rf "$lock"; echo "watch: signalled — the guarded tree was killed, the lock released" >&2; exit 143' INT TERM
echo $$ > "$lock/pid"
printf '%s\n' "$*" > "$lock/cmd"
while :; do
    said=$(start_floor_said)
    [ -z "$said" ] && break
    echo "$said" >&2
    sleep 5
done
AVRA_WATCH_HELD=$$
export AVRA_WATCH_HELD
leader "$@"
pid=$!
if [ -n "$AVRA_SAMPLE" ]; then
    mkdir -p build
    prof="${AVRA_SAMPLE_FILE:-build/avra-sample.txt}"
    # A PROFILE NAMES ITS SUBJECT. `$!` is the command this watchdog
    # launched — right when that command EXECS (`./avra` does), and the
    # WRONG process the moment it forks a worker and waits. A profile
    # of the wrong pid does not fail; it reports its subject as idle,
    # and a reader with two hypotheses and no pid cannot tell that from
    # a slow syscall. Say which pid, so the question is answerable.
    # A PROFILE NAMES ITS SUBJECT, FROM THE REPORT ITSELF. `$!` is the
    # command this watchdog launched — the right pid when that command
    # EXECS, as `./avra` does, and the WRONG one the moment something
    # forks a worker and waits on it. A profile of the wrong process
    # does not fail: it reports its subject as IDLE, and a reader with
    # no pid cannot tell that from a slow syscall.
    # ASKING `ps` IS NOT THE WAY. Read at launch it answers `/bin/sh`
    # for every `./avra` run, because the script has not reached its
    # `exec` yet — a diagnostic that lies in the same direction as the
    # defect it exists to expose. `sample`'s own header cannot race:
    # it names what the sampler actually attached to.
    ( sleep "${AVRA_SAMPLE_AFTER:-0}"
      sample "$pid" "$AVRA_SAMPLE" -file "$prof" > "$prof.log" 2>&1
      head -1 "$prof" 2>/dev/null | sed 's/^/watch: profiled /' >&2
      echo "watch: profile at $prof" >&2 ) &
    sampler=$!
fi
peak=0
fired=0
# The tree's PHYSICAL FOOTPRINT in MB — `footprint`'s number, which
# counts a page the compressor holds. RSS does not, and read a
# 2.4 GB compiler as 1.4 GB on a machine that then panicked. (tree_mem,
# tree_kill and tree_rss are defined above, ahead of the traps that
# may need to call tree_kill before this point in the file runs.)
# THE STEP IS WAITED FOR, THE TRIPWIRE POLLS BESIDE IT. A warm build is 80 ms of
# work: a loop that looked for its end between polls cost it the poll, and one
# that slept between looks cost it the sleep. The poller keeps the tripwire's
# cadence — RSS every 0.25 s, the footprint every fourth poll, never the first —
# and says what it saw in the lock's own directory, which dies with the step.
state="$lock/watch"
# A TREE THAT GROWS WHILE THE MACHINE IS UNDER AVRA_WATCH_FREE_MB is killed whatever its own count
# says; a tree holding steady while something else takes the machine is left to finish.
free_floor="${AVRA_WATCH_FREE_MB:-$unset_AVRA_WATCH_FREE_MB}"
( polls=0; seen=0; was=0
  while kill -0 "$pid" 2>/dev/null; do
      sleep 0.25
      kill -0 "$pid" 2>/dev/null || break
      rss=$(tree_rss "$pid")
      [ -z "$rss" ] && rss=0
      vsz=$(tree_vsz "$pid")
      set -- $(machine_free)
      if [ -n "$1" ] && [ "$1" -lt "$free_floor" ] && [ "$vsz" -gt "$was" ] && [ "$polls" -gt 0 ]; then
          echo "$1 MB available, $2 MB in the compressor, under the ${free_floor} MB floor while the tree grew to ${vsz} MB mapped" > "$state.machine"
          echo 1 > "$state.fired"
          tree_kill "$pid"
          break
      fi
      was=$vsz
      mem=$rss
      if [ $((polls % 4)) -eq 3 ]; then
          fp=$(tree_mem "$pid")
          [ -n "$fp" ] && [ "$fp" -gt "$mem" ] && mem=$fp
      fi
      polls=$((polls + 1))
      if [ "$mem" -gt "$seen" ]; then seen=$mem; echo "$seen" > "$state.peak"; fi
      if [ "$mem" -gt "$cap_mb" ]; then
          echo 1 > "$state.fired"
          tree_kill "$pid"
          break
      fi
  done ) &
poller=$!
wait "$pid" 2>/dev/null
status=$?
kill "$poller" 2>/dev/null
wait "$poller" 2>/dev/null
[ -f "$state.peak" ] && peak=$(cat "$state.peak")
[ -f "$state.fired" ] && fired=1
[ -n "$sampler" ] && wait "$sampler" 2>/dev/null
[ "$fired" -eq 1 ] && status=137
[ -f "$state.machine" ] && echo "watch: the machine floor fired — $(cat "$state.machine")" >&2
echo "watch: peak ${peak} MB, status ${status}" >&2
exit $status
