# the old wisp's `inputs`, its tests and the tree it guards read by it, by the old compiler
A=$HOME/projects/tristanMatthias/avra; L=$HOME/.avra/meta-lane/tc; export AVRA_HEAVY_HELD=1 LLVM_PREFIX=/opt/homebrew/opt/llvm NO_COLOR=1
cd $L/packages/wisp && timeout 400 $A/build/avra test src/commands/tests/inputs_test.av 2>&1 | grep -v '^$' | tail -25 | cut -c1-250
cd $L && timeout 300 $A/build/avra build packages/wisp 2>&1 | tail -3 | cut -c1-250
b=$(find $L/packages/wisp/build $L/build -name 'wisp*' -type f -perm +111 -newer $L/packages/wisp/src/commands/inputs.av 2>/dev/null | head -1); echo "binary $b"
[ -n "$b" ] && $b inputs --avra $A/build/avra 2>&1 | cut -c1-260 | head -80; echo INPUTS_DONE
