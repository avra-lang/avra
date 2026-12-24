#!/bin/sh
# The explain lane's proof before a push: its three test files, then the idiom
# gate over the two packages it touches. One line a step; exit 1 if any failed.
set -u
out=build/explain_proof
mkdir -p "$out"
failed=0
step() {
    name=$1
    shift
    if "$@" >"$out/$name.log" 2>&1; then verdict=ok; else verdict="FAILED $?"; failed=1; fi
    echo "== $name: $verdict — $(grep -aE 'tests passed|NEW violation' "$out/$name.log" | tail -1)"
    if [ "$verdict" != ok ]; then grep -aE -A8 'actual:|^error|NEW violation' "$out/$name.log" | head -40; fi
}
# OWED, NOT RUN: cache_walk and the cache command have no spec to point at. `cache_walk_spec.av` never existed
# (there is only compiler/cache_walk.av, the source) and `cache_spec.av` is gone — today's cache specs are
# warm_cache_spec.av and sound_check_cache_spec.av. Both steps used to sit above, naming files that are not there,
# so this proof answered FAILED on every run and its other three steps could not be read. avra-4abg.10.17 keeps
# the debt; give it a spec and put the step back.
step explain_test build/avra test packages/cli/src/commands/tests/explain_spec.av
step idioms_cli build/avra check packages/cli --baseline tools/idioms.baseline
step idioms_std_avrac build/avra check packages/std-avrac --baseline tools/idioms.baseline
exit $failed
