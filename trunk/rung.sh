cd $1 || exit; . /w/env; export AVRA_STD=$1/packages AVRA_MACHINE_STORE_DIR=/w/store-rung AVRA_HOT_LEAVES=1 AVRA_PROGRAM_MODE=dev,link=whole AVRA_WORK_AHEAD_CORES=1
mkdir -p build; cp /w/avra/build/avra build/avra
s=$(date +%s); build/avra build packages/avra3 > rung.log 2>&1; echo "gen0 rc $? $(($(date +%s)-s)) s"; find packages/avra3 -size +5M -type f | grep -v avra-cache | xargs -r ls -la; grep -A1 "^error" rung.log | cut -c1-170 | head -20
