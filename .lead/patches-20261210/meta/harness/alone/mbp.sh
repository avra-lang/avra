# the shared store as a compaction would meet it, told; with GO=1 compacted too, alone, as its `standing` lock proves, and every record read before and after
ulimit -n 65536; export LLVM_PREFIX=$HOME/llvm23 PATH=$HOME/llvm23/bin:/usr/local/bin:$PATH AVRA_SYS_SEARCH=$HOME/llvm23/lib
R=$HOME/avra-runs; L=$R/meta-sweep; O=$R/shared-store/engine3; A=$L/alone; mkdir -p $A/told
export COPY=${COPY:-256000000} SPARE=${SPARE:-1000000000} TOOLS=0 FLOOR=700 ALONE=$A/prog/build/alone GOING=$A/told/going LISTED=$A/told/listed
free() { df -Pm "$HOME" | awk 'NR==2{print $4}'; }
stop() { echo "STOPPED: $1; $(free) MB free"; exit 1; }
grep -q 'NOT LOOKED AT' $ALONE || sh $A/mbp_build.sh; grep -q 'NOT LOOKED AT' $ALONE || stop "the tool is not built"
part() { # LOOK, name, seconds
  find $A/told/$2.said -delete 2>/dev/null; LOOK=$1 SAID=$A/told/$2.said sh $L/capped.sh ${3:-900} 9500 sh $A/run.sh x $O > $A/told/$2.log 2>&1; rc=$?; grep -hE 'PEAK|CAPPED|^HELD|^RESID|^TOOK' $A/told/$2.log
  grep -vE '^(STANDS|HOLDS|step)' $A/told/$2.said; [ $rc = 0 ] || { grep -v '^$' $A/told/$2.log | head -12 | cut -c1-300; stop "$2 ended $rc"; }
  grep -q 'NOT ALONE' $A/told/$2.said && stop "another store stands open: $(lsof 2>/dev/null | grep $O/standing | awk '{print $1,$2}' | tr '\n' ' ')"; }
echo "before: store $(du -sm $O | cut -f1) MB, free $(free) MB"; du -sm $O/*
part 1 before; grep -q '^PLAN' $A/told/before.said || stop "nothing was planned"; [ "$GO" = 1 ] || { echo LOOKED; exit 0; }
grep -q 'strange: none' $A/told/before.said || stop "a frontier this reader cannot read stands"; grep -q '^HOLDS [1-9]' $A/told/before.said || stop "no frontier holds an answer"
part 0 went 1700; grep -E '^step' $A/told/went.said | tail -3; part 1 after
for f in before after; do grep -hE '^(HOLDS|MARKED)' $A/told/$f.said | sed 's/, [0-9]* ms$//' | sort > $A/told/$f.held; done
cmp $A/told/before.held $A/told/after.held && echo "THE SAME before and after: $(grep -c HOLDS $A/told/after.held) frontiers"; echo "after: store $(du -sm $O | cut -f1) MB, free $(free) MB"; echo ALONE_DONE
