# a box its body makes and fills, its cells stored in place: built twice, over an empty store, two programs guarded, then small cold builds counted beside the landed
export TREE=$HOME/.avra/work-lane/comp9 CORES=3; H=$HOME/.avra; W=$H/warm-lane; L=$H/work-lane; l=$H/warm-logs/f3.empty.log
# the tree holds link/11 and place2 does too, so a C edit of this checkout is seen over the shared store (.331)
B=$W/place2.bin; export STORE=$H/shared-store
sh $L/obj/build.sh $B f1 || { echo "PROOF STOPS at f1"; exit 1; }
for p in seats fill; do sh $L/$p/run.sh $B $TREE land && sh $L/$p/run.sh $W/f1.bin $TREE f1 || { echo "PROOF STOPS at $p"; exit 1; }; done
O=$L/obj; export TMPDIR=$O/tmp; mkdir -p $TMPDIR/avra-units $O/whole $O/kept; find $O/whole $O/kept $O/line $O/line.stop $O/map -type f -delete 2>/dev/null
perl $O/grab.pl $TMPDIR/avra-units $O/whole 0.0007 & g=$!; perl $O/linkline.pl $O/line & q=$!
sh $L/obj/build.sh $W/f1.bin f2 || { echo "PROOF STOPS at f2"; exit 1; }
touch $O/whole/stop $O/line.stop; wait $g $q; unset TMPDIR; wc -c $O/line; ls $O/whole | wc -l; cp $TREE/packages/avra3/build/avra3.units $TREE/packages/avra3/build/avra3.objects $O/; perl $O/kept.pl; ls $O/kept | wc -l
bad=0; S="sh $L/obj/same.sh"; last=f2; $S "f1 = f2" $W/f1.bin $W/f2.bin || { sh $L/obj/build.sh $W/f2.bin f3 || { echo "PROOF STOPS at f3"; exit 1; }; last=f3; $S "f2 = f3" $W/f2.bin $W/f3.bin || bad=1; }
ls -l $B $W/$last.bin | awk '{print $5, $9}'
for p in seats fill; do sh $L/$p/run.sh $W/$last.bin $TREE $last && $S "words of $p" $L/$p/$last/out $L/$p/land/out || bad=1; done
for p in seats small; do sh $L/obj/worked.sh $B landed $p && sh $L/obj/worked.sh $W/$last.bin fill $p || bad=1; done
E=$H/empty7; mkdir -p $E; find $E -type f -delete
w=$H/warm-logs/who.log; find $w.stop -delete 2>/dev/null; perl $L/obj/who.pl $w & q=$!
find $TREE/packages/avra3/build -name avra3 -type f -delete; MORE="AVRA_ENGINE_TRACE=1" sh $H/xk/run.sh $W/$last.bin $E $l 1500 $TREE/packages/avra3 --time; touch $w.stop; wait $q; tail -1 $l; grep -v "^Q " $l | grep " ms " | sort -rn | head -14 | cut -c1-140
tail -1 $l | grep -q "^RC 0" && $S "over an empty store" $W/$last.bin $TREE/packages/avra3/build/avra3 || bad=1
find $E -type f -delete; echo "FILL DONE, wrong: $bad"; exit $bad
