#!/bin/sh
# specs.sh TREE PACKAGE [PATH]: the one way to run a tree's specs. avra2 reads @std from the packages beside ITS OWN binary,
# not from AVRA_STD, so the tree's own copy of avra2 runs them (put in TREE/build/avra2 from the trunk's build/avra2 if missing),
# over a store of its own, and the log is read by verdict.sh. Prints the verdict; answers its exit code (0, 1, 2 = did not run).
T=$(cd "${1:?tree}" && pwd -P) || exit 9; P=${2:?package}; D=${3:-src/tests}; H=$HOME/.avra
[ -x "$T/build/avra2" ] || { mkdir -p "$T/build"; cp -c /Users/tristan/projects/tristanMatthias/avra/build/avra2 "$T/build/avra2"; }
O=$T/build/specs-store-$$; mkdir -p $O; L=$T/build/specs-$P-$(echo "$D" | tr / _).log
cd "$T/packages/$P" || exit 9
env AVRA_STD=$T/packages AVRA_MACHINE_STORE_DIR=$O NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_WORK_AHEAD_CORES=2 \
  sh $H/xk/capped.sh 3000 9000 "$T/build/avra2" test "$D" > "$L" 2>&1
find $O -delete; echo "$P $D: $(sh $H/xk/verdict.sh "$L") ($L)"; sh $H/xk/verdict.sh "$L" > /dev/null
