# beside.sh: compactions that are owed run beside builds, each over a store of its own. A program is built and the store
# compacted; a second and a third that share packages are built and the second's tree removed, so part of a segment is dead and
# part in use, and the store has outgrown its last compaction; then `--collect` runs while the third is edited and built. The
# first rc but 0 stops it, and so does no compaction, no build beside one, or nothing written again.
L=$HOME/.avra/meta-lane; W=$L/t08; B=${B:-$L/rides/w3.bin}; R=$L/rides/beside; S=$R/st; O=$S/engine3; TURNS=${TURNS:-4}; BESIDE=0; RAN=0; AGAIN=0
mkdir -p $R; find $R -mindepth 1 -delete; . $L/alone/held.sh; trap let_go EXIT
export AVRA_WORK_AHEAD_CORES=1 AVRA_STD=$W/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1
ms() { perl -MTime::HiRes=time -e 'printf "%d", time*1000'; }
stop() { echo "FAILED: $1"; exit 1; }
laid() { cp -Rc $1 $R/$2; find $R/$2 \( -name build -o -name .avra-cache \) -prune -exec find {} -delete \; ; }
built() { # program, store
  (cd $R/$1 && AVRA_MACHINE_STORE_DIR=${2:-$S} timeout 180 $B $PWD > $R/$1.log 2>&1); rc=$?; [ $rc = 0 ] || { grep -v '^$' $R/$1.log | head -8 | cut -c1-200; stop "the build of $1 ended $rc"; }; }
print() { cksum < "$(find $R/$1/build -type f -perm +111 | head -1)" | cut -d' ' -f1; }
runs() { timeout 10 "$(find $R/$1/build -type f -perm +111 | head -1)" > $R/$1.out 2>&1; rc=$?; [ $rc = 0 ] || stop "$1 ran to $rc"; }
collect() { AVRA_MACHINE_STORE_DIR=$S timeout 170 $B --collect > $R/collect.log 2>&1; echo $? > $R/collect.rc; ms > $R/collect.end; }
for n in $(seq $TURNS); do
  let_go; find $S $R/first $R/worked -delete 2>/dev/null
  laid $HOME/.avra/lead-if first; laid $HOME/.avra/lead-if worked; cp $L/worked.av $R/worked/src/main.av
  hold $O; built first; let_go; collect; [ "$(cat $R/collect.rc)" = 0 ] || stop "the first collect: $(tail -2 $R/collect.log)"
  laid $HOME/.avra/small gone; hold $O; built gone; built worked; runs worked; find $R/gone -delete
  echo "println(\"turn \${$n + 1}\")" >> $R/worked/src/main.av
  let_go; find $R/collect.end -delete 2>/dev/null; before=$(du -sk $O | cut -f1); began=$(ms); collect & j=$!
  beside=0; while :; do from=$(ms); built worked; runs worked; beside=$((beside+1)); [ -f $R/collect.end ] && break; echo "println(\"more \${$from + 1}\")" >> $R/worked/src/main.av; done; wait $j
  [ "$(cat $R/collect.rc)" = 0 ] || stop "collect ended $(cat $R/collect.rc): $(tail -2 $R/collect.log)"
  if grep -q 'no compaction is owed\|stood back\|waits\|not compacted' $R/collect.log; then echo "turn $n: $(tail -1 $R/collect.log)"; else RAN=$((RAN+1)); AGAIN=$((AGAIN+$(sed -n "s/.* live, \([0-9]*\) MB written again.*/\1/p" $R/collect.log))); BESIDE=$((BESIDE+beside)); echo "turn $n: $beside builds beside, $(($(cat $R/collect.end)-began)) ms, $before KB -> $(du -sk $O | cut -f1) KB: $(tail -1 $R/collect.log)"; fi
  hold $O; v=$(AVRA_MACHINE_STORE_DIR=$S timeout 60 $B --verify 2>&1 | tail -1); echo "$v"; echo "$v" | grep -q ': 0 blobs recorded whose file is gone' || stop "a blob is gone"
built worked; mine=$(print worked); find $R/worked/build $R/whole -delete 2>/dev/null; built worked $R/whole; whole=$(print worked); [ "$mine" = "$whole" ] || stop "the binary differs from one built over an empty store: $mine, $whole"
done
echo "binary $mine, the same over an empty store"; echo "$RAN compactions ran, $BESIDE builds stood beside one, $AGAIN MB written again"; [ $RAN -ge 1 ] && [ $BESIDE -ge 1 ] && [ $AGAIN -ge 1 ] || stop "nothing was proven"
let_go; trap - EXIT; find $R -delete; echo BESIDE_PROVEN
