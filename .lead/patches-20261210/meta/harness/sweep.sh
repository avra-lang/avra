# sweep.sh: the shared store let go of what no standing frontier reaches. Run inside the heavy lock; takes the light one.
# 1 blobs no frontier reaches, 2 a compaction by shared-builder where the disk has room for what it writes again.
L=$HOME/.avra/meta-lane; O=$HOME/.avra/shared-store/engine3; B=$HOME/.avra/shared-builder; T=$HOME/.avra/lead-tree
[ -z "$AVRA_LIGHT_HELD" ] && AVRA_LIGHT_HELD=1 exec lockf -k -t 600 $HOME/.avra/light.lock sh "$0" "$@"
export AVRA_HEAVY_HELD=1 HOLDINGS=$O
free() { df -Pm "$HOME" | awk 'NR==2{print $4}'; }
told() { echo "== $1: store $(du -sm $O | cut -f1) MB, blobs $(du -sm $O/blobs | cut -f1) MB, segments $(ls $O/segments | grep -c 'seg$'), free $(free) MB"; }
reader() { ls $O/blobs > $O.files; find $O.told -delete 2>/dev/null; GOING=$1 sh $HOME/.avra/xk/capped.sh 300 6800 sh $L/hold.sh 2>&1 | grep -E 'passed|PEAK|CAPPED|error'; grep -v FRONTIER $O.told; mv $O.told $L/$2.told; find $O.files -delete; }
back() { env AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store AVRA_WORK_AHEAD_CORES=1 AVRA_PROGRAM_MODE=dev,link=whole AVRA_STD=$T/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 sh $HOME/.avra/xk/capped.sh 300 6000 $B $T/packages/avra3 --time > $L/back.$1 2>&1; echo "-- lead-tree read back $1: rc $?"; head -45 $L/back.$1 | cut -c1-150; }
others() { lsof 2>/dev/null | grep "$O" | awk '{print $1,$2}' | grep -v "perl $(pgrep -f hold-jobs.pl)" | sort -u; }
strings -a $B | grep -q '%s/standing' || { echo "REFUSED: the builder lacks 01"; exit 1; }
i=0; while [ -n "$(others)" ] && [ $i -lt 60 ]; do [ $i = 0 ] && { echo "waits for:"; others; }; sleep 5; i=$((i+1)); done
[ -n "$(others)" ] && { echo "REFUSED: still open:"; others; exit 75; }
told before

others | grep . && { echo "REFUSED: opened meanwhile"; exit 75; }
reader 1 blobs; told "dead blobs gone"
small=$(awk '/^SMALL_MB/{print $2}' $L/blobs.told)
[ -n "$small" ] && grep -q '^NOT_THERE 0 ' $L/blobs.told || { echo "STOPPED before the segments: the reader did not finish whole"; exit 1; }
need=$((small + 300 + 1500)); [ "$(free)" -gt "$need" ] || { echo "SEGMENTS STAND: $(free) MB free, $need wanted"; back after; exit 0; }
p=$(pgrep -f "$HOME/.avra/hold-jobs.pl"); [ -n "$p" ] && kill $p && sleep 1
others | grep . && { echo "REFUSED: opened meanwhile"; exit 75; }
AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store sh $HOME/.avra/xk/capped.sh 900 6800 $B --collect 2>&1 | tail -5
told "compacted"
reader 0 after
grep FRONTIER $L/blobs.told | sed 's/.* blobs //' | sort > $L/f1; grep FRONTIER $L/after.told | sed 's/.* blobs //' | sort > $L/f2
echo "frontiers: $(wc -l < $L/f1) before, $(wc -l < $L/f2) after, $(comm -23 $L/f1 $L/f2 | grep -c .) lost"
back after; told end; echo SWEPT_DONE
