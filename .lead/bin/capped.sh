#!/bin/sh
# capped.sh <secs> <MB> <command...>: its whole tree stopped past <MB> of real memory (asked only where the cheap sum, which
# counts shared pages once a process, passes it), past <secs>, or under 2 GB of free disk
secs=${1:?}; cap=${2:?}; shift 2; "$@" & pid=$!; start=$(date +%s); peak=0; n=0
while kill -0 $pid 2>/dev/null; do
  rows=$(ps -Ao pid=,ppid=,rss= | awk -v root=$pid '{p[NR]=$1; up[$1]=$2; m[$1]=$3} END {for (i=1;i<=NR;i++) {q=p[i]; for (k=0;k<12 && q!=root && q>1;k++) q=up[q]; if (q==root) print p[i], int(m[p[i]]/1024)}}')
  rss=$(echo "$rows" | awk '{s+=$2} END{print int(s)}'); why=; n=$((n+1))
  if [ "$rss" -gt $cap ]; then rss=$peak; if [ $((n % 8)) -eq 1 ] || [ $peak -lt 1000 ]; then
    rss=$(footprint $(echo "$rows" | awk '{print $1}') 2>/dev/null | awk '$1=="phys_footprint:"{n=$2;u=$3;if(u=="KB")n/=1024;else if(u=="GB")n*=1024;else if(u=="B")n/=1048576;s+=n}END{print int(s)}'); [ "${rss:-0}" -gt $cap ] && why="${rss} MB"; fi; fi
  [ "${rss:-0}" -gt "$peak" ] && peak=$rss
  [ $(($(date +%s) - start)) -gt $secs ] && why="${secs}s passed"
  [ "$(df -Pm $HOME | awk 'NR==2{print $4}')" -lt 2000 ] && why="disk"
  [ -n "$why" ] && { echo "CAPPED: $why"; kill $(echo "$rows" | awk '{print $1}') 2>/dev/null; }
  sleep 1
done
wait $pid; rc=$?; echo "PEAK $peak"; exit $rc
