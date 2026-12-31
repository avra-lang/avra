#!/bin/sh
# specs.sh <compiler> <secs> [spec...]: builds each std-link spec program over a store of this lane's own, 2 cores, and runs it.
# Run from the worktree's root. A spec that builds prints its output whole; one past <secs> is ended.
C=${1:?compiler}; SECS=${2:?seconds}; shift 2; W=$PWD; R=$W/.avra-cache/link-specs; mkdir -p "$R"
export AVRA_STD=$W/packages AVRA_MACHINE_STORE_DIR=$R/store AVRA_CORES=2 AVRA_WORK_AHEAD_CORES=2 AVRA_JOBS=2 AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=${AVRA_SYS_SEARCH:-/usr/local/lib}
for s in ${@:-patched spike}; do
  D=$R/$s; mkdir -p "$D/src/support"
  sed "s/^use tests\.support\./use support./" "$W/packages/std-link/src/tests/$s/$s.av" > "$D/src/main.av"; cp "$W/packages/std-link/src/tests/support/linked_cases.av" "$D/src/support/"
  printf '[package]\nname        = "%s"\nversion     = "0.0.1"\ndescription = "a spec"\n\n[bin]\nname = "%s"\npath = "src/main.av"\n' "$s" "$s" > "$D/avra.toml"
  t=$(date +%s); perl -e 'alarm shift; exec @ARGV' "$SECS" "$C" "$D" > "$D/build.log" 2>&1; rc=$?
  echo "== $s: build rc $rc, $(($(date +%s) - t)) s"
  [ $rc = 0 ] || { tail -c 5000 "$D/build.log"; continue; }
  perl -e 'alarm shift; exec @ARGV' 110 "$D/build/$s" > "$D/said" 2>&1; echo "ran rc $?"; cat "$D/said"
done
