#!/bin/sh
# One measuring run: each std-avrac path the avrac families deal, tested alone over a warm store, its wall.
set -u
export AVRA_SUITE_ALL=1
build/avra check packages/std-avrac > /dev/null 2>&1 || :
{
    find packages/std-avrac/src/compiler/tests -mindepth 1 -maxdepth 1 ! -name '.*'
    find packages/std-avrac/src/compiler -mindepth 1 -maxdepth 1 ! -name tests ! -name '.*'
    find packages/std-avrac/src/features -mindepth 1 -maxdepth 1 -type d
} | sort | awk -v n="${MEASURE_EVERY:-1}" "NR % n == 0" > /tmp/paths
echo "measure: $(wc -l < /tmp/paths) paths"
one() { t0=$(date +%s); build/avra test "$1" > /dev/null 2>&1; echo "$1 $(( $(date +%s) - t0 ))"; }
while read -r p; do one "$p"; done < /tmp/paths | tee /tmp/seconds
echo "measure: done"
