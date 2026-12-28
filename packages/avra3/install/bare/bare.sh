# bare.sh: inside a bare system, libc's development files alone and nothing told of any compiler: hi, tasks, a trap with calls deferred, the crud app, and a package with C
. /etc/os-release; export HOME=/root LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive; echo "=== $PRETTY_NAME $(uname -m)"
if command -v apt-get > /dev/null; then apt-get update -qq > /dev/null 2>&1; apt-get install -y --no-install-recommends libc6-dev zstd > /tmp/i 2>&1; e=$?; else dnf install -y --setopt=install_weak_deps=False glibc-devel zstd tar findutils diffutils > /tmp/i 2>&1; e=$?; fi
echo "   installed $e; compilers, linkers, archivers and gcc's files here: [$(for t in clang gcc cc ld ld.lld ar nm llvm-ar; do command -v $t; done | tr '\n' ' ')$(find /usr/lib /usr/lib64 -name 'crtbegin*' -o -name 'libgcc.a' -o -name libgcc_s.so | tr '\n' ' ')] CC=[${CC:-}]"
a=$(date +%s%N); mkdir -p /root/avra; zstd -dc --long=27 /served/first/*.tar.zst | tar -xf - -C /root/avra; A=/root/avra/bin/avra; echo "   unpacked in $((($(date +%s%N) - a) / 1000000)) ms; $(ls /root/avra/packages/std-link/llvm | tr '\n' ' ')"
for n in hi cut_short trap_cleanups wares; do for k in dev whole; do cp -r /progs/$n /root/$n.$k; o=/root/$n.$k; w=; [ $k = whole ] && w=link=whole
  a=$(date +%s%N); $A build $o $w > /tmp/said 2>&1; e=$?; ms=$((($(date +%s%N) - a) / 1000000)); f=$(find $o/build -maxdepth 1 -type f -perm -u+x ! -name '*.so*' 2>/dev/null | head -1)
  if [ $e = 0 ]; then timeout 20 $f > /tmp/out 2>/tmp/err; r=$?; same=; [ -f /progs/$n.expected ] && { [ "$(cat /tmp/out)" = "$(cat /progs/$n.expected)" ] && same=", as expected" || same=", NOT AS EXPECTED: $(diff /tmp/out /progs/$n.expected | head -4 | tr '\n' '|')"; }
    echo "   $n $k: built in $ms ms, ran $r$same: $(tail -1 /tmp/out | cut -c1-80) $(head -2 /tmp/err | cut -c1-160); needs $(ldd $f | awk '{print $1}' | grep -v vdso | tr '\n' ' ')"; grep -a "did not ship" /tmp/said
  else echo "   $n $k: BUILD $e: $(head -9 /tmp/said | cut -c1-260)"; fi; done; done
echo 'println("again")' > /root/hi.dev/src/main.av; $A build /root/hi.dev > /tmp/said 2>&1; e=$?; echo "   hi edited: $e $([ $e = 0 ] && $(head -1 /tmp/said) 2>&1 | tail -1)"
cp -r /progs/hi /root/own; mkdir -p /root/own/src/c; echo '#include <stdint.h>
int64_t own_n(void) { return 7; }' > /root/own/src/c/n.c; printf 'extern fn own_n() -> int\n\nprintln("${own_n()}")\n' > /root/own/src/main.av; $A build /root/own > /tmp/said 2>&1; echo "   a package with C: $? $(head -3 /tmp/said | cut -c1-300)"
$A --verify 2>&1 | tail -2; echo "   a compiler here now: [$(command -v clang gcc cc)]"
