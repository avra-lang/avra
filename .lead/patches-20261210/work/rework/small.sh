# small.sh <plain compiler> <counted>: small built cold on one core by both, then the three passes: how much slower each is
W=$HOME/.avra/work-lane; d=$W/rework/small; mkdir -p $d/store $d/p/src; cp $HOME/.avra/small/avra.toml $d/p/; cp $HOME/.avra/small/src/main.av $d/p/src/
export AVRA_STD=${TREE:?}/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_MACHINE_STORE_DIR=$d/store AVRA_WORK_AHEAD_CORES=1
export BEFORE="find $d/store $d/p/build -type f -delete 2>/dev/null; true"
t() { perl -MTime::HiRes=time -e '$t=time; $r=system(@ARGV); printf STDERR "%.1f s rc %d\n", time-$t, $r>>8; exit($r ? 1 : 0)' "$@"; }
sh -c "$BEFORE"; t "$1" $d/p > /dev/null; cp $d/p/build/small $d/plain || { echo "WRONG: small not built"; exit 1; }; sh -c "$BEFORE"; echo "the counted compiler, recording nothing"; t "$2" $d/p >/dev/null; sh $W/obj/same.sh small $d/plain $d/p/build/small || exit 1
FOR=120 t sh $W/rework/passes.sh $d/rw "$2" $d/p > /dev/null || { echo "WRONG: a pass failed"; exit 1; }
find $d/store -type f -delete; for p in 1 2 3; do [ -s $d/rw.$p ] || { echo "WRONG: pass $p says nothing"; exit 1; }; echo "pass $p"; head -40 $d/rw.$p | cut -c1-200; done
