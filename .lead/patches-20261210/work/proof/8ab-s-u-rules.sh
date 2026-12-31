# the rules for the hot leaves, weighed on the whole compiler, and where a cold build's object seconds go. One cold build over a store of its own hands over every module, the link's words and its times; then every module is made again under each rule, linked, and that compiler's instructions counted on small. Memory expected: 3.8 GB in the build, 1 GB after. About 14 minutes
H=$HOME/.avra; W=$H/work-lane/obj; export TREE=$H/work-lane/comp9 CORES=3; B=$H/warm-lane/place2.bin; E=$H/empty7; l=$H/warm-logs/rules.empty.log; w=$H/warm-logs/rules.who; cd $W
[ -z "$AVRA_HEAVY_HELD" ] && { AVRA_HEAVY_HELD=1 exec lockf -k -t 14400 $H/heavy.lock sh "$0"; }
export TMPDIR=$W/tmp; mkdir -p $TMPDIR/avra-units $E whole kept; find $E whole kept line line.stop map $w.stop -type f -delete 2>/dev/null; find $TREE/packages/avra3/build -name avra3 -type f -delete
trap 'touch $W/whole/stop $W/line.stop $w.stop; find $E -type f -delete' EXIT
perl grab.pl $TMPDIR/avra-units whole 0.0007 & g=$!; perl linkline.pl $W/line & q=$!; perl who.pl $w & v=$!
MORE="AVRA_ENGINE_TRACE=1" sh $H/xk/run.sh $B $E $l 1500 $TREE/packages/avra3 --time; touch whole/stop line.stop $w.stop; wait $g $q $v; unset TMPDIR; tail -1 $l
tail -1 $l | grep -q "^RC 0 " || { echo "STOPS: the cold build failed"; exit 1; }; [ -s line ] || { echo "STOPS: the link line was not seen"; exit 1; }
cp $TREE/packages/avra3/build/avra3 made.bin && cp $TREE/packages/avra3/build/avra3.units $TREE/packages/avra3/build/avra3.objects . || exit 1; perl kept.pl; find $E -type f -delete; echo "$(ls whole/*.bc | wc -l) modules, $(wc -l < avra3.objects) objects"
echo "== the cold build's steps"; grep -v "^Q " $l | grep " ms " | sort -rn | head -12 | cut -c1-110; perl $W/steps.pl $l $w
rule() { # <name> <leaf file> <small>
  o=$W/o_$1; mkdir -p $o; find $o $W/$1.bin -type f -delete 2>/dev/null; s=$(date +%s); for i in 0 1 2; do ./fpolicy whole 99999 $2 $3 2 $i 3 $o > $o.$i & done; wait; echo "== $1: $(($(date +%s) - s)) s on three cores"; cat $o.0 $o.1 $o.2 | cut -c1-230
  [ -s map ] || { perl named.pl $o kept avra3.objects > map; find kept -type f -delete; }; [ "$(wc -l < map)" -eq "$(wc -l < avra3.objects)" ] || { echo "STOPS: $(wc -l < map) objects known of $(wc -l < avra3.objects)"; exit 1; }
  sed "s|^|\"$o/|; s|\$|\"|" map > $o.list; perl -pe 's|@\S+\.objects\S*|\@'$o.list'|; s|-o \S+|-o '$W/$1.bin' '$W/extra.o'|' line > $o.sh; sh $o.sh 2>&1 | grep -v "^ld: warn" | head -5
  [ -s $1.bin ] || { echo "WRONG $1: not linked"; return; }; ls -l $1.bin | awk '{print "octets", $5}'; find $o -type f -delete; sh worked.sh $W/$1.bin $1 small || echo "WRONG $1: does not build small"; }
rule landed hot.bc -1; rule small small.bc -1; rule fast fast.bc -1; rule reads reads.bc -1; rule loops small.bc 0; rule readloops reads.bc 0; rule none none -1
find whole -type f -delete; echo "RULES DONE"
