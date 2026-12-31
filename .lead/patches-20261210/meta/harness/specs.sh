cd /Users/tristan/projects/tristanMatthias/avra-lane-meta
export AVRA_STD=$PWD/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
i=0; while [ $i -lt 60 ] && [ "$(memory_pressure -Q | awk '/free percentage/{print int($NF)}')" -lt 25 ]; do sleep 5; i=$((i+1)); done
for s in $@; do echo "== $s"; timeout 600 build/avra2 test packages/std-engine/src/tests/$s 2>&1 | tail -30; done
echo SPECS DONE
