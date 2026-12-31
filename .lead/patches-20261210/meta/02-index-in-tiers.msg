std-engine: the store's index in tiers, so an open reads only what is new

An open of a store of 2,621 segments took 100-122 ms and held 221 MB: every sealed segment's slots were read again, what
was scanned merged only once it was a quarter of the index, and each segment was opened, locked and mapped.

The index is now tiers: immutable tables, each taking in those not over twice its size, so there are few and a record is
written again seldom. A segment a tier covers whole, whose writer is gone, is not opened until something in it is read.
A tier counts for a segment only where it begins within what the others cover, so a race between two writers costs a
record read twice. A name's time lies in its slot, and the newest naming wins whatever order segments are read in: the
open before this answered 50 stale names over that store.

Over a clone of that store: 1.5 ms over one tier, 1.8-3.1 ms over three; 2.5-2.7 MB. Of 3,728,964 hashes none is lost,
none holds other octets, and no name is older.
The first open of a store with no tiers reads it all once: up to 344 MB, 19 s where its files are not in memory. One
process reads it and those that open at once wait for its tiers.

A sweep's hold puts files aside by name and lets them go after it, and looks only at the segments still written. Its
longest hold was 3 to 21 ms over five runs, and 71 ms in the race below: a single rename may wait on a busy disk.

PROVEN: std-engine's specs, 199 passed, 0 failed (store 43, compaction 21, the rest 135). Five processes opening, writing, naming and
closing over one store: about 1.2 million records written, a sample read back each round, 0 lost, 0 stale names. Two builders beside a sweeper for 20 s, 1,807
rounds, 257 MB in all: no blob lost, missing or holding other octets.
Two program tests fail with it and without it, alike, by defects of the compiler that builds them: frontier (through_at:
LLVM verification) and forked_reads (a static read names no data).
The hold's tail goes away with generations.

In that race 672 of the 1,807 second runs worked their question again though nothing was lost. The store before this does it
too, 36 of 236 rounds: two processes that work one question out at once drop each other's trace (engine.av). 02b mends it.
