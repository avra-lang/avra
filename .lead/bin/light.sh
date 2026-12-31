#!/bin/sh
# light.sh <secs> <command...>: one small run beside the one heavy run. Its own lock, so never two; it starts only where
# 45% of memory and 2.5 GB of disk are free, and its whole tree is stopped past 1500 MB really held (asked only where the cheap sum, which counts mapped files, passes it) or <secs>.
# A step of a front job has the heavy run's place already: it waits for no small run, or the whole queue would.
if [ -z "$AVRA_LIGHT_HELD" ] && [ -z "$AVRA_HEAVY_HELD" ]; then
  # SHORT: a run bounded at 60 s goes ahead of the long ones, so nothing small waits an hour.
  [ "${1:-999}" -le 60 ] 2>/dev/null && AVRA_LIGHT_FIRST=1
  # AVRA_LIGHT_FIRST=1, the lead's word for what a landing waits on, goes ahead; else first come, first served: a lock alone lets any waiter in, and one waited while later ones ran
  Q=$HOME/.avra/light.q; mkdir -p "$Q"; AVRA_TICKET=$Q/${AVRA_LIGHT_FIRST:+0}$(perl -MTime::HiRes=time -e 'printf "%.6f", time').$$; : > "$AVRA_TICKET"; export AVRA_TICKET
  while f=$(ls "$Q" | head -1) && [ "$Q/$f" != "$AVRA_TICKET" ]; do kill -0 "${f##*.}" 2>/dev/null || find "$Q/$f" -delete 2>/dev/null; sleep 1; done
  AVRA_LIGHT_HELD=1 exec lockf -k -t 14400 "$HOME/.avra/light.lock" sh "$0" "$@"
fi
[ -n "$AVRA_TICKET" ] && { find "$AVRA_TICKET" -delete 2>/dev/null; unset AVRA_TICKET; }
secs="${1:?}"; shift; cap=1500
free() { memory_pressure -Q | awk '/free percentage/{print int($NF)}'; }
i=0; while [ $i -lt 60 ] && [ "$(free)" -lt 45 ]; do sleep 5; i=$((i+1)); done
[ $i -ge 60 ] && { echo "LIGHT REFUSED: under 45% of memory free for 5 minutes" >&2; exit 75; }
room() { df -Pm "$HOME" | awk 'NR==2 {print $4}'; }  # an empty store beside it gives its room back in minutes: wait, do not lose the place
i=0; while [ "$(room)" -lt "${ROOM:-1100}" ] && [ $i -lt 360 ]; do sleep 5; i=$((i+1)); done; [ "$(room)" -lt "${ROOM:-1100}" ] && { echo "LIGHT REFUSED: $(room) MB of disk free for 30 minutes" >&2; exit 75; }
export FLOOR="${FLOOR:-900}"; AVRA_HEAVY_HELD=1 "$@" & pid=$!; start=$(date +%s); peak=0
tree() { ps -Ao pid=,ppid=,rss= | awk -v root=$pid '{p[NR]=$1; up[$1]=$2; m[$1]=$3} END {for (i=1;i<=NR;i++) {q=p[i]; for (k=0;k<12 && q!=root && q>1;k++) q=up[q]; if (q==root) print p[i], int(m[p[i]]/1024)}}'; }
while kill -0 $pid 2>/dev/null; do
  rows=$(tree); rss=$(echo "$rows" | awk '{s+=$2} END{print int(s)}'); why=
  [ "$rss" -gt $cap ] && rss=$(footprint $(echo "$rows" | awk '{print $1}') 2>/dev/null | awk '$1=="phys_footprint:"{n=$2;u=$3;if(u=="KB")n/=1024;else if(u=="GB")n*=1024;else if(u=="B")n/=1048576;s+=n}END{print int(s)}')
  [ "${rss:-0}" -gt $cap ] && why="${rss} MB, over ${cap}: this is a heavy run, use run.sh"
  [ "${rss:-0}" -gt "$peak" ] && peak=$rss
  [ $(($(date +%s) - start)) -gt "$secs" ] && why="${secs}s passed"
  [ "$(free)" -lt 25 ] && why="the machine has under 25% of memory free"
  [ -n "$why" ] && { echo "LIGHT STOPPED: $why" >&2; kill $(echo "$rows" | awk '{print $1}') 2>/dev/null; }
  sleep 0.5
done
wait $pid; rc=$?; echo "LIGHT rc $rc $(($(date +%s) - start)) s, peak ${peak} MB" >&2; exit $rc
