#!/bin/sh
# specs.sh <tree> <package/spec>...: leadspecs, one spec at a time, stopped at the first that does not compile.
[ -z "$AVRA_HEAVY_HELD" ] && AVRA_HEAVY_HELD=1 exec lockf -k -t 14400 $HOME/.avra/heavy.lock sh "$0" "$@"
T=${1:?}; shift; bad=0
set -- "$@" $(cat $HOME/.avra/check-lane/more.list 2>/dev/null)  # what was added while it waited
for s in "$@"; do
  sh $HOME/.avra/leadspecs.sh $T $s | grep -v '^draft\|^LEADSPECS' | cut -c1-300; o=$HOME/.avra/lead-logs/${s%%/*}-$(basename $s).log
  grep -qE '[0-9]+ failed, [0-9]+ passed' $o || { echo "STOPPED at $s: no tests ran"; tail -40 $o | cut -c1-600; exit 1; }
  grep -q '^0 failed' $o || { bad=1; grep -vE '^warning|^ *[╭│·]|^───' $o | tail -60 | cut -c1-1200; }
done; echo "SPECS $bad"; exit $bad
