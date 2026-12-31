L=$HOME/.avra/meta-lane; cd $L/tc/packages/wisp
AVRA_MACHINE_STORE_DIR=$L/rides/sta AVRA_WORK_AHEAD_CORES=1 AVRA_STD=$L/tc/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 timeout 165 $HOME/.avra/warm-lane/t5.bin $PWD 2>&1 | grep -v '^$' | head -${N:-20} | cut -c1-250
