# mk.sh: the bench built, the leaves as the compiler embeds them
cd $HOME/.avra/work-lane/obj; L=/opt/homebrew/opt/llvm; R=$HOME/.avra/work-lane/comp8
$L/bin/clang -O2 -emit-llvm -c $R/runtime/avra_hot.c -I$R/runtime -o hot.bc || exit 1
$L/bin/clang -O2 -std=c23 -w bench.c stub.c -I$R/packages/std-native/src/c -I$R/runtime $($L/bin/llvm-config --cflags) -DAVRA_HOT_LEAVES="\"$PWD/hot.bc\"" -o bench $($L/bin/llvm-config --ldflags --libs) -lc++ $1
