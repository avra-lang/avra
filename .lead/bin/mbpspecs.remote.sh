# mbpspecs.remote.sh <tree's name> <secs> <MB> <package/spec>...: on the MBP, each spec of a tree laid by mbpspecs.sh, by avra2, whose answers lie in answers/ and the packs: no avra3 runs here and engine3 is not opened. Four at once, first come first served; 70 when none came free in an hour
N=$1 SECS=$2 MB=$3; shift 3; R=$HOME/avra-runs; D=$R/specs; T=$D/$N; ulimit -n 65536
if [ -z "$SLOT" ]; then
  mkdir -p $D/q; TICKET=$D/q/$(perl -MTime::HiRes=time -e 'printf "%.6f", time').$$; : > $TICKET; trap 'find $TICKET -delete 2>/dev/null' EXIT; export TICKET
  for i in $(seq 1800); do
    while f=$(ls $D/q | head -1) && [ -n "$f" ] && [ "$D/q/$f" != "$TICKET" ] && ! kill -0 "${f##*.}" 2>/dev/null; do find $D/q/$f -delete 2>/dev/null; done
    [ "$D/q/$f" = "$TICKET" ] && for k in 1 2 3 4; do SLOT=$k lockf -k -s -t 0 $D/slot$k sh "$0" "$N" "$SECS" "$MB" "$@"; r=$?; [ $r = 75 ] || exit $r; done
    sleep 2
  done; echo "MBPSPECS NO SLOT in an hour"; exit 70
fi
find $TICKET -delete 2>/dev/null
export AVRA_STD=$T/packages AVRA_MACHINE_STORE_DIR=$R/shared-store NO_COLOR=1 LLVM_PREFIX=$HOME/llvm23 AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=$HOME/llvm23/lib AVRA_WORK_AHEAD_CORES=1 PATH=$HOME/llvm23/bin:/usr/local/bin:$PATH
# room for all four. One that runs is ended under 1,500
need=3000; export FLOOR=1500
f=$(df -Pm $HOME | awk 'NR==2{print $4}'); [ "$f" -ge $need ] || { echo "MBPSPECS REFUSED: $f MB of disk free there, under $need"; exit 70; }
mkdir -p $T/build $T/logs; cmp -s $D/avra2 $T/build/avra2 || { cp -c $D/avra2 $T/build/avra2.new && mv -f $T/build/avra2.new $T/build/avra2; }; bad=0
# avra2 keeps stale typing where the questions a tree declares are others than its kept answers were made with (MEANING 174), in the tree's caches and in the shared store:
# such a set of questions has a store of its own, opened at its first refusal by that typing, by each later run, and from the start under OWN=1, since stale typing may also pass.
# The tree's caches go with a change of the set or of the store; a store of its own no run opened for a day goes
q=$(cd $T/packages && grep -rhA3 --include="*.av" -E "^ *@(question|input|query|parted_query)" . | shasum | cut -c1-40); own=$D/store-$q; shared=$AVRA_MACHINE_STORE_DIR
over_own() { [ -d $own ] || { mkdir -p $own; export AVRA_WORK_AHEAD_CORES=3; [ $SECS -ge 1500 ] || SECS=1500; }; touch $own; export AVRA_MACHINE_STORE_DIR=$own
  find $D -maxdepth 1 -name "store-*" -mtime +1 | while read d; do find $d -delete; done; }
fitted() { w="$q $AVRA_MACHINE_STORE_DIR"; [ "$w" = "$(cat $T/questions.was 2>/dev/null)" ] || { find $T -type d -name .avra-cache -prune -exec find {} -delete ';'; echo "$w" > $T/questions.was; }; }
stale() { [ $AVRA_MACHINE_STORE_DIR = $shared ] && grep -qE "in a body no law reads yet|of an untyped subject" $o; }
run() { sh $D/capped.sh $SECS $MB $T/build/avra2 test $f > $o 2>&1; r=$?; }
[ -d $own ] || [ "$OWN" = 1 ] && { over_own; echo "over the store of its own questions, $(basename $own)"; }; fitted
for s in "$@"; do p=${s%%/*}; f=${s#*/}; o=$T/logs/$p-$(basename $f).log; cd $T/packages/$p || exit 9; b=$(date +%s)
  run; [ $r != 0 ] && stale && { was="rc $r, $(tail -2 $o | tr "\n" " " | cut -c1-160)"; cp $o $o.first; over_own; fitted; run; echo "$s asked again over the store of its own questions: first $was; then rc $r"; }; [ $r = 0 ] || bad=1
  echo "$s rc $r, $(($(date +%s) - b)) s: $(tail -2 $o | tr "\n" " " | cut -c1-160)"; [ $r = 0 ] || sh $D/said.sh $o; done
# green, and under 6 GB free: what the run made here goes, the sources, logs and the store stay; red keeps it to be looked at
[ $bad = 0 ] && [ "$(df -Pm $HOME | awk 'NR==2{print $4}')" -lt 6000 ] && cd $HOME && find $T -type d \( -name .avra-cache -o -name build \) -prune -exec find {} -delete ';'
echo "MBPSPECS $bad"; exit $bad
