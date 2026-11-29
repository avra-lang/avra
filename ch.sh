set -u
curl -fsSL -o gb.tar.gz https://github.com/avra-lang/avra/releases/download/gate-builder/compiler.tar.gz && tar xzf gb.tar.gz build/avra
st() { echo "== $1"; shift; "$@" > build/s.out 2>&1 && { tail -4 build/s.out; echo "== ok"; } || { tail -30 build/s.out; echo "== RED"; }; }
st make-try make try
cp build/avra-try build/avra
st rules-listed sh -c './avra rules --json | grep -o "layer_climbs\|by_id_writer\|blocking_extern" | sort -u'
for p in std-avrac std-relation cli std-sqlite wisp; do st check-$p sh -c "./avra check packages/$p --baseline tools/idioms.baseline"; done
st test-wisp ./avra test packages/wisp
st dogfooding make -s -o avra dogfooding-rules
st clock-holds ./wisp --compiler build/avra clock_holds
f=packages/std-avrac/src/core/types.av; cp $f build/k1
printf '\nuse compiler.{Program}\n' >> $f
./avra check packages/std-avrac > build/p1.out 2>&1; echo "== plant-climb rc=$?"; grep -m2 'layer_climbs' build/p1.out; cp build/k1 $f
g=packages/std-sqlite/src/c/statement.av; cp $g build/k2
printf '\nextern fn sleep(seconds: int) -> int\n' >> $g
./avra check packages/std-sqlite > build/p2.out 2>&1; echo "== plant-extern rc=$?"; grep -m2 'blocking_extern' build/p2.out; cp build/k2 $g
