set -u
curl -fsSL -o gb.tar.gz https://github.com/avra-lang/avra/releases/download/gate-builder/compiler.tar.gz && tar xzf gb.tar.gz build/avra
st() { echo "== $1"; shift; "$@" > build/s.out 2>&1; r=$?; tail -${N:-6} build/s.out; echo "== rc=$r"; }
st make-try make try
cp build/avra-try build/avra
for p in std-avrac std-relation cli std-sqlite wisp; do N=40 st check-$p ./avra check packages/$p --baseline tools/idioms.baseline; done
st trapped-test ./avra test packages/std-avrac/src/compiler/tests/rule_trapped_test.av
st test-wisp ./avra test packages/wisp
f=packages/std-avrac/src/core/types.av; cp $f build/k1
printf '\nuse compiler.{Program}\n' >> $f
./avra check packages/std-avrac > build/p1.out 2>&1; echo "== plant-climb rc=$?"; grep -m3 -B2 -A4 'layer_climbs\|trap\|avra:' build/p1.out | head -30; tail -15 build/p1.out; cp build/k1 $f
./avra rules --markdown > build/rules.md 2>&1; echo "== rules-md rc=$?"
echo '== RULES-BEGIN'; gzip -9c build/rules.md | base64 -w 1000; echo '== RULES-END'
