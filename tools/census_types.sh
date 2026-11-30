#!/bin/sh
# BOXES A PROGRAM'S RUNTIME ROWS ANSWER, BY TYPE, ranked: the census's
# `type:` table for any program, not only the compiler. The program is
# built against a census runtime (-DAVRA_CENSUS), each owning row's
# answer counted by its type (AVRA_CENSUS_TYPES=1), the hot leaves kept
# as calls (AVRA_INLINE_RUNTIME=0), then run once.
#   sh tools/census_types.sh benchmarks/http/request/src/main.av [args...]
#
# A FLAGGED BUILD NEVER FILLS THE SHIPPING STORE. The tree's stores
# stand aside for the build and come back on every exit, with the
# shipping runtime library rebuilt.
# A cold run clears the tree's `.avra-cache`; the machine store lives there too, or "cold" would read the machine's rows.
. "$(dirname "$0")/lib/scratch.sh"
export AVRA_CACHE_DIR="$(cd "$(dirname "$0")/.." && pwd)/.avra-cache"
# a store is copied, counted or emptied here between builds, so each build saves its own before it answers
export AVRA_STORE_KEPT_HERE=1
set -eu
cd "$(dirname "$0")/.."
src=${1:?usage: sh tools/census_types.sh <program.av> [args...]}
shift
[ -x build/avra ] || { echo "census-types: no build/avra — run \`make avra\` first"; exit 1; }
stores=.avra-cache.census-types-saved
# A MADE BOX IS NAMED BY ITS CALLER'S CALLER, two frames up, which only frame pointers reach: macOS keeps
# them always, Linux only when asked, in the runtime and in every emitted fn (tools/census_compiler.sh).
counted="-DAVRA_CENSUS -fno-omit-frame-pointer"
restore() {
    make --no-print-directory build/libavra_runtime.a > /dev/null 2>&1 || \
        echo "census-types: the shipping runtime did NOT rebuild — run \`make build/libavra_runtime.a\`"
    if [ -d "$stores" ]; then rm -rf .avra-cache; mv "$stores" .avra-cache; fi
}
scratch_also restore

make --no-print-directory CFLAGS_avra_runtime="$counted" CFLAGS_avra_hot="$counted" build/libavra_runtime.a > /dev/null
rm -rf "$stores"
[ -d .avra-cache ] && mv .avra-cache "$stores"
AVRA_FRAME_POINTERS=1 AVRA_CENSUS_TYPES=1 AVRA_INLINE_RUNTIME=0 AVRA_PROGRAM_MODE=release,instruments=on build/avra build "$src" > build/census-types-build.out 2>&1 || {
    tail -20 build/census-types-build.out; echo "census-types: the program did not build"; exit 1; }
rm -rf .avra-cache
# the program's own output is not the census's; its counts arrive on stderr
out="$(AVRA_MEM_STATS=1 "${src%.av}" "$@" 2>&1 > /dev/null | grep -Ev '^mem:' || true)"
printf '%s\n' "$out" | grep -q '^type:' || { printf '%s\n' "$out" | tail -5; echo "census-types: the run printed no type counts"; exit 1; }
printf '%s\n' "$out"
