# one avra3 with the ride rule, beside tf.bin, this morning's trunk without it; each builds PAR's case and small
L=$HOME/.avra/meta-lane; W=$L/wtm; S=$W/packages/std-native/src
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
echo "== without (tf.bin)"; probed $HOME/.avra/tf.bin w0
sh $L/disk.sh || exit 75
cp $L/ride-src/memory.av $L/ride-src/rides.av $S/
echo "== with"
TREE=$W sh $HOME/.avra/xk/run.sh $B $HOME/.avra/shared-store $L/rides/w1.build.log 1200; tail -1 $L/rides/w1.build.log
grep -q '^RC 0' $L/rides/w1.build.log || { grep -v '^$' $L/rides/w1.build.log | head -20 | cut -c1-300; echo STOPPED; exit 1; }
cp -c "$(find $W/packages/avra3/build -type f -perm +111 -size +20M | head -1)" $L/rides/w1.bin
probed $L/rides/w1.bin w1
echo RIDES DONE
