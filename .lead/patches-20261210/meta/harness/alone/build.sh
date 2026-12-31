# the tool built as a program by this Mac's shared builder, over a store of its own
L=$HOME/.avra/meta-lane; mkdir -p $L/rides/sta; cd $L/alone/prog || exit 1
B=${B:-$HOME/.avra/warm-lane/t5.bin}
AVRA_MACHINE_STORE_DIR=$L/rides/sta AVRA_WORK_AHEAD_CORES=2 AVRA_STD=$L/tl/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 timeout 170 $B $PWD 2>&1 | head -30
ls -la $(find build -type f -perm +111)
