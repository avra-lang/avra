#!/bin/bash
# fill.sh: this commit's pack, unsigned, from its clone alone: its compiler, shown to build itself to the same file, and a
# store that holds that build, std-engine's suite and what the programs of std-avra's share. The clone, the store and the
# cache stand outside every home folder, since pack.sh refuses a pack that names one.
#   AVRA_MACHINE_STORE_DIR=<store> AVRA_CACHE_DIR=<cache> bash bootstrap/linux/fill.sh <empty directory> [seed]
set -euo pipefail; HERE=$(cd "$(dirname "$0")" && pwd); OUT=$(realpath "$1")
: "${AVRA_MACHINE_STORE_DIR:?}" "${AVRA_CACHE_DIR:?}"
# A store begun from pack after pack keeps what no tree asks for any more: past this many MB it is begun anew.
MOST=9000
bash "$HERE/start.sh" "${2:-}"; . "$HERE/env.sh"; OWN=build/cloud/avra3-two
# A build leaves the store's own jobs at work beside itself, a compaction among them. They are waited for, so the store is
# measured as they leave it, and none is let go of while something writes there.
working() { grep -qsaE -e '--[a-z]+-aside' /proc/[0-9]*/cmdline; }
for _ in $(seq 600); do working || break; sleep 1; done
! working || { echo "fill: a job of the store did not end in 600 s" >&2; exit 1; }
mb=$(du -sm "$AVRA_MACHINE_STORE_DIR/engine3" | cut -f1)
[ "$mb" -le $MOST ] || { echo "fill: a store of $mb MB is begun anew"; rm -rf "$AVRA_MACHINE_STORE_DIR/engine3"; }
# An older pack's compiler wrote this one, so its code may be that one's still: what it builds is this commit's, and builds
# itself to the same file, or no pack is made.
own() { "$OWN" packages/avra3 link=whole > build/cloud/fill.log 2>&1 || { tail -n 20 build/cloud/fill.log; exit 1; }; cmp -s packages/avra3/build/avra3 "$OWN"; }
if ! own; then
  cp packages/avra3/build/avra3 build/cloud/avra3-own; OWN=build/cloud/avra3-own
  own || { echo "fill: the compiler does not build itself to the same file" >&2; exit 1; }
fi
# The suite is run for what it leaves in the store; whether it passes was the landing's to judge.
"$OWN" test packages/std-engine > build/cloud/fill.log 2>&1 || true
grep -aE "^FAIL|got =|want =|TRAP|trapped" build/cloud/fill.log | head -n 60 | cut -c1-300 || true
grep -a "passed in" build/cloud/fill.log | tail -n 1 || true
# One small spec file of std-avra reaches its library whole, which every program of its suite is made over: its laws read,
# its definitions typed, its objects made. The rest of each is a test's own, and a machine makes it for the tests it runs.
"$OWN" test packages/std-avra absence_spec > build/cloud/fill.log 2>&1 || true
grep -a "passed in" build/cloud/fill.log | tail -n 1 || true
bash "$HERE/pack.sh" "$OWN" "$OUT"
