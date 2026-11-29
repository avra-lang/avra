set -u
curl -fsSL -o gb.tar.gz https://github.com/avra-lang/avra/releases/download/gate-builder/compiler.tar.gz && tar xzf gb.tar.gz build/avra
st() { echo "== $1"; shift; "$@" > build/s.out 2>&1 && { tail -4 build/s.out; echo "== ok"; } || { tail -30 build/s.out; echo "== RED"; }; }
st make-try make try
cp build/avra-try build/avra
st rules-listed sh -c './avra rules --json | grep -c "layer_climbs\|by_id_writer"'
for p in std-avrac std-relation cli; do st check-$p sh -c "./avra check packages/$p --baseline tools/idioms.baseline"; done
st dogfooding make -s -o avra dogfooding-rules
f=packages/std-avrac/src/core/types.av
cp $f build/types.keep
printf '\nuse compiler.{Program}\n' >> $f
./avra check packages/std-avrac > build/plant.out 2>&1; echo "== plant rc=$?"; grep -m3 'layer_climbs\|climb' build/plant.out
cp build/types.keep $f
