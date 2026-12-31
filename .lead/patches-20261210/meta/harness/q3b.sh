sh ~/.avra/meta-lane/disk.sh || exit 75
W=$HOME/.avra/meta-lane/wt3a; cd ~/.avra/meta-lane
sh ~/.avra/leadspecs.sh $W std-build/src/tests/build_spec.av > sb.log 2>&1; tail -3 sb.log
grep -v '^avra2:' ~/.avra/lead-logs/std-build-build_spec.av.log | tail -30 | cut -c1-240
sh ~/.avra/meta-lane/disk.sh || exit 75
TREE=$W sh ~/.avra/xk/run.sh $W/build/avra2 $HOME/.avra/shared-store $PWD/a3.log 600 build; grep -v '^avra2:' a3.log | tail -15 | cut -c1-300
sh ~/.avra/meta-lane/disk.sh || exit 75
TREE=$W sh ~/.avra/xk/run.sh $W/build/avra $PWD/store $PWD/avrac.log 600 check $W/packages/std-avrac; tail -12 avrac.log | cut -c1-300
echo Q3B DONE
