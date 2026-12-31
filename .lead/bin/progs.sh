#!/bin/sh
# progs.sh <tree> <package> <test>...: a package's program tests, each built by avra3 as a package of its own and run in
# an empty directory. One passes by what it owes: `<test>.expected` is its whole output, `<test>.refuses` the words it
# says ending by 2. Small: run it through light.sh. AVRA3 names the compiler, PROGS where the packages and store stand.
tree="${1:?tree}"; package="${2:?package}"; shift 2
compiler="${AVRA3:-$HOME/.avra/shared-builder}"; at="${PROGS:-$HOME/.avra/progs}"; tests="$tree/packages/$package/src/tests"
bad=0
for t in "$@"; do
  from="$tests/$t/$t"; to="$at/$t"
  [ -f "$from.av" ] || { echo "FAIL $t: no $from.av"; bad=1; continue; }
  mkdir -p "$to/src" "$at/store"; cp "$from.av" "$to/src/main.av"
  printf '[package]\nname = "prog-%s"\nversion = "0.0.1"\n\n[bin]\nname = "prog"\npath = "src/main.av"\n' "$t" > "$to/avra.toml"
  TREE="$tree" CORES=1 sh "$HOME/.avra/xk/run.sh" "$compiler" "$at/store" "$to/log" 120 "$to"
  tail -1 "$to/log" | grep -q '^RC 0' || { echo "FAIL $t: it does not build"; grep -v '^RC' "$to/log" | head -6 | cut -c1-260; bad=1; continue; }
  run=$(mktemp -d "$to/run.XXXXXX"); (cd "$run" && timeout 60 "$to/build/prog-$t" > "$to/out" 2> "$to/err"); rc=$?
  if [ -f "$from.expected" ]; then [ $rc -eq 0 ] && cmp -s "$to/out" "$from.expected"
  elif [ -f "$from.refuses" ]; then [ $rc -eq 2 ] && grep -qF "$(cat "$from.refuses")" "$to/err"
  else echo "FAIL $t: it owes nothing, neither .expected nor .refuses"; bad=1; continue; fi \
    && echo "pass $t" || { echo "FAIL $t: ends by $rc"; tail -3 "$to/err" "$to/out" | cut -c1-260; bad=1; }
done
exit $bad
