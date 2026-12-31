# colds.sh <avra3> <program dir> <from s> <for s>: the program built cold on one core, sampled over a stretch of it
A=${1:?}; s=${2:?}; W=$HOME/.avra/work-lane; n=$(basename $s); d=$W/cold/$n-s
export AVRA_STD=${STD:-$W/work-w8/packages} AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm
[ -d $d/store ] && find $d/store -delete; mkdir -p $d/store $d/p/src; cp $s/avra.toml $d/p/; cp $s/src/*.av $d/p/src/
export AVRA_MACHINE_STORE_DIR=$d/store AVRA_WORK_AHEAD_CORES=1
"$A" $d/p --time > $d/out 2> $d/err & p=$!
sleep $3; sample $p $4 1 -mayDie -file $d/sample.txt > /dev/null 2>&1; wait $p; grep -h "the whole" $d/out $d/err; find $d/store -delete
