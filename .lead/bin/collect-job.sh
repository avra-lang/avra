# DISK 3000
# avra-j5o6 META: the shared store collected because it passed its bound; queued by xk/front.sh, never by a build.
# The collector is meta-lane/trunk.bin, proved on a copy (q601) and on the store (q602). Undone by meta-lane/uncollect.sh;
# any failure after the store stood beside itself puts it back here. A small build by the shared builder after it is
# the proof that what it kept still builds; its words end COLLECTED, NOT COLLECTED, or PUT BACK.
H=$HOME/.avra; L=$H/meta-lane; S=$H/shared-store; B=$L/trunk.bin; W=$L/real-work
export AVRA_MACHINE_STORE_DIR=$S AVRA_STD=$HOME/projects/tristanMatthias/avra/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 AVRA_WORK_AHEAD_CORES=2
now() { date +%H:%M:%S; }; room() { df -Pm $HOME | awk 'NR==2{print $4}'; }
restart_hold() { pgrep -qf "avra/hold-jobs.pl" || perl -MPOSIX -e 'exit if fork; POSIX::setsid(); exec @ARGV' perl "$H/hold-jobs.pl" >> "$H/hold-jobs.log" 2>&1 < /dev/null; }
# collectors.ok: the collectors proved over a store holding chained frontiers (30a84ccb2297 and those proved after it), one sha a line
k=$(shasum $B | cut -c1-12); [ "$k" = "$(cat $L/trunk.sha 2>/dev/null)" ] && grep -qx "$k" $L/collectors.ok || { echo "$(now) NOT COLLECTED: trunk.bin ($k) is not a collector proved over chained frontiers (meta-lane/trunk.sha, collectors.ok)"; exit 1; }
[ -e $S/engine3.before ] && { echo "$(now) NOT COLLECTED: what undoes an earlier collection stands"; exit 1; }
[ -e $W ] && find $W -delete; mkdir -p $W/small
cp -Rc $H/small/. $W/small; find $W/small -name .avra-cache -prune -exec find {} -delete \; 2>/dev/null
small() { sh $H/xk/capped.sh 300 5000 $H/shared-builder $W/small --time > $W/out 2>&1 && echo "$(now) $1: $(grep 'the whole' $W/out | tail -1)"; }
small "small, first" || { restart_hold; echo "NOT COLLECTED: small does not build"; exit 1; }
was=$(du -sm $S/engine3 | cut -f1); segs=$(ls $S/engine3/segments | wc -l | tr -d ' ')
lockf -k -t 1800 $H/light.lock env AVRA_MACHINE_STORE_DIR=$S sh $L/collect_part.sh; r=$?; restart_hold
[ $r = 3 ] && { echo "$(now) NOT COLLECTED: it stood back, nothing touched"; exit 1; }
[ $r = 2 ] && { sh $L/uncollect.sh; echo "$(now) PUT BACK: not collected or a kept build lost something"; exit 1; }
small "small, collected" || { sh $L/uncollect.sh; echo "$(now) PUT BACK: small does not build after"; exit 1; }
find $S/engine3.before -delete
echo "$(now) COLLECTED: $was MB / $segs segments -> $(du -sm $S/engine3 | cut -f1) MB / $(ls $S/engine3/segments | wc -l | tr -d ' ') segments; $(cat $W/took) s; $(awk '/peak memory/{print int($1/1048576)" MB peak"}' $W/col.time); $(room) MB of room"
