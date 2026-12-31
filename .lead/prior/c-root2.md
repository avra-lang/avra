# c-root2: FEEDBACK.md, README.md, ROADMAP-ARCHIVE.md, ROADMAP-STANDARDS.md

Read 12-11 against pipeline-rebuild at ccef034ee4. Nothing was built or run. FB = FEEDBACK.md, AR = ROADMAP-ARCHIVE.md,
ST = ROADMAP-STANDARDS.md. Every number is the OLD compiler's (std-avrac) unless said. "avra3 today" was read from source; where
only the grammar was read (std-avra/src/avra.av) it says "grammar". Rows of SPEED_PRIOR_ART.md are not repeated.

## First

| # | What | Where | avra3 today | Do |
|---|---|---|---|---|
| 1 | Looking a held answer up one at a time was the cost, not the work: 4,625 reads of 43 us were 201 of 230 ms. Not walking the held at all made it 230 -> 2 ms (09-19) | FB:13757, 13808 | REDONE: a tool-body edit looks at 108,673 answers for about 70 worked (.lead/README.md, PAR) | PAR and META: aim at "a held answer is never visited", not at cheaper visits. Guard used then: skip only where something IS held, or a cold build emits dead code |
| 2 | A question about the whole program asked once a file: 276 scans, emit 7.6 -> 1.8 s; cold 34.6 -> 23.4 s with clang at width 4 (09-19) | FB:14188-14214 | REDONE: WORK finds the same shape (`reached` x4.2 at double size, `parks` one a definition; patches-20261210/wisp/NEXT.txt) | WORK: take the method. Sampled leaves name malloc and counts; only the call tree names who asked. Look for repeated whole-program questions first |
| 3 | A held build's objects must be the same bytes as a fresh build's. Diagnostics compared equal while the held compiler trapped (09-16..18) | FB:13243, 13621 | PART: `prove` plans "a warm build is a fresh one" (docs/2026_12_10_WISP2.md:19, :43) | WISP: the row compares OBJECTS and kept answers, never only messages or output |
| 4 | A key is a pure function of the value it names. A source digest put in the object key broke the build in 3 tries and once with no cache at all (09-19) | FB:13890-13945 | REDONE: keys are being changed now (link/08-11, check/04, defect .305) | LINK and CHECK: change every place that derives the key in one patch, and prove held = fresh (row 3) before any warm number is believed |
| 5 | Test runner decided by the owner's request, 09-03: longest first by its last time, a memory limit and a time budget a test, results kept, only affected run | FB:6048-6129 | PART: draft test/03 keeps results by the image's hash and runs in parallel. It queues in path order, and its only limit is 120 s of silence. No memory limit found in the draft or std-test/src | TEST: add longest first (times are already told), a memory limit and a whole-test budget |
| 6 | A failing case shows the values it compared; sessions wrote throwaway programs to see them, 25 minutes once | FB:2694, 2810; decided as T6 at FB:6097 | PART: the draft shows what a test printed (`TestRun.said`). LACKS the values: searched std-test/src (says, report, test, outcome) | TEST: next after landing |
| 7 | A write through a shared table copies the table, and nothing says so: 26-33 us a write at 6,400 rows; fixing four sites 1.16 -> 0.65 s CPU (09-19) | FB:13683-13755 | PART: the runtime counts them (`g_copies`, avra_runtime.c:380; AVRA_ALIAS_LOG) and no gate reads them. The draft "a held list appended in place" (patches-20261209/inplace) has no lane | WISP: "copies" as a counted row of `measure`. Then give the inplace draft to a lane |
| 8 | A spare value for index types, so a nullable index takes no box: 52.2 -> 50.5 s from the flat form, yet list boxes rose 5% because each `ExprId?` became one (09-04) | FB:8990-9007 | LACKS: std-avra/src/layouts.av:51 `nullable_laid` gives a nullable flat record a one-slot box | Owner decides (an index never equals the smallest int). First count the boxes with `wisp2 allocs` |
| 9 | Every trap names its fn, file and line; cost "an hour" and "10 minutes" a time | FB:7504, 10282, 10351 | PART: AVRA_TRAP_TRACE prints a C stack (avra_runtime.c:2207); the message has no Avra place | Give the trap rows a place as a constant in the cold branch. Matters once only avra3 builds the compiler |
| 10 | The formatter's proof: read its output again, compare with the source; idempotence alone passed while it lost comments | FB:3276-3335 | REDONE and right: fmt/01 reads each item again and refuses a loss | FMT: nothing to add but the old list of losses as cases (FB:3276-3335) |

## Compiler speed: edits and the engine

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Laws: incremental per declaration; work proportional to the change; keys by content | ST:229-285 | decided 08-30 | HAS: std-engine/src/verify.av, frontier.av | the goal of PAR and META |
| Targets: parse 5 M lines/s a core, check 1 M, warm 200 ms | FB:5872 | stated 09-03, never met | newer goals stand (.lead/README.md) | not needed |
| Hash only the files a build read, not all found: 667 hashed, 276 read | FB:13447-13475 | measured 09-18; a "skip tests/" rule refused | HAS: a file is an input when asked, std-engine/src/files.av `located_input` | none |
| Trust a file's size and time instead of its bytes | FB:13465 | REFUSED 09-18: a kept time can lie | avra3 trusts a stamp, made of changed time AND inode-change time (std-io/src/c/std_io.c:54-62), so the old objection falls | none |
| Hash folded 7 bytes at a time: no-op 0.29 -> 0.10 s, edit 1.72 -> 1.35 s, cold 30.7 -> 28.8 s | FB:13475-13501 | built 09-18 | HAS: hashing in C, std_engine_hashes.c | none |
| Provider modules parsed only to find exported grammars, none found: 2 s of a warm edit | FB:13367-13387 | built, abc3579 | HAS in another form: block words read from tokens alone, avra.av `grammars_declared` | none |
| What decides a type's layout must be read at once; only parameter and answer types may wait | FB:13398-13440 | found 09-18 | HAS: layouts.av `declared` reads the declaration alone | a rule for META's lazy columns |
| A record's layout depended on the order of impls | FB:13264 | fixed da7e1b6 | HAS: as above | none |
| A phase told as wall time, not CPU, hid the real cost by about 2 s | FB:13558-13566 | found 09-19 | LACKS: `--time` tells wall time alone, std-process/src/spent.av `spent_by_now` (the process age) | `measure` should tell both |
| A failed build left bad answers kept, and the next run blamed something else; hours, twice | FB:13558-13566 | found 09-19 | PART: meta/10 lets go of answers the disk refused; a build that failed for its own reason was not looked at | a case in `prove` |
| A directory made for each stored row; writes 1.3 s | FB:14257 | measured 09-19, left | NOT NEEDED: one store file, std_engine_store.c | none |
| A compare of two builds that changes the shape of the work compares nothing | FB:13808-13821 | learned 09-19 | - | a rule for `measure` |
| No-op and edit measured as one command, not by hand | FB:14620, 14685 | asked 10-26 | REDONE: wisp2 `measure` (wisp/03 draft) | take: clear store, N runs, both trees, one table |

## Compiler speed: cold, parse, hot paths

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A nine-step hunt: checking std-avrac 59.8 -> 14.9 s CPU (header counts, impl index, memo, lengths in the header, flat query kernel) | FB:9009-9078 | built 09-04 | HAS the runtime parts; the front end is another program | the method: one change, one number |
| Three mallocs made one: 2.7x worse. A stronger pointer hash: 1.6x worse | FB:9009-9078 | REFUSED by measurement 09-04 | - | do not try again without a new reason |
| What was expected is worked out only where a parse fails: parse 29.4 -> 18.9 s | FB:9019-9032 | built 09-04 | HAS: std-syntax/src/failures.av, apart from the parse | none |
| Parse tries 18 branches a token, 17.6 us a token; first-token sets worked out and unread | FB:14260-14360 | measured 09-19 | HAS: std-syntax/src/predict.av | none |
| Runtime reads inlined in emitted code, length and index first | FB:14041-14071 | asked 09-19 | HAS: runtime/avra_hot.h (counts, `array_get`, `slot_get`, `array_len`), linked as bitcode by llvm_wrapper.c | map lookup and text reads are still calls |
| Inlining for the lexer alone | FB:13945-14040 | measured: 0.4% of a 7.5 s parse, not worth it | - | none |
| Lists of symbols made sets: emit 1.8 -> 1.1 s | FB:14232 | built 09-19 | HAS: `EmitIndex`, std-native/src/llvm.av | none |
| Text joined in pairs, not grown: 41.1 -> 2.1 s at 2,000 items | ST:194-200 | built 08-30 | HAS: one buffer, lowers.av (SPEED_PRIOR_ART) | none |
| A text's length read from its header: 6.81 -> 1.64 s at 8,000 items | ST:204-211 | built | HAS: same runtime | none |
| A record read once; `mut` seats written through: `lower` 1,700 -> 250 ms, edit 6.7 -> 3.8 s | FB:13320-13339 | built 09-18 | HAS: lowers.av `avra_slot_unique`, `avra_cell_unique` | none |
| Per-expression columns merged into records | FB:7904 | REFUSED; columns kept | the engine goes the same way (par/11-16) | supports META and PAR |

## Codegen, memory, linking

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A nullable never allocates: a pointer or a pair | FB:1385-1702 | built | PART: layouts.av:51; a nullable FLAT RECORD still takes a box | First, row 8 |
| `Result` in registers: tag, ok, err | FB:5304, 8502 | recorded, waiting on ownership | PART: layouts.av `result_layout` packs it when both sides are one word; else a box | owed: count how many stay boxed |
| A name of a generic's instance never holds an ordinal | FB:6790 | found 09-05 | HAS: units named by face, objects.av `unit_face` | none |
| Memory ladder: move at last use, reuse in place, regions a scope, generations | FB:8438-8584 | decided 09-01; regions never built | PART: std-native/src/memory.av moves into seats and cells; no region found there | regions also in SPEED_PRIOR_ART |
| Read, change, write back copies: 20,000 pushes 1.71 s against 0.00 | FB:9484-9489 | measured | HAS for `Cell.push`, `set_at`, `put` (lowers.av) | the get-then-set form still copies |
| Borrowing the held value out of a `Cell` | FB:13116-13160 | REFUSED: `get` answers a copy | same law | do not add it back |
| A flat record with methods keeps its box | FB:8993-8998 | exclusion kept 09-04 | layouts.av reads the declaration alone, so not excluded | none |
| Borrowed slot reads made it slower, 7.5 -> 25.6 s, until path reads took no extra count | FB:7075-7125 | measured | - | a caution for WORK's leaves' rule `reads` (On hold): count path reads too |
| One file an instruction in the IR | AR:980 | REFUSED by measurement | - | none |
| Patching the output file in place as the linker | ST:287 | recorded, not scheduled | NOT NEEDED: measured and dropped for the overlay (SPEED_PRIOR_ART) | link/04 |

## Tests and proofs

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| One file's test compiled the whole package | FB:11554 | asked 09-13 | HAS: an image is what its entry reaches, draft test/03 `image_parts` | none |
| A failed program test hid the spec results | FB:12819 | asked 09-16 | HAS in the draft: one total over both kinds, `package_held` | keep a case for it |
| The language assembled again for each case: 58 -> 8 ms; `make test` 218 -> 110 s | FB:8862-8908 | built 09-04 | NOT NEEDED: the language is a `once` value, avra.av `avra_sugars` | none |
| Filter by name | FB:3614 | asked | HAS: std-avra/src/tested.av `goes_by` (paths and files, not a case's name) | a case's name: owed |
| A killed test says it was memory | FB:14552 | asked 10-26 | LACKS: searched std-test/src for memory | with First, row 5 |
| A child's error output shown | FB:2987 | asked | HAS: draft `TestRun.errs` | none |
| A race won without a stopwatch: losers get a long limit, the winner is instant | FB:12791 | built 09-15 | - | method for TEST |
| Undo the fix and see the test fail | FB:12858 | practice | `prove` does not plan it | method |
| Snapshot files with `--accept`; seeds recorded | FB:6107 | decided 09-03 | LACKS: not found in std-test/src by its file list | after `avra3 test` |

## Language and sugars

| What | Where | Asked or built | avra3 today | Owed |
|---|---|---|---|---|
| Hex and binary numbers | FB:13603 | asked 09-18 | HAS: grammar `number` | none |
| `continue`, labels | FB:5246 | asked | HAS: grammar `jump` | none |
| `or` patterns over one slot | FB:5026 | asked | HAS in grammar (`either`); defect .307, it cannot build itself | FMT's slot has it |
| Spread in lists, maps, records, calls | FB:4991, 10822 | asked | HAS: grammar `element`, `entry`, `init`, `argument` | none |
| Holes in parameter lists and in fields | FB:10142 | asked | HAS: grammar `param`, `field` (`..` hole) | none |
| `export use` | FB:4562 | asked | HAS: grammar `decl`, declarations.av:78 | none |
| `return` inside a lambda | FB:14596 | asked 10-26 | HAS: grammar `lambda`, `arrow` | none |
| Early exit from a `catch` arm | FB:13162 | asked 09-17 | PART: the fallback is an expression; a block `{ return … }` is used (avra3/src/main.av, `collect_aside`) | none |
| Maps keyed by records | FB:8168-8203 | decided | HAS: lowers.av `filed_keys` | none |
| A missing key type or bound on a type's own parameter | FB:4430 | asked | HAS in grammar (`tparam` with a type) | not tried |
| Field names alone: `T { name, value }` | FB:4791 | asked | LACKS: grammar `init` wants `word: expr`; patterns have it | sugar, cheap |
| Escapes by code point `\u{…}` | FB:5114 | asked 09-05 | LACKS: not found in avra.av or std-syntax/src/automaton.av | silent wrong text; refuse it at least |
| Logical right shift | FB:13606 | asked 09-18 | LACKS: grammar has `<<`, `>>` alone | hashing code wants it |
| `_` as a parameter | FB:4345 | asked | not settled: the grammar's `ident` is a name, and `_` is its own word | ask when met |
| A table cell over several lines | FB:4076 | asked | LACKS: grammar `table_` ends a row at a newline | small |
| Weak captures, so a closure held by its owner can die | FB:4752, 14613 | asked 09-05 | LACKS: no such word in the grammar | matters in a resident process |
| Growing a list to a size | FB:3170, 10332 | asked | one `resize` exists in std-*; not a list verb in lowers.av | small |
| Import form, one separator | FB:7685-7695 | ratified 09-02 by the owner | HAS: grammar `use_` | settled; do not reopen |

## Tools, messages, library

| What | Where | Asked or built | avra3 today | Owed |
|---|---|---|---|---|
| Show what an annotation made | FB:2183, 10784 | built in the old compiler | HAS: `avra3 <dir> --made <package>/<path>` | none |
| A binary says the commit it was built from | FB:12052, 12316, 13617 | asked often | LACKS: `version` not found in avra3/src but for a tool's manifest | cheap; stops a stale-builder hour |
| The compiler says when a write copies | FB:13740 | asked 09-19 | LACKS | First, row 7 |
| Why a fn counts as one that writes its argument | FB:14437 | asked in autumn | LACKS: no such command in avra3/src/main.av | small |
| A message's fix is compiled before it ships | FB:10379 | built in the old compiler | not found: searched std-avra/src for suggestions; its messages carry no fix | later, with `check` |
| Commands raced side by side: 33 in 5.4 s -> 75 ms | FB:12714-12756 | built 09-15 | HAS: std-process | none |
| A child's end is an event, not a 20 ms poll | FB:14133 | asked 09-19 | HAS: pidfd and kqueue, std-process/src/c/std_process.c:249 | none |
| A package may act at a fork | FB:14624 | landed #1334 | HAS: runtime/avra_cores.c | LLVM on a thread (SPEED_PRIOR_ART) could use it |
| A server that restarts answers 503, keeps the last good page | FB:14632-14664 | found 10-26 | services wait (WIP_PROJECTS.md) | with services |
| A file outside any package may `use @std.…` | FB:12473 | asked 09-15 | LACKS: avra3/src/main.av `built` wants a manifest; std is AVRA_STD or the package parent | small; probes need it |

## Files

Read whole, 4 of 4: FEEDBACK.md (14,723 lines), README.md (167), ROADMAP-ARCHIVE.md (1,133), ROADMAP-STANDARDS.md (341). None unread.
FB:1-2107 mostly repeats the two roadmap files. Small asks met once, with no number and no decision, are left out.
"LACKS" means the named search found nothing; no program was compiled to prove it.
