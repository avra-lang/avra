# A child's wait never wakes while a spawned task parks on signals (avra-8sb5.257)

Each probe is a package: `./avra run probes/sched-wake/p<x>` (a 30 s `timeout` around it).

| probe | shape | at program 9ddae04c |
|---|---|---|
| pa | start `sleep 1` (inherited streams), `wait` in the entry's task | returns |
| pb | pa + a spawned task parked on `signals([.Term]).next()` | hangs |
| pc | the spawned task waits and calls `exit`; the entry's task parks on signals | returns |
| pd | pb with captured streams | hangs |

Found building `avra dev`'s hand-off (lane/gate-speed/dev-cut-2), which takes pc's shape.
