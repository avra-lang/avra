#!/bin/sh
# ONE HEAVY RUN AT A TIME on this machine, whoever asks: the lock is the system's, let go when its holder ends, and a run
# does not start while less than a quarter of the memory is available.
if [ -z "$AVRA_HEAVY_HELD" ]; then AVRA_HEAVY_HELD=1 exec lockf -k -t 14400 "$HOME/.avra/heavy.lock" sh "$0" "$@"; fi
sh "$HOME/.avra/xk/front.sh"
i=0; while [ $i -lt 60 ] && [ "$(memory_pressure -Q | awk '/free percentage/{print int($NF)}')" -lt 25 ]; do sleep 5; i=$((i+1)); done
[ $i -ge 60 ] && { echo "REFUSED: under 25% of memory free for 5 minutes" >&2; exit 75; }
sh "$HOME/.avra/xk/drafts.sh"; free=$(df -Pm "$HOME" | awk 'NR==2 {print $4}'); [ "$free" -lt "${ROOM:-1700}" ] && { echo "REFUSED: ${free} MB of disk free, under ${ROOM:-1700}" >&2; exit 75; }
# usage: run.sh <compiler> <store> <log> <secs> [args...]: avra3 in $TREE's avra3 dir; kills only its own tree where one process
# passes 8000 MB or all 6000 MB by phys_footprint. `footprint` costs cores, so it is asked only past 1000 MB
# resident and at most every 10 s. PEAK_RSS counts a mapped file once a process; HELD is the memory really held.
T=${TREE:-/Users/tristan/projects/tristanMatthias/avra-lane-xk2}
cd $T/packages/avra3 || exit 9
c="$1"; st="$2"; log="$3"; secs="$4"; shift 4
[ $# -eq 0 ] && set -- "$PWD"
env AVRA_MEM_POOL_WAIT_MS=600000 AVRA_MACHINE_STORE_DIR=$st AVRA_WORK_AHEAD_CORES=${CORES:-4} AVRA_STD=$T/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 $MORE "$c" "$@" > "$log" 2>&1 &
pid=$!; start=$(date +%s); peak=0; held=0; n=0
tree() { ps -Ao pid=,ppid=,rss= | awk -v root=$pid '{p[NR]=$1; up[$1]=$2; m[$1]=$3} END {for (i=1;i<=NR;i++) {q=p[i]; for (k=0;k<12 && q!=root && q>1;k++) q=up[q]; if (q==root) print p[i], int(m[p[i]]/1024)}}'; }
over() {
  footprint $(echo "$rows" | awk '{print $1}') 2>/dev/null | awk '$1=="phys_footprint:" { n=$2; u=$3; if (u=="KB") n/=1024; else if (u=="GB") n*=1024; else if (u=="B") n/=1048576; s+=n; if (n>m) m=n } END { print int(s), int(m) }'
}
while kill -0 $pid 2>/dev/null; do
  rows=$(tree); rss=$(echo "$rows" | awk '{s+=$2} END{print int(s)}')
  [ "$rss" -gt "$peak" ] && peak=$rss
  el=$(($(date +%s) - start)); why=
  [ "$el" -gt "$secs" ] && why="${el}s"
  n=$((n + 1))
  if [ $((n % 4)) -eq 1 ] && [ "$rss" -gt 1000 ]; then
    set -- $(over); [ "${1:-0}" -gt "$held" ] && held=$1
    [ "${1:-0}" -gt 6000 ] || [ "${2:-0}" -gt 8000 ] && why="$1 MB, largest $2 MB"
  fi
  [ -n "$why" ] && { for q in $(echo "$rows" | awk '{print $1}' | head -4); do sample $q 1 5 -mayDie 2>/dev/null | sed -n '/Call graph/,/Total number/p' | head -12 >> "$log.stuck"; done; echo "GUARD: $why, killing (samples: $log.stuck)" >> "$log"; kill $(echo "$rows" | awk '{print $1}') 2>/dev/null; }
  sleep 2.5
done
wait $pid; rc=$?
echo "RC $rc SECS $(($(date +%s) - start)) PEAK_RSS ${peak} MB HELD ${held} MB" >> "$log"
