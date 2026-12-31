sh ~/.avra/meta-lane/disk.sh || exit 75
sh ~/.avra/meta-lane/q6.sh > ~/.avra/meta-lane/q6.log 2>&1
cd ~/.avra/meta-lane; find ~/.avra/meta-lane/store -mindepth 1 -delete
sh ~/.avra/meta-lane/q7.sh > ~/.avra/meta-lane/q7.log 2>&1
cd ~/.avra/meta-lane; sh specs3a.sh std-c std-build > specs3a.log 2>&1
