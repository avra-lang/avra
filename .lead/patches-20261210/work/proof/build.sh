#!/bin/sh
# build.sh <compiler> <name>: $TREE built by <compiler> over the shared store, its time by step in the log, the product to <name>.bin
H=$HOME/.avra; W=$H/warm-lane; l=$H/warm-logs/$2.1.log
find $TREE/packages/avra3/build -name avra3 -type f -delete 2>/dev/null
sh $H/xk/run.sh "$1" ${STORE:?} $l 1500 ${TREE:?}/packages/avra3 --time
tail -1 $l; tail -1 $l | grep -q '^RC 0' || { echo "not built"; grep -v '^Q ' $l | head -40 | cut -c1-240; exit 1; }
[ -s $TREE/packages/avra3/build/avra3 ] || { echo "WRONG: no product"; exit 1; }
cp $TREE/packages/avra3/build/avra3 $W/$2.next && mv $W/$2.next $W/$2.bin; echo "built $2 $(shasum $W/$2.bin | cut -c1-12)"; grep -v '^Q ' $l | tail -30 | cut -c1-160
