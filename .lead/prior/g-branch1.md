# Prior work in the g-branch1 list (read 2026-12-11)

82 documents that stand only on branches. Each is named here by a short word; the branch and path of each are in the last
section. "avra3 today" is from reading and searching the tree on 12-11 (HEAD 7e79c64043). Nothing was built or run. "Searched"
means grep over `std-avra`, `std-engine`, `std-native`, `std-syntax`, `avra3` (src). Paths without a prefix are under `packages/`.

## First

| # | What | Where | What to do |
|---|---|---|---|
| 1 | A generator under avra3 is not told a type's body, a field's default, or any `///` text. It gets none and says nothing. Readers that break without a word: `std-config/src/config.av:99` (no body: it makes nothing, so `App.load` does not exist), `std-db/src/db.av:426` (a draft's default is dropped), `std-validate/src/derive.av:356` (field descriptions empty). | ANN-DOC:5-15 is the same loss, fixed in the old compiler 10-21 | Ticket avra-kkm3 is open and names ui, validate and relation; add config and db to it. Write the fields in `std-avra/src/meta_literal.av:100-196`. Use ANN-DOC's case for docs: an annotation holding a `quote` must not take the doc from its declaration. `meta_literal_fields_spec.av:75` lists what is missing. |
| 2 | Reads of a whole list of names made most of the graph: 2.27 M of 5.31 M edges were name buckets, and one kind of kept-signature read was 1.33 M of 1.38-1.55 M reads an edit. | DBM:67, 127-130, 310-320 | REDONE by check/02 and PAR. Before more work on columns, count avra3's edges by question, the same way. If a few questions hold most of them, ask those by name and the graph shrinks at its source. |
| 3 | Reading a kept answer's recorded reads first helps one edit and hurts the common one. Changed descriptions: 41.1 -> 17.5 s. A plain body edit: 5.0 -> 7.5 s. Ruling: use the list only where the answer will not stand. | DBM:505-538 | PAR's 10-16 have the same shape ("an edit +10%"). Time a plain body edit and an interface edit apart; do not land on the second alone. |
| 4 | A question whose body starts a task is refused by name (owner, 10-06). Reads made inside the task reach no asker. | DB01:226-239 | LACKS: no refusal in `std-engine/src/engine.av` (searched `task`, `spawn`). Add it. `std-avra/src/parks.av` already knows which bodies wait. Structured children are ticket avra-8sb5.57.187. |
| 5 | An input that changes while a question runs: run it again, at most so many times, then a named error; never a mixed answer (owner, 10-06). | DB01:226-239 | PART: `engine.av:571` drops the stamp when one file moved while it was read. Nothing checks that two files were read at one moment. Harmless for a build (the next one mends it); owed before the engine serves a running program. |
| 6 | Code hashes kept across a signature edit: the fold through a signature edit was finished and proved (14.97 -> 10.46 s; program walk 2.19 -> 0). | CODEHASH:5-13 | REDONE by link/07 and the code-hash mends. Take its proof, not its code: `tools/witness_shape_fold.py`, 5 seeds of 24 edits, and its named hole (an old body naming a moved declaration). Branch `final/avra-lane-code-hash-3`. |
| 7 | Documentation for Avra was designed, measured and ruled on by the owner. None of it is in avra3. | VISION:33-44; DOCDB:25-208; SHOW:78-420 | When docs start, begin there. Settled: no `@param`; examples teach and prose does not; an example runs in its subject's own module; `check` and `build` never compile one. Do not research it again. |
| 8 | The iPhone work is on `ios-spike`. The trunk took the differ, the native facts and the lowering memo; not the host (1,406 lines), the bench or the pool of rows. | BENCH:591-611, 659-721 | Nothing now. When UI restarts, take the host's numbers as given and build PLACE next (about 110 of 647 lines; 1.5 -> about 0.35 ms a scroll step). It was never built. |
| 9 | The graph product is on `feat/graph-selection`: 638 files against 45 on the trunk, last touched 11-03. | GHAND:13-22, 71-75 | Do not start it again from the trunk. Whole-question answers were 2 of 36; the causes and what was tried and dropped are written down. |
| 10 | A refusal case must assert the words, not the code: a code can be right for the wrong reason. (The suite of refused programs itself is in `mixed.md`.) | VISION:1589-1597; REFUSALS:3-21 | A rule for `avra3 test`'s refusal cases: pin the words. avra3 has no codes, so it does this already; keep it so if codes come. |

## Engine, store and edits

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Size of the old graph, check of the cli | DBM:41-47, 79-85 | 70,015 cells, 5.31 M edges, 37.2 M reads; 74 bytes an edge; 445 MB of 1.87 GB (EPYC, 10-06) | other shape: traces in the store, `frontier.av` | a yardstick for PAR's columns |
| Edit by part | DBM:190-240 | load 1.8-1.9 s, admit 1.1, analyze 0.5, lower 0.75, keep 0.18; wall 4.7-4.85 | a compiler leaf edit 2.9 s (README) | - |
| Load grew with files held, whatever was edited | DBM:243-262 | about 4 ms a file: 6 ms at 4 files, 3.3 s at 867 | HAS PART: `frontier.av` walks what it holds | PAR; `grow.sh` watches it |
| The same edit 10 times slower in two weeks | DBM:173-184 | 0.5 -> 4.7-7.2 s, 09-21 to 10-06, no test failed | `wisp2 budget` judges time, memory, disk | keep the budget on edits, not only cold and no-op |
| Files nothing reaches parsed on each run | DBM:285-364 | 13 -> 3 parsed; 4.7 -> 3.7 s | HAS: only what is reached is read (`reached.av`) | - |
| A compile-time run keyed by whole files | DBM:314-318 | 12 files' keys moved by one literal | HAS: check/04, a tool by its own code; `generated_spec.av:753` | REDONE, landed |
| Built-in names filed under "file 0" lost what was held | DBM:382-390, 452-466 | 40 -> 7.2 s | NOT NEEDED: names are placed by package and path | - |
| Two roots shared nothing, the key held the root | DBM:397-401 | measured | HAS: one store, files by package and path (`store.av`) | - |
| Order of built fns followed the store's state | DBM:440-450 | warm and cold binaries 4.77 MB apart | HAS: every landing compares with an empty store | - |
| A kept verdict carries its run's reads | DBM:468-503 | 4 wrong records -> 0; +0.37% bytes | HAS: a trace holds its reads (`engine.av:98`) | - |
| Work thrown away is printed nowhere | DBM:243-262 | 4.5 s said of 8.5 s | PART: W8, work run twice | lane WORK; count it in `--time` |
| Keys by bytes, never by a hash | DB01:115-118 | decided 10-06 | NOT NEEDED: 128 bits of blake3 (`hash.av:13`) | - |
| A frame left by a failure is closed | DB01:91-93 | built | HAS: `framed_off`, `engine.av:850` | - |
| Engines made and dropped free themselves | DB01:145-153 | 20,000 leave 1.6 MB | PART: live answers are `once fn` tables for the process (`marks.av:129`) | matters for suites of many engines: `avra3 test` |
| Cost goals for one read | DB01:324-330 | 938 -> 350 instructions | not measured | lane WORK |
| Held answers let go by a clock | HELD:11-39; MEMHUNT:9-15 | cold check 2,344 MB at peak, 1,401 in lists; nothing held: no end in 15 min against 63 s. 64 MB: half the memory, warm build 73% slower. A two-age form landed in the old compiler 11-30 (25292bde92) | LACKS: every answer is held to the end | as `e-lead1.md` says: not now. No single size was found; the sweep never ran |
| A no-op | DBM:238 | 0.125 s and 0.1 ms a file | 62-124 ms on the compiler | - |

## Building and proving the compiler

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Two generations the same | GATE2:13-14 | 94,636,304 bytes, 185 and 170 s, 11-16 | HAS, each landing | - |
| A seed that is the tree needs no self-build | BOOT:19-38 | 57-110 s against 57 + 880 + 856 | PART: `./conjure` builds the tree once with the seed (`with=build/avra-seed`), always, and never a second time | skip the one build where the seed is the tree, when `wisp2 seed` is made |
| Four builds at once over one store | OPSGATE:9-10 | 213 of 640 "could not be placed"; never run again alone | `image.av` `renamed` | a case for TEST: many builds, one store |
| One method filed twice, the link refused | OPSGATE:12 | a `dyn` grow, 11-16 | HAS: filed once (`lowers.av:7494` `first_filed`) | try the old program `borrow_dyn` |
| A failed run in a forked child went on into the parent's work and hung | GATE3:15-16 | given to no lane | PART: a core leaves by `avra_cores_leave` (`parallel.av:47`); a body that fails between was not traced | one case: a question that traps on a core |
| A whole suite under the soundness check | GATE3:14 | past 12 GB | no such check | - |
| A mac's tar carries `._*` files that break a build | LINUX:17-18 | found | not searched | when the seed goes to Linux |
| Benchmarks: C as floor, Go as goal | BENCHES:10-15, 161-184 | 2x time, 3x bytes; ping-pong 2.6x Go, over | HAS: `benchmarks/bench.toml`, run by the old tools | wisp2 `measure` should read the same file |
| Refused programs as folders, words pinned | REFUSALS:3-21 | built | LACKS | in `mixed.md` already |

## Language

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `==` by parts | EQ:34-77 | prototype 10-06, held for the owner; landed later, maps refused | HAS: `lowers.av:3404` `same_value`, maps refused at 7160; `equality_spec.av` | done twice already; nothing owed |
| `==` on a type that holds itself | EQ:63-69 | refuse it | not found (searched `recursive`, `itself`) | one case for CHECK |
| Annotation left out its last arguments | ANN-DEF:7-39 | built 10-21, 188 tests | HAS: the tool calls the fn as written, so its defaults fill (`generated_spec.av:380`) | - |
| Two files' private fns of one name shared a default | DEF-SYM:5-15 | fixed 10-21 ("beta beta") | HAS: names kept apart (`package.av:1549`). Not tried with a default | one case |
| A re-exported import is used | REEXP:7-11 | fixed | NOT NEEDED: no such warning yet | when warnings come |
| A trait's static in a `dyn` table crashed LLVM | INSTANCE:81-101 | fixed 10-05 | HAS: statics left out (`lowers.av:7519`) | - |
| `T?` over a record of one field | INSTANCE:120-123 | ticket | HAS: `.Maybe` is laid by its part; `equality_spec.av` has one | - |
| `law` declarations | LAW:3, 37-74 | design agreed, six steps, 10-06; never built | LACKS: no `law` in the grammar | not now. Settled: a soft word, no `trusted`, failed cases kept in a file |
| Components: typed blocks, `check()`, offers, `expand` | COMP:326-580 | steps 1-5 landed 09-23 | PART: instances, `declares`, `collect` (`generated.av:288`, `collects_spec.av`). No `offer` and no `check()` found; `--made` is `expand` | CHECK: take the decisions table COMP:405-435 |
| `provide x: T` / `env T` | PROVIDE:3 | design 10-02 | HAS another form: contexts (`contexts_spec.av`) | drop |
| `on click {}`, `derived`, `query`, `@model` | BOARD:165-413 | gaps named 10-04 | not looked up one by one | UI |
| A payload enum cost what its scalars did not need | BOARD:165-211 | measured 10-04 | HAS: `.Tagged`, held in registers (`lowers.av:3432`) | - |
| A deferred body shielded from a cancel | LADDER6:7-72 | 3 of 3, 224 of 224 mutations killed, 10-09; `avra_vtask_set_unwinding` had no caller | HAS the shield (`lowers.av:3629`); that fn still has no caller in std-avra | leave, or delete the fn |
| Scopes: a test reads an export over a private name; `m.av` beside `m/` | FIXTURES (six files) | pinned as programs | `names_spec`, `imports_spec`; not compared one by one | TEST: run the fixtures under avra3 |
| `.length` of text counts bytes | PROBES:337-352 | true 09-05 | same runtime | - |

## Documentation

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| What teaches | RESEARCH:35-81; COLD:20-32 | with a brief 9 of 10, without 2 of 10; `llms.txt` no effect; 6 of 8 failures were how to show a value | - | keep a page on showing a value |
| Doc text goes stale less than prose | VISION:120-131 | 2 of 40 against 3 of 24; p = 0.355, so not proved | - | do not quote it as a fact |
| Best source of examples: the specs | VISION:185-201 | 638 cases | - | with `avra3 test` |
| Tags `@shows`, `@answers`, `@refuses` | DOCDB:25-67 | agreed; `@refuses` names the exact set | LACKS | later |
| Where a doc belongs | SPINE:673-810 | 156 false orphans -> 1 | LACKS: comments stand in the tree, no owner | later; the rule is written |
| A doc question must read the text | SPINE:814-886; VISION:887-897 | a comment edit must move docs and nothing else | HAS the base: places kept apart from text (`package.av:1775`) | - |
| A comment's length moved the parse | SPINE:25-40 | fixed | NOT NEEDED: new lexer | - |
| Examples alone | DOCDB:158-175 | 5 of 9 died outside their module | - | run them inside it |
| Probe log of the language | PROBES:30-51 | 47 notes: 38 true, 3 drifted, 3 stale | - | notes need a program beside them |

## UI and phone

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Against a hand-written twin, iPhone 13 Pro Max | BENCH:16-27, 711-721 | start 133 against 132 ms; memory 22.8 against 13.2 MB; toggle 24.1 against 27.8; a row 242 against about 130 us; slow scroll drops 0 of 360 | library code; not built by avra3 | the bar |
| Measuring text without a control | BENCH:167-176 | 270 -> 1.9 us a call | on `ios-spike` only | take it |
| A paint that moves no box places nothing | BENCH:177-181 | built | HAS: `std-ui/src/realize/native/patch.av:27` | - |
| A node lowered once while it stands | BENCH:545-551 | built | HAS: `realize/native/live.av:20` | - |
| Rows recycled whole, pool filled ahead, parked and never hidden | BENCH:326-332, 659-680 | built | on `ios-spike` only | take it |
| Small moves often | BENCH:456-461, 582-585 | worse, twice | - | refused |
| Direct calls in place of a text frame | BENCH:435-454 | 1.5 ms less | on `ios-spike` only | the format work in WIP_PROJECTS does this again by another way; compare first |
| A simulator for per-row cost | BENCH:641-649 | misleads | - | measure on the device |
| A list with no window | BENCH:95-96 | 10,000 rows: 37.8 s, 3.5 GB | - | always window |
| SQLite in the client | BENCH:228-248; UIHAND:51-62 | 1.3 of 2.9 MB; ticket avra-8sb5.59.29.7 | STILL: `std-crud/src/routes.av:35` imports it | UI |
| Kept rows need to know what a row read | KEPT:20-29, 110-122; UIHAND:51-62 | rules 1-8 approved, avra-8sb5.109.16 | LACKS in std-ui (searched `ReadSet`, `reads_of`) | UI |
| One differ for all targets | NEUTRAL:94-103 | landed 11-25 | HAS: `realize/diff/matcher.av` | - |
| State kept by instance | INSTANCE:40-79 | built in `packages/ui-instance` 10-05 | HAS in another form: `std-ui/src/tree/standing.av`, `identity.av` | - |
| `() -> {}` as a handler became an empty map | IOSFIND:22-25 | avra-8sb5.114.10 | not tried | one case for TEST |
| The phone's run loop holds our tasks | IOS:63-71, 118-127 | a hop 0.19 us, a dispatch 3.4-6.1 us | runtime has the hosted form (`avra_fiber.c:431`); the Apple one is on `ios-spike` (2ea4abe36f) | with targets |
| Objects of a package a platform | IOS:193-220 | built, 55 tests | LACKS: no `objects_for` in std-build or std-c | NOT NEEDED: std-c reads the C a program calls, for a target |

## The graph product (`feat/graph-selection`, none on the trunk but a first slice)

| What | Where | Number, date, result | Today | Owed |
|---|---|---|---|---|
| Parts finished | M01:6-21; M03:21-27; P01:24-35; E01:28-51; I01:6-21; I02:39-44; L01:28-52; CONTRACTS:6-35 | tests 12, 30, 165, 151, 103, 126, 185, 52, all green | on branches | land them from there |
| Whole questions | RECALL:15-21, 162-171; GHAND:13-22 | 0 -> 2 of 36; a perfect planner 8; plain search 5 of 35 | open | the planner is not the only fault |
| Where the time goes | PROFILE:19-62 | the language model 87%, the encoder 12%; 30 sources about 24 min (M1) | open | fewer calls, not faster ones |
| Tried and dropped | GHAND:71-75, 153-155; TRAIN:28-59, 138-144; TUNE:66-80 | contrast 1 of 13; beam 5x slower; batching 15x slower; tuning 85 against 87 of 109 | - | do not repeat |
| Plans chosen whole, by running them | QA:89-128; DEEPQA:41-99 | recommended, never built | - | the next step there |
| Read-only Cypher | CYPHER:49-93 | gaps 1-9 listed | - | - |
| What std gained | CONTRACTS:13; PLAN:195-204 | `@items` lengths (376f3c98), wide rows and keys of several columns (#1161) | `items` with bounds: HAS (`std-validate/src/validate.av:100`). The other two: commit not on the trunk, not searched by name | std-db: compare |

## Notes on other files

- `SPEED_PRIOR_ART.md`: no row is wrong. Two to add: the list of reads used only where an answer will not stand (First 3); most
  edges come from a few questions over whole lists (First 2).
- `e-lead1.md:84` (the clock): add that a two-age form landed in the old compiler on 11-30.

## Read

All 82 read whole. Short names, as `branch:path`:
REFUSALS avra-lane-ci-speed-2:tools/program-refusals/README; FIXTURES avra-lane-ci-speed:packages/std-avrac/tests/fixtures (README and six
below it); backup/graph-before-main-r-20261021:graph — M01 acceptance/app/M01-HANDOFF, acceptance/app/README, acceptance/AUDIT, PLAN
acceptance/PLAN, acceptance/README, CONTRACTS contracts/HANDOFF, contracts/README, MODULARITY, RESEARCH (the graph's), WORKERS;
PROVIDE bis-172:docs/2026_10_02_PROVIDE_ENV; collections-combine:docs — 2026_10_02_UI_TARGETS_AND_WIRE, BOARD 2026_10_04_DECLARATIVE_BOARD,
INSTANCE 2026_10_05_INSTANCE_STATE; DB01 db-engine:docs/2026_10_06_DB_01_ONE_ENGINE; DBM db-measure:tools/db_measure/RESULTS;
docs/hold-command:docs — RESEARCH (Documentation table) 2026_09_05_DOC_RESEARCH_prior_art, SPINE DOC_SPINE_DESIGN, PROBES
DOC_SUBSET_PROBE_LOG, VISION DOCUMENTATION_VISION, COLD 2026_09_06_COLD_START_MEASUREMENT_01, SHOW 2026_09_06_SHOW_FORMAT;
e2e-train-scratch-1, -2, -3 (hold nothing); EQ eqstruct:avra-channels-briefs/structural_equality; feat/graph-fast — ANN-DEF
docs/2026_10_21_ANNOTATION_DEFAULTS, ANN-DOC ANNOTATION_DOC_OWNER, DEF-SYM DEFAULT_SYMBOL_OWNERS, M03 acceptance/app/M03-HANDOFF, REEXP
REEXPORT-FIX, GAPS, extract/README, MODEL-SEMANTICS, P01, QUICKSTART, SOTA, E01, I01, I02, L01 (src/ingest); feat/graph-selection:graph
— PROFILE, RECALL, CYPHER CYPHER-SCOPE, gym/README, GHAND HANDOFF-2026-10-26, QA QA-RESEARCH, DEEP-INGEST, DEEPQA DEEP-QA, TRAIN
DEEP-TRAIN-EVAL-RUNTIME; final/…:.lead/handoff — CODEHASH avra-lane-code-hash, GATE2 avra-ops-gate-2, GATE3 avra-ops-gate-3, OPSGATE
avra-ops-gate, LINUX avra-ops-linux-compiler; DOCDB fix/fmt-impl-generic:docs/2026_09_06_DOC_DB_ARCHITECTURE; LADDER6
flow-03-6:docs/2026_10_09_FLOW_03_LADDER6; LAW flow-law:docs/2026_10_06_LAW_DECLARATIONS_DESIGN; graph-tune:graph/tune — AUTHORING, TUNE
README, SPEC; handoff/20261125-1144/mem-hunt — HELD docs/2026_11_25_HELD_ANSWERS, MEMHUNT HANDOFF; ios-spike:docs/2026_11_25_ — BENCH
IOS_BENCH, IOSFIND IOS_SPIKE_FINDINGS, IOS IOS_SPIKE, KEPT KEPT_ROW, NEUTRAL NEUTRAL_PATCH, PLACE PLACE_BY_IDENTITY, UIHAND UI_HANDOFF;
L-attacks — BENCHES benchmarks/README, BOOT bootstrap/README, COMP docs/2026_09_23_COMPONENT_EXPANSION, docs/2026_09_29_UI_TOUR.

Not read: none of the list. Patch messages were searched, not read whole.
