222. **A stack run out is said on Linux by code nobody has run there (12-11, WORK, patch 15).** `runtime/avra_stack.c` asks `pthread_getattr_np` where
   the main stack ends, and takes the megabyte below it for its guard. Run: `runtime/tests/fiber_adversarial_test.c`, the cases `main_recurses`,
   `main_recurses_alone` and `faults_alone`; and what a start costs, since that call reads `/proc/self/maps`. FIRES: avra3's first build on Linux.
