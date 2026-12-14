# chain.sh: on a runner, the trunk's own compilers made in order from what stands: build/avra, avra2, avra3; for the pack
cd /w/avra || exit 2; . /w/env; export AVRA_STD=/w/avra/packages
say() { echo "$(date -u +%T) $*"; }
until [ -x build/avra ] || ! pgrep -f conjure >/dev/null; do sleep 2; done; say "avra: $(build/avra --version 2>&1 | head -1)"
build/avra build packages/avra2 > /w/avra2.log 2>&1; say "avra2 rc $?"
[ ! -x packages/avra2/src/main ] || { cp packages/avra2/src/main build/avra2.new && mv build/avra2.new build/avra2; }
build/avra build packages/avra3 > /w/avra3.log 2>&1; say "avra3 rc $?"
[ ! -x packages/avra3/src/main ] || { cp packages/avra3/src/main build/avra3.new && mv build/avra3.new build/avra3; }
(cd packages/wisp2 && ../../build/avra2 test src/tests/limit_spec.av) > /w/spec.log 2>&1; say "spec rc $? $(tail -3 /w/spec.log | tr '\n' ' ')"
