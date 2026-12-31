cd ~/.avra/meta-lane/min/p; export AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=1
for t in ${P:-f6 f7 f8 f10 t5 t6}; do echo "== $t"; timeout 60 ../../wt01/build/avra2 test src/tests/$t/$t.av 2>&1 | grep -vE '^avra2: [0-9]|rerun' | head -7; done
