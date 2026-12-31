sh ~/.avra/meta-lane/disk.sh || exit 75
W=$HOME/.avra/meta-lane/wtm; export AVRA_STD=$W/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store NO_COLOR=1 AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=1
cd $W/packages/std-native; timeout 400 $W/build/avra2 test src/tests/rides_spec.av 2>&1 | grep -v '^avra2: [0-9]' | tail -${N:-70}
