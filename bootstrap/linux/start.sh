#!/bin/bash
# start.sh: what a cloud machine runs, from a bare Ubuntu 24.04 with a clone and a seed of avra3 alone, to a compiler that
# builds itself to the same file. Run it at the clone's root, as root or where sudo asks nothing.
#   bash bootstrap/linux/start.sh <seed.tar.gz> [suites]
set -eu; export LC_ALL=C DEBIAN_FRONTEND=noninteractive
SEED=$1; T0=$(date +%s); say() { echo "[$(($(date +%s) - T0))] $*"; }
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo -E "$@"; fi; }

# 1. Unless all of it stands: LLVM 22 by apt.llvm.org, clang, its headers and lld's libraries of one version; git, curl, a time that says a peak
if [ ! -e /usr/lib/llvm-22/include/lld/Common/Driver.h ] || ! command -v g++ time > /dev/null; then
  as_root apt-get update -qq
  as_root apt-get install -y -qq --no-install-recommends ca-certificates curl git time > /dev/null
  curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key | as_root tee /etc/apt/trusted.gpg.d/llvm.asc > /dev/null
  echo "deb http://apt.llvm.org/noble/ llvm-toolchain-noble-22 main" | as_root tee /etc/apt/sources.list.d/llvm.list > /dev/null
  as_root apt-get update -qq
  as_root apt-get install -y -qq --no-install-recommends clang-22 llvm-22-dev lld-22 liblld-22-dev libclang-rt-22-dev libzstd-dev zlib1g-dev g++ > /dev/null
fi
say "$(uname -m), $(nproc) cores, $(free -m | awk '/^Mem/ {print $2}') MB, $(. /etc/os-release; echo $PRETTY_NAME), LLVM $(/usr/lib/llvm-22/bin/llvm-config --version), glibc $(ldd --version | awk 'NR == 1 {print $NF}')"

# 2. What every line here is given
export LLVM_PREFIX=/usr/lib/llvm-22 PATH=/usr/lib/llvm-22/bin:$PATH CC=/usr/lib/llvm-22/bin/clang NO_COLOR=1
export AVRA_CXX_RUNTIME=stdc++ AVRA_SYS_SEARCH=/usr/lib AVRA_HOT_LEAVES=1 AVRA_MEM_CEILING_MB=12000
export AVRA_MACHINE_STORE_DIR=${AVRA_MACHINE_STORE_DIR:-$HOME/.avra/store} AVRA_CACHE_DIR=${AVRA_CACHE_DIR:-$HOME/.avra/cache} AVRA_STD=$PWD/packages
mkdir -p "$AVRA_MACHINE_STORE_DIR" "$AVRA_CACHE_DIR"; ulimit -n 65536 2> /dev/null || ulimit -n "$(ulimit -Hn)"

# 3. The seed's text to a compiler, and by it the tree's own: build/avra3
timed() { local w=$1; shift; local e=0; /usr/bin/time -f "%e s wall, %U user, %M KB" -o /tmp/tm "$@" > /tmp/said 2>&1 || e=$?; say "$w: status $e, $(tail -1 /tmp/tm)"; [ $e = 0 ] || { tail -40 /tmp/said | cut -c1-240; for f in c3 link3 compiler3; do [ ! -s build/conjure/$f.log ] || { echo "== $f.log"; tail -15 build/conjure/$f.log | cut -c1-300; }; done; echo FAILED; exit 1; }; }
AVRA_SEED=$SEED timed "one, by the seed" ./conjure; grep -a "✓\|✗\|ready" /tmp/said || true

# 4. Built by itself, and once more by that: the same octets, or the compiler is not its own fixed point
built() { timed "$1" "$2" packages/avra3 link=whole --time; grep -a -m1 "questions worked out:" /tmp/said | cut -c1-120 || true; cp packages/avra3/build/avra3 "$3"; }
mkdir -p build/cloud
built "two, by one" build/avra3 build/cloud/avra3-two
built "three, by two" build/cloud/avra3-two build/cloud/avra3-three
if cmp build/cloud/avra3-two build/cloud/avra3-three; then say "two and three are the same $(stat -c %s build/cloud/avra3-two) octets"; else say "two and three DIFFER"; fi
file -b build/cloud/avra3-two 2> /dev/null | cut -c1-100 || true; du -sm "$AVRA_MACHINE_STORE_DIR" | cut -f1 | sed 's/^/store MB: /'

# 5. The suites whose counts are compared with ARM's
for p in ${2:-}; do e=0; /usr/bin/time -f "%e s wall, %U user, %M KB" -o /tmp/tm build/cloud/avra3-two test packages/$p > /tmp/said 2>&1 || e=$?; say "$p: status $e, $(tail -1 /tmp/tm)"; grep -aE "^FAIL|got =|want =|TRAP|trapped" /tmp/said | head -60 | cut -c1-300; tail -2 /tmp/said | cut -c1-200; done
say DONE
