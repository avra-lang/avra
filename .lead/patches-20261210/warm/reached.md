# `reached` and what else wakes for one private fn (WARM, 12-11)

State: `asks` LANDED (52e52a4cc8). The design of `file_edges` is below, to be read; four of its numbers wait on `8ac-chb9-probe.sh`.

## What one private fn works again (a store of one build, `~/.avra/warm-logs/sig2-moved.txt`)
11,320 answers worked, 11,223 to the same value. By time: `reached` 3.2 s (moved), `asks` 1.7 s, `unit_object` 0.8 s,
`AvraToolCall.code` 0.6 s (META 23), `file_types` 0.3 s. Then no step names 2.2 s; keeping takes 1.2 s.

## Prior
`prior.sh reached frontier reach`, `reachability`, `incremental graph walk`: none. By hand:
- prior/e-lead1.md:41, PROGRAM_DESIGN.md:1298: the reach folded forward over its own last answer, the whole computation as
  oracle, a switch off and a mode running both. Built in the old compiler. It is step 3 below, and comes last.
- g-branch4:49, docs/2026_11_30_REACH_IN_PARTS.md (438e2a3882): the reach split in a head and parts by bucket, for cold. Its
  refusal stands: per-unit proofs sent to the cores gain nothing. Never written.
- work/11 (landed): the walk is judged for an endless call a few times, not at every piece.

## `asks`
One private fn added to the compiler, by turns, META 24 beneath both: 11.0, 7.7, 8.4 s before and 7.3, 5.2, 6.0 s with it
(`reach-was-*.log`, `reach-now-*.log`). The question itself took 1.4-2.1 s of it and is worked not once now.
Each annotated item placed its whole file against every home of the package. `written_placed(file)` is one answer a file now,
by the names it writes, and `written_type(name)` one answer a name: a name come or gone beside it stops there.

## `reached`
It holds every definition asked, by instance, and every unit linked. Its value rightly moves. `@reaches` does not fit the set
itself: it answers yes or no from a definition down, and this is the set from the entry down.

### What the walk crosses, and no code before the second table is whole
| | count |
|---|---|
| pieces, asks, instances | 6,328, 26,529, 7,670 |
| units, calls between them, files | 16,055, 38,549, 201 |

### What each part takes, everything held
| | time | ns each |
|---|---|---|
| each ask resolved again to its definition | 83 ms | 3,140 |
| each piece's question made | 25 ms | 3,960 |
| each piece's answer asked again, held: its hash, its octets (8.7 MB) | 26 ms, 45 ms | 4,160, 7,050 |
| the same the first time, in the walk: `piece_calls`, one of them worked anew | 1.0-1.4 s | 157,000-223,000 |
| `linked`, the walk over units as it is | 21-24 ms | 590 a call |
| its octets decoded | | |
| edges by file decoded | | |
| the whole walk over ready edges, dense numbers | | |

So the walk is not what is dear: every ask resolved, every answer asked and the units linked are under 0.2 s together. The first read
of each piece is nearly all of it, some 40 times what a second one costs. The probe now running splits it: settled, octets, decoded.

## THE DESIGN: a file's edges are one row (step 1; no code yet)

**`file_edges(file, part, instances)` takes the place of `piece_calls`.** One question for one; nothing beside it.

### What a row holds
Columns of words, read where the store laid them and never decoded into records:
| column | what |
|---|---|
| units | each unit's id (16 octets), whether it is refused, and where its definition begins |
| calls | a callee each: a place in this row, or a place in `out` |
| out | each name asked outside the row, once: the row it stands in and its id there, resolved already |
| wanted, grows | the instances its definitions want, and the calls an instance makes of a generic (few; records, as now) |
| hosted | the fns left to the host |

Numbers are the row's own, so no number in it moves for an edit elsewhere. The walk makes the program's numbers as it goes.

### Which rows
- **Plain definitions:** a file in parts of at most 64 definitions, a definition in the part its name's hash says. A part and not the
  whole file because `lowers.av` alone declares some 800: one new call there would read all of them again.
- **Instances** (some 1,150 of the 6,328 by the built compiler's symbols): the same row, keyed by the generics' file and the sorted
  list of instances asked of it. Plain rows are closed over first, then each round of instances asks one row a file.
- About 280 rows in all, for 6,328 reads. By estimate, until the probe counts them.

### Who writes it
The row's own body, from the `piece` of each definition it names. A piece carries its edges as a field of its own, written as it is lowered,
and the row reads that field in place (`Saved`), never the code beside it. Today `piece_calls` decodes the whole piece to drop the code.
`unit_place`, the other reader of `piece_calls`, reads the same field of the one piece.

### What moves it
| edit | works again | stops at |
|---|---|---|
| a body, its calls as they were | its piece, its row (64 fields read in place) | the row: same octets, so `reached` stands |
| a body that calls something new | its piece, its row, the walk | `reached_in` of every file whose units stayed |
| a private fn added and called | the same; its part may be another row, so two | the same |
| an instance nobody asked before | one instance row, under its new list | the same |
| a fn elsewhere takes or leaves a name | each row that asks that name, where its answer moved | the same |

### What the walk costs
It stays whole: each row read, each `out` turned into a program number once, then arrays.
| | by what | estimate |
|---|---|---|
| 280 rows read and mapped | 7 us an answer held, measured; 160-220 us if a first read stays as dear as a piece's | 2-3 ms, 45-60 at worst |
| `out` names made numbers | at most 26,529, a map read each | 3-5 ms |
| 38,549 calls walked, 16,055 units | arrays; `linked` does it by hash in 21-24 ms now | 1-4 ms |
| its own answer written | as today | not measured apart |
The 83 ms of resolving asks moves into the rows, and is paid only for a row that moved. So 10-15 ms for what is 1.1-1.5 s, 70 at worst; step 3
(the fold over the last answer) is wanted only at the worst. Estimates until the probe's last three rows and one built walk say so.

### What could refuse it, and what I look at first
1. **The first read may not be decoding.** If the probe says the 160-220 us is the engine settling a question, 280 rows still settle 280
   questions, so the count of reads is what saves; if it is decoding, the columns are. Either way the row wins, for another reason.
2. **A plain row names definitions nothing reaches**, so a cold build would lower them. The probe counts them. Where they are more than a
   few in a hundred, a plain row is keyed as an instance row is: by the names asked of it.
3. **Resolving inside the row reads `declaring` there.** A name with no home is answered by the program's own package and parts, so
   the row is asked for those two as well; every row of one program shares them.
4. **The piece grows by its edges** while `piece_calls` goes: the store should shrink by its 8.7 MB less what the columns take.

### Prior
`prior.sh` on edges by file, reached file, call graph columns, adjacency, per file answer, early cutoff: none. Found by hand and kept to:
- "Reads of a whole list of names made most of the graph" (prior/g-branch1): a row is read by one walk, not by each definition.
- "Emit by buckets, 32 of them, 9.7 -> 1.9 s" (prior/d-archive2) and "do not return to buckets" for OBJECTS (prior/e-lead2, 9.7 GB): parts
  here hold edges alone, some 30 KB each, and no object.
- REACH_IN_PARTS (438e2a3882) cut the reach's ANSWER by bucket for a cold build. This cuts what the walk READS.

### Order
1. The edges a field of the piece, `file_edges` over it, the walk over rows; `piece_calls` deleted. Oracle: today's walk, kept in a spec
   alone, over random programs edited at random, the two answers octet for octet.
2. `reached_in` (175 worked again, all the same) reads its file's part of an answer laid by file.
3. Not planned: the fold over the last answer.
