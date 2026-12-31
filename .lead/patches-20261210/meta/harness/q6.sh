sh ~/.avra/meta-lane/disk.sh || exit 75
cd ~/.avra/meta-lane/min; export AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
for p in ${P:-$(ls -d */)}; do echo "== $p"; (cd $p; AVRA_WORK_AHEAD_CORES=1 timeout 90 ../../wt01/build/avra2 build 2>&1 | grep -v '^avra2:' | cut -c1-240 | head -8; b=$(find . -maxdepth 1 -type f -perm +111 | head -1); [ -n "$b" ] && timeout 10 $b 2>&1 | head -4); done
echo Q6 DONE
