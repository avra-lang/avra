export AVRA_HEAVY_HELD=1
# one avra3 with the ride rule, beside tf.bin, this morning's trunk without it; each builds PAR's case and small
L=$HOME/.avra/meta-lane; W=$L/te; S=$W/packages/std-native/src
B=${BUILDER:-$HOME/.avra/shared-builder}
sh $L/disk.sh || exit 75
counted() { # binary: what it places, by callee
  for f in avra_rc_retain avra_rc_release; do echo "  $(/opt/homebrew/opt/llvm/bin/llvm-objdump -d --no-show-raw-insn "$1" | grep -cE "bl.*<_$f[a-z_]*>") $f"; done
}
probed() { # binary: PAR's case and small, each built cold over a store of its own
  find $L/rides/st -mindepth 1 -delete 2>/dev/null; mkdir -p $L/rides/st
  find $L/rides/packed/build $L/rides/small/build -delete 2>/dev/null
  e="env AVRA_MACHINE_STORE_DIR=$L/rides/st AVRA_WORK_AHEAD_CORES=1 AVRA_STD=$W/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1"
  for p in packed small; do
    cd $L/rides/$p; /usr/bin/time -l timeout 180 $e $1 $PWD > $L/rides/$2.$p.log 2>&1; echo "-- $2 $p rc $?"
    grep -E 'error|instructions retired|maximum resident' $L/rides/$2.$p.log | head -5 | cut -c1-200
    b=$(find build -type f -perm +111 2>/dev/null | head -1); [ -n "$b" ] && { cp -c $b $L/rides/$2.$p.bin; counted $b; }
    [ $p = packed ] && [ -n "$b" ] && for n in 1 2 3; do timeout 10 $b; done
  done
}
a3() { TREE=$W CORES=1 sh $HOME/.avra/xk/run.sh $1 $HOME/.avra/shared-store $L/rides/$2.log $3 $W/packages/avra3 --time; tail -1 $L/rides/$2.log; }
edits() { # binary, name: one line in a spec, then one in the engine, each built again
  for f in std-engine/src/tests/laid_spec.av std-engine/src/engine.av; do
    echo "// $2" >> $W/packages/$f; n=$2.edit.$(basename $f .av); sh $L/disk.sh || exit 75; a3 $1 $n 300
    echo "-- $2 after a line in $f"; grep -E 'taken up|learned kept|store opened|the whole|error' $L/rides/$n.log | cut -c1-120
  done
}
N=$L/rides/w1.bin   # avra3 with 04, 05 and 06, built by shared-builder
echo "== 04-06's avra3 builds the train with 07 and 09"
a3 $N w2.self 1200
grep -q '^RC 0' $L/rides/w2.self.log || { grep -v '^$' $L/rides/w2.self.log | head -20 | cut -c1-300; echo STOPPED; exit 1; }
cp -c "$(find $W/packages/avra3/build -type f -perm +111 -size +20M | head -1)" $L/rides/w2.bin
probed $L/rides/w2.bin w2
echo "== a compaction of the small store, then one with no room"; 
for n in 1 2; do AVRA_MACHINE_STORE_DIR=$L/rides/st timeout 60 $L/rides/w2.bin --collect; echo "rc $?"; done; du -sm $L/rides/st | cut -f1
edits $B old; edits $N new
for k in 1 2; do a3 $N new.still$k 300; done; grep -hE "taken up|learned kept|store opened|the whole" $L/rides/new.still2.log | cut -c1-120
echo "== 09: the same two edits by the avra3 with it, then who keeps a frontier"
for k in 1 2; do edits $L/rides/w2.bin nine$k; done
sh $HOME/.avra/xk/capped.sh 600 6800 sh $L/hold.sh > $L/reader.log 2>&1; tail -1 $L/reader.log | cut -c1-200
O=$HOME/.avra/shared-store/engine3; grep -E '^TOLD|^NOT_THERE' $O.told | tail -2; grep '^FRONTIER' $O.told | grep -c '/.avra-cache/tool/'; grep '^FRONTIER.*tool of' $O.told | cut -c1-200
echo RIDES DONE
