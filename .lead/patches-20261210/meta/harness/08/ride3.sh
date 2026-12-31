export AVRA_HEAVY_HELD=1
# an avra3 with 08, then its compaction run beside builds of two small programs, over a store of its own
L=$HOME/.avra/meta-lane; W=$L/t8; N=$L/rides/w1.bin; O=$L/rides/st3
sh $L/disk.sh || exit 75
TREE=$W CORES=1 sh $HOME/.avra/xk/run.sh $N $HOME/.avra/shared-store $L/rides/w3.self.log 1200 $W/packages/avra3 --time; tail -1 $L/rides/w3.self.log
grep -q '^RC 0' $L/rides/w3.self.log || { grep -v '^$' $L/rides/w3.self.log | head -20 | cut -c1-300; echo STOPPED; exit 1; }
B=$L/rides/w3.bin; cp -c "$(find $W/packages/avra3/build -type f -perm +111 -size +20M | head -1)" $B.n && mv $B.n $B
sh $L/beside.sh; echo RIDE3 DONE
