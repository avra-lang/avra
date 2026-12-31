# toolcost.sh <turn|once|alone>: the 8 tools of a cold build of the compiler, on one core each: one after another over one empty store, three at once over one, or each over an empty store of its own; what each worked out, by the engine's trace
W=$HOME/.avra/work-lane; how=$1; d=$W/obj/tools_$how; mkdir -p $d; find $d -type f -delete
export AVRA_ENGINE_TRACE=1 AVRA_IN_TOOL=1 AVRA_STD=$W/comp9/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_WORK_AHEAD_CORES=1
cat > $d/one.sh <<'F'
d=$1; t=$2; how=$3; S=$d/store; [ $how = alone ] && S=$d/store_$t; mkdir -p $S $d/$t
AVRA_MACHINE_STORE_DIR=$S AVRA_CWD=$d/$t /usr/bin/time -l $HOME/.avra/shared-builder $d/$t --time > $d/$t.log 2>&1 || echo "$t failed: $(grep -v '^Q ' $d/$t.log | head -2)"
[ $how = alone ] && find $S -type f -delete
F
list=; for t in $(cd $W/comp8/packages/avra3/.avra-cache/tool; ls -tr -d [0-9a-f]*); do c=$W/comp8/packages/avra3/.avra-cache/tool/$t; [ -n "$(find $c -maxdepth 0 -newermt '2026-12-10 22:23:30')" ] || continue
mkdir -p $d/$t/src; cp $c/avra.toml $d/$t/; cp $c/src/main.av $d/$t/src/; list="$list $t"; done
p=1; [ $how = once ] && p=3; s=$(date +%s); echo $list | tr ' ' '\n' | xargs -P $p -I T sh $d/one.sh $d T $how; echo "$how: $(($(date +%s) - s)) s"
for t in $list; do perl $W/obj/worked.pl "$(grep sites $d/$t/avra.toml)" $d/$t.log; done; perl $W/obj/worked.pl "ALL $how" $d/*.log
find $d/store* -type f -delete
