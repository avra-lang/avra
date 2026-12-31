# run.sh <compiler> <plain compiler> <name>: the program built plainly by both, then counted, and its three passes
W=$HOME/.avra/work-lane; d=$W/rework/$3; mkdir -p $d/store $d/p/src; cp $W/rework/avra.toml $d/p/; cp $W/rework/src/main.av $d/p/src/
export AVRA_STD=${TREE:?}/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_MACHINE_STORE_DIR=$d/store AVRA_WORK_AHEAD_CORES=1
b=$d/p/build; S="sh $W/obj/same.sh"; bad=0; find $d/store $b $d/plain $d/counted $d/landed $d/out $d/out.c -type f -delete 2>/dev/null
"$1" $d/p > $d/said 2>&1 && cp $b/rework $d/plain || { tail -5 $d/said | cut -c1-200; echo "WRONG: not built plainly"; exit 1; }
find $b -type f -delete; "$1" $d/p --counted > $d/said.c 2>&1 && cp $b/rework.counted $d/counted || { tail -8 $d/said.c | cut -c1-300; echo "WRONG: not built counted"; exit 1; }
find $d/store $b -type f -delete; "$2" $d/p > $d/said.l 2>&1; $S "plain program and the landed compiler's" $b/rework $d/plain || bad=1
find $b -type f -delete; "$1" $d/p > $d/said 2>&1; $S "plain program after a counted build" $b/rework $d/plain || bad=1
sh $W/rework/passes.sh $d/rw $d/counted > $d/out.c || { echo "WRONG: a pass failed"; exit 1; }; $d/plain > $d/out || bad=1; $S "words, plain and counted" $d/out $d/out.c || bad=1
find $d/store -delete; for p in 1 2 3; do [ -s $d/rw.$p ] || { echo "WRONG: pass $p says nothing"; exit 1; }; echo "pass $p"; head -22 $d/rw.$p | cut -c1-150; done
exit $bad
