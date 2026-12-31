# Prior work in the `mixed` list, against avra3

Read-only, 12-11, branch pipeline-rebuild at ccef034ee4. Nothing built, timed or run.
A state is from today's source, searched in `packages/avra3`, `std-avra`, `std-engine`, `std-native`, `std-syntax`, `std-c`, `std-ir`,
`std-prelude`, `wisp2`. Numbers are the document's, in its own setting; none is a claim about avra3.
Short names: RM = ROADMAP.md, DOG = DOGFOODING.md, HW = docs/HTTP_WORKING.md, CEN = packages/std-sqlite/src/c/CENSUS.md,
FLAGS = packages/std-sqlite/vendor/FLAGS.md. Patches are under .lead/patches-20261210/. "Not timed" = no number anywhere read.

## First

| # | What | Where | What to do |
|---|---|---|---|
| 1 | A call through a fn value must move the code hash. The old compiler keyed it by the type noted for the box: never stale, but an edit truly reaching 39 of 120 queries moved 118 | RM 3256-3266 (11-12) | avra3 has no general rule: `code_hash.av` follows symbols only, so a fn handed in at run time is in no hash. .328 is that hole, and link/10 closes it for ONE runner by hand. List every question whose body calls a fn it did not name (`ctx`, record fields, parameters), and refuse or fold each. When folding, use the instantiated type, or it over-reaches as before |
| 2 | Three wrong warm answers that a random-edit test did not catch: checks made within 2 s of the write; workers over a shared store; a component whose provider changed | RM 3268-3288 (11-29) | Make each a row of `prove` (wisp/05) before par/10-16 land. Its rows vary cores and edits; its message names no shared store with workers, no wait past the stamp, no provider edit |
| 3 | Frontier: keeping WHICH PART each read named, as columns, gained nothing (still 61 re-checks) and grew the file 63-81 to 96-114 MB. Asking the part only where it moved took 5,999 re-checks to 61 | RM 3329-3340 (11-24) | Lane PAR: add no part column to the new graph. Keep the second half |
| 4 | Whole-file answers made "nothing changed" 28% cheaper (689,807 to 497,234 boxes) and were taken back: an edit in another file then reworked bystanders | RM 3317-3327 (11-26) | WARM and CHECK: put a file answer OVER its item answers, as a stop, never in their place. `library_said` (reached.av:362) is one such answer to look at |
| 5 | Nested lifting: one declaration was read ~28 times in a cold check. Generator runs were 4.8 of 12.5 s | RM 2767-2785 (4888de75) | avra3 already runs generators as native tools, so the runs are paid. Count how often one declaration is handed over in the 21 s of tools before planning more there |
| 6 | A list of hashes holds a box for each: 84,434 hashes were 5 MB, ~60 bytes each. Held as plain words: 16 | DOG 2122-2127 | std-engine holds `List<EngineHash>` in `readers`, `asks`, `beside`, `kept` (engine.av:104-206). par/10 moves them to columns; hold the rest the same way, after confirming that a list of two-word records still boxes |
| 7 | Time a warm edit only with text never seen before. A toggle measured a 225 ms hit where the true edit took 8 s and 6 s | DOG 1898-1905 | REDONE as a rule in wisp/03 and work/01b. Check that each `measure` row writes new text every round |
| 8 | Hold a claim as a count, not a time: one binary read 4.0 s and 6.2 s. Ceilings that only fall, in `tools/work.budget` | DOG 2053-2064 | REDONE by work/01, 01b and wisp/03. Take the old list of counters and the rule "a ceiling may only fall" |
| 9 | A generic fn that nothing calls is never lowered, so every law said while lowering misses it | RM 1240-1253 (09-05) | Same in avra3 (lowers.av:567, "each instance a call wanted"). `avra3 check` (check/01) must say so, or lower one instance over its own parameters |
| 10 | A child that cannot be reaped is said to be "killed by signal 9" | RM 3304-3315 (P1, 11-29) | Still open: std-process/src/process.av:798 and :1360. Generator tools and `avra3 test` run children, so a false "killed" will cost a lane hours. One new `Exit` variant |

## Query engine and store

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A stop hash per reader, so a blank line moves places and not meaning | RM 241-275 | decided 09 | HAS: package.av keeps text apart from place | - |
| A remembered item kept its old place after an edit above it | RM 1188 | found 09 | HAS PART: places told apart; a comment inside a body still types it again (SPEED_PRIOR_ART) | owed there |
| 13 question families, one a declaration; four rounds of batching deleted | docs/MINIMUM.md 9-57 | decided | HAS: `@question` fns over std-engine | - |
| The list of generic instances is the memo itself, no work list | MINIMUM 128 | decided | HAS: reached.av `reached` | - |
| A field default is a declaration of its own | MINIMUM 195 | decided | HAS PART: `fields_defaulted` (avra.av, rule `type_`); own question not confirmed | - |
| Counting a frontier's doubt instead of reading again | par/15 | 2.2 to 0.8 G instructions, 100k questions | LACKS, patch not landed | the old engine had only the part-aware meet (First 3) |
| What a process holds judged as kept | RM 3275 (494f8b5c40) | an unchanged second check worked 7 questions, not 0 | HAS PART: `not_kept`, `vouched` (engine.av); no test of the count 0 found | add "nothing changed works 0" to `prove` |
| A package renamed in its manifest leaves old generic symbols kept | graph/DESIGN.md 151, ticket .63.25 | OPEN since 10-20 | Not known: questions name the package, so a rename asks anew; no test found | one `prove` row |
| Text with a last empty field lost it, so one file was never reused | DOG 766 | found, mended | HAS: answers are encoded by length (std-engine/src/encoding), never split text | - |
| A file is published by rename | DOG 783 | suite binary not runnable in 5 of 6 warm rounds | HAS: image.av:145, objects.av:183 | - |
| Two let-go fixes to cut a test slice's peak | RM 3239-3255 (11-29) | moved nothing: 7,440 / 7,374 / 7,442 MB | NOT NEEDED: old engine | before cutting memory, split the peak by process |
| An id is not a count | DOG 861 | a number that packs small as a count packs badly as an id | HAS PART: frontier columns; widths not checked | par/13 |
| One sweep made by index, not by scanning | DOG 235 | 2,000 hostile heads 5.6 to 0.05 s | Not searched site by site | fmt/05 was the same defect: 60 broken fns 31.4 to 1.28 s |

## Code hash and objects

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A hash names a C fn by symbol, never by its code | graph/ROADMAP.md 199, graph/README.md 228 | known limit | HAS PART: `own_code` folds the C of its OWN package (code_hash.av:51, `c_held`) | REDONE: .305, link/08, meta/12. It was written down before |
| LLVM's version is no part of an object's key | RM 3342-3352 | known risk | HAS: `avra_llvm_emitter` folds version, emitting C and modes (llvm_wrapper.c:559), read by objects.av:135 | paid; a changed LLVM is also refused at load (llvm_load.c:134) |
| Two statics of one name and other content | RM 3342 | true by habit, unchecked | HAS: the object is named by its bitcode's hash (objects.av `object_of`) | - |
| Compiler objects apart from package objects | RM 2160 | 9.2 s off every cold build | HAS: one object a unit, one a C file (std-c/src/object.av) | - |
| A C package compiled a file at a time into an archive, only reached members linked | std-compress/README.md 8-18 | built | HAS: std-c/src/library.av `CLinkage.Linked` | - |
| A default engine that lists every question | link/09 | 124 of 133 hashes moved by one edit | LACKS, patch not landed (.292) | same disease as First 1, by another road |

## Memory and machine code

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Parameters are lent; counts were 41% of own time | RM 1007-1134 | ceiling 22.9%; later landed | HAS: std-native/src/memory.av | - |
| A field of `self` held across a call that cannot reach `self` | RM 3387 | ~184 M counts a cold cli build | HAS: `root_handed` (memory.av:1062) holds only where the call is handed the root | paid, but a root lost at a load still counts; count it once on avra3 |
| A dying box reused; box and cells in one block (R1, R2) | RM 2791-2800 | landed 09-23 | HAS: memory.av (moves, reuse) | - |
| Records of numbers in registers (R4) | RM 2803, ticket .34.6 | landed; cli check -8% | HAS PART: std-ir `Layout.Fields`, layouts.av:22; numbers, truths and plain enums only | - |
| Such a record laid inside the box holding it (R4b) | RM 2806, .34.10 | 1.28 to 1.09 us a request | HAS PART: lists by stride (lowers.av:1424); fields that hold text stay boxed | - |
| A callee may take over a dying argument (R3) | .34.4 | landed | HAS: consuming seats, memory.av ~330 | std-avra's lowering names none: searched "consum" and "SeatMark", no mark found, so whether avra3 ever marks a seat is unproved |
| `once` values never counted | RM 189-203, HW 933-957 | 410 to 238 M counts; 2,066 to 2,028 ns a head. First try broke: clones corrupted | Not found for `once`; literals are (memory.av:88 `immortal_regs`) | small; mind the failed first form |
| Frame taken out of `array_get_owned` | RM 204-232 | refuted: nothing gained | NOT NEEDED | do not try again |
| Append in place through a local | DOG 255-273 (09-23) | 100k appends 13.7 to 0.001 s | HAS: `extend` in std-prelude/verbs; memory.av | through a field or `Cell.get`/`set` it still copied (20k = 0.45 s) |
| `push_all` on a list | RM 3524 | a no-op walk was quadratic without it | HAS: List `extend`. `Cell.extend` pushes one by one | `Cell.extend` in place |
| Grouping copied 76 M elements in a cold check | RM 3836 | measured | HAS: `grouped_by` fills cells | - |
| Path writes must be opened before the reuse pass runs | DOG 515-545 | sweep 7.5 to 25.6 s, mended to 6.87 | HAS: `avra_slot_unique` rows in lowers.av | - |
| A record read from a slot and held over a write clones it | DOG 549 | two 13-field clones a request | Same rule of the language | look in `--time` clones if any |
| A fn answering two values in registers | RM 3474 | wanted by the generated parser | HAS in effect: a record of two numbers rides registers; not with a generic `T` | - |
| Hoisted literal bytes | HW, RM 3011-3055 | 17 of 90 ns | HAS: literals laid as data (lowers.av:2286) | - |
| Every frame touches each page it opens | CLAUDE.md "A FRAME NEVER SKIPS" | decided | HAS: llvm_wrapper.c:339 | - |
| Multi-way choice as a jump table | CLAUDE.md IR rules | built | PART: the back end emits it (llvm_emit.av:213), std-avra's lowering never makes one (only lowers.av:6860 reads it) | a `match` is a chain of tests today; not timed |

## Front end and generators

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| One precedence level costs ~9% of a compile | RM 156-182 (09-07) | old parser | NOT NEEDED: tiers in one fold (avra.av `TIERS`) | - |
| Native generator runs | RM 2767-2785 | planned; win at most 4.8 s, 5% of check CPU | HAS: generators.av tools | REDONE in full; its five debts follow |
| - a run past its budget is refused, the same everywhere | RM 2775 | decided as part of the language | LACKS: no step limit in generators.av; "budget" there is cores | a generator that loops hangs a build |
| - a run reads other declarations while running | RM 2781 | owed | HAS: all asks handed as data, asked again (generators.av:237) | - |
| A generated fn called from another file was undefined | repro/derive-free-fn-cross-file/README.md 12-95 | 16 of 16 failed in the old compiler | Not run. lead/05 ("a call never vanishes") makes it speak | run that folder once with avra3 |
| A `grammar`/block rule tried as two branches on one keyword | CLAUDE.md grammar laws | decided | HAS: predict.av picks by what may follow | - |
| A body of broken text costs far more than its size | - | - | HAS: fmt/05 landed, .310 closed | - |

## Language and sugars

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A map from a comprehension `{k: v for ..}` | RM 3481 | wanted by std-avra's own types.av and lowers.av | LACKS | sugar; two sites |
| `"x".repeat(n)` | RM 3489 | wanted | LACKS: none in std-prelude/verbs | one fn |
| `strip_prefix` verbs | DOG 1036 | 35 sites in 8 packages | HAS: std-prelude/verbs | - |
| A record mark on its own line | RM 3494 | wanted | LACKS: rule `field` is `annotation* word` with no break (avra.av) | one word of grammar |
| Statements spliced mid-block | RM 3502 | wanted | Not checked | - |
| A C fn taking any number of arguments, called by a fixed shape | CEN 446-502, RM 1948 | wrong number on arm64; refuse for good | Not found: "variadic" is in no file of std-avra | the header reader knows it (std-c/src/declared.av:47) and nothing asks it |
| C's `int` read as 64 bits turns -1 into 4294967295 | CEN 600-641 | 226 fns, 19 of 59 out-seats | HAS: `i32` (std-avra/src/layouts.av:329) | - |
| An Avra declaration of a C fn held to the header | CEN 72, 743 | keeper asked for | PART: std-c/src/header.av reads the declarations; used only inside std-c | join it to `extern fn`: kills both rows above |
| Text with a zero byte crossing to C | RM 3122-3212 | owner decided 09-07 | HAS: llvm_emit.av `crossing`, `inert` | - |
| Every refusal has help, a witness, a test | docs/VOICES.md 11-37 | 315 kinds, 281 witnessed, 280 with help, 12 fixes | PART: ~98 `help:` lines in std-avra; tests/voices_spec.av; no list of kinds, no machine fix | owed with `avra3 check` |
| 74 idiom rules found by the compiler, baseline by site | DOG 28-190 | built | LACKS: no rule engine in std-avra or avra3 | owed before the old compilers go |
| The rules of `pure` and `memo` | RM 1606-1626 | put to the owner | LACKS | - |

## Std library, HTTP, SQLite

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| HTTP: heads, requests, routes | HW 1893 | 2,045 ns a head; 102-118k requests/s one core; 300 routes 23,427 to 346 ns | std packages stand; never measured as avra3 builds them | one `measure` row: the best check that avra3's code is as fast |
| HTTP/1.0 answers sent in chunks; recursion a byte deep | HW 1731, 1914 | undecided (.1.16, .1.17) | untouched | owed |
| A stale connection closes a stranger's | HW 102 | found; numbered handles owed | Not checked | owed |
| A bound tested after the work | HW 218-250 | 680 KB against 52 MB kept | HAS: std-process reads one byte past | - |
| SQLite's own C compiled with 3 words refused | FLAGS 84-209 | auto-init and depth 0 crash; URI names out | HAS: std-sqlite/avra.toml:20-48, depth 1000 | - |
| SQLite's compile | FLAGS 19 | 12.5 s, 2.2 MB, clang 21 | HAS, kept by std-c's question | counts once in a cold store |
| SQL checked against the schema while compiling | RM 1663-1704 | decided later | Not searched | - |

## Tools, tests, measuring, UI

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| 1,215 small programs (folders, counted today), each one law, run in one go | tools/program-refusals/README.md 3-18 | built, words pinned (`PIN=1`) | LACKS: no `avra3 test`; `prove` takes written programs | lane TEST: take these folders, do not write new ones |
| A test stands where the real thing stands | DOG 1789 | 44 of 44 green while every real run failed | a rule | `prove`'s two `compiler` rows have run over stand-ins alone |
| Suites listed by hand missed whole packages | HW 166, 1681; DOG 65 | net and http never ran; 71 sites unseen | HAS PART: wisp2 `affected` | lane TEST: find by looking, say how many |
| Dumps of every stage compared to a saved text | std-avrac/tests/fixtures READMEs | `avra tapes` | NOT NEEDED: avra3's specs | - |
| UI board: one page, the same in a browser and a terminal | tools/ui-board/README.md | built | NOT NEEDED now; see WIP_PROJECTS.md | - |

## Wrong or stale, seen on the way

- packages/std-sqlite/README.md 11: "84 of 357, a `mut` seat is refused". `mut` seats of C fns landed since (HW 1324).
- RM 3342-3352 (LLVM not in the key) and RM 3387 (`self` field) are paid in avra3, as shown above.
- RM 3804 and 3816 say the same thing twice.
- RM 1822 "a manifest says what to link, never how to build" is answered by std-c.

## Read

All 29 files of `mixed.list` were read whole; none stopped part way. avra3's own source was searched, not read whole; "Not checked",
"Not searched" and "Not run" above mean just that. CLAUDE.md, CODING_GUIDELINES.md and docs/LIBRARIES.md are mostly rules; only what they say was
built or measured is here.
