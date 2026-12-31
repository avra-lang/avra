std-engine: two processes that work one question out at once each find their own trace again

A question's list of traces was read before its body ran and named after, outside any turn: of two processes that worked
one question out together, the later dropped the trace the other had kept, and the next run worked it out again.

The list is read and named in one turn now, once the body ran. A turn holds its lock's file open and takes in what others
wrote only where the directory of segments changed or a segment still written grew.

PROVEN: the new case of engine_spec fails without the change and passes with it; std-engine's specs, 198 passed, 0 failed, and
lease_forked. Two builders over one store for 5 s: 201 of 968 rounds worked again without it, none of 1,105 with it.
One program alone: 493, 562 and 624 rounds in 4 s without it, 550, 561 and 580 with it.
