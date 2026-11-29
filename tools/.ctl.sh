#!/bin/sh
# the control: program's compiler on packages seeds 17-24, four at a time, then one at a time; then regress-7's on 18, 20, 21 alone
. tools/lib/scratch.sh
set -u
root=$(pwd)
make try >/dev/null 2>&1 || { echo "TRY failed"; exit 1; }
fuzzer=$(./wisp --compiler "$root/build/avra" --path) || exit 1
scratch_dir d
fz() { "$fuzzer" store_fuzz --compiler "$1" --fixture packages --seeds "$2" --steps 12 --no-shrink > "$d/$3-$2.log" 2>&1; echo $? > "$d/$3-$2.st"; }
pids=
for s in 17 18 19 20 21 22 23 24; do
    while [ "$(for p in $pids; do kill -0 $p 2>/dev/null && echo x; done | wc -l)" -ge 4 ]; do sleep 1; done
    fz "$root/build/avra-try" $s par & pids="$pids $!"
done
for p in $pids; do wait $p; done
for s in 17 18 19 20 21 22 23 24; do fz "$root/build/avra-try" $s ser; done
echo "base, four at a time:"; for s in 17 18 19 20 21 22 23 24; do printf ' %s:%s' $s $(cat $d/par-$s.st); done; echo
echo "base, one at a time:"; for s in 17 18 19 20 21 22 23 24; do printf ' %s:%s' $s $(cat $d/ser-$s.st); done; echo
for s in 17 18 19 20 21 22 23 24; do [ "$(cat $d/par-$s.st)" = 0 ] || grep -m1 FAILS $d/par-$s.log | cut -c1-260; done
scratch_dir w; git worktree add -q --detach "$w" HEAD; (cd "$w" && git apply "$root"/tools/store-fuzz/regress-7-*.patch) || exit 1
(cd "$w" && mkdir -p build && cp -p "$root"/build/avra "$root"/build/.avra-built-from "$root"/build/*.o "$root"/build/*.a build/ 2>/dev/null; AVRA_PROGRAM_NET=0 make avra >make.log 2>&1) || { echo "build failed"; exit 1; }
for s in 18 20 21 1; do fz "$w/build/avra" $s p7; done
echo "regress-7, one at a time:"; for s in 18 20 21 1; do printf ' %s:%s' $s $(cat $d/p7-$s.st); done; echo
echo "ctl done"
