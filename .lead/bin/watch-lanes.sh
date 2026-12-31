#!/bin/sh
# watch-lanes.sh: one line for each front job that ends, for low disk, for a lane quiet 15 minutes with no job queued, and
# for the MBP coming back. Run under Monitor, again as each watch expires.
# a held job that no row of .lead/README.md names is said at every arming
sh "$HOME/projects/tristanMatthias/avra/.lead/held.sh" | grep "NO ROW"
L=$HOME/.avra/front/done/log; T=/private/tmp/claude-502/-Users-tristan-projects-tristanMatthias-avra/ce6d80a5-0c8d-4635-9ed1-13dc5332352b/tasks
n=$(wc -l < $L); low=0; said=" "; up=0; i=0
while sleep 15; do i=$((i+1)); m=$(wc -l < $L)
  if [ $m -gt $n ]; then tail -n +$((n+1)) $L | grep -E "ended|held" | while read t f w; do echo "$t $f $w"
      grep -E "^FAIL|LEADSPECS|STOP|REFUSED|NOT BUILT|not built|DONE|^error|DIFFERS|SAME|passed|failed" $HOME/.avra/front/done/$f.out 2>/dev/null | sort -u | head -8 | cut -c1-160; done; n=$m; fi
  d=$(df -Pm $HOME | awk 'NR==2{print $4}')
  if [ $d -lt 2600 ]; then [ $low = 0 ] && echo "LOW DISK $d MB"; low=1; elif [ $d -gt 2900 ]; then low=0; fi
  for a in a1713be0c955f91a9:META a76d620f57d0f1a22:PAR a56ac1c7964208d9f:WORK; do f=$T/${a%%:*}.output; k=${a##*:}; age=$(( $(date +%s) - $(stat -L -f %m $f 2>/dev/null || date +%s) ))
    if [ $age -gt 900 ]; then case "$said" in *" $k "*) ;; *) echo "QUIET $k for $((age/60)) min"; said="$said$k ";; esac; else said=$(echo "$said" | sed "s/ $k / /"); fi; done
  if [ $up = 0 ] && [ $((i % 8)) = 0 ] && nc -z -G 3 100.81.15.12 22 2>/dev/null; then echo "MBP BACK"; up=1; fi
done
