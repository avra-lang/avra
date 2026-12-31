cd ~/.avra/meta-lane/wt02; export AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=1
for s in lease_forked cores rows; do echo "== $s"; timeout 60 ./build/avra2 test packages/std-engine/src/tests/$s/$s.av 2>&1 | grep -v '^avra2:' | tail -5; done
