T=$HOME/.avra/lead-tree; L=$HOME/.avra/meta-lane
back() { env AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store AVRA_WORK_AHEAD_CORES=4 AVRA_PROGRAM_MODE=dev,link=whole AVRA_STD=$T/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 sh $HOME/.avra/xk/capped.sh 160 6000 $HOME/.avra/tf.bin $T/packages/avra3 --time > $L/back.$1 2>&1; echo "-- lead-tree read back $1: rc $?"; head -45 $L/back.$1 | cut -c1-150; }
back tf1
