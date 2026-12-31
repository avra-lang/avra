sh ~/.avra/meta-lane/disk.sh || exit 75
cd ~/.avra/meta-lane/race01; mkdir -p s
echo "== 01 alone 1s"; find s -mindepth 1 -delete; timeout 20 ./program build s a 1; du -sm s
echo "== 01 two 1s"; find s -mindepth 1 -delete; timeout 20 ./program build s a 1 & timeout 20 ./program build s b 1; wait; du -sm s
echo "== 01 two and a sweeper 1s"; find s -mindepth 1 -delete; timeout 20 ./program build s a 1 & timeout 20 ./program build s b 1 & timeout 20 ./program sweep s 1; wait
find s -mindepth 1 -delete; echo Q5B DONE
