# guarded.sh <program> <compiler> <its tree> <name>: $W/<program> built over an empty store and run guarded, its words to <program>/<name>/out; anything that fails or says nothing is WRONG
W=$HOME/.avra/work-lane; d=$W/$1/$4; wrong() { echo "WRONG $1 $2: $3"; exit 1; }; [ -x "$2" ] || wrong $1 $4 "no compiler at $2"
mkdir -p $d/store $d/p/src; find $d/store $d/p/build $d/out -type f -delete 2>/dev/null; cp $W/$1/avra.toml $d/p/ && cp $W/$1/src/main.av $d/p/src/ || wrong $1 $4 "no program"
export AVRA_STD=$3/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_MACHINE_STORE_DIR=$d/store AVRA_WORK_AHEAD_CORES=1
"$2" $d/p > $d/said 2>&1; r=$?; find $d/store -type f -delete; b=$d/p/build/$1
[ $r = 0 ] && [ -x $b ] || { grep -v "^$" $d/said | tail -12 | cut -c1-200; wrong $1 $4 "not built, rc $r"; }
AVRA_RC_GUARD=1 AVRA_MEM_STATS=1 $b > $d/out 2> $d/err; r=$?; grep -E "live|guard|freed" $d/err | head -5
[ $r = 0 ] && [ -s $d/out ] || wrong $1 $4 "its run, rc $r, $(wc -l < $d/out) lines"; echo "$1 $4: built and run, $(wc -l < $d/out) lines"
