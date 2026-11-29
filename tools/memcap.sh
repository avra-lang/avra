#!/bin/sh
# tool-witness: --self-test
# Run a command with a resident-memory ceiling over its whole process tree.
# Polls every second; past the cap the tree is killed and the exit is 137.
# Usage: sh memcap.sh <cap-MB> <command> [args...]
# Default cap for a compiler build or suite: 6000 MB (the compiler self-build peaks at ~4.5 GB).
#
# THE COMMAND IS A PROCESS-GROUP LEADER, WITH OR WITHOUT A TTY: `setsid`
# gives a background job its own pgid, equal to its own pid, that every
# descendant inherits — job control is the fallback for macOS (no `setsid`).
# Membership is one `ps` column, never a ppid chain. A ppid goes stale the
# instant a parent dies and is reparented away; once that freed pid is
# reused by an unrelated process elsewhere on a loaded machine, a
# ppid-chain walk attributes the reused pid's whole subtree to the wrong
# root. A pgid does not go stale this way. A shell that cannot take a tty
# answers `set -m` with "job control turned off" and leaves the job in its
# caller's group, so the pgid filter matches nothing and the cap never
# fires — the fallback's stderr is shut for that reason.
#
# AVRA_WATCH_HELD IS SET BEFORE THE COMMAND RUNS, unconditionally —
# tools/watch.sh's own name for "do not fork a nested watch.sh", read
# by the `./avra` shim and by watch.sh's own entry check. A guarded
# command that itself runs a heavy `./avra` step (`make seed`'s
# `./avra emit packages/cli`, for one) would otherwise hand that step
# to a NESTED watch.sh, whose own `set -m` mints a second process
# group this cap's pgid filter cannot see — a real cost going
# uncounted, the same blindness as the reported bug but in the other
# direction. The var suppresses a nested WATCHDOG, never a nested CAP,
# so memcap never reads it to excuse its own loop.
# WHAT A PROCESS COSTS THE MACHINE IS ITS ANONYMOUS MEMORY AND THE FILE PAGES IT DIRTIED, never the clean
# file pages it maps: a mapped pack is page cache the kernel takes back under pressure, so a cap or an
# admission that charged it would hold a slice to memory nobody spent. `charged_mb` reads the
# concatenated smaps_rollup of a tree on stdin and answers its charge in MB: each process's Pss_Anon and
# Pss_Shmem, and the part of its Pss_Dirty that is neither, summed — or its Pss where the kernel says no
# Pss_Anon.
charged_mb() {
    awk '
        function close_one() {
            if (!seen) return
            d = dirty - anon - shm; if (d < 0) d = 0
            s += split_ok ? anon + shm + d : pss
        }
        /\[rollup\]/ { close_one(); seen = 1; pss = anon = shm = dirty = 0; split_ok = 0; next }
        $1 == "Pss:" { pss = $2; if (!seen) seen = 1 }
        $1 == "Pss_Anon:" { anon = $2; split_ok = 1 }
        $1 == "Pss_Shmem:" { shm = $2 }
        $1 == "Pss_Dirty:" { dirty = $2 }
        END { close_one(); print int(s / 1024) }'
}
# `memcap.sh --charged`: the charge of the rollups on stdin, for a caller that reads its own tree
if [ "${1:-}" = --charged ]; then charged_mb; exit 0; fi
tree_pids() {
    awk -v root="$1" '$2 == root { print $1 }'
}
# A child between spawn and exec shares its parent's address space and `ps` reports the parent's RSS
# for it, so a big process whose RSS equals its parent's to the kilobyte is that memory once.
tree_rss_ps() {
    ps -axo pid=,pgid=,rss=,ppid= | awk -v root="$1" '
        $2 == root { rss[$1] = $3; parent[$1] = $4 }
        END {
            for (p in rss) {
                if (parent[p] != p && (parent[p] in rss) && rss[p] == rss[parent[p]] && rss[p] > 102400) continue
                s += rss[p]
            }
            print int(s / 1024)
        }'
}
# WHAT THE TREE REALLY HOLDS IS ITS PROPORTIONAL SHARE, never its RSS: RSS counts every shared page once
# per process that maps it, so a pack mapped by fifty processes reads fifty times over and a cap kills a
# run over memory nobody spent. PSS gives each shared page to its sharers in proportion, and the charge
# is its anonymous and dirty part (`charged_mb` above): a clean mapped page the kernel takes back is no
# one's spending. Linux only (smaps_rollup); elsewhere ps's RSS, with its spawn-twin rule above.
tree_pss() {
    for p in $(ps -axo pid=,pgid= | tree_pids "$1"); do echo "/proc/$p/smaps_rollup"; done |
        xargs cat 2>/dev/null | charged_mb
}
tree_rss() {
    if [ -r /proc/self/smaps_rollup ]; then tree_pss "$1"; else tree_rss_ps "$1"; fi
}
kill_tree() {
    ps -axo pid=,pgid= | tree_pids "$1" | xargs kill -9 2>/dev/null
}
# THE GUARDED COMMAND'S GROUP, ALWAYS ITS OWN. `setsid` is preferred;
# job control is the fallback for macOS, and its stderr is shut because
# dash without a tty answers `set -m` with "can't access tty; job control
# turned off" — a line a caller's output diff would read as content.
if command -v setsid >/dev/null 2>&1; then
    leader() { setsid "$@" & }
else
    set -m 2>/dev/null
    leader() { "$@" & }
fi
if [ "$1" = "--self-test" ]; then
    # A REUSED pid IS A DECOY'S ppid field STILL NAMING A NUMBER THAT
    # NOW BELONGS TO A LIVE TREE MEMBER — proven by construction, never
    # by winning a real race. 501 is a genuine child of root 500; the
    # decoy at 777 is unrelated, in an unrelated group, with a ppid
    # that coincides with 501 and an rss that dwarfs the real tree's.
    snapshot="500 500 500 1024
501 500 500 2048
777 501 9999 999999"
    got=$(printf '%s\n' "$snapshot" | awk '{print $1, $3}' | tree_pids 500 | sort -n | tr '\n' ' ')
    if [ "$got" != "500 501 " ]; then
        echo "memcap: self-test: wanted pids '500 501 ', got '$got'"
        exit 1
    fi
    rss=$(printf '%s\n' "$snapshot" | awk '{print $1, $3, $4}' | awk -v root=500 '$2 == root { s += $3 } END { print int(s/1024) }')
    if [ "$rss" != 3 ]; then
        echo "memcap: self-test: wanted 3 MB, the decoy's rss leaked in as $rss MB"
        exit 1
    fi
    # A CAP KEYED ON A pgid NEEDS THE GUARDED TREE TO HAVE ONE. A leader
    # with a grandchild proves the group exists, where a refused `set -m`
    # would leave every process in the caller's group and tree_rss would
    # count none of them.
    leader sh -c 'sleep 30 & wait' >/dev/null 2>&1
    lead=$!
    i=0; n=0
    while [ $i -lt 40 ]; do
        n=$(ps -axo pid=,pgid= | tree_pids "$lead" | wc -l | tr -d ' ')
        [ "$n" -ge 2 ] && break
        sleep 0.25; i=$((i + 1))
    done
    if [ "$n" -lt 2 ]; then
        echo "memcap: self-test: the guarded tree has no process group of its own (pgid $lead holds $n pid(s))"
        kill_tree "$lead"; kill -9 "$lead" 2>/dev/null
        exit 1
    fi
    kill_tree "$lead"
    # A SHARED PAGE IS COUNTED ONCE: eight sleepers of one shell share its libc and its own text, so
    # where PSS can be read the tree's sum is under the RSS each process reports for itself
    # A CLEAN MAPPED PAGE IS NO ONE'S SPENDING: two rollups by construction, a driver holding 3 GB of clean
    # pack pages beside 3.8 GB anonymous and 100 MB of dirty file pages, and a kernel naming no split
    two="55-77 ---p 0 00:00 0 [rollup]
Pss:             7168000 kB
Pss_Dirty:       3993600 kB
Pss_Anon:        3891200 kB
Pss_File:        3276800 kB
Pss_Shmem:             0 kB
66-88 ---p 0 00:00 0 [rollup]
Pss:              204800 kB"
    charged=$(printf '%s\n' "$two" | charged_mb)
    if [ "$charged" != 4100 ]; then
        echo "memcap: self-test: wanted 4100 MB charged (3800 anonymous, 100 dirty, 200 unsplit), got '$charged'"
        exit 1
    fi
    fixtures=3
    if [ -r /proc/self/smaps_rollup ]; then
        leader sh -c 'for i in 1 2 3 4 5 6 7 8; do sleep 30 & done; wait' >/dev/null 2>&1
        lead=$!
        i=0; n=0
        while [ $i -lt 40 ]; do
            n=$(ps -axo pid=,pgid= | tree_pids "$lead" | wc -l | tr -d ' ')
            [ "$n" -ge 9 ] && break
            sleep 0.25; i=$((i + 1))
        done
        held=$(tree_rss "$lead")
        rss_mb=$(ps -axo pid=,pgid=,rss= | awk -v root="$lead" '$2 == root { s += $3 } END { print int(s / 1024) }')
        kill_tree "$lead"
        if [ "$n" -lt 9 ] || [ "$held" -ge "$rss_mb" ]; then
            echo "memcap: self-test: nine processes sharing their pages were held at $held MB against $rss_mb MB of RSS ($n pid(s)) — a shared page counted more than once"
            exit 1
        fi
        fixtures=4
    fi
    echo "memcap: self-test passed — $fixtures fixtures"
    exit 0
fi
cap_mb="$1"; shift
AVRA_WATCH_HELD=$$
export AVRA_WATCH_HELD
leader "$@"
root=$!
peak=0
while kill -0 "$root" 2>/dev/null; do
    mb=$(tree_rss "$root")
    [ "$mb" -gt "$peak" ] && peak=$mb
    if [ "$mb" -gt "$cap_mb" ]; then
        echo "memcap: KILLED at ${mb} MB (cap ${cap_mb} MB): $*" >&2
        kill_tree "$root"
        wait "$root" 2>/dev/null
        exit 137
    fi
    sleep 1
done
wait "$root"
st=$?
echo "memcap: peak ${peak} MB, exit $st: $*" >&2
exit $st
