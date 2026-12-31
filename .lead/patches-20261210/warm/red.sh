#!/bin/bash
# red.sh <compiler>: each way an image could be kept when it should not be, over a toy and a store of its own.
if [ -z "$AVRA_HEAVY_HELD" ]; then export AVRA_HEAVY_HELD=1; exec lockf -k -t 3600 "$HOME/.avra/heavy.lock" bash "$0" "$@"; fi
c=$1; T=${TREE:-$PWD}; W=$HOME/.avra/warm-lane; export LLVM_PREFIX=${LLVM_PREFIX:-/opt/homebrew/opt/llvm}
R=$W/red; find $R -mindepth 1 -delete 2>/dev/null; mkdir -p $R/store $R/lib $R/lib2; cp -R $(dirname "$0")/toy $R/one
lib() { printf '#include <stdint.h>\nint64_t toy_extra(void){return %s;}\n' "$2" > $R/x.c; clang -c $R/x.c -o $R/x.o; find $1 -name libtoyextra.a -delete; ar rcs $1/libtoyextra.a $R/x.o; }
lib $R/lib 1; lib $R/lib2 2
inc=inc; L=$R/lib; D=$R/one; extra=""
b() { ( cd $D; env $extra AVRA_ENGINE_TRACE=1 AVRA_MEM_POOL_WAIT_MS=600000 AVRA_MACHINE_STORE_DIR=$R/store AVRA_WORK_AHEAD_CORES=2 AVRA_STD=$T/packages TOY_INC=$inc TOY_LIB=$L "$c" "$D" > $R/log 2>&1; echo $? > $R/rc ); }
# say <case> <image|parts|none worked> <output>
say() { w=$(grep -c '^Q worked .*image.av:image ' $R/log); p=$(grep -c '^Q worked .*image.av:image_parts ' $R/log); out=$($D/build/toy 2>&1); got="$w$p $out rc$(cat $R/rc)"
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: want [$2] got [$got]"; grep -v '^Q' $R/log | head -5; fi; }
b; say "first build" "11 apple 7 1 rc0"
b; say "nothing changed" "00 apple 7 1 rc0"
find $D/build/toy -delete; b; say "binary deleted" "10 apple 7 1 rc0"
b; say "held again" "00 apple 7 1 rc0"
touch $D/build/toy; b; say "binary touched" "10 apple 7 1 rc0"
printf 'x' >> $D/build/toy; b; say "binary written over" "10 apple 7 1 rc0"
cp /bin/echo $D/build/toy; b; say "binary replaced" "10 apple 7 1 rc0"
sleep 2; sed -i '' s/7/8/ $D/inc/toy.h; b; say "C header edited" "10 apple 8 1 rc0"
sleep 2; sed -i '' s/8/7/ $D/inc/toy.h; b; say "C header reverted" "10 apple 7 1 rc0"
mkdir -p $D/inc2; echo '#define SEVEN 9' > $D/inc2/toy.h; inc=inc2; b; say "include env moved" "10 apple 9 1 rc0"
inc=inc; b; say "include env back" "10 apple 7 1 rc0"
L=$R/lib2; b; say "search env moved" "10 apple 7 2 rc0"
L=$R/lib; b; say "search env back" "10 apple 7 1 rc0"
lib $R/lib 5; b; say "library rebuilt in place" "10 apple 7 5 rc0"
sleep 2; sed -i '' s/apple/berry/ $D/src/word.av; b; say "body edited" "10 berry 7 5 rc0"
sleep 2; sed -i '' s/berry/apple/ $D/src/word.av; b; say "body reverted" "10 apple 7 5 rc0"
sleep 2; echo '// a comment' >> $D/src/word.av; b; say "comment at a file's end" "00 apple 7 5 rc0"
cp -R $D $R/two; D=$R/two; b; say "another checkout, its binary copied" "10 apple 7 5 rc0"
D=$R/one; b; say "the first checkout stands" "00 apple 7 5 rc0"
sleep 2; sed -i '' s/apple/cherry/ $R/two/src/word.av; D=$R/two; b; say "the second edited" "10 cherry 7 5 rc0"
D=$R/one; b; say "the first still its own" "00 apple 7 5 rc0"
mv $D/src/word.av $D/src/words.av; b; say "a file renamed under its import" "11 apple 7 5 rc1"
sed -i '' 's/use word\./use words./' $D/src/main.av; b; say "its import follows" "11 apple 7 5 rc0"
sleep 2; echo 'println(nope)' >> $D/src/main.av; b; say "source refused" "11 apple 7 5 rc1"
b; say "still refused, worked out by nothing" "00 apple 7 5 rc1"; grep -v '^Q' $R/log | head -3
sleep 2; sed -i '' '$d' $D/src/main.av; b; say "refusal lifted" "00 apple 7 5 rc0"
sed -i '' 's/toyextra/nolib/' $D/avra.toml; b; say "a library no one has" "11 apple 7 5 rc1"
b; say "a stop is asked again" "10 apple 7 5 rc1"
sleep 2; sed -i '' 's/nolib/toyextra/' $D/avra.toml; b; say "link words back" "00 apple 7 5 rc0"
mv $D $R/moved; D=$R/moved; b; say "the checkout moved, binary and all" "00 apple 7 5 rc0"
extra="AVRA_FRAME_POINTERS=1"; b; say "another way to emit" "10 apple 7 5 rc0"
extra=""; b; say "the way to emit back" "10 apple 7 5 rc0"
cp "$c" $R/other; c=$R/other; b; say "another compiler" "00 apple 7 5 rc0"
