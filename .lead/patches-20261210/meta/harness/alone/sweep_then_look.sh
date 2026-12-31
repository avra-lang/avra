# the tools' frontiers let go of by hand taken back where their tree stands; the files no frontier reaches let go of, once;
# then what a compaction would leave
L=$HOME/.avra/meta-lane/alone; export AVRA_LIGHT_HELD=1 TRIES=40 TOOLS=back ALONE=$L/alone.now
grep -q 'taken back, whose tree' $L/prog/build/alone || { echo "STOPPED: the tool is not built"; exit 1; }
cp $L/prog/build/alone $L/alone.next; mv $L/alone.next $ALONE
sh $L/files.sh | grep -v '^FRONTIER.*/.avra-cache/tool/'; echo "SWEEP ended"
TOOLS=0 ONLY_LOOK=1 sh $L/mac.sh | grep -v '^FRONTIER'; echo "LOOK ended"
