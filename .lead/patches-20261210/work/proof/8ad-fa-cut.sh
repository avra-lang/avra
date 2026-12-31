# the reach of a build cut to each package's library, and a tool's turn given back as it ends: the compiler built twice, then the trunk's and this one's cold builds over empty stores, and an edit to a dependency's test after each
H=$HOME/.avra; W=$H/warm-lane; L=$H/work-lane; export TREE=$L/cut CORES=3 STORE=$H/shared-store; E=$H/empty7; mkdir -p $E
[ -f $L/cut.ready ] || { echo "CUT NOT READY"; exit 1; }
# link/11, which lands first: place2 and the tree both hold it
B=$W/place2.bin; K=/Users/tristan/projects/tristanMatthias/avra/.lead/patches-20261210/link/11-a-packages-c-is-told-from-where-it-stands.patch
cd $TREE || exit 1; grep -q "real_path" packages/std-engine/src/files.av || { git apply $K && git add -A && git commit -qm "link/11"; } || { echo "STOPS: link/11 does not apply"; exit 1; }
sh $L/obj/build.sh $B cut1 || { echo "PROOF STOPS at cut1"; exit 1; }
sh $L/obj/build.sh $W/cut1.bin cut2 || { echo "PROOF STOPS at cut2"; exit 1; }
bad=0; S="sh $L/obj/same.sh"; last=cut2; $S "cut1 = cut2" $W/cut1.bin $W/cut2.bin || { sh $L/obj/build.sh $W/cut2.bin cut3 || exit 1; last=cut3; $S "cut2 = cut3" $W/cut2.bin $W/cut3.bin || bad=1; }
t=$TREE/packages/std-io/src/tests/beneath_test.av; cp $t $L/cut.kept; trap 'cp $L/cut.kept $t; find $E -type f -delete' EXIT
for c in $B $W/$last.bin; do n=$(basename $c .bin); find $E -type f -delete
  for s in cold again edit import; do
    [ $s = edit ] && echo '// one more line' >> $t
    [ $s = import ] && { echo 'use @std.compress.{deflated}' > $t; cat $L/cut.kept >> $t; }
    [ $s = cold ] && find $TREE/packages/avra3/build -name avra3 -type f -delete
    l=$H/warm-logs/$n.$s.log; MORE="AVRA_ENGINE_TRACE=1" sh $H/xk/run.sh $c $E $l 1500 $TREE/packages/avra3 --time
    tail -1 $l | grep -q "^RC 0" || { echo "WRONG $n $s: not built"; bad=1; }
    echo "$(perl $L/obj/worked.pl "$n $s" $l) | $(tail -1 $l) | $(grep 'the whole' $l)"
    [ $s = cold ] && [ $n != place2 ] && { $S "over an empty store" $c $TREE/packages/avra3/build/avra3 || bad=1; }
  done; cp $L/cut.kept $t
done; echo "CUT DONE, wrong: $bad"; exit $bad
