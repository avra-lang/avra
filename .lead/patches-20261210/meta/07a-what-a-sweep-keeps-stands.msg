std-engine: what a compaction was told to keep can no longer be lost, hidden or half written

- A hash two segments hold has a slot for each in every table, and a lookup passes over the one in a segment that is to
  go. One slot a hash survived a merge, often the doomed one's, so the record vanished with its first copy and the next
  compaction deleted the second: 3 of 6 runs of the spec's case before, none after; the red team's 12 of 12 hold.
- A record a sweep is told to keep and cannot read ends it with nothing let go, saying which, unless another build wrote
  meanwhile: then that is taken in and all is marked again.
- A blob that cannot be read is placed nowhere. After an empty blob it was placed as an empty file, and called right.
- A segment is made under a staged name, locked, then renamed, so no open takes a living writer for a dead one.
- A store keeps no descriptor of a segment another writes, and an empty segment whose maker is gone is settled.
- A big blob half written is staged under its writer's number, so the next sweep takes it.
- A set input's question is kept as any asked question is: what read it names it.
- The walk over records, the staging of a segment and the writing of a blob's file are each said once.

Six cases in store_spec, each seen failing over the C before. The staged name's race has no case: it needs a process held
between two system calls, which the red team's t_known R1 does (1000 of 1000 found, the name right).
