# the rework recorder: the compiler holding it, the program it must judge, then the compiler counted and its slowdown on small
# over a store of its own, emptied first: a shared one can hand back another checkout's C, or the runtime's before an edit (.330, .331)
export TREE=$HOME/.avra/work-lane/comp CORES=3; H=$HOME/.avra; W=$H/warm-lane; L=$H/work-lane; E=$L/count-store
mkdir -p $E; find $E -type f -delete; trap 'find $E -type f -delete' EXIT
made() { l=$H/warm-logs/$2.log; n=$2; c=$1; o=$3; shift 3; sh $H/xk/run.sh $c $E $l 1500 $TREE/packages/avra3 "$@" --time; tail -1 $l; tail -1 $l | grep -q "^RC 0" || { echo "STOPS at $n"; grep -v "^Q " $l | head -60 | cut -c1-300; exit 1; }; cp $TREE/packages/avra3/build/$o $W/$n.next && mv $W/$n.next $W/$n.bin; echo "$n holds $(nm $W/$n.bin | grep -c '[Tt] _avra_rework_') of the recorder's symbols, $(wc -c < $W/$n.bin) octets"; }
made $H/shared-builder r1 avra3
[ "$(nm $W/r1.bin | grep -c '_avra_rework_')" = 0 ] || { echo "WRONG: a plain build holds the recorder"; exit 1; }
sh $L/rework/run.sh $W/r1.bin $H/shared-builder r1 || { echo "STOPS at rework/run"; exit 1; }
made $W/r1.bin r1c avra3.counted --counted
k=$(nm $W/r1c.bin | grep -c '[Tt] _avra_rework_'); [ "$k" -ge 11 ] || { echo "STOPS: the counted compiler holds $k of 11"; exit 1; }
sh $L/rework/small.sh $W/r1.bin $W/r1c.bin || { echo "STOPS at rework/small"; exit 1; }
