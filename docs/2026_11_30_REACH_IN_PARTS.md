# The reach in parts: `ReachedProgram` as per-bucket parts the cores write

A cold build reaches its program in one process: `program_reached` answers one
`ReachedProgram` for the whole program, and the cores stand idle while it runs.
This splits that answer into a program-wide head and one part per bucket. The
cores write the parts, and the asking process writes only the head.

## What it costs today

These are measured over a cold laid `build packages/cli` on 4 cores, with
perf and DWARF stacks on the main thread only. The tree is the `cold` stack:
heaviest-first, the bounded memory scans and the proofs wave.

- `program_reached` takes ~1.75 s, alone on the asking process, between the
  placed wave and the beside fork. Per unit (20,224 of them) it does four
  things. It asks `placed_names`, which is proved, about half the time. It
  looks up `unit_facts`, decodes `declared`, and writes the `ReachedUnit`
  (encoding is ~0.1 s).
- Then `opens` is a reduction over every unit's names. It gives the stand-ins
  and hashed targets, which join `declared`, and from those come each unit's
  `sees` and its `unit_keys`.
- What the record is read for is almost all per bucket: `keyed_objects`,
  `bucket_asked`, `bucket_weights` and each emit core's `bucket_lowered`.
  The exceptions are `refusal_shape`, which reads by file, and
  `program_code_shape`/`program_code_hashes`, which read the whole program.
- Moving the per-unit proofs into the placed wave, the same move as the proofs
  wave, was tried and is a wash. The cores' work grows from 382 to 2,082
  samples, and what is left on main is the per-unit assembly itself (~1 s),
  because the record is one value. Starting the code hashes earlier, while the
  reach runs, is a wash for the same reason: main slows under the cores'
  contention.

## The shape

- `ReachHead`, program-wide: `entry_kept`, `entry_sees`, `scheduled`,
  `externs`, `unlowered`, `wrappers`, `stand_ins`, `hashed`, `files`, the
  occupied buckets with each one's unit count and size, and the program-wide
  `declared` beyond the units' (stand-ins, hashed, wrappers, the entry's
  lifts).
- `ReachPart` for bucket `b`: its units in symbol order, each with `called`,
  `kept`, `sees`, `size` and its key words, the `declared` slice its units
  contribute, and its units' file indices into the head's `files`.
- `ShapeAt` reads the head and asks a part only when a bucket is read. An emit
  core then decodes its own part and never the whole program, which is a win
  past the reach as well.

## Who answers what

The reach has a global step in the middle, so it runs in three steps:

1. **Names, on the cores.** A wave over the occupied buckets (dealt by
   `size`, heaviest first) asks per bucket `reach_names(file, b)`. That is
   each unit's `placed_names`, its facts' `declared` and its `wrappers`, from
   the walk the build already holds. This is where today's ~1 s of per-unit
   work goes.
2. **The head, in the asking process.** It reads the parts' names (one small
   answer per bucket, ~1.7k rather than ~60k), reduces them to `opens`, the
   stand-ins and hashed targets, and writes the head and the program-wide
   `declared` digest the parts' `sees` read.
3. **The parts, on the cores.** A second wave asks `reach_part(file, b)` per
   bucket, which gives `sees` and the key words. Its only program-wide read is
   the head's `declared`. Emit's own wave can ask this, so no extra fork is
   needed: the core that keys and lowers bucket `b` makes `b`'s part first.

## The incremental side

Folding moves from the whole record to the head and parts.
`program_reached_again` refolds every unit whose tests or sees moved. Under
parts, an edit moves its own bucket's part. It moves the head only where
`opens` or the program-wide `declared` moves, and then every part reading the
head re-asks its `sees` by the head's `declared` digest. That is the same
answer the record's fold reaches today, at the granularity emit already keys
by.

## What it costs

- The saved shape moves, so `ReachedProgram`'s store records become cold once.
  The program layer writes `ReachHead` and `ReachPart`.
- There are more answers: up to 1,024 parts and 1,024 names answers, against
  one record. Each part is small, and the store already keeps ~1,700 objects
  per build.
- A part must answer the same however its waves are dealt. Each one reads only
  the walk, the head and its own units, so dealing decides who answers it and
  never what the answer is.
- `refusal_shape` groups by file and reads every part. That is no worse than
  today's whole-record read, and it runs after the parts stand.

## Expected

On the critical path, `program_reached`'s ~1.75 s becomes the head's
reduction (~0.3 s, an estimate) plus two waves over 4 cores. Step 3 hides in
emit's wave. Each emit core reads its part rather than the record.

Estimate: ~1–1.3 s off a ~28 s cold laid cli build. A body edit refolds one
part, not the record.

## Open questions

1. Should the parts be emit's buckets (`CHUNKS`, 1,024), or coarser for the
   reach alone? Emit's buckets make step 3 free and give one key per bucket.
2. Should the head carry the program-wide `declared` whole, or only its
   digest? Then each part re-reads the bodies it names from step 1's answers.
