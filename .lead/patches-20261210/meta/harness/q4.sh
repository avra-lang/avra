sh ~/.avra/meta-lane/disk.sh || exit 75
cd ~/.avra/meta-lane
sh race3.sh > race3.log 2>&1
cd wt01; export AVRA_STD=$PWD/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
for s in forked_reads frontier; do echo "== $s"; timeout 300 ./build/avra2 test packages/std-engine/src/tests/$s 2>&1 | tail -15; done > ../base01.log
echo BASE DONE >> ../base01.log
