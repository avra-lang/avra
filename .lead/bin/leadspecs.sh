#!/bin/sh
# leadspecs.sh <tree> <package/path>...: ONE `test` invocation per PACKAGE DIRECTORY, then each named spec's failures read out
# of that one log. Per-file invocations each paid the package build (400-700 s) and answered an empty log, which reads as
# "VERDICT 1" and examines nothing — the check-that-examined-nothing defect wearing a tool's clothes. A directory build is
# 400 s once and the warm store makes the next one seconds.
[ -z "$AVRA_HEAVY_HELD" ] && AVRA_HEAVY_HELD=1 exec lockf -k -t 14400 $HOME/.avra/heavy.lock sh "$0" "$@"
T=${1:?}; shift; L=$HOME/.avra/lead-logs; bad=0
mkdir -p $L
export AVRA_STD=$T/packages AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=1

# the packages this run touches, each once
pkgs=$(for s in "$@"; do echo "${s%%/*}"; done | sort -u)
for p in $pkgs; do
  specs=$(for s in "$@"; do [ "${s%%/*}" = "$p" ] && echo "${s#*/}"; done)
  dir=$(for f in $specs; do echo "${f%/*}"; done | sort -u | head -1)
  [ -d "$T/packages/$p/$dir" ] || dir=src/tests
  o=$L/$p-$dir.log; mkdir -p "$(dirname "$o")"   # $dir holds a slash, so the log lands in a subdirectory: without this the redirect fails, the log is never written, and rc 1 says "examined nothing"
  sh "$HOME/.avra/xk/front.sh"
  cd "$T/packages/$p" || exit 9
  s=$(date +%s)
  sh $HOME/.avra/xk/capped.sh 2400 7000 $T/build/avra2 test "$dir" > "$o" 2>&1
  r=$?
  echo "$p $dir rc $r after $(( $(date +%s) - s ))s: $(sh $HOME/.avra/xk/verdict.sh "$o")"
  [ $r = 0 ] || { bad=1; sh $HOME/.avra/xk/said.sh "$o"; }
  # each named spec's own verdict, from the one log
  for f in $specs; do
    n=$(grep -cE "^FAIL $f:" "$o" 2>/dev/null)
    echo "  $f: $n failing"
    [ "$n" = 0 ] || grep -E "^FAIL $f:" "$o" | sed 's/ in @std.*//' | head -6
  done
done
sh $HOME/.avra/xk/drafts.sh; echo "LEADSPECS $bad"; exit $bad
