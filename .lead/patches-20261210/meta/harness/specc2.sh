# specc.sh <package> <spec>...: C as inputs, in tc
W=$HOME/.avra/meta-lane/tc; export AVRA_STD=$W/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=1 AVRA_HOT_LEAVES=1
cd $W/packages/$1 || exit 1; shift; for s in "$@"; do echo "== $s"; timeout 110 $W/build/avra2 test ${D:-src/tests}/${s%:*}_${K:-spec}.av${s##*[a-z]} 2>&1 | grep -vE '^avra2?: |^$|help|rerun' | head -${N:-40} | cut -c1-260; done
