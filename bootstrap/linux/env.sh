# env.sh: what every line of start.sh and fill.sh is given, at a clone's root. The store and the cache are the machine's own
# unless they are named.
export LC_ALL=C LLVM_PREFIX=/usr/lib/llvm-22 PATH=/usr/lib/llvm-22/bin:$PATH CC=/usr/lib/llvm-22/bin/clang NO_COLOR=1
export AVRA_CXX_RUNTIME=stdc++ AVRA_SYS_SEARCH=/usr/lib AVRA_HOT_LEAVES=1 AVRA_MEM_CEILING_MB=12000
export AVRA_MACHINE_STORE_DIR=${AVRA_MACHINE_STORE_DIR:-$HOME/.avra/store} AVRA_CACHE_DIR=${AVRA_CACHE_DIR:-$HOME/.avra/cache} AVRA_STD=$PWD/packages
mkdir -p "$AVRA_MACHINE_STORE_DIR" "$AVRA_CACHE_DIR"; ulimit -n 65536 2> /dev/null || ulimit -n "$(ulimit -Hn)"
