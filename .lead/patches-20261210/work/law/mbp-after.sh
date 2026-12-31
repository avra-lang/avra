W=$HOME/avra-runs/w8-lane; cd $W
export AVRA_STD=$HOME/avra-runs/work-w8/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=$HOME/llvm23/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=$HOME/llvm23
sh why.sh > why.out 2>&1
mkdir -p jstore; AVRA_CWD=$W/judge AVRA_MACHINE_STORE_DIR=$W/jstore ./w8.bin $W/judge > judge.out 2>&1 || { head -5 judge.out; exit 4; }
find jstore three -mindepth 1 -delete
for i in 1 2; do s=$(date +%s); sh law.sh $W/w8.bin $W/law$i 100 > law$i.out 2>&1; echo "law $i $(($(date +%s)-s)) s"; find law$i -mindepth 1 -maxdepth 2 -name store -exec find {} -delete \;; done
cmp law1.out law2.out && echo "LAW THE SAME TWICE"; echo AFTER DONE
