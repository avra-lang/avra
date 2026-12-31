#!/bin/sh
# mb.sh <tree> <secs> <log> <script>: the tree pushed to the MBP and the script run there, under its lock.
cd "$HOME/.avra/check-lane/${1:?}" || exit 9
E='export R=$HOME/avra-runs W=$PWD; export AVRA_STD=$W/packages AVRA_MACHINE_STORE_DIR=$R/shared-store AVRA_WORK_AHEAD_CORES=6 AVRA_JOBS=6 AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=$HOME/llvm23/lib AVRA_HOT_LEAVES=1 AVRA_MEM_POOL_WAIT_MS=600000;'
AVRA_CWD=$PWD perl -e 'alarm shift; exec @ARGV' "$2" $HOME/projects/tristanMatthias/avra-mbp/src/main run "$E echo $(base64 < "$4" | tr -d '\n') | base64 -d > \$R/chk-$1.sh; sh \$R/chk-$1.sh" > "$3" 2>&1; echo "MBP RC $?" >> "$3"
