# this Mac's shared store compacted by 08 alone, as its `standing` lock proves; every record told before and after
ulimit -n 65536; export LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_SYS_SEARCH=/opt/homebrew/lib
L=$HOME/.avra/meta-lane/alone; O=$HOME/.avra/shared-store/engine3; W=$HOME/.avra/meta-lane/tl
[ -z "$AVRA_LIGHT_HELD" ] && AVRA_LIGHT_HELD=1 exec lockf -k -t 900 $HOME/.avra/light.lock sh "$0"
export AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store COPY=${COPY:-256000000} SPARE=${SPARE:-1000000000}
free() { df -Pm "$HOME" | awk 'NR==2{print $4}'; }
stop() { echo "STOPPED: $1; $(free) MB free"; exit 1; }
part() { # LOOK, name, seconds
  find $L/$2.said -delete 2>/dev/null; LOOK=$1 SAID=$L/$2.said sh $HOME/.avra/xk/capped.sh ${3:-600} 6800 sh $L/run.sh $W $O > $L/$2.log 2>&1; rc=$?; grep -hE 'PEAK|CAPPED|^HELD|^RESID|^TOOK' $L/$2.log
  grep -vE '^(STANDS|HOLDS|step)' $L/$2.said; [ $rc = 0 ] || { grep -v '^$' $L/$2.log | head -12 | cut -c1-300; stop "$2 ended $rc"; }
  grep -q 'NOT ALONE' $L/$2.said && stop "another store stands open: $(lsof 2>/dev/null | grep $O/standing | awk '{print $1,$2}' | tr '\n' ' ')"; }
echo "before: store $(du -sm $O | cut -f1) MB, free $(free) MB"
part 1 before; [ "$ONLY_LOOK" = 1 ] && { echo LOOKED; exit 0; }
grep -q " 0 not here, strange: none" $L/before.said || stop "something is not here, so nothing is compacted"
grep -q '^HOLDS [1-9]' $L/before.said || stop "no frontier holds an answer"
[ "$ONLY_LOOK" = 1 ] && { echo LOOKED; exit 0; }
part 0 went 900; grep -E '^step' $L/went.said | tail -3
part 1 after
for f in before after; do grep -hE '^(HOLDS|MARKED)' $L/$f.said | sed 's/, [0-9]* ms$//' | sort > $L/$f.held; done
cmp $L/before.held $L/after.held && echo "THE SAME before and after: $(grep -c HOLDS $L/after.held) frontiers"
echo "after: store $(du -sm $O | cut -f1) MB, free $(free) MB"; echo ALONE_DONE
