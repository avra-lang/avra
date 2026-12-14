. /w/env; export AVRA_STD=/w/avra/packages AVRA_HOT_LEAVES=1
cd /w/r1; s=$(date +%s); AVRA_MACHINE_STORE_DIR=/w/store-rung AVRA_PROGRAM_MODE=release,link=whole AVRA_WORK_AHEAD_CORES=1 AVRA_STD=/w/r1/packages build/avra build packages/avra2 > a2w.log 2>&1; echo "avra2 whole rc $? $(($(date +%s)-s)) s $(stat -c %s packages/avra2/src/main)"
cp packages/avra2/src/main /w/avra/build/avra2.new && mv /w/avra/build/avra2.new /w/avra/build/avra2
cd /w/avra/packages/avra3; h() { sha256sum build/avra3 | cut -c1-12; }
for g in 2 3; do s=$(date +%s); ../../build/avra3 $PWD link=whole --time > /w/gen$g.log 2>&1; r=$?; echo "gen$g rc $r $(($(date +%s)-s)) s $(h)"; [ $r = 0 ] || break; cp build/avra3 ../../build/avra3.new && mv ../../build/avra3.new ../../build/avra3; done
s=$(date +%s%N); ../../build/avra3 $PWD link=whole > /w/same.log 2>&1; echo "nothing changed rc $? $((($(date +%s%N)-s)/1000000)) ms"; echo ALL DONE
