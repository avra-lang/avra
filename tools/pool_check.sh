#!/bin/sh
# THE MEMORY POOL, held to what it promises, with real processes: a run needing more than the whole
# pool refuses in its own words; a run inside it finishes; a run that finds the pool held waits for
# it and then finishes; a run past its peak holds only what it still uses, for the child it waits on
# and for any other run; a run whose compile ended holds none of it; a compile's peak holds the
# tools it waited for, sampled as they ran; a hold keeps its megabytes for the command it runs; a
# compile's peak is said as a demand row, and a demand row is the floor it is admitted at. Each case gets a pool of its
# own, so no real run's slots are touched.
. "$(dirname "$0")/lib/scratch.sh"
set -u
cd "$(dirname "$0")/.."
# every case stands in a pool of its own, outside any grant this run was started inside
unset AVRA_COMPILE_SLOT
probe_dir=tools/pool
scratch_dir pools
./avra build "$PWD/$probe_dir" >/dev/null 2>"$pools/build.log" || { cat "$pools/build.log"; echo "pool: the probe does not build"; exit 1; }
probe=$probe_dir/src/main
failed=0
said() { echo "pool: $1"; }

mkdir "$pools/over"
out=$(AVRA_MEM_POOL_DIR="$pools/over" AVRA_MEM_POOL_MB=512 POOL_MB=1500 "$probe" 2>&1)
case "$out" in *"needs more than the machine's whole memory pool"*) said "a run over the whole pool refuses";; *) said "FAIL: a run over the whole pool did not refuse: $out"; failed=1;; esac

mkdir "$pools/inside"
out=$(AVRA_MEM_POOL_DIR="$pools/inside" AVRA_MEM_POOL_MB=2048 POOL_MB=300 "$probe" 2>&1)
case "$out" in *"done 300 MiB"*) said "a run inside the pool finishes";; *) said "FAIL: a run inside the pool: $out"; failed=1;; esac

# A run holds a slot for each 256 MiB it uses past its first 256, rounding at half a slot, and the
# probe holds exactly its POOL_MB MiB in one buffer: in a pool of four slots a 700 MiB run holds three,
# so a 400 MiB run, needing two, waits for it.
mkdir "$pools/shared"
AVRA_MEM_POOL_DIR="$pools/shared" AVRA_MEM_POOL_MB=1024 POOL_MB=700 HOLD_MS=3000 "$probe" >"$pools/first.out" 2>&1 &
first=$!
sleep 1
second=$(AVRA_MEM_POOL_DIR="$pools/shared" AVRA_MEM_POOL_MB=1024 POOL_MB=400 "$probe" 2>&1)
held=0; kill -0 "$first" 2>/dev/null && held=1
wait "$first"
case "$held:$second" in 0:*"done 400 MiB"*) said "a run finding the pool held waits, then finishes";; *) said "FAIL: a run finding the pool held finished beside its holder (holder alive: $held): $second"; failed=1;; esac
grep -q "done 700 MiB" "$pools/first.out" || { said "FAIL: the run holding the pool: $(cat "$pools/first.out")"; failed=1; }

# A run past its peak holds what it uses: a 700 MiB buffer made and dropped, in a pool of four slots.
# At its peak it holds three, so a child needing three finds one free and is refused at its wait,
# unless the dropped list's slots went back.
mkdir "$pools/peak"
out=$(AVRA_MEM_POOL_DIR="$pools/peak" AVRA_MEM_POOL_MB=1024 AVRA_MEM_POOL_WAIT_MS=2000 PEAK_MB=700 CHILD_MB=700 POOL_MB=1 POOL_SELF="$PWD/$probe" "$probe" 2>&1)
case "$out" in *"child 0: allocated 700 MiB"*"done 700 MiB"*) said "a run past its peak lets the child it waits on take its slots";; *) said "FAIL: a run past its peak kept its slots from its child: $out"; failed=1;; esac

# The same peak, then idle: another run needing three slots finishes while it still lives.
mkdir "$pools/idle"
AVRA_MEM_POOL_DIR="$pools/idle" AVRA_MEM_POOL_MB=1024 PEAK_MB=700 POOL_MB=1 HOLD_MS=6000 "$probe" >"$pools/idle.out" 2>&1 &
idle=$!
n=0
until grep -q "allocated" "$pools/idle.out" || [ "$n" -ge 50 ]; do sleep 0.1; n=$((n + 1)); done
other=$(AVRA_MEM_POOL_DIR="$pools/idle" AVRA_MEM_POOL_MB=1024 AVRA_MEM_POOL_WAIT_MS=2000 POOL_MB=700 "$probe" 2>&1)
alive=0; kill -0 "$idle" 2>/dev/null && alive=1
wait "$idle"
case "$alive:$other" in 1:*"done 700 MiB"*) said "an idle run past its peak lets another run take its slots";; *) said "FAIL: an idle run past its peak kept its slots (idle alive: $alive): $other"; failed=1;; esac
grep -q "done 1 MiB" "$pools/idle.out" || { said "FAIL: the idle run: $(cat "$pools/idle.out")"; failed=1; }

# A compile's scope ended, then idle: admitted at half the pool for its compile, the run holds none
# of it once the compile ends, so another run needing three slots finishes while it still lives.
mkdir "$pools/scoped"
AVRA_MEM_POOL_DIR="$pools/scoped" AVRA_MEM_POOL_MB=1024 ADMITTED=probe POOL_MB=1 HOLD_MS=6000 "$probe" >"$pools/scoped.out" 2>&1 &
scoped=$!
n=0
until grep -q "allocated" "$pools/scoped.out" || [ "$n" -ge 50 ]; do sleep 0.1; n=$((n + 1)); done
other=$(AVRA_MEM_POOL_DIR="$pools/scoped" AVRA_MEM_POOL_MB=1024 AVRA_MEM_POOL_WAIT_MS=2000 POOL_MB=700 "$probe" 2>&1)
alive=0; kill -0 "$scoped" 2>/dev/null && alive=1
wait "$scoped"
case "$alive:$other" in 1:*"done 700 MiB"*) said "a run whose compile ended lets another run take its slots";; *) said "FAIL: a run whose compile ended kept its slots (alive: $alive): $other"; failed=1;; esac
grep -q "admitted" "$pools/scoped.out" || { said "FAIL: the scoped run: $(cat "$pools/scoped.out")"; failed=1; }

# A compile's peak counts the tools it waits for in the pool's unit: a child writing 200 MiB, run
# inside the compile's scope, is sampled while it runs, and the peak kept for the compile holds it.
mkdir "$pools/tools"
out=$(AVRA_MEM_POOL_DIR="$pools/tools" AVRA_MEM_POOL_MB=4096 ADMITTED=probe CHILD_MB=200 FILLED=1 HOLD_MS=300 POOL_MB=1 POOL_SELF="$PWD/$probe" "$probe" 2>&1)
kept=$(cut -d" " -f1 "$pools/tools/peaks/"* 2>/dev/null | head -1)
case "$out" in *"child 0:"*) if [ "${kept:-0}" -ge 209715200 ]; then said "a compile's peak holds the tool tree it waited for: $((kept / 1048576)) MiB"; else said "FAIL: a compile's peak missed the tool it waited for: ${kept:-none} bytes"; failed=1; fi;; *) said "FAIL: the tool run: $out"; failed=1;; esac

# A hold takes its megabytes for the command it runs: in a pool of four slots a hold of 700 MiB takes
# three, the command inside the grant runs asking the pool nothing, and a run needing three slots
# waits for the hold to end.
mkdir "$pools/hold"
AVRA_MEM_POOL_DIR="$pools/hold" AVRA_MEM_POOL_MB=1024 POOL_MB=1 HOLD_MS=3000 ./avra pool --hold 700 --cores 2 -- "$PWD/$probe" >"$pools/hold.out" 2>&1 &
holder=$!
n=0
until grep -q "allocated" "$pools/hold.out" || [ "$n" -ge 50 ]; do sleep 0.1; n=$((n + 1)); done
other=$(AVRA_MEM_POOL_DIR="$pools/hold" AVRA_MEM_POOL_MB=1024 POOL_MB=700 "$probe" 2>&1)
alive=0; kill -0 "$holder" 2>/dev/null && alive=1
wait "$holder"
case "$alive:$other" in 0:*"done 700 MiB"*) said "a run finding the pool held by a hold waits for it to end";; *) said "FAIL: a run finished beside a hold of its slots (hold alive: $alive): $other"; failed=1;; esac
grep -q "slot held:2" "$pools/hold.out" && grep -q "done 1 MiB" "$pools/hold.out" || { said "FAIL: the command under the hold: $(cat "$pools/hold.out")"; failed=1; }

# A compile keyed in a package leaves its peak as a demand row: `avra pool --peaks` says
# `run <word> <package> <cores> <MB>` for the check that ran.
mkdir "$pools/peaks"
AVRA_MEM_POOL_DIR="$pools/peaks" AVRA_MEM_POOL_MB=4096 ./avra check "$PWD/$probe_dir" >/dev/null 2>&1
rows=$(AVRA_MEM_POOL_DIR="$pools/peaks" AVRA_MEM_POOL_MB=4096 ./avra pool --peaks 2>&1)
case "$rows" in "run check pool-probe "[0-9]*" "[0-9]*) said "a compile's peak is said as its demand row: $rows";; *) said "FAIL: the peaks said: $rows"; failed=1;; esac

# A DEMAND ROW IS THE FLOOR a compile is admitted at, ahead of what this machine measured: a
# compiler standing beside `tools/gate/demand` runs a check beside a run holding three of four
# slots when its row says 100 MB, and waits for that run to end when its row says 600.
mkdir -p "$pools/tree/build" "$pools/tree/tools/gate"
cp build/avra "$pools/tree/build/avra"
ln -s "$PWD/packages" "$pools/tree/packages"
for demand in 100 600; do
    mkdir "$pools/demand-$demand"
    echo "run check pool-probe 1 $demand" > "$pools/tree/tools/gate/demand"
    AVRA_MEM_POOL_DIR="$pools/demand-$demand" AVRA_MEM_POOL_MB=1024 POOL_MB=700 HOLD_MS=5000 "$probe" >"$pools/demand-$demand.out" 2>&1 &
    holder=$!
    n=0
    until grep -q "allocated" "$pools/demand-$demand.out" || [ "$n" -ge 50 ]; do sleep 0.1; n=$((n + 1)); done
    AVRA_MEM_POOL_DIR="$pools/demand-$demand" AVRA_MEM_POOL_MB=1024 "$pools/tree/build/avra" check "$PWD/$probe_dir" >/dev/null 2>&1
    alive=0; kill -0 "$holder" 2>/dev/null && alive=1
    wait "$holder"
    eval "beside_$demand=$alive"
done
case "$beside_100:$beside_600" in 1:0) said "a demand row is the floor a compile is admitted at";; *) said "FAIL: a demand row did not set the floor (beside the holder at 100 MB: $beside_100, at 600 MB: $beside_600)"; failed=1;; esac

[ "$failed" = 0 ] && said "10 cases held" && exit 0
exit 1
