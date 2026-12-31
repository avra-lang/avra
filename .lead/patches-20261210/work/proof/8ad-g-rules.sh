# every module of the compiler made again under each rule for the leaves, linked, and the instructions a small cold build costs the product
H=$HOME/.avra; W=$H/work-lane/obj; cd $W
[ -z "$AVRA_HEAVY_HELD" ] && { AVRA_HEAVY_HELD=1 exec lockf -k -t 14400 $H/heavy.lock sh "$0"; }
rule() { # <name> <leaf file> <small> <level>
  o=$W/o_$1; mkdir -p $o; s=$(date +%s)
  for i in 0 1 2; do ./fpolicy whole 99999 $2 $3 $4 $i 3 $o > $o.$i & done; wait; echo "== $1: $(($(date +%s) - s)) s on three cores"; cat $o.0 $o.1 $o.2 | cut -c1-200
  [ -f map ] || perl named.pl $o kept avra3.objects > map; wc -l < map
  sed "s|^|\"$o/|; s|\$|\"|" map > $o.list
  perl -pe 's|@\S+\.objects|\@'$o.list'|; s|-o \S+|-o '$W/$1.bin' '$W/extra.o'|' line > $o.sh; find $W/$1.bin -type f -delete 2>/dev/null; sh $o.sh 2>&1 | grep -v "^ld: warn" | head -5
  [ -s $1.bin ] || { echo "WRONG $1: not linked"; exit 1; }
  ls -l $1.bin | awk '{print "octets", $5}'; find $o -type f -delete
  for p in seats small; do sh worked.sh $W/$1.bin $1 $p || exit 1; done
}
rule landed hot.bc -1 2; sh same.sh "landed = f2" landed.bin $H/warm-lane/f2.bin; [ $? = 2 ] && exit 1
rule bare bare.bc -1 2; rule small small.bc -1 2; rule loops small.bc 0 2; rule loops20 small.bc 20 2; rule loops40 small.bc 40 2; rule none none -1 2
echo "RULES DONE"
