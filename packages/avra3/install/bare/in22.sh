# in22.sh <step>: inside a container of an older Ubuntu, /t the tree, /k what is carried between steps
set -u; export LC_ALL=C NO_COLOR=1 DEBIAN_FRONTEND=noninteractive HOME=/root; say() { echo "[$SECONDS] $1: $2"; }
. /etc/os-release; say sys "$PRETTY_NAME, $(ldd --version | head -1), $(uname -m), $(nproc) cores"
apt-get update -qq > /k/apt.log 2>&1; apt-get install -y -qq --no-install-recommends ca-certificates curl git xz-utils perl time procps zstd libc6-dev ${EXTRA:-} >> /k/apt.log 2>&1 || { tail -5 /k/apt.log; exit 1; }
rested() { for _ in $(seq 400); do pgrep -f "collect-aside|lay-aside|graph-aside|c-beside" > /dev/null || return; sleep 0.3; done; say rested "still at work"; }
if [ "$1" = make ]; then
  echo "deb [trusted=yes] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-22 main" > /etc/apt/sources.list.d/llvm.list; apt-get update -qq >> /k/apt.log 2>&1
  apt-get install -y -qq --no-install-recommends clang-22 lld-22 llvm-22-dev libclang-rt-22-dev libzstd-dev zlib1g-dev libstdc++-12-dev >> /k/apt.log 2>&1 || { tail -8 /k/apt.log; exit 1; }
  B=/usr/lib/llvm-22/bin; cp -P $(readlink -f $B/clang) $B/clang.real; for n in clang clang++; do find $B/$n -delete; done; ln -s clang.real $B/clang++; printf "#!/bin/sh\nexec $B/clang.real -Wno-unused-command-line-argument -D_GNU_SOURCE \"\$@\"\n" > $B/clang; chmod 755 $B/clang; cat $B/clang
  export LLVM_PREFIX=/usr/lib/llvm-22 PATH=/usr/lib/llvm-22/bin:$PATH; say llvm "$(clang --version | head -1)"
  cd /t && git config --global --add safe.directory '*'; [ -d .git ] || { git init -q . ; }
  AVRA_MACHINE_STORE_DIR=/k/build ./conjure > /k/conjure.log 2>&1; say conjure "status $?"; tail -14 /k/conjure.log | cut -c1-240
  [ -x build/avra3 ] || { ls build; tail -20 build/seed/*.log 2>/dev/null | cut -c1-240; exit 1; }
  mkdir -p /k/a /k/lib; cp build/avra3 /k/a/avra3; say needs "$(objdump -T /k/a/avra3 2>/dev/null | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1) at most"; ldd /k/a/avra3
  export AVRA_STD=/t/packages CC=clang; /k/a/avra3 build $AVRA_STD link=shipped > /k/m 2>&1; say making "status $?"; tail -3 /k/m | cut -c1-300
  for l in $(ldd /k/a/avra3 | awk '$3 ~ /^\// { print $3 }' | grep -E 'LLVM|edit|xml|icu|tinfo|bsd|md\.|zstd|libz\.|ffi|lzma'); do cp -L $l /k/lib/; done; ls /k/lib | tr '\n' ' '; echo
  [ -d /k/a/avra3.pack ] && say packed "$(cd /k/a/avra3.pack; tar cf - . | zstd -T0 -19 --long=27 -q | wc -c) octets at -19"
  exit 0
fi
# try: a user's machine of its own clang, the compiler and its LLVM carried
export LD_LIBRARY_PATH=/k/lib; mkdir -p /w/bare /w/std; cp -R /t/packages /t/runtime /w/std/; cp /k/a/avra3 /w/bare/avra3; export AVRA_STD=/w/std/packages; C=$(command -v clang || ls /usr/bin/clang-* | head -1); export CC=$C; say clang "$($C --version | head -1)"
mkdir -p /w/bin; printf '#!/bin/sh\ncase "$*" in *-c*) echo "$*" >> /w/said;; esac\nexec %s "$@"\n' "$C" > /w/bin/clang; chmod 755 /w/bin/clang; export CC=/w/bin/clang PATH=/w/bin:$PATH
perl /t/packages/avra3/install/bare/app62.pl /w/app 2; find /w/app -name '*.av' | xargs perl -pi -e 's/Item/Ware/g; s/item/ware/g; s/Tally/Count/g; s/tallied/tocount/g; s/shown/said/g'; sed -i 's/"app"/"wares"/' /w/app/avra.toml
for row in P E P E; do cp -r /w/app /w/u; : > /w/said; B=/k/a/avra3; [ $row = E ] && B=/w/bare/avra3
 AVRA_MACHINE_STORE_DIR=/w/s /usr/bin/time -o /w/t -f "%e s wall, %U user" $B build /w/u > /w/o 2>&1; e=$?; say $row "status $e, $(tail -1 /w/t), $(grep -c -- ' -c ' /w/said) files of C compiled"; [ $e = 0 ] || head -12 /w/o | cut -c1-300; x=$(tail -1 /w/o); [ -x "$x" ] && "$x" 2>&1 | head -2 | cut -c1-100
 rested; find /w/s /w/u -delete; done
