. /w/env; export AVRA_STD=/w/avra/packages AVRA_MACHINE_STORE_DIR=/w/store-gen AVRA_HOT_LEAVES=1
cd /w/avra/packages/avra3; mkdir -p /w/store-gen; s=$(date +%s)
$1 $PWD link=whole --time > /w/gen1.log 2>&1; echo "gen1 rc $? $(($(date +%s)-s)) s"; ls -la build; tail -5 /w/gen1.log | cut -c1-300; grep -A3 "^error" /w/gen1.log | cut -c1-200 | head -40
