# collect_part.sh: the collection step of q602 over the shared store, run under light.lock so no small run starts beside
# it (avra-j5o6). Status 0 collected and verified, 2 the store stands beside itself and is owed a put back, 3 nothing touched.
H=$HOME/.avra; L=$H/meta-lane; S=$H/shared-store; J=$S/engine3/job; B=$L/trunk.bin; W=$L/real-work
now() { date +%H:%M:%S; }; room() { df -Pm $HOME | awk 'NR==2{print $4}'; }
for p in $(lsof -t $J); do case "$(ps -o command= -p $p)" in "perl $H/hold-jobs.pl") kill $p ;; *) echo "$p holds the job: $(ps -o command= -p $p)"; exit 3 ;; esac; done; sleep 1
for i in $(seq 60); do [ -z "$(lsof -t +d $S/engine3/segments 2>/dev/null)" ] && break; sleep 2; done
[ -n "$(lsof -t +d $S/engine3/segments 2>/dev/null)" ] && { echo "a build stands in the store"; exit 3; }
/usr/bin/time -l $B --collect --tell > $W/tell 2> $W/tell.time || { tail -4 $W/tell; exit 3; }; tail -2 $W/tell | cut -c1-400
again=$(sed -n "s/.*would write \([0-9]*\) MB again.*/\1/p" $W/tell)
[ -n "$again" ] && [ $((again + 1800)) -lt "$(room)" ] || { echo "it would write ${again:-?} MB again, with $(room) MB of room"; exit 3; }
echo "$(now) stood beside itself: $(perl $L/undo_made.pl $S/engine3 $S/engine3.before 2>&1 | tail -1)"
[ "$(find $S/engine3.before -type f | wc -l)" -eq "$(find $S/engine3 -type f | wc -l)" ] || { find $S/engine3.before -delete; echo "not every file stands beside it"; exit 3; }
t0=$(date +%s)
for go in 1 2 3; do
  /usr/bin/time -l $B --collect > $W/col 2> $W/col.time
  echo "$(now) turn $go: $(tail -3 $W/col | tr '\n' ' ' | cut -c1-500); $(awk '/peak memory/{print int($1/1048576)" MB peak"}' $W/col.time)"
  grep -q '^compacted: ' $W/col && break
done
echo $(($(date +%s) - t0)) > $W/took; grep -q '^compacted: ' $W/col || exit 2
$B --verify > $W/ver 2>&1; tail -3 $W/ver | cut -c1-300; grep -q '0 records kept frontiers reach lie nowhere' $W/ver || exit 2
exit 0
