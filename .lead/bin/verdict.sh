#!/bin/sh
# verdict.sh LOG: the one reading of a test run's log. Prints and answers:
#   RAN <failed> <passed>   exit 0 when 0 failed, 1 when some failed
#   DID-NOT-RUN <why>       exit 2: no "N failed, M passed" count, so nothing was examined; never a pass
# verdict.sh --compare BEFORE AFTER: the failures AFTER adds; exit 2 when either did not run, 1 when it adds any, else 0.
one() {
  [ -s "$1" ] || { echo "DID-NOT-RUN no log ($1)"; return 2; }
  w=$(grep -oE '[0-9]+ files: [0-9]+ passed, [0-9]+ failed, [0-9]+ did not run' "$1" | tail -1)
  if [ -n "$w" ]; then
    set -- $(echo "$w" | grep -oE '[0-9]+'); p=$2; f=$3; d=$4
  else
    c=$(grep -oE '[0-9]+ failed, [0-9]+ passed' "$1" | tail -1)
    [ -n "$c" ] || { echo "DID-NOT-RUN no count: $(grep -m1 -E '^error|STOPS|broke|refused' "$1" | cut -c1-160)"; return 2; }
    f=${c%% failed*}; p=$(echo "$c" | sed 's/.*, \([0-9]*\) passed/\1/')
    d=$(grep -oE '[0-9]+ did not run' "$1" | tail -1 | cut -d" " -f1); d=${d:-0}
  fi
  echo "RAN $f $p$( [ "$d" = 0 ] || echo " DID-NOT-RUN-FILES $d")"; [ "$f" = 0 ] && [ "$d" = 0 ]
}
fails() { grep -E '^FAIL ' "$1" | sed 's/ in @std.*//' | sort -u; }
if [ "$1" = --compare ]; then
  a=$(one "$2"); ra=$?; b=$(one "$3"); rb=$?; echo "before: $a"; echo "after:  $b"
  [ $ra = 2 ] || [ $rb = 2 ] && { echo "COMPARISON VOID: a side did not run"; exit 2; }
  t=$(mktemp); fails "$2" > "$t"; new=$(fails "$3" | comm -13 "$t" -); find "$t" -delete
  dn() { n=$(grep -oE '[0-9]+ did not run' "$1" | tail -1 | cut -d" " -f1); echo ${n:-0}; }
  [ "$(dn "$3")" -gt "$(dn "$2")" ] && new="$new
MORE FILES DID NOT RUN: $(dn "$2") -> $(dn "$3")"
  [ -z "$new" ] && { echo "ADDS NO FAILURE"; exit 0; }; echo "ADDS FAILURES:"; echo "$new"; exit 1
fi
one "$1"
