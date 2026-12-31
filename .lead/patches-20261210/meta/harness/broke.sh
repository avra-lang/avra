L=$HOME/.avra/meta-lane; O=$L/ts/engine3
export AVRA_MACHINE_STORE_DIR=$L/ts AVRA_WORK_AHEAD_CORES=1 AVRA_STD=$HOME/.avra/lead-tree/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1
if [ ! -d $O ]; then for p in small packed; do (cd $L/rides/$p; timeout 60 $HOME/.avra/tiers.bin $PWD > $L/ts.$p.log 2>&1; echo "$p rc $?"); done; fi
ls $O/blobs | wc -l
f=none; [ -n "$AGAIN" ] && { f=$(ls -S $O/blobs | sed -n 3p); find $O/blobs/$f -delete; echo "taking away $f"; }
ls $O/blobs > $O.files
GOING=1 HOLD=1 sh $L/ts.sh 2>&1 | grep -E 'passed|got|signal|error'; cat $O.told; find $O.told -delete
echo "== collect"; $HOME/.avra/tiers.bin --collect 2>&1 | tail -2; ls $O/blobs > $O.files; GOING=0 sh $L/ts.sh > /dev/null 2>&1; grep -v FRONTIER $O.told; find $O.told -delete
for p in small packed; do cd $L/rides/$p; timeout 60 $HOME/.avra/tiers.bin $PWD > $L/ts.$p.log 2>&1; echo "$p rc $?"; done
