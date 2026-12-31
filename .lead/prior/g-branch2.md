# Prior work in the g-branch2 list (read 2026-12-11)

42 documents that stand only on old branches. "avra3 today" is from reading and searching the tree on 12-11; nothing was built or run.
Numbers are the old compiler's (std-avrac / cli) on this Mac unless said. Paths without a prefix are under `packages/`.

**Short names.** BC = 2026_09_16_BUILD_CACHE, CC = 2026_09_21_COMPILER_CACHE, H1 / H2 / H3 = CACHE_HANDOFF, _II, _III, CA = CACHE_INTERFACE_AUDIT,
UP = UNIFIED_PIPELINE, PH = COMPILER_PERF_HANDOVER, CD = COMPTIME_DESIGN, PT = PARSED_TEMPLATES, PC = PERFECT_COMPILER, PCH = its HANDOFF,
CT = HANDOFF_comptime, UA = UI_ARCHITECTURE, UD = UI_DERIVATIONS, UL = UI_LIBRARY, CU = COMPILED_UI, AS = UI_ASSETS, WU = WEB_UI,
AI = UI_ARCHIVE_INDEX, RS = READ_SETS, SD = STD_SQLITE_DESIGN_declarative, SR = _resource, TD = TECH_DEBT, RL = STD_RELAUNCH, HO = STD_HANDOVER.
The full paths are at the end.

## First

| # | What | Where | avra3 today | What to do |
|---|---|---|---|---|
| 1 | **A generator may read the world, and its answer is kept as if it had not.** The old design refuses it: each runtime row says what it reaches, and code run at compile time that reaches the world is refused with the chain of calls | CD:494-507 | LACKS for generators. The tool runs in the whole environment (`avra3/src/generators.av` `untraced`, `ran`) and nothing looks at what it calls: no `Reach` in std-avra or avra3. The column stands (`std-ir/src/ins.av:1199`), and WARM's patch warm/const/0001 already asks it of consts (`reads_the_world`) | One use more of WARM's fn: a generator whose code is `worldly` is refused, or never kept. Do it when warm/const lands |
| 2 | **`embed` does nothing under avra3.** The old compiler settles it while it builds; a running program that reaches it traps | CD:388-397; AS:254-258; std-meta/src/meta.av:4-15 | LACKS. Searched `embed` in std-avra, avra3, std-engine: none; only the row (`std-ir/src/rows.av:4721`) and the C are there | Owed before the old compiler goes. Read it as an input of the engine. Keep the law that was paid for: a path out of the package, an absolute one or a link is refused at the literal (on 10-05 `/etc/hosts` compiled in). warm/const treats it as "world", so it would be put off to run time and trap: say so there |
| 3 | **Every source of the compiler edited once, one at a time, each build judged.** 315 edits; 9 were wrong, three causes, after two measured edits had passed as sound | CC:55-61, 77-79; `tools/hold_sweep.sh` still in the tree | REDONE in part by `prove` (wisp/05): made programs, five written ones, every kind of edit. No row edits each file of the compiler | Add it as a `large` row of `prove`, run in the night. The compiler's own shapes are what made programs miss |
| 4 | **A check that a warm build was warm.** The old attack ran 22 green steps that held 0 of 6; the sweep then failed any build that held under 85% | CC:85-86; hold_sweep.sh | Not found in wisp/05 (searched `held`, `kept`, `worked`). A `warm` row passes where nothing was kept | One assertion: the warm side worked fewer questions than the fresh side, else the row fails. work/01 already counts them |
| 5 | **A generator or a const that never ends.** Old limits: 600,000 steps and 5 MiB, ten times the largest of 164 real ones | CD:509-528 | LACKS for generators: `run.run()` has no limit of time or memory. warm/const gives consts 60 seconds | The same two limits for both. With seconds alone the same program builds on one machine and not on another |
| 6 | **A failed build over kept answers is worked out again from the sources alone**, and says so if that passes. A wrong kept answer then costs time, never a wrong word to the user | CC:50-53 | LACKS: no such path in avra3/src/main.av; only `--collect`, `--verify` | Cheap: on a refusal alone, build over an empty store in memory; where that passes, print it as a defect. It finds only wrong refusals, not wrong programs: those are 3 and 4 |
| 7 | **A library left as one file a source file, joined ahead (`ld -r`)**: 277 objects then link in about 1 s; "the link is the floor" | BC:816-829 | LACKS (searched `"-r"`, `relocatable`). 12,112 objects are handed to clang each time (`image.av` `link`) | Only if link/04 does not land, or for `link=whole`: an edit joins one file again. No number of avra3's |
| 8 | **The code hash already does what was only an idea in September**: hash the code with its names taken out, so a rename or a reindent does no work | BC:120-128, 317-346 | HAS for code a program asks of (`std-avra/src/code_hash.av` `own_code`), and an object is found by its bitcode (`objects.av` `module_object`). The bitcode still holds names, so a rename makes a new object | Nothing to build now. Do not write it a third time; the named trap (`avra_array_get` and `_owned` must differ) is met, rows are folded by name |
| 9 | **UI waits on three things avra3 lacks, and the rest is built.** `component` state and `state` lowering, a WebAssembly target, `asset` | UA:384-605, 615-698; AS | `state` and `asset` are read and mean nothing (`avra.av:225, 264`); no build for wasm in avra3 (`BuildTarget.Host` everywhere) | When UI starts again, take UA as the law and CU and UD as history. Its numbers to hold: a one-line edit of the board shown in 1.1-1.6 s, 23 bytes a button on the wire |
| 10 | **Read sets: which `state` a fn reads, as a question.** Built in the old compiler, then found unsound for a record's `state` field and a closure | RS:61-78, 104-139, 221-232 | LACKS (searched `fn_reads`, `read_set` in std-avra). `parks.av` is the same shape: one answer a definition, solved least | The owner never ruled on the six asks. Take them up before UI's typing is written for avra3, not after. `parks` is the pattern to copy |

## Store, engine and cache

| What | Where (file:line) | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Edit of packages/cli, split by part | BC:19-29 | 35 s of CPU: analysis 14-18, lower and emit 5, link 10 (09-16) | 2.9 s a leaf edit | none |
| Nothing changed | BC:12-17 | 93.0 -> 0.25 s | HAS: the image is a question | none |
| Cold 21.0 s, leaf edit 1.3, core file 1.6 | CC:14-25 | 09-21, 274 of 291 files held | cold 151-179 s | The old compiler's cold time with clang at work in parallel is the mark to reach; it compiled 291 objects, avra3 12,112 |
| Parts of that cold build | H2:113 | 28.9 s: clang 10.4, emit 7.5, parse 7.5, lower 3.0, analyze 2.8 | front end 57 s alone | Typing and lowering were 5.8 s there. avra3 has not been split the same way: worth one table |
| Invalidation by the field read | BC:110-113 | idea, no number | PART: finer questions do it one by one | none |
| Kept on disk, not in a process that stays | BC:196-230, 431-516 | DECIDED | HAS | none |
| One file of IR a source, shared parts repeated | BC:235-245 | cache 19 -> 210 MB; 17.3 MB once shared | HAS the right form: a unit carries only the faces it names (`objects.av` `stub_of`) | Faces and carried bodies repeat by design; their share of the 57 of 316 MB META found is not known |
| A key must not hold global state | BC:348-388 | a key moved for a file with no link to the change; only the control edit found it | HAS: units are named by the hash of their spelling (`reached.av:43`) | `prove` has a control only where an edit "changes nothing the body calls": keep one |
| A key that leaves out which bodies were reached: two programs share a wrong object | UP:324-342 | reproduced 09-19 | HAS: an object is named by its bitcode | none |
| Key without level or runtime | CC:174-178 | left open then | HAS: `OPT` and `emitter()` (the C, hot leaves, LLVM, switches) are folded in, `objects.av:182` | The target is not (`BuildTarget.Host`); it is in the bitcode. Say it in the key when a second target comes |
| Flat or boxed decided by who was asked first | CA:185-244; H1:92-100 | a wrong program: one id a pointer in one object and a number in the other; LLVM says nothing | HAS: a layout is an answer of the declaration, and a unit's face holds the layouts of its callees | none |
| A module cycle | BC:414-428 | members take a key of their bytes | HAS: cycles solved as one (`package.av`, `code_hash.av`) | none |
| Findings of a file not worked again must still be said | BC:565-571 | paid | Findings are part of an answer | Hold CHECK to it: a warm check says what a cold one says |
| Making declarations without resolving | BC:581-617 | no gain: 15.8 / 15.1 against 15.6 / 14.5 s | NOT NEEDED | Do not try |
| A second copy of the graph kept by hand | BC:621-645 | REFUSED: it drifts | HAS: one engine | none |
| Answers in one packed file | BC:787-789 | REFUSED then | avra3 took slabs, with an index | none |
| Any value frozen to one block, read back immortal | CC:111-121 | designed; parsing was 8.8 of 11.6 s of a check | PART: `Saved<T>` reads where it lies (`std-engine/src/encoding/answers.av`) | Third writing of one idea: `Saved`, warm/const's data, META 20. Ask that const data and `Saved` share one layout |
| A push through a shared table copies the table | H3:18-38 | 26-33 us a write at 6,400 rows; 215 -> 50, 310 -> 233, 107 -> 39 ms | avra3's source has three of the form `.set(k, old.concat(..))`: `frontier.av:613`, `declarations.av:88`, `types.av:552` | Small. They belong to WORK's list of lists copied to grow |
| Cell read, pushed, set back | BC:144-149 | 0.453 s for 20,000 against 0.001 s with `Cell.push` | searched for that form: none found outside a first read | none |
| Read a record once a build; no map cloned a unit; hash batched | H2:90-102 | 6.7 -> 5.1 -> 3.8 -> 1.7 s; nothing changed 0.29 -> 0.10 s | other code | none |
| No gain: another digest, bitcode for text, append in place | H2:99-101, 116-154 | 0 in CPU; cache 57 -> 44 MB | NOT NEEDED | Do not try |
| Compact records | H3:42-47 | the wrong lever | NOT NEEDED | Count reads before packing, as META does |
| Big tables of answers in rows of 256 | PH:7-10 | check cli 158.7 -> 124.7 s; 301 M copies at one place | NOT NEEDED: cells | none |
| Measure by CPU; the clock swings 2.5x | H3:49-64 | a rule | HAS: instructions a build (work/01b) | none |
| A file name that starts with `-` is an option to clang | H2:173-176 | the compiler could not build its own mend | HAS: names are hex | none |
| Edit timed by copy back, never `git checkout` | H2:206 | a checkout moves stamps | see `prove`'s undo | none |

## Parser and front end

| What | Where | Result | avra3 today | Owed |
|---|---|---|---|---|
| A failed terminal makes a list | CC:122-126 | designed: keep a cursor, gather words only on a failed parse | NOT NEEDED: decisions are walked ahead (`std-syntax/src/predict.av`), no "farthest" record | none |
| A parse cost 27 ms a file | BC:824 | 09-16 | far faster (31.5 MB/s) | none |
| Captures kept as whole copies, N squared | TD:83-87 | open then | NOT NEEDED: one flat tree | none |
| Ids local to a file | CC:127-131 | designed | HAS: places and symbols, no global numbers | none |
| Passes as a declared table | CC:132-134; UP:74-95 | designed | HAS: questions | none |
| One fn an object | CC:137-139 | REFUSED for inlining | avra3 took it with carried bodies | already in SPEED_PRIOR_ART |

## Language and compile time

| What | Where | Result | avra3 today | Owed |
|---|---|---|---|---|
| Consts, derives, quotes, `collect`, static data | CD:3-39, 720-1156 | all landed 09-09 to 09-14 | HAS derives, quotes, `collect`; consts as data are WARM's patch | 2 and 5 above |
| `const` seats: a fn made again for each constant | CD, S5; CT:44-56 | landed | LACKS: the grammar reads `const` on a seat (`avra.av:264, 422`), no lowering names it | Say it in the list of what is read and not done, beside `state` and `isolated` |
| A name a derive makes is seen by other files | repro/derive-free-fn-cross-file:10-92 | 16 of 16 failed in the old compiler | HAS: `generated_spec.av:863, 866` | Run the 16 once, then the repro can go |
| An undefined name in a quote trapped the compiler | PCH:254-269 | open then (avra-wzuw) | HAS: refused at its place, `generated_spec.av:267` | close the ticket |
| A derive's `export` did nothing | PCH:254-269 | open (avra-l4xk) | HAS: `generated_spec.av:866` | close the ticket |
| A derive could not read a payload's type | PCH:286-299 | blocked C2b | HAS by its spec: the types a site reaches are handed over (`generated_spec.av:193`) | check one enum payload |
| A generator asked twice for one item | PCH:254-269 (avra-iwls) | open | HAS: "asked once over two consumers", `:93` | none |
| A quote is parsed where it stands, its holes by place | PT:358-417 | landed 09-13 | HAS | none |
| `avra expand` shows what was made, and from where | PT:407-409 | built | PART: `avra3 <package> --made <file>` (`main.av:86`); whether it names the template was not looked up | check once |
| `type` is always a new type | CD:1330-1353 | DECIDED | not looked up | none |
| A JIT, type operators, rights to read in a manifest, `@total` | CD:1307-1310 | never built | LACKS | none |
| Properties of a type as marks | PC:134-183 | MEASURED and withdrawn | NOT NEEDED | Do not try |
| What each instruction reads and writes, derived | PC:203-238, 382-395 | landed | HAS: `std-ir/src/ins.av:117` | none |
| The C header made from the rows | PC:253-296 | 83 rows against 230 externs; the keeper stayed | PART: rows in std-ir, the C apart | b-docs1's first two rows hold it |
| Attacks made from the grammar | PC:397-428 | planned | PART: `std-syntax/src/fuzz.av` breaks sources; no program is made from the rules | none |
| `while let`, texts marked `sql"…"`, a handle that closes itself, `*out` seats | SD:1879-2043; SR:1657-1684 | asked for 09-05 | `while let` and marked texts LACK (`avra.av:376`, `:219`); the others are b-docs1's rows 3 and 4 | asks, no orders |

## UI

| What | Where | Result | avra3 today | Owed |
|---|---|---|---|---|
| The law of `@std/ui`: a handler is a closure, an event is data | UA:9-17 | BUILT 10-05, after five failed tries at the other way | in std-ui, built by the old compiler | CU's `Msg` is dead: do not take it up |
| Difference worked out in Avra, the host applies it | UA:36-72 | built; a fuzz law and a host test | same | none |
| Wire, version 12 | UA:190-235 | 100,000 buttons 78 -> 61 -> 23 bytes each; listeners 100,000 -> 1 | same | none |
| A fault stays in its turn | UA:237-266 | built | same | none |
| One layout rule, flexbox, held to a browser | UA:268-292 | built | same | none |
| Instances with their own state | UA:384-605 | built | same | needs `state` in avra3 |
| `avra dev` | UA:615-698 | board cold 2.7 s, one line 1.1-1.6 s, nothing 0.2-0.3 s; most is `wasm-opt -Oz` | `dev` is its own package now, so the server's 205 MB cold is out of the compiler | With avra3: no `-Oz` while developing |
| Every export of a native program is a root | UA:661-668 | 1,132 symbols against 411 | NOT NEEDED: avra3 links what the entry reaches | none |
| Compiled patches, a site at a time | CU:71-104 | never shipped | LACKS | none |
| What is missing, as a table | UD:746-779 | rows windowed since (`std-ui/src/tree/standing.av`), dev server since; text measure, gestures, lifecycle, languages, editing open | same | tickets .59.35-.42 |
| Assets by content: BLAKE3, first 128 bits | AS:99 | design | the engine's blobs are named so | five questions to the owner unanswered, AS:260-266 |
| Associated types yes; colours worked out from one seed not in v1; charts, maps, rich text apart | UL:559-575 | DECIDED by the owner 10-01 | not looked up | none |
| Browsers: Baseline Widely Available | WU:880-884, 1246-1249 | DECIDED by the owner 09-29 | same | none |
| Branches kept | AI:3-56 | `origin/archive/ui/*`: flat child rows (wasm-flat, 2e448a94), file events for `avra dev` (os-watch) | none | os-watch first, if `dev` still polls |

## Std library and tools

| What | Where | Result | avra3 today | Owed |
|---|---|---|---|---|
| compress, http, net, tls, url: their laws | their READMEs | built | the same files in the tree, 0 to 8 lines apart | Whether avra3 builds each was not checked |
| sqlite: class never turned into another; extended codes; double-quoted text off; write transactions begin at once; `close_v2` | SD:309-320, 784-788, 1081-1089; SR:251-256, 612-640 | planned 09-05 | HAS: `std-sqlite/src/tx.av:4-10`, `error.av`, `avra.toml` `SQLITE_DQS=0`, `open.av` | NaN refused at a seat (SD:914): not found in `stmt.av` `bind_real` |
| sqlite: any SQL may open any file | std-sqlite/README.md:19-41 | owed: an authorizer | LACKS (`sqlite3_set_authorizer` only in the README) | still owed |
| `@avra/graph`, kept in sqlite | graph/README.md:186-275 | first slice built | `std-graph` is another thing (cycles of numbers) | names will clash in reading |
| An acceptance test names the whole job, not its first step | PCH:61-68 | a law, paid twice | - | "Landed" for a patch is already two builds and an empty store: good |
| A log grew to 43 GB; a script started itself 986 times | RL; HO:17-25 | paid | `tools/capped.sh` stands | none |
| Agents that edit in parallel harm, that read in parallel help | UP:391-398 | measured on that work | - | none |
| Comments on a line of their own lost by `fmt` | PCH:170, 183-191 | one ordered walk over the remarks was the mend | REDONE by FMT in that very form (fmt/01: what stands between two tokens) | none |
| Read every release of a box: AVRA_RC_GUARD | README.md:53-62 | built | HAS: `runtime/avra_runtime.c:1858` | none |

## What is a correction
- SPEED_PRIOR_ART, "Many fns in one object": add a number. One process for each of 275 modules took 330 s, one process for all 30 s (BC:820-822, 09-16). The
  cost was starting clang, which avra3 does not do; so it does not argue for grouping by itself.
- AS:254-258's hole in `embed` was mended later (`std-meta/src/meta.av:7-12` says so); the document still calls it open.

## Not looked up
Whether avra3 builds std-ui, std-http, std-net, std-tls; what an undeclared rule such as `asset` says when it is met; `type` as always a new type.

## Files: 42 of 42 read whole, none left
At L-attacks: docs/2026_09_29_UI, 2026_09_29_WEB_UI, 2026_10_01_UI_LIBRARY, 2026_10_02_COMPILED_UI, 2026_10_04_UI_DERIVATIONS, 2026_10_05_UI_ARCHITECTURE,
2026_10_05_UI_ASSETS, UI_ARCHIVE_INDEX; graph/README; the READMEs of std-compress, std-http, std-net, std-sqlite, std-tls, std-url; README;
repro/derive-free-fn-cross-file/README; tools/ui-board/README. At land/c2: docs/2026_09_14_STD_RELAUNCH, 2026_09_22_STD_HANDOVER. At lane/par: .lead/README
(an older copy of today's). At read-sets: docs/2026_11_25_READ_SETS. At recover/stash-cache-cas--107: docs/2026_09_09_COMPTIME_DESIGN,
2026_09_10_COMPTIME_S3D_CONSTRUCTION_PROBE, 2026_09_12_HANDOFF_comptime, 2026_09_13_PARSED_TEMPLATES, 2026_09_14_PERFECT_COMPILER,
2026_09_15_PERFECT_COMPILER_HANDOFF, 2026_09_16_BUILD_CACHE, 2026_09_16_COMPILER_PERF_HANDOVER, 2026_09_18_CACHE_HANDOFF,
2026_09_18_CACHE_INTERFACE_AUDIT, 2026_09_19_CACHE_HANDOFF_II. At --113: docs/2026_09_19_UNIFIED_PIPELINE, 2026_09_21_COMPILER_CACHE, and three stubs of four
lines that say "superseded" (2026_09_20_CACHE_AUDIT_AND_HANDOFF, _CACHE_NEXT_AGENT_PROMPT, _CODEGEN_UNITS). At --128: docs/2026_09_19_CACHE_HANDOFF_III.
At recover/stash-lane-c--112: TECH_DEBT. At recover/stash-lane-sq-driver--54: docs/2026_09_05_STD_SQLITE_DESIGN_declarative, _resource.
