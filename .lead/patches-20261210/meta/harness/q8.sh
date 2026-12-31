sh ~/.avra/meta-lane/disk.sh || exit 75
cd ~/.avra/meta-lane
for i in 1 2 3; do for r in race race02; do mkdir -p $r/s; find $r/s -mindepth 1 -delete; echo "$r $(cd $r; timeout 20 ./program build s a 4)"; find $r/s -mindepth 1 -delete; done; done
export AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
cd wt02; for s in $(ls packages/std-engine/src/tests/*_spec.av); do echo "== $s"; AVRA_WORK_AHEAD_CORES=1 timeout 200 ./build/avra2 test $s 2>&1 | grep -vE '^avra2:' | grep -E 'passed|FAIL|want|got|error|\.av:' | head -6; done
echo Q8 DONE
