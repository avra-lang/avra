sh ~/.avra/meta-lane/disk.sh || exit 75
export AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
cd ~/.avra/meta-lane/wt01; echo "== over 01, the witness"; AVRA_WORK_AHEAD_CORES=1 timeout 300 ./build/avra2 test packages/std-engine/src/tests/engine_spec.av 2>&1 | tail -15
cd ../wt02; for s in engine_spec.av answering_spec.av cycle_spec.av laid_spec.av compaction_spec.av store_spec.av; do echo "== $s"; AVRA_WORK_AHEAD_CORES=1 timeout 400 ./build/avra2 test packages/std-engine/src/tests/$s 2>&1 | tail -15; done
cd ../race02 && AVRA_WORK_AHEAD_CORES=1 timeout 250 ../wt02/build/avra2 build 2>&1 | tail -5; mkdir -p s
echo "== fixed, two"; timeout 20 ./program build s a 5 & timeout 20 ./program build s b 5; wait; find s -mindepth 1 -delete
echo Q7 DONE
