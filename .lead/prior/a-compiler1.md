# a-compiler1: what twelve compiler documents already hold

Read 12-11. Nothing was built or run. The state of avra3 was read in its source; where a search found nothing, what was searched is said.

Short names: COMP = docs/2026_09_21_COMPILER.md, REUSE = docs/2026_09_23_REUSE_IN_PLACE.md, TOWN = docs/2026_09_26_COMPILER_DB_TOWNHALL.md,
DB = docs/2026_10_06_COMPILER_DB.md, HAND = docs/2026_10_06_COMPILER_DB_HANDOFF.md, SEAMS = docs/2026_10_06_PIPELINE_SEAMS.md,
PIPE = docs/2026_10_11_THE_PIPELINE.md, MEM = docs/2026_10_15_MEMORY_AND_REPRESENTATION.md, WARM = docs/2026_10_30_HANDOFF_WARM_EDIT.md,
RC = docs/2026_11_14_RC_CELL_SETTLE.md, LENT = docs/2026_11_15_LENT_ACCESSOR_INLINE.md, PROC = docs/2026_09_04_STD_PROCESS_RESEARCH_supervision_pipelines.md.

Every number is the OLD compiler's, on the machine and program named. None is a claim about avra3.
"Searched" = a grep of `packages/{avra3,std-avra,std-engine,std-native,std-syntax,std-c,std-build,std-ir,std-test,wisp2}` and `runtime/`.
What `.lead/SPEED_PRIOR_ART.md` has is not said again.

## First

| # | What | Where | avra3 | What to do |
|---|---|---|---|---|
| 1 | **A `Result` with a `bool` or `float` side needs no box.** 105.4 -> 81.4 instructions a call, -22.7% (Mac, 5 M calls) | REUSE:1439-1532 | LOST. `std-avra/src/layouts.av:127 side_word` answers none for `.Truth` and `.Real`, so it is boxed. avra3's own packages write `Result<bool,` 217 times (tests included) | The smallest piece here. Say 0 for both, on the `Result` side ALONE: the same for enum payloads broke a generation then (REUSE:1466). Prove by two compilers in a row |
| 2 | **An independent checker of the counts**: reads the memory pass's output and refuses a wrong retain or release. It caught all 3 planted bugs; +23.2% on `check cli`, so behind a switch | REUSE:2223-2357 | LOST. Only `std-avrac/src/compiler/soundness`; `AVRA_SOUND_CHECK` is in the runtime's settings and nothing new reads it | Write it over `std-ir` before work/06, the rule `reads`, link/10 and `.307` land: each changes who owns a box, and today only a wrong program says so |
| 3 | **Growing a list held in a FIELD copies it.** The reuse reaches a bare local and a cell, never a field or a value at a body's tail. Four probes show it | REUSE:1084-1113 | Same gap: `std-native/src/memory.av:1575 handover` knows an owned register or a refilled cell | REDONE: the draft `inplace` (09-12) and work/13 (a file's lists grow in place) go round this. Take the four probes as its spec, and mend `handover` once instead of one list at a time |
| 4 | **Bodies only a `once fn` reaches, compiled for size.** Compiler 8.57 -> 7.34 MB (-14.4%), cycles -6.7%, instructions +1.4% | REUSE:687-782 | LOST. `avra_llvm_set_cold` stands in `std-native/src/c/llvm_wrapper.c:368`; no `.av` of the new packages calls it | For WORK, beside the leaves' rule (11.3 -> 7.4 MB). It bears on cold's machine code and link: measure both. A program with no `once fn` gains nothing |
| 5 | **A question lists what it read itself, never what those read.** Flattened: 33.3 M edges where 13,578 were direct, 4 GB; cold cli +62% | HAND:168-174; TOWN:2406 | The traces list direct reads. Frontiers and asker lists keep the reach beside them | REDONE by par/10-16 and meta/15, 17-20. Take the sizes to check against: 70,015 questions, 5.3 M edges, median 3 reads, longest 41,435 (DB:1485, 1509); 74 B an edge then |
| 6 | **The library as one compare.** An answer that read only `@std` is proven by one look; one revision a tier | DB:550 | LACKS (searched `durab`, `tier`) | For PAR and META: the edit of a tool's body that looks at 108,673 answers for about 70 worked. Beside it: one hash a distinct read list a run (DB:551) |
| 7 | **What a code hash must fold, and an attack for each way a fn is reached**: direct, closure in a record, fn value passed, `dyn`, generic, const, runtime C row — each seen failing with its fold off | DB:522-543 | PART. `code_hash.av` folds cycles, statics, a package's C; a runtime row by its NAME only (`:4-6`), so an edit to `runtime/*.c` moves no hash | REDONE by link/07, link/08, meta/12 and `.305`. Take the seven cases as one spec file, and decide the runtime's C in words: folded, or why not |
| 8 | **Never keep a position.** A place is (token, offset in it), turned into a line when it is printed; findings are kept as data. Comment edit of the cli 5.0 -> 1.64-1.79 s with the rest of that set | WARM:257-264, 312-333 | PART. Items stand by name and reparse is in; a frame's place folds to nothing in a hash. Kept findings are not: check/09 `Said` is "later" | REDONE by `Said`. Take the identity and its 5 cases (`std-avrac/src/compiler/token_place.av`) before choosing another form |
| 9 | **A test runs again only where a read of its answer moved**; what it reads outside (files, clock, network) must be declared | DB:195; COMP:392 | PART. `std-build/src/test.av` keeps one that ends the same again; test/03 refuses to keep one that looked at nothing known | REDONE by lane TEST. The open word is the owner's since 09-21: may a suite say it is hermetic, and is there a switch to run it anyway |
| 10 | **An answer moving out of its own cell takes no count.** 22.7 M of 61.6 M such pairs in a cold cli build (Linux). The rule is written out | RC:26-52 | Not seen. `memory.av:499` empties a cell only at a hand-over to a reusing twin; a load that is the body's answer is retained, then the cell released | After item 2. One rule in `memory.av`. The other shape is 780 sites of 98,955 and was DROPPED (RC:54-73): do not write it |

## Memory: who owns a box

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Text and octets are one kind of box | REUSE:8 | decided and built 09-23 | HAS: `std-ir/src/rows.av`, twins between the two | |
| A row that may write its first seat where nobody else holds it | REUSE:22, 167 | built: 100,000 appends of text 385 -> 4 ms, list 13.7 s -> 1 ms (Mac) | HAS: `memory.av:477-500`, `rows.av:5881 rt_reusing_twin` | the held list: First 3 |
| An append of nothing shares the box | REUSE:18 | built | not looked up | |
| The box's real size asked on the slow path only | REUSE:1041-1142 | built: 1,086 -> 790 instructions a turn. Asked on the cheap path: REFUSED, 3.6% dearer | HAS: `runtime/avra_runtime.c:2027 sized_moved` | |
| A seat that takes ownership, inferred | REUSE:1668, 2541-2729 | built, then under the noise: 878.8 against 878.4 M | DEAD CODE: `memory.av:77-150` and `native.av:49` read `SeatMark.consumed`; nothing in `std-avra` sets it | take the readers out, or say why they stay |
| A call counts its argument only where it is also handed the root it was read from | REUSE:1542-1644 | built: check cli -4.1%, a request -1.2% | HAS, wider: `memory.av` `roots_of`, `quiet` | a trap with it: a load whose source is not known must count (REUSE:1569) |
| A cell of borrowed values | RC:75-88 | not built; about 25 M counts (cold cli, Linux) | LACKS | after First 10 |
| Counts by reason | RC:90-108 | measured, 1,364 M retains: owned twins 54.0%, rows that keep 26.7, owned loads 5.2, held views 2.7, yields 2.1, cell stores 1.4, early answers 1.2 | PART: `memory.av` `noted` names the reasons; nobody has this table for avra3 | WORK: one run before choosing the next rule |
| An answer lent to the caller | RC:110 | DROPPED, 0.9% of counts | NOT NEEDED | |
| A keep that moves its value | RC:118 | CLOSED, nothing left to gain | HAS: `memory.av` `moved_into`, `rt_moving_twin` | |
| Every program test run under the guard, and 0 bytes live at its end | REUSE:1912-2056 | built: found 2 leaks at once; +76% wall, nearly all in starting processes | LACKS in `std-test` and test/03 (searched `AVRA_SOUND`, `RC_GUARD`); old home `cli/src/stage.av:65` | TEST: opt-in, after `avra3 test` lands |
| Accounting off unless asked | REUSE:654 | built, part of -6.4% a request | HAS: `[build] instruments` (`wisp2/src/commands/budget.av:191`) | |
| A box filled where it is made | REUSE:654-668 (a reply as one gathered box) | built by hand for one case | work/06, on hold | the general form is work/06's |
| Passes run to a bounded fixed point | MEM:86 | proposed | not looked up | |

## How a value is laid out

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Small records carried by value | REUSE:204-253 | built: check cli 7.71 -> 7.10 s (Mac) | HAS: `layouts.av record_declared`; fields int, bool, bare enum; no `float` | a `float` field: not measured |
| An enum with no payload is its tag | REUSE:299-330 | built, -7.5% instructions | HAS: `layouts.av enum_declared` | |
| An enum of one word a variant, by value | REUSE:553-599 | built | HAS; a generic one is always boxed (`layouts.av:95`) | generic ones: nobody has measured |
| A `Result` in registers | REUSE:601-627 | built, -0.4% | HAS: `layouts.av result_layout` | First 1 |
| A bare enum's absence is a spare tag | REUSE:909-1037 | built, binary -0.24% | HAS: `layouts.av nullable_laid` | |
| A flat record as an enum's payload | REUSE:2394-2478 | built: 500.4 -> 12.1 M in its bench | HAS for a record of one field; wider is boxed | |
| A nullable record of several words | REUSE:441-498 | built inside a parent record | PART: a one-slot box (`BoxKind.Slot`) | count them before doing it |
| A layout fact never changes once read | REUSE:2070-2189 | built, +0.6% | NOT NEEDED: a layout is an answer of a question | |
| A list's element type decides its cells | MEM:55 | decided | HAS: strides (`std-ir/src/rows.av`, `stride_spec.av`) | |

## Machine code

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Fns of the same body folded by LLVM | REUSE:1264-1348 | built: binary -2.41%, build +0.21% | PART: on at any level above 0 (`llvm_wrapper.c:1900`), within one object; avra3 has an object a unit, so it finds little | same bitcode is compiled once, but each copy is still linked; 1,425 such bodies, about 86 KB, were left then (REUSE:1366) |
| `defer` with no closure | REUSE:1166-1231 | built: 1,195 -> 526.8 M | HAS: `lowers.av:2485-2530` | |
| A closure that captures nothing is static | REUSE:1829-1898 | built: 605 -> 210 M | HAS: `lowers.av:4109` | |
| Literals of constants as data, copied at the first write | REUSE:500-531 | built | PART: WARM has "consts as data" next | the copy at the first write is the half that traps |
| Text built piece by piece in one buffer | REUSE:277 | built | HAS: `lowers.av:2096-2110` | |
| The runtime's hot leaves inlined | REUSE:391-426 | built: -11.5% instructions, binary +29% | HAS: `avra3/src/image.av:259` | REDONE: the rule `reads` cuts that 29%. The old price is here |
| Level 0 against level 1, whole run | LENT:20-22 | measured: 219.9 against 176.4 G (checking std-relation, Linux) | level 2 alone | adds to prior art's first row: level 0 runs 25% more |
| A codegen unit a fn | COMP:516 | REFUSED then, about 30 ms each | taken by avra3, for warm edits | prior art §5 says it |
| `ld -r`, no driver | COMP:519 | 8 and 5 ms | link/04 | prior art |
| A file's source places in the link's order | COMP:208 | law: the same program in the same order | HAS: two compilers in a row are compared | |

## Store and engine

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| What a recorded read costs | TOWN:1758-1786; HAND:80 | measured: not recorded 117-137 instructions, again 300-330, a new one 1,830-2,050; law: at most twice a bare read | not measured | META, PAR: one micro-bench, the same three rows |
| A table a question under way, for its reads | TOWN:1799-1832 | REFUSED, +14.9%; one stack saved and restored, +0.36% | not compared | look before changing how reads are gathered |
| Text for a trace built only when tracing | TOWN:1691 | built, -0.7% | `engine.av:1179 traced`; callers not checked | |
| Buckets of a name index move one at a time | DB:1235-1246; SEAMS:213 | -38.6% list writes, -20.9% reads | HAS: `std-engine` relations | law to keep: an EMPTY bucket that was read is a read |
| Two names joined by "." as a key | TOWN:2856 | a defect: two keys met | HAS: arguments are laid in fields | |
| A refusal or a half-done answer is never kept | DB:73; COMP:277 | law | HAS: `not_kept`, meta/12 for inputs | |
| Two values for one key is a defect, said | DB:563 | decided | PART: `std-engine/src/audit.av` works a sample out again; only `avra2` runs it, avra3 never calls it | CHECK or WISP: let avra3 run `audited` |
| Why was this worked out | DB, HAND:129-143; TOWN:2793-2913 | decided, and it never writes the store | PART: `std-engine/src/why.av` (`why`, `moved_reads`, `read_by`) stands; no command of avra3 asks it | one flag. It names what woke a leaf in every lane's hunt |
| Ten revisions kept to go back to | DB:574 | decided | PART: the newest frontier and the one before | NOT NEEDED: the goal wants less kept |
| zstd, a dictionary a family | DB:462-472 | decided | LACKS | prior art |
| How deep a chain of changed segments may be | DB:462-472 | at most 2 | HAS in kind: `frontier.av`, compaction | |
| An old store is slower | WARM:389 | measured: up to 4 times | HAS: compaction aside | |
| A store after a trap or a full disk | WARM:390 | was poisoned | wisp/05 stops a build at 25, 50 and 90% | REDONE: add a full disk |
| An empty answer read as none | WARM:395 | defect | not checked | one case of `std-engine`'s spec |
| Edits built against an empty store | DB:436; COMP:158 | 62 builds | HAS: 231 edits a landing, `warm_spec.av`, seeds | REDONE by `prove`. Two laws: refuse a run that held nothing (22 were green at held 0 of 6, COMP:235); "right" is not "held" (25 of 292, COMP:236) |
| A solved cycle whose answer shrinks | DB:845 | a defect | HAS: `engine.av:1156-1173` | |
| One index of who read what, a run | WARM:234 | built: 7.6-8.1 -> 1.9-2.4 s on an old store | HAS: the frontier's readers | PAR A lays it in columns |
| An input looked at once a run | DB:1156-1171 | hashing 1,513 sources 40 ms, a stat each 3.2 ms; 85,647 system calls for the store | HAS | prior art (one disk call a directory) |
| BLAKE3 over SHA-256 | DB:1168-1169 | decided; 362 against 216 MB/s | not looked up | |
| A process that stays | DB D7; COMP:523 | REFUSED by the owner | — | prior art §4 |

## Speed of an edit, a check, a cold build

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Owner's limits of October | DB:36-50 | unchanged check 60 ms, one edit 300 (aim 150), build 500 | replaced 12-10 by 100 ms | |
| A command opens one workspace | TOWN:1653-1666 | built: cold cli check 590.7 -> 338.7 G, peak 1.95 GB -> 816 MB | HAS: one engine a run | work/07 counts what runs twice: the same hunt |
| A name found by index | TOWN:1690 | built, -15.3% cold | HAS | |
| A value held past its last read copies on the next write | TOWN:1907-1917 | 220 M elements copied, 103 -> 2 s | the hazard is the language's | WORK: look for it first when a family passes N |
| A map got, tested, set: cloned each time | COMP:261; WARM:398 | a third of one run's samples | HAS in the language: a write through `get` is one probe | same |
| A memo dearer than the work | COMP:242, 520; WARM:276-289 | 3 tried, all slower | — | a test for any new kept answer: cost of keeping against working |
| Comment above 1,000 generated types | DB:968 | 603-612 ms | not measured | a row for `measure`: comment edit, generated file |
| Time grows with N, counted | MEM:129 | rule: 1k, 10k, 20k, and a ratio refused | PART: `wisp2/src/commands/scaling.av`, `.lead/bin/grow.sh` | REDONE by WORK W8; its bound hid a quadratic for months because the bench capped at 64 |

## Tools, gates, tests

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| `fmt(x) == x`, byte for byte, every file | PIPE:388; COMP:492 | law; running `fmt` twice hid every lost comment | fmt-lane compares file by file | REDONE by FMT: keep this as its gate, never "twice is the same" |
| The runtime's C broken a line at a time; some test must fail | PIPE:395 | built | LACKS; branch `wisp/mutations` stands | REDONE in part by wisp/04, which only runs the tests |
| A program that spawns nothing links no scheduler | PIPE:391 | built | HAS in the link; `pool_words` (`image.av:173`); no gate seen | a row of `measure` (size) |
| Never judged by the compiler under test | PIPE:412 | law | in WISP2.md | |
| Limits only fall, a machine each | PIPE:455-469 | law | WISP2.md, `budget` | |
| Two compared files are never cut short | PIPE:505 | law | — | for `prove` |
| A budget that cuts work must say so | PIPE:590-611 | a derive was dropped in silence | generators answer or refuse | |
| Self-build on 4 Linux cores | PIPE:488 | 508 s: lowering 368 | 151-179 s, 3 cores | |
| A phase timed by running it N times in one process | COMP:168 | built | LACKS (searched) | useful for `print` and `parse` hunts |

## Language, grammar, how a feature is added

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A new statement is one file, not 7 and 9 shared edits | SEAMS:13-17, 521 | measured: about 23 registrations | PART: one form a construct in `std-avra/src/avra.av` with its constraints; its lowering stands in `lowers.av` | |
| A field is its label in the grammar; roles; parts derived | SEAMS:90, 131 | proposed | HAS: `std-syntax` forms, `@derive(Parts)` | |
| A refusal as a declared thing, with its help and its proof | SEAMS:332, 438 | proposed | PART: `voices_spec.av`; no `@runs`, `@refuses` (searched) | check/09 is near: read SEAMS:332 first |
| A list kept by hand beside an enum is refused | SEAMS:416 | proposed | PART: `hand_kept_spec.av` | |
| Farthest failure of a parse | COMP:390 | proposed | NOT NEEDED: branches are told apart ahead (`std-syntax/src/predict.av`) and a failure has its place (`failures.av`) | |
| A failure carries where it rose | TOWN:2524-2625 | designed | not looked up | |

## Std library

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Children ended with TERM, a grace, then KILL | PROC:437 | verdict: build | HAS: `std-process/src/process.av:742-912` | |
| Start, and wait till ready | PROC:209, 454 | build | HAS: `Ready` :127, `start` :757, `serving` :943 | |
| A pipeline answering each stage's end | PROC:592 | build | HAS: `Pipeline` :964, `PipeOutcome` :967 | |
| A runner that can be scripted or only planned | PROC:878 | build | PART: `host`, `scripted`, `plan` (:1608-1657); no record and replay | |
| A command as a literal, each hole one word | PROC:970-1043 | build | LACKS in `std-process` (searched: only `cmd(tool, args)`) | |
| A service as a declared component | PROC:205-299 | build | LACKS there | WIP_PROJECTS has services |
| What a command reads and writes, declared | PROC:757, 802 | build | LACKS in `std-process`; a build's own C tools are inputs (meta/12) | same want as First 9 |
| A request | REUSE:629 | measured: 5.40 -> 1.70 µs, 146k -> 330k a second; C does 1.14 M (Mac) | not measured under avra3 | a row of `measure` once avra3 builds `@std/http` |

## Where SPEED_PRIOR_ART is short

- "Small readers inlined before counts are placed ... carried bodies are inlined after" is right; LENT:88 adds the order decided: try the linker's own inlining first.
- It says COMPILER_DB, THE_PIPELINE and COMPILER.md were not read whole. They are now. No row of it was found wrong.

## Files

Read whole, 12 of 12: the twelve named at the top. Not read: none.
TOWN and parts of DB say what later parts of the same file, or DB itself, replaced; only what still holds, or has a number, was taken.
Rows marked "not looked up" or "not checked" are just that.
