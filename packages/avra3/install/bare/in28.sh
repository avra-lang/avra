# in28.sh make|try: LLVM and lld both linked into the compiler, tried with no library of either on the machine
case $(uname -m) in x86_64) CPU=x86 NAME=X86;; *) CPU=aarch64 NAME=AArch64;; esac; GCC=$(uname -m)-linux-gnu; set -u; export LC_ALL=C NO_COLOR=1 DEBIAN_FRONTEND=noninteractive HOME=/root; say() { echo "[$SECONDS] $*"; }; . /etc/os-release
inst() { apt-get install -y -qq --no-install-recommends "$@" >> /k/apt.log 2>&1 || tail -8 /k/apt.log; }
apt-get update -qq >> /k/apt.log 2>&1; inst ca-certificates curl git xz-utils perl time procps zstd libc6-dev file binutils linux-tools-generic
rested() { for _ in $(seq 400); do pgrep -f "collect-aside|lay-aside|graph-aside|c-beside" > /dev/null || return; sleep 0.3; done; say "still at work"; }
size() { zstd -T0 --ultra -22 --long=27 -q < $1 | wc -c; }
if [ $1 = make ]; then
  echo "deb [trusted=yes] https://apt.llvm.org/$VERSION_CODENAME/ llvm-toolchain-$VERSION_CODENAME-22 main" > /etc/apt/sources.list.d/llvm.list; apt-get update -qq >> /k/apt.log 2>&1
  inst clang-22 lld-22 llvm-22-dev liblld-22-dev libclang-rt-22-dev libunwind-22-dev libzstd-dev zlib1g-dev libstdc++-12-dev
  B=/usr/lib/llvm-22/bin; L=/usr/lib/llvm-22/lib; export LLVM_PREFIX=/usr/lib/llvm-22 PATH=$B:$PATH
  cp -P $(readlink -f $B/clang) $B/clang.real; for n in clang clang++; do find $B/$n -delete; done; ln -s clang.real $B/clang++; say "$($B/clang.real --version | head -1), $(ls $L/libLLVM*.a | wc -l) archives of LLVM, $(ls $L/liblld*.a | wc -l) of lld"
  # a link told to drop what nothing reaches, where /k/gc stands
  printf '#!/bin/sh\ngc=; case " $* " in *" -c "*|*" -E "*|*" --version "*) ;; *) [ -e /k/gc ] && gc="-Wl,--gc-sections -Wl,-s";; esac\nexec %s/clang.real -Wno-unused-command-line-argument -Wno-macro-redefined -D_GNU_SOURCE "$@" $gc\n' $B > $B/clang; chmod 755 $B/clang
  COMP="core passes $CPU webassembly bitreader bitwriter linker irreader"; LIBS="-llldELF -llldCommon $($B/llvm-config --link-static --libs $COMP lto dtlto option object debuginfodwarf targetparser | tr ' ' '\n' | grep -v Polly | tr '\n' ' ')"; say "it takes $(echo $LIBS | wc -w) archives; the system's: $($B/llvm-config --link-static --system-libs $COMP | tr '\n' ' ')"
  # linked in
  P=/t/packages/std-native; cp -r $P /tmp/native; mkdir -p /k/B; cp /t/packages/std-link/src/c/std_link.c /tmp/sl.c; nm $L/liblldELF.a 2>/dev/null | grep -oE "U LLVMInitialize[A-Za-z0-9]+" | cut -c3- | grep -vE "$NAME|WebAssembly" | sort -u > /tmp/names; say "$(wc -l < /tmp/names) other targets stood in for"; perl /t/packages/avra3/install/bare/both.pl /t/packages/std-link/src/c/std_link.c /tmp/names
  printf '// The names resolve in the archives this image links.\n#include <llvm-c/Core.h>\n' > $P/src/c/llvm_load.c
  names=$(for l in $LIBS; do echo "\"${l#-l}\", "; done | tr -d '\n'); perl -pi -e "s{^libs .*}{libs = [${names}\":libstdc++.a\", \":libz.a\", \":libzstd.a\", \"pthread\", \"dl\", \"m\"]\nsearch = [\"/usr/lib/llvm-22/lib\", \"/usr/lib/gcc/$GCC/12\"]}" $P/avra.toml; grep -c LLVMCore $P/avra.toml
  touch /k/gc; export AVRA_STD=/t/packages CC=$B/clang AVRA_MACHINE_STORE_DIR=/k/build;
  /k/a/avra3 /t/packages/avra3 link=whole > /tmp/o 2>/tmp/e; e=$?; say "BOTH INSIDE builds: $e"; [ $e = 0 ] || { tail -25 /tmp/e | cut -c1-300; exit 1; }
  cp -L "$(tail -1 /tmp/o)" /k/B/avra3; say "BOTH INSIDE: $(stat -c %s /k/B/avra3) octets, packed $(size /k/B/avra3)"; ldd /k/B/avra3 | awk '{print $1}' | tr '\n' ' '; echo; find $P -delete; cp -r /tmp/native $P; cp /tmp/sl.c /t/packages/std-link/src/c/std_link.c; find /k/gc -delete
  inst openssl; openssl genpkey -algorithm ed25519 -out /k/trial.pem; find /k/out -delete 2>/dev/null; export LLVM_PREFIX=/usr/lib/llvm-22 PATH=$B:$PATH; unset AVRA_STD AVRA_MACHINE_STORE_DIR; sh /t/packages/avra3/install/release.sh /k/B/avra3 /t first /k/trial.pem https://avra.invalid /k/out > /tmp/r 2>&1; say "release: $? $(tail -3 /tmp/r | cut -c1-200)"; ls -l /k/out/*
  exit 0
fi
inst clang; CC=$(command -v clang); export CC; say "$PRETTY_NAME, $($CC --version | head -1)"; mkdir -p /w/std; say "LLVM or lld here: $(ldconfig -p | grep -c 'libLLVM\|liblld')"; cp -R /t/packages /t/runtime /w/std/; export AVRA_STD=/w/std/packages
mkdir -p /w/L; cp /k/B/avra3 /w/L/; perl /t/packages/avra3/install/bare/app62.pl /w/app 2; find /w/app -name "*.av" | xargs perl -pi -e "s/Item/Ware/g; s/item/ware/g; s/Tally/Count/g; s/tallied/tocount/g; s/shown/said/g"; sed -i 's/"app"/"wares"/' /w/app/avra.toml
for f in L; do B=/w/$f/avra3; $B build $AVRA_STD link=shipped > /tmp/m 2>&1; say "$f makes its pack: $? $(tail -1 /tmp/m | cut -c1-160)"; done
mkdir -p /w/hello/src; printf '[package]\nname = "hello"\nversion = "0.0.1"\n\n[bin]\nname = "hello"\npath = "src/main.av"\n' > /w/hello/avra.toml; echo 'println("hello")' > /w/hello/src/main.av
for turn in 1 2 3; do for f in L; do B=/w/$f/avra3; export AVRA_MACHINE_STORE_DIR=/w/s$f; [ -d /w/s$f ] || { $B check /w/hello > /dev/null 2>&1; $B build /w/hello > /dev/null 2>&1; rested; }
  /usr/bin/time -f "%e" -o /w/t sh -c "for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do $B check /w/hello > /dev/null 2>&1; done"; say "$f: a hello check, twenty of them $(cat /w/t) s"
  n=$RANDOM; echo "println(\"$n\")" > /w/hello/src/main.av; /usr/bin/time -f "%e s wall, %U user, %M KB" -o /w/t $B build /w/hello > /w/o 2>&1; say "$f: hello edited and built: $? $(cat /w/t)"; rested
  echo "println(\"$n again\")" > /w/hello/src/main.av; $B build /w/hello --time > /w/o 2>&1; say "$(grep -aoE "what moved linked in this process|the link, by ld.*" /w/o | head -2 | cut -c1-200); it says $($(grep -a "^/" /w/o | tail -1) 2>&1 | tail -1)"; rested
  cp -r /w/app /w/u; AVRA_MACHINE_STORE_DIR=/w/n /usr/bin/time -f "%e s wall, %U user" -o /w/t $B build /w/u > /w/o 2>&1; say "$f: an app's first build with the pack: $? $(cat /w/t)"; rested; find /w/n /w/u -delete
done; done
for f in L; do cp -r /w/app /w/u; mkdir -p /w/bare$f; cp /w/$f/avra3 /w/bare$f/; AVRA_MACHINE_STORE_DIR=/w/n /usr/bin/time -f "%e s wall, %U user" -o /w/t /w/bare$f/avra3 build /w/u > /w/o 2>&1; say "$f: without the pack: $? $(cat /w/t)"; rested; find /w/n /w/u -delete; done
