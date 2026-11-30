# A settlement's reads scale with the files it reaches

A const settled at compile time, or anything else that makes a program through `made_reaching`,
walks every body its value reaches (`walked`), takes each body it met (`taken_walk`), and grows the
program lazily as the run calls a deferred fn (`made_late`). Every per-body step of that walk is
made in the asker's frame: `facts_lying` reads `body_facts`, `body_asked`/`declared_asked` read the
impl lookups (`impls_given`, `impl_given`, `lowered_trait_static`), and `reached_body` reads the
lowering query the step names. So the asker's read list grows with the BODIES it reaches.

Settling `AVRA_ASSEMBLY` reached ~3.6k bodies in ~640 files: 20,069 distinct reads (197k recorded),
past the reads cap of 3,000. `language_features()` alone settles on 16,079. Per query:
`body_facts` 3,576, `method_body_typed` 2,786, `resolved` 2,694, `impls_with` 1,974, `item_held`
1,831, `item_under` 1,818, `item_tape` 1,615, `written_typed` 1,413, then a tail. The assembly is a
`once fn` again until this lands (docs/2026_11_30_STATIC_GRAMMAR.md).

## Why one query per file does not fit

A body's step is a function of its CALL, not of its file. `BodyAsked` carries the call's generic
layouts (`under`), its framed lambdas, the program a gathering collect is read as, the impl it was
given in, its statics. A per-file query can't precompute its file's steps without guessing every
instantiation. It also can't step every body of the file without lowering bodies nobody reaches,
which the cost gate refuses.

## The design: the walk asks in waves, one step query per file per wave

1. **`walk_steps(file, calls)`**, a PARTED query in pass `lower`, one answer part per call. `calls`
   are the distinct calls into `file` that one wave of a walk met, folded to ONE value (a set by
   symbol, never a wave index or a position) and carrying nothing of their callers. For each call it
   answers the call's step:
   its `BodyAsked`, its `UnitFacts` (or why it has none), the question that lowers its body and
   that answer's hash, and the extern row it names, if any. Every per-body read the walk makes today
   is made inside this query, so it is this query's read, not the asker's.
2. **The walk goes by waves.** `walked` keeps its breadth-first order but takes the queue a wave at a
   time: wave 0 is the start calls, wave k+1 every call the bodies met in wave k name that is not
   yet seen. A wave groups its calls by file and asks `walk_steps` once per file. What the walk
   decides per call (seen, external, deferred, held as a value, missed) is unchanged; it reads the
   step from the wave's answer instead of asking per body.
3. **Taking reads a body by the hash its own step part vouched for.** The asker reads each body's
   PART of the `walk_steps` answer, a recorded part read, so the frontier holds the edge and `meets`
   meets the asker only where that body's part moved. It then reads the body itself through
   `unrecorded_begun`/`recorded_again`: the body's answer hash is in that part. This is the face law
   the engine already holds for declarations, read per part, so an edit to one body never meets a
   settlement that took only its file's other bodies.
4. **What the asker reads**: the survey and root reads it makes today, plus Σ over waves of the
   files each wave touches. The walk's depth bounds the waves. A file whose calls span several waves
   is read once per wave, so the worst case is files × waves; the shape of a deep call tree reached
   through few files keeps it near #files. Measured target: `AVRA_ASSEMBLY` under 3,000; probed
   before the build, with the wave and file counts printed.

## Warm cutoffs are no coarser

An edit to one body moves that body's per-body answers. The one `walk_steps(file, calls)` question
that asked them re-asks, reusing every other call's answer, and moves only that body's PART. The
asker reads parts, so it is met only where the part it read moved, which is exactly when today's
per-body read would have moved. The key holds no wave index and no caller, so an edit that adds or
removes a call elsewhere re-keys only the waves whose own call sets it changes. A step query's
calls are fixed by the wave that asked them, so an edit that changes a body's CALLS changes the next
wave's keys. Those are new questions, asked once, as today's per-body questions for new callees are.
Warm (cse_01F8zAGbwfE5X4Bhnysoo7f1) compares the frontier's re-asks on the edit matrix before and
after; the slice is READY only where they don't grow.

## Parked

Built and measured, then parked: what it buys back is the settled assembly's ~12 ms a process,
and against program be80fcec (whose assembly also settles), in-tree compilers, store off:

- cold `check packages/cli`: `queries_computed` 315,336 -> 317,161 (+0.58%), `query_reads`
  2,104,040 -> 2,115,996 (+0.57%), peak and wall within noise;
- cold `build packages/cli`: lower asks 120,329 -> 124,025 (+3.1%), typing asks 36,558 -> 37,960
  (+3.8%), lower self time 32.5 s -> 35.8 s, wall 94.5 s -> 99.2 s.

The rise is the step questions themselves, one per file per wave. Avra's assembly stays a `once fn`.
The lever that would shrink them, one step per file across the whole walk, is filed as a ticket.
The code stands on avra-lane-r3-parity-resolve-269b.

## As built

- `walk_steps(file, calls)` (item_program.av) steps the program walk: `walked` takes its queue a wave
  at a time (`wave_keys`), asks each wave's step query per file, and reads it WHOLE once. The asker
  took every call in it, so a part that moves meets it exactly as that part's own read would. A
  met body is read by its step's `BodyAsked` unrecorded (`taken_body`); a call whose generic unit
  the walk replaced by a lesser spelling of it reads as before.
- The const value loop walks too. `consts_read` (item_typed.av) went body by body through
  `declared_read`, `fn_body` and `methods_run`; it now asks `consts_steps(file, bodies,
  through_bodies)` per file per wave in the same order, each part one body's consts and the
  bodies it runs next.
- Measured, cold `check packages/cli --read-lists`: `const_settlement` 1,269 with the assembly
  settled (20,069 before), `consts_steps` 506 at most, `walk_steps` 150 at most.

## The churn to measure

An edit that changes one body's CALLS moves which calls fall in which wave for every file reached
below it. Those files get new `(file, calls)` keys: every per-body answer under them hits, but each
step is a new question, asked and kept. It is bounded by files × depth below the edit, and the
per-body scheme has none of it. Warm's matrix counts NEW questions beside re-asks on edit-signature
and on an edit-body that adds a call. If the churn shows, a file's step is keyed by the calls into
it over the WHOLE walk so far rather than the wave, or a later wave's step reuses an earlier one's
answers by call.

## What it costs

- No body is stepped or lowered that the walk did not reach: a step query steps only the calls it
  was asked.
- New: one `walk_steps` answer per (file, wave), each a list of steps. The asker's read list shrinks
  from per body to per (file, wave); the step answers duplicate nothing the per-body queries keep.
- The cold `check-cli` and `build-cli` rows (boxes, retains, `queries_computed`, peak) are measured
  before and after on the smallest slice that shows them. A rise beyond noise stops the slice.

## Proof

- Cold `check packages/cli --read-lists`: `const_settlement` under 3,000 with `AVRA_ASSEMBLY`
  settled again, and no new query past the cap.
- The std-avrac and cli slices; the matrix and edit cost rows with a `Cost:` cause.
- Warm's re-ask comparison.
