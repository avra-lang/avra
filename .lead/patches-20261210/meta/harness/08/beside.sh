# builds of two programs beside compactions, over a store of its own: each build's program runs, and nothing is lost
L=$HOME/.avra/meta-lane; W=$L/t8; B=$L/rides/w3.bin; O=$L/rides/st3
mkdir -p $O; find $O -mindepth 1 -delete; export AVRA_MACHINE_STORE_DIR=$O AVRA_WORK_AHEAD_CORES=1 AVRA_STD=$W/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1
for p in packed small; do mkdir -p $L/rides/b3; cp -Rc $L/rides/$p $L/rides/b3/; done
built() { (cd $L/rides/b3/$1 && timeout 180 $B $PWD) > $L/rides/b3/$1.log 2>&1 || { echo "BUILD $1 FAILED"; grep -v '^$' $L/rides/b3/$1.log | head -5 | cut -c1-200; }; timeout 10 "$(find $L/rides/b3/$1/build -type f -perm +111 | head -1)" > $L/rides/b3/$1.out 2>&1; echo "$1 rc $? $(cksum < $L/rides/b3/$1.out)"; }
built packed; built small
for n in 1 2 3 4; do
  (timeout 170 $B --collect 2>&1 | tail -2) & j=$!
  for p in packed small; do f=$(find $L/rides/b3/$p -name '*.av' -not -path '*/build/*' -not -path '*/.avra*' | head -1); echo "// $n" >> $f; built $p; done
  wait $j
done
timeout 170 $B --collect; timeout 60 $B --verify 2>&1 | tail -1; built packed; du -sm $O | cut -f1
