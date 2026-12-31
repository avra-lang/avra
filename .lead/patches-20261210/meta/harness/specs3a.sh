cd $HOME/.avra/meta-lane/wt3a
export AVRA_STD=$PWD/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
A=./build/avra2
for s in $@; do sh ~/.avra/meta-lane/disk.sh || break; echo "== $s"; AVRA_WORK_AHEAD_CORES=1 timeout 600 $A test packages/$s 2>&1 | tail -40; done
echo SPECS DONE
