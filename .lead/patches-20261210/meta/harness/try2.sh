cd ~/.avra/meta-lane; L=$PWD/alone; S=$PWD/rides/stc/engine3
export LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store
find rides/stc -delete; cp -Rc rides/st rides/stc; find $L/try.said -delete 2>/dev/null
mv rides/packed rides/packed.away; du -sm $S
for look in 1 0 1; do LOOK=$look SAID=$L/try.said SPARE=600000000 COPY=5000000 sh $L/run.sh $PWD/tl $S 2>&1 | tail -20; done; cut -c1-200 $L/try.said; du -sm $S
ls $S/blobs > $S.files; GOING=0 TOOLS=0 HOLDINGS=$S sh ~/.avra/sweep/hold.sh | tail -3; cat $S.told
mv ~/.avra/meta-lane/rides/packed.away ~/.avra/meta-lane/rides/packed
