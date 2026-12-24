#!/bin/sh
# THE HOST'S TABLE IS GENERATED: runtime/dom/wire.gen.js is what
# `host_table` (packages/std-ui/src/realize/dom/wire.av) writes, and a
# number changed in Avra alone would leave a host reading another wire.
# Regenerate: sh tools/ui_host.sh --write
set -eu
. "$(dirname "$0")/lib/avra3.sh"
cd "$(dirname "$0")/.."
kept=runtime/dom/wire.gen.js
gen=build/wire.gen.js
mkdir -p build
program=$(made packages/std-ui/src/realize/dom/tests/host/host.av) || exit 1
"$program" > "$gen"
[ -s "$gen" ] || { echo "ui-host: the program wrote no table — nothing was compared"; exit 1; }
if [ "${1:-}" = --write ]; then cp "$gen" "$kept"; fi
if ! cmp -s "$gen" "$kept"; then
  echo "ui-host: runtime/dom/wire.gen.js is not what realize/dom/wire.av says — it is generated, never edited:"
  echo "ui-host:   sh tools/ui_host.sh --write"
  diff "$kept" "$gen" | head -20
  exit 1
fi
echo "ui-host: the host's table is the wire's ($(grep -c '^export const' "$gen") exports compared)"
