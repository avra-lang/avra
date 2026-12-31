# how a cold build of the compiler spends cores: 3, 4, 6, then 8 at once, each over an empty store and only if the one before held under 5 GB and swap did not grow. Every process watched ten times a second
H=$HOME/.avra; L=$H/work-lane; export TREE=$L/comp9; E=$H/empty7; trap 'find $E -type f -delete' EXIT; mkdir -p $E
swap() { sysctl -n vm.swapusage | perl -ne '/used = ([\d.]+)M/ and print int $1'; }
for c in 3 4 6 8; do find $E -type f -delete; l=$H/warm-logs/cores$c.log; w=$H/warm-logs/cores$c.who; find $H/warm-logs -name "cores$c.*" -delete; s=$(swap); perl $L/obj/who.pl $w & q=$!
  [ $c = 3 ] && { find $w.sample -delete 2>/dev/null; ( i=0; while [ $i -lt 600 ]; do p=$(pgrep -x -f "$H/warm-lane/place2.bin $TREE/packages/avra3 --time" | head -1); [ -n "$p" ] && { sample $p 200 10 -mayDie -file $w.sample > /dev/null 2>&1; break; }; sleep 0.2; i=$((i+1)); done ) & z=$!; }
  CORES=$c sh $H/xk/run.sh $L/place2.timed $E $l 1500 $TREE/packages/avra3 --time; touch $w.stop; wait $q; [ $c = 3 ] && { wait $z; perl $L/obj/serial.pl $w.sample 10; }; e=$(swap); t=$(tail -1 $l); echo "$c cores: $t; swap $s -> $e MB"; perl $L/obj/busy.pl $w
  case "$t" in "RC 0 "*) ;; *) echo "STOPS: the build at $c failed"; exit 1;; esac
  m=$(echo "$t" | perl -ne '/PEAK_RSS (\d+)/ and print $1'); h=$(echo "$t" | perl -ne '/HELD (\d+)/ and print $1'); [ -n "$m" ] && [ -n "$h" ] && [ -n "$s" ] && [ -n "$e" ] || { echo "STOPS: memory not told"; exit 1; }
  [ "$h" -lt 5000 ] || { echo "STOPS: $h MB held at $c"; break; }; [ "$e" -le $((s + 64)) ] || { echo "STOPS: swap grew at $c"; break; }; done; echo "CORES DONE"
