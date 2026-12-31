sh ~/.avra/meta-lane/disk.sh || exit 75
cd ~/.avra/meta-lane; export AVRA_MACHINE_STORE_DIR=$HOME/.avra/meta-lane/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
(cd race01 && AVRA_WORK_AHEAD_CORES=1 timeout 250 ../wt01/build/avra2 build 2>&1 | tail -15)
(cd race && AVRA_WORK_AHEAD_CORES=1 timeout 250 ../wt3b/build/avra2 build 2>&1 | tail -15)
find store -mindepth 1 -delete; for r in race race01; do cd ~/.avra/meta-lane/$r; mkdir -p s; 
 echo "== $r alone"; find s -mindepth 1 -delete; timeout 20 ./program build s a 5
 echo "== $r two"; find s -mindepth 1 -delete; timeout 20 ./program build s a 5 & timeout 20 ./program build s b 5; wait
 echo "== $r two and a sweeper"; find s -mindepth 1 -delete; timeout 20 ./program build s a 8 & timeout 20 ./program build s b 8 & timeout 20 ./program sweep s 8; wait
 find s -mindepth 1 -delete
done
echo Q5 DONE
