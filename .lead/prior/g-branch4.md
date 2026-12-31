# Prior work in the g-branch4 list (read 2026-12-11)

Documents are named by their place in `g-branch4.list` (D01 to D64); `D22:13` is line 13 of the 22nd. The names are at the end.
"avra3 today" is from reading and searching the tree on 12-11. Nothing was built or run. Paths without a prefix are under `packages/`.
"Old" is the old compiler (std-avrac, cli). Its counts are a cold `check packages/cli` on Linux x86 with 4 cores, unless said.

## First

| # | What | Where | What to do |
|---|---|---|---|
| 1 | **`avra3 test` runs its files one after another.** | `.lead/patches-20261209/test/07`, `package_held`: `for t in tests`. D40:23-37: the cli's suite 312 -> 75 s warm, 2.8 -> 1.05 GB, 941 -> 731 s cold (4 cores) | REDONE by lane TEST. Take three things: files claimed first come, **longest first by the time each took last run**, and as many at once as memory allows. Cases inside a file already run at once (`std-test/src/run.av:22`). |
| 2 | **Refusal cases side by side.** | D37:23: 1,204 cases, 1,107 -> 486 s with 4 at once, output the same byte for byte, 7.0 GB | Same slice as 1. a-compiler2's row 4 (one store for all) is the other half. |
| 3 | **No `extern fn` is checked against its C header in avra3.** The reader is there and kept by the engine; only the old compiler asks it (`std-avrac/src/compiler/item_c.av:8`). | `std-c/src/header.av:24 declared`, `:107`; D30:42-47 (dump cut 32 MB -> 33 KB for @std/tls) | For lane META ("C read as inputs: the gaps"). The narrow dump is already in. Owed: avra3 asks it for each extern, and the runtime's own rows (94 fns, D30:6-53). A wrong C width compiles clean today. |
| 4 | **A compile-time constant may read more answers than a question should hold.** | D19:8-14: settling the grammar read 20,069 different answers over 3,600 bodies, past the old limit of 3,000; one question a file does NOT fit (:16-22) | For WARM's "consts as data". avra3 has no limit on reads (searched `3000`, `too many`). Count the reads of the grammar's constant before landing; D19:24-48 has the design: steps asked in waves, one question a file a wave. |
| 5 | **`@sealed` does nothing in avra3.** The word is declared (`std-meta/src/meta.av:556`) and nothing in std-avra reads it (searched `sealed`, 0 hits). A program the old compiler refuses compiles. | D07 C.25 asked for such a type; the rule is in CLAUDE.md and store seats lean on it | For lane CHECK: refuse it before the old `check` is retired. |
| 6 | **The check for "warm is right": what a warm build works out is what a fresh one reaches.** | D23:13-36; every mended defect is put back as a patch and must be caught (:46-52) | REDONE by `wisp prove`. Take two things: the two sets compared, not only the two binaries; and each mended defect kept as a patch that `prove` must fail on. |
| 7 | **What makes a count the same twice.** | D64:49-52: one core (a forked child's counts are lost), nothing left of the last product (+86 boxes), away from the file-time window; then checks are identical and a cold build moves by 4 retains. D24:1-48: count per site, not per operation: 1.42x against 1.61x | For `wisp measure` and work/01. `wisp2/src/commands/allocs.av:137` sets one core; `budget` and `warm` set nothing (searched). |
| 8 | **Let the reads go, keep the hash.** Reads were most of 3.4 GB held. Approved, not built. | D41:83-137, with five rules that must hold and a test for each | REDONE in part by par/11-14 and meta/18, 20 (reads as columns, kept once). After them, measure what reads still hold. If it is large, take the five rules as written; the list of what must never be let go (:111-118) is the part nobody else wrote. |
| 9 | **A pack of a part that dies there still takes a count.** The rule is designed and was built once; avra3 only counts the candidates. | D21:95-104; D22:20 (-600,390 retains, marked provisional) ; `std-native/src/memory.av:461-473` | Small change in one arm: take the part's reference, as `.Store` does at :394. Its patch is `108a6757` (still in git). Re-measure: its number came from a damaged store. |
| 10 | **A call never hands a dying value over.** avra3's memory pass reads `consumed` seats, but nothing sets one (`avra3/src/objects.av:264 body_of` makes a body with no marks; searched `consumed`, `SeatMark` in std-avra). The gain is small: about 660,000 pairs, 1.3 M of 101 M counts. | D21:9-24 | Last of the count work. Order: the pack above, keeping rows, callees, methods (D21:119-137). A method's subject is handed over ONLY to a row that reuses its box: doing it everywhere cost 16.7% more retains (D22:13). **Warning D21:155-162:** it is safe only while a cycle's answer is not read before it settles. avra3's engine solves cycles to a least answer and par/16 solves one again, so a seat may flip and free twice. Read it only after the cycle settles. |

## Memory and counting

| What | Where | Number, date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A cell's value moves out at its last touch | D22:14 | -1.39 M retains, 11-30 | PART: `memory.av:499` empties a cell for a reusing row only; not for an answer | a-compiler1 row 10 is the same gap; patch `4d17c6b9` |
| `avra_slot_put_owned`: a box put back with no count | D22:15 | -151,000, 11-30 | LACKS: the row stands (`std-ir/src/rows.av:1915`), nobody calls it | Small; patch `80ab611c` |
| A `!` view of a dying box moves into the row that keeps it | D22:16 | -257,000 | LACKS (searched `view_of` in memory.av: riders only) | Patch `58ca53ab` |
| A merge of values that stand for the whole body is borrowed | D22:18 | -120,000 | not seen | Patch `1ad226ec` |
| `s?.f ?? b` asks the subject once | D22:19 | boxes -10.2%, list writes -4.09 M | LACKS (searched `coalesc`, `chain`, `fused` in lowers.av) | Owed: count `?.` with `??` in avra3's source first; patch `44bcb4bd` |
| Every count by reason, one process, cold cli build | D57:80-86 | 11-19: 3.40 G retains, 4.65 G releases; reads that own 1.33 G, owning seats 0.91, releases inside a freed box 1.38 | HAS the naming (`noted` in memory.av) | Use it as the shape of the first table |
| An answer lent, not owned | D57:36-53 | design approved, code never compiled | LACKS | SPEED_PRIOR_ART has "small readers inlined" at under 1%: do that first |
| Lists of flat records held in line | D50:44-49 | 11-19: boxes 1,226.16 -> 1,211.80 M | HAS: `stride_spec.av`, `lowers.av:1420` | none |
| Enums of several words by value | D50:65-100 | half built, not measured | LACKS: `layouts.av variant_word` takes one word | The half-built commit is gone from git |
| A nullable flat record as a pair | D50:106 | never built | PART: a one-slot box | a-compiler1 has the row |
| A box longer than 4 GiB | D04:993-998 | must be refused | HAS: `runtime/avra_runtime.c:2069, 5927` | none |
| Huge pages for the slabs | D46:16 | built 11-29 | HAS: `avra_runtime.c:1176-1187` | none |
| A compile takes its share of one machine's memory | D18:19-31 | approved, never proven; also mends a 19 GB over-count of what a fork shares | PART: cores are budgeted (`jobs_taken`), memory is not (`lead/07-memory-pool.patch` is not landed) | REDONE by lead/07. Take the over-count rule: a fork counts only what it grew |
| Each generated declaration costs 75-140 KB in the compiler | D07:534-543 | 10-05, Mac, old | not measured | One row for `measure`: 1,000 derived types |

## Compiler speed and the engine

| What | Where | Number, date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| What many pieces read in common is worked out before them | D31:58-60, D41:17 | 22.0 -> 19.1 s; cores had waited 5.4-6.1 s each on one answer | HAS: `std-avra/src/reached.av asked_ahead`, `read_in_common` | none |
| Widest first | D41:16 | built | HAS by text length: `reached.av` `cost` | WORK/PAR: a piece's last time is a better guess than its text |
| Waiting timed by the wrong clock | D31:59 | the tasks' clock read 0.5 s where 18.5 s had gone | not checked | When WORK names the 18-46 unnamed seconds of a cold build, time waits by the machine's clock |
| The store's files opened and mapped once a process | D41:15 | 19.5 -> 9.5 GB | PART: the store is mapped (`store/disk.av:1`); frontiers not checked | REDONE by meta/17-20 |
| What a program reaches, in parts | D20:10-95 | 1.75 s alone of about 28 s; each unit's proof sent to the cores: NO gain (:26-31) | PART: the walk is one process (`reached.av`), the pieces are not | work/11 and 11b cut it another way. Take the refusal: do not send the per-unit part to the cores |
| The end of a cold check is one process | D46:32-37 | one sort of 9.3 M items, 0.82 s of 10 to write what is kept | meta/21 and par/11-14 cut what is written | Take: each worker hands back a sorted run; merge, never sort again |
| Answers taken without proof where the shipped ones are whole | D46:25-29 | 14.5 -> 9.9-11.4 s, boxes halved | LACKS | SPEED_PRIOR_ART has it |
| Re-runs after each kind of edit, by one name cut | D63:42-54 | 11-19: text 81 -> 43, signature 103 -> 65, added before 303 -> 266 | HAS: an item is known by its name | These edit kinds are a good list for `measure` |
| Checks folded by item | D54:44-46 | cli 92.7 -> 83.2 s, std-avrac 127.4 -> 111.4 s of CPU | LACKS `check` as yet | For lane CHECK: one answer an item, names by number |
| One place asked about each `use` line | D58:32 | 40.8 -> 23.0 CPU s | as above | For lane CHECK |
| Finding a checker's fixed point one round sooner | D31:15 | 38.6 -> about 13 s | as above | For lane CHECK: a walk to a fixed point must stop when the last round moved nothing |
| A package's unused dependency | D34:15-18 | one `@std/hash` row removed: 54.9 -> 40.7 s of CPU | PART: avra3 reads what is reached | Not checked: whether a manifest row alone costs avra3 anything |
| The old pipeline and what it kept | D06:71-87 | a refusal is never kept (:87) | HAS: meta/10 | none |
| Evaluator 2.4 us a step; native tool 2.9 ms to start, 0.68 s cold build | D07:1203-1249 | 10-05, Mac | NOT NEEDED: avra3 has no evaluator; tools are programs (`avra3/src/generators.av`) | The start and build costs bear on lane PAR's tool edits |
| A comment re-ran every derive | D07:1203-1249 | 0.04 -> 0.25 s for 1,000 types | HAS: a maker is asked by its item's text (`std-avra/src/generated.av`) | none |
| Hashing on the store's own directory made every listing stale | D31:22-34 | mended 11-29 | not checked | Add to `prove`: a build inside a package moves no listing |

## Tools, tests and the gate

| What | Where | Number, date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A trap in one case hid every later case | D03:103-107, 1195-1215 | 09-05 | HAS: each case is a process (`std-test/src/run.av`) | none |
| Find cases by walking, never from a list | D03:1180-1193 | a package missing from the list was green | HAS in test/03 (tests listed by file) | none |
| A compiler freed before the suite it made runs | D41:31-35, D40:30 | 775 -> 136 MB | LACKS in test/07 (the maker waits while the test runs) | For TEST, if memory limits how many run at once |
| `tested` passed while a suite failed | D15:17-19 | any pinned failure hid the exit status | test/07 judges both | none |
| A pin that passes fails the gate; each spec ends in a planted fault | D11:20-24 | in use | old `wisp` | REDONE by `wisp owed` and `prove` |
| A warm row that must be zero is a law, not a number to accept | D39:13 | built 11-29 | LACKS in wisp2 tables (searched `invariant`) | For `measure`: a limit that `accept` cannot move (an unchanged build asks 0) |
| The count run costs 2.2 times a plain one | D24:3-12 | 54.0 against 21.6 G instructions | instruments are a build switch | First 7 |
| The order of items never in a kept place | D60:26, 53 | built | HAS: `AvraUnitAt` by name | none |
| Cost remarks on a fn: which counts remain and why | D56:20-21 | `explain --cost` built 11-19 | PART: `memory.av:107 memory_declines` stands, no verb of avra3 or wisp2 asks it | A verb over code that exists |
| `fmt` moved a comment out of a chain; `.Sqlite(path:)` came out in parentheses | D41:55-59; D27:300-303 | old fmt | avra3's fmt is not landed | For lane FMT: two specs to add |
| A fixed point in one pass; compare by parsed statements | D55:19-22 | 11-19 | fmt/01 | For lane FMT |

## Language

| What | Where | State | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A later `let g` makes an earlier call of fn `g` wrong | D39:16-45, D35:40-47 | avra-8sb5.264, open | not run | One spec in avra3, then close the task by name |
| A bodiless static of a trait, called by the trait's name, checked clean | D09:199-202 | avra-2y5c.21, open | not run | Same: one spec |
| Generics: prefix `f<int>`, default `<T, E = never>` | D59:20-26 | built 11-19 | HAS: `std-avra/src/avra.av:261, 615` | `never` not found in types.av |
| `\|>` | D07:346-376 | designed 10-05 | HAS: `avra.av:132, 733-737` | none |
| `ctx` | D62:40 | steps 1-3 built; keys of kept fns owed | HAS: `generated.av:141` | none |
| A map used as a set | D34:30-52 | 35 found, all true; 83 places changed, not landed; a `Map<K, void>` checked clean and crashed (:19-26) | LACKS a set type (searched `type Set`) | a-compiler2 row 7; add the crash as a spec |
| `id<T>`, a 64-bit primitive; `uuid` apart; `index<T>` first in the library | D12:8-13 | OWNER DECIDED 11-27 | LACKS (searched `id<`, `uuid`) | Design: D12:79-88. Bounds checks removed by it: REFUSED, unsound and at most 0.21 ns (:118-143) |
| 32-bit ids in the compiler | D43:25 | at most 265 MB of 5.1 GB | NOT NEEDED now | 64-bit costs nothing |
| Generics over an unused parameter were boxed and could not be compared | D12:145-164 | open 11-27 | a generic record is boxed (`layouts.av record_declared`) | Comes with `id<T>` |
| No silent int to float; floats compare as IEEE; a float is no key or pattern | D04:334-341, 1153-1177 | decided 09-05, built | not checked one by one | none |
| Text is UTF-8 by habit only: `substring` may cut a letter in half | D02:512-541 | known since 09-05 | same runtime (`avra_str_substring`) | Open; nobody has decided |
| Patterns over text with captures | D02:660 | an ask | patterns land with .307 | Later |
| Owner's rule: nothing a scope starts outlives it, a lone `select` too | D53:54-75 | defect 11-19 | not run | One spec in avra3 |
| A module never reached that runs statements passes | D58:48 | open 11-19 | not run | For lane CHECK |
| A dead watch: a descriptor closed without telling the runtime | D38:39-41 | 11-29 | HAS: std-net, std-io, std-process all tell it; the rule is at `runtime/avra_fiber.c:887-892` | none |
| A handle that closes itself at its last release | D35:3-35 | owner decided; runtime and tests built | PART: runtime (`avra_box.h:18`) and emitter (`llvm.av:998`) stand; std-avra's lowering never fills `closers` | Owed when avra3 compiles a program with handles; `docs/2026_11_29_RELEASE.md` on `9811c1072` |

## Targets, sources, library and UI (waiting projects)

| What | Where | State | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `[app]`, one table of targets, `@host` chooses a trait's answer | D09:168-197, D10:156-179 | OWNER APPROVED 11-25 | LACKS (searched `[app]`, `TARGETS`) | a-compiler2 row 9 |
| Apple: no icon catalogue in v1; nothing makes certificates or devices | D08:128-140 | ruled 11-26 | LACKS | Waits |
| Build-time sources: steps are native programs; `avra.lock`; a compiler upgrade runs them again | D07:1078-1095 | OWNER DECIDED 10-05 | PART: generators are native programs | Take :101-149 when it starts: a file that was NOT there, a setting and a tool's own bytes are inputs too |
| `embed` | D07 C.2, C.23, C.35 | defects of the old one, one closed | LACKS in std-avra (searched `embed`); test/07 edits its spec | avra3 needs it before the old compiler goes |
| Accounts and permissions: `policy Card { … }` | D14:3-8, 123-143 | shape ruled 11-28; two language changes need the owner | LACKS | Waits. 7 ns a check, 1 us a session; 2,000 rows, 0 disagreements (:208, :241). D13 is its probes only |
| `choice` over an enum's cases | D25:7-29 | primitive approved 11-27; six questions open (:195-212) | LACKS (searched `choice` in std-ui) | `docs/2026_11_28_CHOICE.md` on its branch |
| One binary frame for the UI | D26:104-125 | BUILT 11-27: 374,167 -> 246,986 octets, 6.5 -> 3.7 ms for 1,000 rows; a toggle 114 -> 58 | LACKS: std-ui has no frame (searched `Frame`) | **Never landed.** 1,177 tests passed at `8a39c4a7`, which stands in git. First thing to take when UI restarts |
| Sync | D27:17-22 | design and probes: 224-265 ns a write over 10,000 watchers against 78 us | LACKS | Waits; questions at :322-337 |
| The selected item drawn | D42:16-37 | not ready | LACKS | `38861d23` stands in git |
| SQLite: 174 traps and the ten tests to have | D01:4956-4969 | 09-05, measured on Apple's 3.51 | HAS most: writes begin IMMEDIATE (`std-sqlite/src/tx.av:4`), keys enforced, double-quoted text off, 3.53.4 vendored, place of an error, an octet 0 in text refused | Two not found: a NaN bound becomes NULL in silence (D01:3277-3317), and `prepare` passes no "kept" hint (`stmt.av:120`, D01:4532-4555) |
| SQLite writes | D01:4399-4467 | 3,338 a row alone, 448,316 in one transaction; WAL 4.2 to 8 times | the driver offers both | Numbers for its guide |
| SQLite without its own lock (`THREADSAFE=2`) | D01:1911-1936 | proposed | REFUSED since: `vendor/FLAGS.md:63` keeps 1 | none |

## Tried and refused, so not tried again

| What | Where | Why |
|---|---|---|
| A tree-shaped text (rope) | D02:616-629 | C needs one run of octets |
| Short text inside the value, 24 octets | D02:407-439 | one counted box does it |
| A hash of a whole file's steps for constants | D19:16-22 | a step depends on its call |
| Per-unit proofs on the cores | D20:26-31 | no gain |
| Earlier code hashes while the reach runs | D20:29-31 | no gain |
| Baselines of kept fns shared between test processes | D40:31 | saved almost nothing |
| A count's reason in the instruction | CLAUDE.md, met again in D24 | count at the place that makes it |

## Where SPEED_PRIOR_ART needs a word

"Small readers inlined" (its line 35) says under 1%. D57:80-86 puts owning reads at 1.33 G of 3.40 G retains in the old compiler, so the whole family is large even where that one cut is small. Both are right; the row should say it is one cut of several.

## What was read

All 64 lines were read whole. None was left. D51 is the same file as D50; D29 is D18 with one section more. D05, D13, D28, D32, D48 and D49 hold nothing to take.

D01 sqlite traps, D02 strings, D03 sqlite tests, D04 value categories, D05 VENDORED, D06 COMPILER_PIPELINE, D07 BUILD_TIME_SOURCES, D08 TARGETS_P3, D09 TARGETS_P1, D10 TARGETS_P2, D11 spec-harness, D12 TYPED_IDS, D13 AUTH_PROBES, D14 AUTH, D15 gate-speed, D16 replay-defects, D17 warm, D18 alloc, D19 SETTLEMENT_READS, D20 REACH_IN_PARTS, D21 CROSS_CALL_CONSUMES, D22 lowering-quality, D23 WARM_COLD, D24 CENSUS_TOTALS, D25 CHOICE, D26 UI_FRAME, D27 SYNC, D28 sync probes; of 11-29: D29 alloc, D30 c-imports, D31 first-paint, D32 gate-speed, D33 and D34 laws-fusion, D35 lowering-quality, D36 parity-resolve-2, D37 parity-types, D38 replay-defects, D39 wrong-answers, D40 spec-harness, D41 std-config, D42 storyboard, D43 typed-ids, D44 ui-choice, D45 ui-frame-format, D46 warm, D47 wisp; D48 soundness sweep, D49 site tables; of 11-19: D50 and D51 alloc, D52 defects, D53 false-refusals, D54 laws-fusion, D55 layer-commands, D56 lowering-quality, D57 parallel-main, D58 parity-resolve-2, D59 parity-types, D60 parity-values, D61 spec-harness, D62 ui-language, D63 warm, D64 wrong-answers.
