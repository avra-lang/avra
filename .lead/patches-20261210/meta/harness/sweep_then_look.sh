# the files no frontier reaches let go of, once, then what a compaction would leave; by the tool as its sources stand now
L=$HOME/.avra/meta-lane/alone; export AVRA_LIGHT_HELD=1 TRIES=40 TOOLS=0 ALONE=$L/alone.now
sh $L/build.sh; grep -q 'NOT LOOKED AT' $L/prog/build/alone || { echo "STOPPED: the tool is not built"; exit 1; }
cp $L/prog/build/alone $L/alone.next; mv $L/alone.next $ALONE
sh $L/files.sh | grep -v '^FRONTIER.*/.avra-cache/tool/'; echo "SWEEP ended"
ONLY_LOOK=1 sh $L/mac.sh | grep -v '^FRONTIER'; echo "LOOK ended"
