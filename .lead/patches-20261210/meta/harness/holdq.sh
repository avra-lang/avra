sh ~/.avra/meta-lane/disk.sh || exit 75
sh ~/.avra/xk/capped.sh 600 6000 sh ~/.avra/meta-lane/hold.sh > ~/.avra/meta-lane/hold.log 2>&1; echo "HELD rc $?"
