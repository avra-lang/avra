cd ~/projects/tristanMatthias/avra/../../../.avra/meta-lane/tc 2>/dev/null || cd ~/.avra/meta-lane/tc; A=~/projects/tristanMatthias/avra/build/avra
export AVRA_STD_ROOT=$PWD/packages LLVM_PREFIX=/opt/homebrew/opt/llvm NO_COLOR=1; cd packages/wisp
timeout ${T:-160} $A ${1:-test} ${2:-src/commands/tests/inputs_test.av} 2>&1 | grep -v '^$' | tail -${N:-25} | cut -c1-250
