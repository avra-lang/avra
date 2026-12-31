W=$HOME/.avra/meta-lane/wtr; export HOLDINGS=${HOLDINGS:-$HOME/.avra/shared-store/engine3} AVRA_STD=$W/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=1 AVRA_HOT_LEAVES=1
cd $W/packages/std-engine; exec $W/build/avra2 test src/tests/kinds_spec.av
