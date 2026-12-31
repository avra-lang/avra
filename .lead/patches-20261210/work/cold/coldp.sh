# coldp.sh <avra3> <program dir> <cores...>: the program built over an empty store at each count of cores; --time kept
A=${1:?}; s=${2:?}; shift 2; W=$HOME/.avra/work-lane; O=$W/cold; n=$(basename $s)
export AVRA_STD=${STD:-$W/work-w8/packages} AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm
for c in "$@"; do
  d=$O/$n-$c; [ -d $d/store ] && find $d/store -delete; mkdir -p $d/store $d/p/src; cp $s/avra.toml $d/p/; cp $s/src/*.av $d/p/src/
  export AVRA_MACHINE_STORE_DIR=$d/store AVRA_WORK_AHEAD_CORES=$c
  /usr/bin/time -l "$A" $d/p --time > $d/out 2> $d/err; echo "$n cores $c rc $? $(grep ' real ' $d/err) $(grep -o '[0-9]*  instructions' $d/err) store $(du -sm $d/store | cut -f1) MB"
done
