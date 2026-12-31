# b-docs3: what 41 documents of October had already done

Read 12-11, all 41 whole. Nothing was built, run or timed: "avra3 today" is read from source alone. LACKS names what was searched.
Searched for every row, unless it says otherwise: `avra3`, `std-avra`, `std-engine`, `std-native`, `std-syntax`, `std-c`, `std-graph` (src, without `witness`).
`lowers.av`, `avra.av`, `package.av` are std-avra's. Documents are in `docs/`, named without their `2026_` head. "Old" is std-avrac and cli.

## First

| # | What | Where | avra3 today | What to do |
|---|---|---|---|---|
| 1 | An edit's cost grows with the store's AGE: same binary, same edit, 1.8-2.0 s over a fresh store, 7.3-22.8 s over an aged one; four speed trials were misread for it | 10_27_ONE_STORE:354-372 | PART. README says small is as fast over the compacted store as over none; no standing check builds an edit over an aged store (wisp2 `warm.av` builds over stores it makes new) | Add a row to wisp2 `measure`: one body edit over an aged store and a fresh one, counts equal. Judge no speed work over one store alone |
| 2 | Thousands of name reads made ONE read of a digest: the longest read list 15,807 -> 3,420, cold cli. A read list cap of 3,000 stood as a check | 10_30_HARVEST:403, :525 | LACKS as a rule: reads are kept one by one | Offer to PAR and META: their tool edit looks at 108,673 answers for ~70 worked. Try with check/02, which makes reads MORE in number (a name each) |
| 3 | Integer overflow traps; wrapping and checked forms are verbs. APPROVED by the owner 10-21 | 10_21_INT_OVERFLOW:3, :25-57 | PART. The verbs are there (`lowers.av:6415`), step 1 of two. The trap is not: `llvm_wrapper.c:699` is a plain add. No later list names it | Put it on MEANING's running list. Measure first: the 1-2% cost is a guess in the document |
| 4 | A task spawned as an argument, a list item, a receiver or a `??` side is not joined: its `defer` never runs. Join at the handle's last release was the shape approved; joining by register was built and failed | 10_18_TASK_OWNERSHIP:17-57, :87-111 | PART. `avra_task_release` stands in `runtime/avra_fiber.c:2730` with a C test; nothing in std-avra or std-native calls it. `lowers.av:2710` joins by frame, for bound tasks | Run the eight positions of :17-27 on avra3. If they fail, let the memory pass call the two rows. Do not retry the register way |
| 5 | A `while` that calls nothing must still see a deadline or a cancel: a test of one byte on the back edge of `while` only, never `for` | 10_06_FLOW_03:33-45 | LACKS: no `avra_tick` and no tick flag in std-avra or std-native; old has it (`core/lowering.av:1274`). `loop` (`lowers.av:4218`) emits none | Owed before the old compiler goes: `within 10 ms { while true {} }` cannot end. Take the byte test; `for` cost x3.5 on a vector sum and was refused |
| 6 | Reads of the world outside an input: an audit, 65 places brought to 31, each of the 31 named with why | 10_06_DB_04_INPUT_DOOR:8-39; 10_16_DB_04E_LEDGER:13-53 | REDONE in meta/12 (`wisp inputs`, the archiver, `nm`) | Hold meta/12's list against the ledger's kinds: finding a tool, starting a process, embedded files |
| 7 | The printer reads the grammar's rule: wordings, one scale of tiers, a rule that cannot be printed refuses the build | 10_08_NODES:89-129 | REDONE by lane FMT (fmt/01, not landed), and further: lists and tiers too, which the old one left by hand | Take two things: the case `.Dot as d` -> `.Dotasd`, and "a rule with no wording fails the build, never the output" |
| 8 | Limits for a warm edit: a ceiling only falls, a run that cannot judge FAILS, runners differ by 1.62x so allow for it | 10_12_CI_BUDGET:120-173; C rows at 2.0x in 10_09_FLOW_G1_GATE:20-53 | REDONE in wisp2 `measure` (wisp/03, a draft) | Take the three rules, and the C rows with their margin: they caught a 13.96x loss (:76-79) |
| 9 | Tests run on a virtual clock, each case its own task, in seeded orders; a deadlock fails one case, not the file. std-http 88.5 -> 59.1 s | 10_06_FLOW_02:59-77 | PART. In `runtime/avra_case.c` and its C tests. test/07 names neither the clock nor the orders | Lane TEST: keep it in `avra3 test`; a nightly of 8 orders. The clock alone took a third off std-http |
| 10 | `{ ..a, x: 3 }` in a record and in a map | 10_17_SPREAD:7-18, :160-291 (built, 5 slices) | LACKS: both refused, "not lowered yet" (`lowers.av:5474`, `:6869`). Lists have it (`:2461`) | Owed before the old compiler goes; `with` and `concat` are one law with it (:51-65) |

Two rows of other papers are wrong and mislead:
- `SPEED_PRIOR_ART.md`, "LLVM loaded at first use": it gives b3de93d01e as its origin. That commit LINKED LLVM whole; loading late was refused there (10_18_STATIC_LLVM:33-40).
- `2026_12_03_MEANING.md:643-650`, items 17 and 18: they say no unwind and no `within`. Both are there now (`lowers.av:2723`, `:3570`; `avra.av:377`). `select`, `produce`, `channel` stay owed, as 18 says.

## Edits, the store, the query engine

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Keys read from names, not from lists of inputs | 10_17_KEYPARTS:9-16 | built: one body edit, 365 suspects judged ~415 ms -> 0, keys made 1,056 -> 86 | HAS: a question stands by its reads (`std-engine/engine.av:113`) | - |
| An edit of an interface | 10_17_KEYPARTS:53-64 | measured: names 674 -> 60 ms, first verdict 246 -> 10 ms | PART: check/02 (a name at a time) is written, its stack is broken | REDONE by CHECK; nothing more to take |
| A key made of content must say what it is made of; a shortcut without was closed unbuilt | 10_17_KEYPARTS:82-88 | decided | HAS | - |
| The answers of an edit read by index, one span a row | 10_18_LAZY_BODY_INDEX:9-58 | built: unchanged check 175 -> 140 ms, opening 35 -> 1 ms; case: at most 8 rows decoded however many stand | HAS, tiers (`std_engine_store.c`) | Take the CASE: a count of rows decoded that does not grow with the store |
| Files looked at when nothing moved | 10_18_LAZY_BODY_INDEX:62 | measured: 1,100 files 22-35 ms | PART: SPEED_PRIOR_ART's pinned files row | - |
| Who read what, kept backwards, must be MADE from the rows, never remembered | 10_27_ONE_STORE:392-412 | built: 7.6-8.1 -> 1.9-2.4 s. A remembered one missed rows written after it, and was refused | PART: `frontier.av` keeps readers | REDONE in par/13 (made when first asked, linked after). Its case to take: a row written after the index was made |
| One name used by two programs wiped what was held | 10_27_ONE_STORE:414-432 | built: 11.5-12.4 -> 7.5 s | HAS: a frontier is told by name and root (`frontier.av:182`) | A test program and its package over one store is the case to try with `avra3 test` |
| A leaf kept with its parent, only a root has a row | 10_27_ONE_STORE:36-44 | built after a 7.9 GB run died | NOT NEEDED: small answers lie in records | - |
| A codec derived, absence its own arm, one stamp | 10_27_ONE_STORE:65-118 | built: 47 pairs; signatures read 2,190 -> 6-58 ms (:262-286) | HAS: `@Encoded` (`std-engine/encoding`) | - |
| A row stands by its shape, not by the compiler that wrote it | 10_30_HARVEST:366, :452 | built on a branch | PART: code hashes by fn (`code_hash.av`); patches link/08-10 carry the rest | REDONE by LINK; same law |
| The store sealed in runs, newest folded while over a quarter of the next | 10_30_HARVEST:375 | built on a branch: 0.65-0.80 -> 0.09-0.10 s, 150 -> 42 MB | HAS another way: segments, tiers, compaction (`store/disk.av`) | Its rule of a quarter is a known good bound for when META compacts |
| Nothing looked at by its time alone, though 90 -> 56-65 ms | 10_30_HARVEST:382 | REFUSED by the owner 10-13 | HAS stamps, content behind them | Do not bring it back without the owner |
| An answer never asked must not be kept as one | 10_30_HARVEST:374, :487 | built (a null digest) | HAS: `not_kept` (`engine.av`) | - |
| A comment above an annotated type runs its generators again | 10_30_HARVEST:405, :524 | measured: 3 lifts; above 1,000 types 603-612 ms | not known | Owed: one case, a comment above a `@derive` runs no tool. par/01 is the place |
| Generated text as rows, one a maker; stop where the TEXT is the same | 10_18_EXPAND_STAGE:99-123 | designed, owner chose one trait for makers (:382) | PART: `generated.av:160` keeps what was made | REDONE by check/04 and par/04. To take: what a tool reads is a list, a head, a text, the least of them (:125-137) |
| Rows of one fact handed over whole or not at all | 10_06_DB_01A2:6-60 | decided by the owner, built in std-relation | HAS: an answer is one value (`rows.av` beside it) | - |
| Traps while measuring: an old binary timed, a run that died leaves a bad cache | 10_27_ONE_STORE_PROCESS:72-75 | measured | - | Same rule as README's "one built over an empty store" |

## Machine code, link, size

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| LLVM linked whole | 10_18_STATIC_LLVM:15-22 | built, Linux x86-64: start 22.6-24.6 -> 12.6-16.4 ms, binary 88 MB | The opposite, landed 12-10: loaded at the first call (link/06; `llvm_load.c`). Better here: cold 210 -> 179 s, since Homebrew's library is optimized and its archives are not | Known price: the builder dies at a `brew upgrade llvm`. The old reasons against (:33-40) were a second file to ship and 98 stubs; they return when the compiler is shipped |
| Unreached code dropped, macOS | 10_18_STATIC_LLVM:63-70 | measured: a start 9.8 -> 7.5 ms | HAS: `std-native/llvm.av:427` | - |
| Only some symbols told out | 10_18_STATIC_LLVM:78-81 | measured: 87.9 -> 70.8 MB, link 7.2 -> 5.8 s | NOT NEEDED: no evaluator looks names up | - |
| A program of nothing | 10_06_NO_OS_FOOTPRINT:10-27 | measured: 26,856 B; with the instruments out 17,568 B and 3.1 MB less empty memory (Go 1.6 MB, Rust 363 KB) | PART: `avra3/avra.toml` says `instruments = true`, and avra3 reads no such key (searched `instruments` in avra3/src, std-c); `avra_platform.h:49` turns them on for every program | Owed: every program avra3 builds carries the instruments. Old does it in `std-build/plan.av:48` |
| WebAssembly: tasks by the browser's own stack switch, a second file for those without | 10_18_WASM_TASKS:10-29, :55-74 | decided; measured: 110 ns a park against 215, the other way +38% size and 1.9x slower when hot | LACKS: avra3 has no word for a target (searched `wasm`, `target`); `emit_ll` takes one | Owed before std-ui's pages move over |
| A loop's check for wasm: once a strip, not a turn | 10_18_WASM_TASKS:196-224 | measured: +3.5-4.9% against +15-23% | LACKS | Read before doing First 5 for `for` |
| One vector experiment with clang before any vector lowering | 10_05_CHANNELS:1512-1545 | never run | LACKS | - |

## Tasks

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| The scheduler: yield 8.3 ns, a spawn 239 ns, a ping-pong 8,506 -> 160 ns, a deadline 9,181 -> 263 ns | 10_06_FLOW_01:150 on | built and measured, Linux x86-64, least of 5 | HAS: `runtime/avra_fiber.c`, shared | - |
| Stacks of 256 KiB, the first 8,191 guarded; bound at the first run | 10_06_FLOW_01:66-81 | built: 10,000 alive 8,054 -> 424 ns | HAS, the same runtime | - |
| The process id kept | 10_09_FLOW_03_TICK_PID | built: a round trip 302 -> 93 ns | HAS, the same runtime | Open there: 10,000 parked and cold, 4.6x Go (:69) |
| `within` answers `Result<T, TimedOut>`; a bare `.await` hands a cancel on; no `cancellable` word | 10_06_FLOW_03:7-33 | D1, D2 decided by the owner, D4 by the lead; built | HAS: `avra.av:377`, `lowers.av:2724` | - |
| One byte read after a call that may wait, and only there | 10_06_FLOW_03:46-57 | built: +0.2%; two reads were +2.6-5.3% | HAS: `parks.av`, `lowers.av:3570` | WORK's `parks` count (an edit 251 -> 451 questions) is of this; old kept "may wait" in the signature's hash (:78) |
| A fn that says it is never broken into: `@unbroken` | 10_06_FLOW_03:64-73 | built | LACKS (searched `unbroken`: another meaning) | Low |
| A deferred body is shielded from the cancel that runs it | 10_08_FLOW_03_LADDER5 | built | HAS: `lowers.av:5602` | - |
| The wait for a cancelled second row | 10_09_FLOW_12 | built | HAS: `lowers.av:2777` | - |
| A deadlock names every task and what it waits for | 10_08_FLOW_G2:29-46 | built | HAS, the runtime | - |
| `avra tasks <pid>`: what a live program waits on. A socket, shared memory and ptrace refused | 10_06_FLOW_G4:9-34 | built | PART: the table of places is emitted (`llvm_wrapper.c:464`); the command is in the old cli | Belongs to WISP's list of old commands |
| `select`: top to bottom, `@fair`, arms over lists, timers as values | 10_12_FLOW_04:7-169 | built; 2 arms 12-15 ns, 8 arms 129-148 against Go's 19-22 (:275-296) | LACKS: grammar only (`avra.av:616`) | Owed, MEANING 18 |
| `produce`, `channel`, `yield`; a fn may answer a running stream | 10_05_CHANNELS:18, :146-151, :1918-1938 | decided by the owner, built in old; a library fn cannot say it (tried) | LACKS: `yield` is in the grammar alone | Owed, MEANING 18 |
| A `reduce` that keeps order: leaves of 8 runs of 128 | 10_05_CHANNELS:1467-1495 | decided, a leaf of mod 8 refuted | LACKS (searched std-task, std-prelude) | Low |
| Work given to a fork: 2.5 ms a core with 64 MB touched; 4,096 items a piece never tuned | 10_05_CHANNELS:1261-1267, :1566-1585 | measured | PART: `std-process/at_once.av` | A number for WORK's "how many cores" |
| Watching files: inotify and kqueue, FSEvents refused | 10_05_FILE_WATCH:36-104 | built | HAS: `std-io/src/watch/watch.av` | - |
| A process's streams wait on events, not on a 20 ms turn | 10_05_CHANNELS_CANVAS:87-94 | designed | not checked past std-process | - |

## The language

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A node is one declaration, rule and meaning together | 10_08_NODES:5-87 | approved by the owner; built for part | HAS, further: `avra.av` holds shape, types and lowering | - |
| A table of operators, each added tier about 9% of a parse | 10_16_FOLD_AND_MEANS:47-68 | built | HAS: `LOOSE`, `TIERS` (`avra.av:69-139`) | The 9% is worth one look in std-syntax |
| A list folded by the grammar | 10_16_FOLD_AND_MEANS:420-657 | built | HAS: `fold(...)`, `%` | - |
| A sugar said by what it means; its refusals must speak of what was written | 10_16_FOLD_AND_MEANS:198-415, :219-231 | built; leaks listed | HAS: `sugar ... means` (`avra.av:730`) | Owed: try the leaks listed at :219-231 on avra3 |
| Walks, equality and rebuild derived | 10_17_GENERIC_RECORD_DERIVES:10-125 | built: 29 hand rows gone | NOT NEEDED: std-syntax walks any tree | - |
| `n.float()` | 10_21_INT_OVERFLOW:73-86 | approved | HAS: `lowers.av:6423` | - |
| `@range(13, 130)` on a type, judged at a literal, free at run time | 10_18_EXPAND_STAGE:267-376 | designed, tried | LACKS at a literal; `@std/validate` judges decoded values | Not ruled; low |
| `picture logo { source: ... }` in place of `asset` | 10_18_EXPAND_STAGE:382 | DECIDED by the owner 10-18 | LACKS: `avra.av:225` still has `asset` | Owed. Do not build `asset` further: its lowering is not there yet either |
| A schema makes a real module | 10_18_EXPAND_STAGE:382 | decided | LACKS (searched `schema` in std-avra, std-meta) | With the maker's trait |
| A moved rule is judged by the second compiler, not the first | 10_17_GENERIC_RECORD_DERIVES:98-125 | found | - | Same as README's "two in a row" |
| Every refusal with a program that makes it, its words and its help | DIAGNOSTICS.md (made, 315 entries) | built | PART: avra3 says refusals as voices (`AvraVoice`), no registry and no made page (searched `diagnostics`, `witness`) | `avra3 check` (check/01, check/10) is the place: DIAGNOSTICS.md is a ready set of 315 bad programs to run it over |

## Tests, tools, landing

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Seeded orders: one a run, 8 by night; each in a child | 10_06_FLOW_02:75-77 | built; N=8 took std-http 59 -> 231 s | PART: First 9 | - |
| A run of C rows as a gate, in C, not Avra, so a compiler change cannot fail it | 10_09_FLOW_G1_GATE:28-32 | built | PART: `benchmarks/tasks`; not in wisp2 | With WISP's runtime C tests |
| A PR's shared first step | 10_12_CI_BUDGET:217-222 | measured: 1,116 -> 466 s | NOT NEEDED now: nothing is pushed | Wakes with the next push |
| A compiler fetched must come with the store made by it | 10_12_CI_BUDGET:252-264 | found | PART: one shared store a machine | Same trap as META's hold on the MBP |
| No landing before its gate, no undo by machine; batches split when red | 10_16_LANDING_DESIGN:143-255 | ruled by the owner 10-16 | NOT NEEDED now; lanes land by hand | - |

## Library and UI

| What | Where | Built, measured, decided or refused | Today (shared packages) | Redone or owed now |
|---|---|---|---|---|
| Queue terms, `check`, a queue with no end refused | 10_16_BOUNDARY_DESIGN:89-223 | built | HAS: `std-queue`, `std-validate/check.av`. The refusal `flow.no_fate` is the old compiler's alone | `avra3 check` owes it |
| `require` struck; `@std/validate` is the law of values | 10_16_BOUNDARY_CONTRACTS:226-270 | decided | HAS | - |
| Not there: a key against doing twice, a breaker, record and replay | 10_16_BOUNDARY_CONTRACTS:29-36 | listed | LACKS (as the document says; not searched again) | Not ordered |
| The web's events made from the W3C's list: 444 entries, 316 types | 10_18_EVENTS:49-60 | approved, built since | HAS: `std-ui/src/tree/dom_event.av` | - |
| `shortcut:`; `@default on press` | 10_18_EVENTS:132-163 | ruled by the owner | PART: a key component (`components/key.av`, `terminal/key.av`); `@default` not found in std-ui | For the UI lane when it wakes |
| The client's cache: 5 min, 16 MB, a guess laid over, each tab its own | 10_26_OBSERVATIONS_CACHE:336-350 | decided by the owner, built since | HAS: `std-ui/src/app/cache.av`, `layers.av`, `asks.av` | - |

## Files

Read whole, 41 of 41: every line of `.lead/prior/b-docs3.list`. In DIAGNOSTICS.md blank lines were skipped.
Not done: no row was tried by running it. First 4, 5 and the comment above a `@derive` need a run to be sure.
