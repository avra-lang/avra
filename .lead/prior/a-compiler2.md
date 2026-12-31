# Prior work in the a-compiler2 list (read 2026-12-11)

Doc names are shortened: UI = docs/2026_11_16_UI.md, MAPS = docs/2026_11_24_MAPS_AND_SETS_DESIGN.md, and so on (the full list is at the end).
"avra3 today" is from reading and searching the tree on 12-11. Nothing was built or run. Paths without a prefix are under `packages/`.

## First

| # | What | Where | What to do |
|---|---|---|---|
| 1 | Every map walk avra3 compiles copies the map's keys (and values) first. The runtime's walk without a copy is built; avra3 does not call it. | MAPS:194-258 (walk 19.6 -> 3.1 ns an entry) | In std-avra/src/lowers.av `walk_source` (~3814) and `values_of` (~3837), call `avra_map_walk_keys` / `avra_map_walk_vals` (rows at std-ir/src/rows.av:1562,1572) in place of `avra_map_keys` / `avra_map_vals`. The old compiler's calls: std-avrac/src/core/lowering.av:1473-1475. No patch does it. Check values wider than one word: no walk row was looked at for `avra_map_vals_cells`. |
| 2 | Consts as data: the WARM lane's patch does again what STATIC_GRAMMAR built in the old compiler. | STATIC_GRAMMAR:18-70; patches-20261210/warm/const/0001 | Keep the patch. Take three things: the grammar's own checks run at compile time and trap there (:35-47); a bound in memory and steps beside the 60 s (:51, 256 MiB / 100 M steps), since seconds depend on the machine; measure binary growth, relocations and `--version` (:54, +9.5 MB, 195k relocations, 9.0 vs 9.9 ms). |
| 3 | `avra3 test` keeps a standing result by the image it ran. A test that reads a file at run time is not run again when only that file changes. | CASE_KEYING:22-38; patches-20261209/test/07 | Put in the key what CASE_KEYING has: the runtime library, the manifest and the whole `tests/` directory. Never keep a pinned or flaky file (:65). Count and print kept cases (:42). |
| 4 | Refusal cases each compile alone. | ONE_TIME_WORK:19 (1,208 cases, about 1,770 -> 750 cpu-s; one part 221 -> 93) | Run them all over one store, and judge 1 in 16 cold, byte for byte. Not in any TEST patch read. |
| 5 | Pinning toolchain files is a small gain. SPEED_PRIOR_ART rank 9 is too high. | DURABILITY_DEFERRED:25-36 (wall 0.217 vs 0.219 s; at most 0.8% of a no-op's instructions) | Move rank 9 down. Measure avra3's share of stamping in a warm edit before any work. `pinned` is built (std-engine/src/files.av:228) and only a test calls it. |
| 6 | Two annotations of one name in scope (a fn and a trait's derive) are not refused: avra3 takes the first. | ONE_ANNOTATION_SPELLING:26, owner-approved 11-24 | Refuse it at std-avra/src/package.av:797-815 (`annotation_fn`) as `annotation.ambiguous`. A wrong program compiles today. |
| 7 | Lists used as sets: 528 `contains` and 101 `index_of`. Text map keys were 27% of string compares in a check of the cli. | MAPS:57, :65 (old compiler, 11-24) | Count the same in avra3's own source first. Then change the hot ones to maps keyed by a typed id, and write the rule `list_used_as_set` (MAPS:403) under lane CHECK. |
| 8 | `wisp2 prove` covers builds that must agree. The laws the old keepers held are not in it. | KEEPERS:33-111; WISP:69-89 | When the owner reads WISP2's list, ask for these by name: no query with over 3,000 reads, extern widths against the C, exhaustive registries, fmt loses nothing, no host clock kept in an answer. |
| 9 | avra3 builds for this machine only, and every native export is a root. | TARGETS:155-166 (owner: yes to all seven, 11-25); UI:1845 (1,132 vs 411 symbols) | Take the seven decisions as settled when targets begin. `BuildTarget` stands in std-build and std-c; `[app]` and `[target.x]` are in no manifest. |
| 10 | UI work that never landed is in two bundles and its branches. | UI:537-870 | Nothing now. When UI restarts, look first at `75ed94baeb`/`b0b17b29a` (cache write layers), `4fa7400f50` (typed board, `send_then`), `fd1e114d94` (`@std/random`). |

## Compiler speed and the gate

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Compiler kept by its own source | GATE_SPEED:29 | Hit 12% of landings (52 of 59 moved it), 11-24 | PART: the image is a question (warm/w1-image) | Low value for CI; do not start again |
| Skip generation 2 where the binaries have equal size | GATE_SPEED:48-60,171 | REFUSED: equal size is not equal bytes | HAS the right form: built twice, compared by octets | none |
| Std answers shipped beside the release | GATE_SPEED:75-94 | 444 s to make against a 49 s check; taken | LACKS | SPEED_PRIOR_ART rank 9 holds it |
| 16-core runner | GATE_SPEED:75-94 | REFUSED; the owner said so again 11-29 | NOT NEEDED | none |
| Answers kept by a hash of each query's code | GATE_SPEED:96-109 | "The only sound narrower key"; designed | HAS: std-avra/src/code_hash.av | none |
| Cold cli build when the zlib and brotli C is reached | GATE_SPEED:151-163 | x2 to x2.7; cause not proven | PART: each C file is an object of its own question | Check that the compiler reaches neither |
| Suite compiled once, not once a part | ONE_TIME_WORK:25 | 161 s cold -> 5 s warm | PART: patch test/07, not landed | owed by TEST |
| A case's pass kept by what it reaches | CASE_KEYING:22-48 | Design, no number | PART: kept by image, which is finer | First 3 |
| Refusal cases over one store | ONE_TIME_WORK:19 | 1,770 -> 750 cpu-s | LACKS: searched the messages of patches test/02, 03, 07 and the 20261210 drafts | First 4 |
| A gate's cost | ONE_TIME_WORK:6 | 32,000 cpu-s against a ceiling of 11,500 | n/a | The size that testing on avra3 must beat |
| Grammar assembled in each process | STATIC_GRAMMAR:8-10 | 40 ms cpu a process; about 2,400 compilers a gate, 100 cpu-s | PART: const `AVRA` is settled once a process; about 17 ms of a 99 ms edit | REDONE by warm/const: First 2 |
| Grammar laid down as data | STATIC_GRAMMAR:65-70 | Refusal case 0.044 -> 0.035 s; check 0.088 -> 0.055-0.076 s | LACKS until warm/const lands | The gain to compare with |
| Grammar's data apart from its functions | STATIC_GRAMMAR:18-29 | Built: std-avrac/src/compiler/mod.av:481-501 | Same split in warm/const: a fn, cell or handle cannot be laid down | A kept grammar from another source was refused by a print; in avra3 the code hash does this |
| Cost not measured again when nothing moved | COST_KEYED:70 | 44 of 204 commits (22%) | LACKS | Already in SPEED_PRIOR_ART |

## Store and query engine

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Skip stamps of std files | DURABILITY_DEFERRED:25-36 | No wall moved; DEFERRED 11-24 | PART: `pinned`, not wired | First 5 |
| Where a no-op's work goes | DURABILITY_DEFERRED:40-47 | 29% a program's consts, 14% stamp table decode, 13% stray files, 12% standing inputs | Not measured for avra3 | With consts as data, the 29% is what to compare |
| Pin only where the toolchain is installed | DURABILITY_DEFERRED:53-63 | Decided: one bit, never in a checkout | HAS the rule: files.av:226 | none |
| A store under a generator that changed shape | STORYBOARD:470 | Old answers read, then a trap | PART: patches check/04 and par/04 know a generator by its code | Add a spec: change a generated record's shape over a warm store |
| A broken edit kept as "nothing" for good | UI:409-428 | Fixed; witness is good, broken, fixed, fresh | `wisp2 prove` row "warm" covers an edit undone | Add a broken edit between two good ones if the row has none |
| Importing `@std/config` in the compiler | CONFIG:543 | +1.1% asks, so a projection was used | NOT NEEDED: no config is read | none |
| `@std/process` imported at a package's root | CONFIG:505-514 | About 12% of a check | Unknown: not measured on avra3 | Cheap to check once |
| Finding or fix in another file, spelled one way | PLACE_IN_ANOTHER_FILE:3-17 | Built: `elsewhere`, a relative path | PART: `AvraPlacedSaid` (std-avra/src/package.av:966) says each finding with its file; no relative second place found (searched `elsewhere`, `file_from`) | Owed with lane CHECK: a template's refusal also says where the template wrote it |

## Codegen, runtime, maps

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Map layout: chunked index, 5/7 load, O(1) remove | MAPS:139-182 | Built. Remove at 100,000: 610,628 -> 63 ns (4-core Xeon) | HAS: the same runtime | none |
| Swiss-table layout | MAPS:139-182 | REFUSED: 44.8 against 24.6 ns a hit | NOT NEEDED | Do not try again without a new reason |
| Walk without a copy | MAPS:194-258 | 19.6 -> 3.1 ns an entry | **LACKS in codegen** | First 1 |
| Scan for small maps, up to 8 | MAPS:184 | In the design | Runtime's; not checked | none |
| Keys of records and enums | MAPS:426 | Decided: hash and equality derived only; no float keys | HAS: `@hashable` lowers.av:1267, inline keys :1493 | none |
| Maps keyed by dense ids, as an array | MAPS:261 | Designed, no number | LACKS (searched `avra_map_`, `dense`) | The columns PAR and META write are the same idea; keep one |
| Sets | MAPS:275 | Designed; owner: no set literal | LACKS (searched `Set<` in std-prelude, std-avra) | After First 7's count |
| A stronger, faster text hash (foldhash) | MAPS:301-306 | Advised, not measured | LACKS | Measure before doing |
| Seven core traits: Eq, Hash, Ord, Walk, Len, Index, Contains | MAPS:478-499 | Asked for by the owner | PART: only `Eq` (std-derive/src/derive.av:60) | Language work, after speed |
| Stack check at every call (wasm) | UI:2519-2551 | REFUSED: +72% on fib 40 (231 -> 397 ms) | NOT NEEDED | none |
| Task switch against a thread | UI:480-535 | 0.19 us against 3-6 us | Runtime's | Design fact for PAR |

## C and linking

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Ask clang only for the names used | C_IMPORTS:58-69 | std-tls 32 MB / 293 ms -> 33 KB / 49 ms; LLVM wrapper 8.9 MB / 456 -> 198 KB / 49 ms | HAS: std-c/src/header.av:109, declared.av:54 | Done; do not do again |
| libclang loaded at run time | C_IMPORTS:25-34 | REFUSED: freed twice at exit | NOT NEEDED | none |
| clang linked in | C_IMPORTS:46-56 | Shelved: +32 MB; would save about 1.3 s cold | NOT NEEDED now | Wakes when a cold build nears 45 s |
| Header read kept by every file it includes | C_IMPORTS:162-181 | Designed | HAS: header.av `-H`, each an input; a refusal is never kept | none |
| Widths, variadic and void taken from the header | C_IMPORTS:111-144 | Built | HAS: declared.av, data model asked of clang | Extern widths need no keeper where a header is read |
| `headers` and `include` rows in a manifest | C_IMPORTS:71-104 | Built | LACKS as rows (searched std-c/src/package.av); the word is given at the call | Check that nothing needs it |

## Language

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `@X` the only spelling for a derive | ONE_ANNOTATION_SPELLING:26-78 | Owner 11-24; about 990 sites in 316 files | PART: both spellings read (std-avra/src/items.av:432); no ambiguity refusal | First 6; then one sweep of the sites |
| fmt never rewrites the spelling | ONE_ANNOTATION_SPELLING:66 | Decided | Lane FMT | Tell FMT |
| Impl on a bound: `impl Sh for List<T: Sh>` | UI:624 | Not landed in the old compiler | PART: patch 20261209/test/04 | REDONE; take the refusal name `type.bound_unmet` |
| `==` by value | UI:595 | Was held; since landed | HAS: lowers.av:8171, 8269 | none |
| `ctx`: required value, read by a callee | UI:205-266 | Built: on the task, kept by a closure | HAS the lowering: lowers.av:2615, 3027 | Check: a read inside a question is a read, and a required one is refused at an entry |
| Component rules: `self.` names, `state` in the head, block slots, `@sets`/`@over` | UI:97-187 | Owner 11-17 and 11-18 | PART: rules at std-avra/src/avra.av:241-284; generated.av:288-333 | Check each when UI restarts |
| Own type named as a built-in (`type Task`) | UI:576 | Owner decision still open | Not checked | Ask with the next language questions |
| Word for each kind of asset; a const that holds a fn | UI:1247, :970 | REFUSED | NOT NEEDED | none |
| Gaps met while writing the queue | DURABLE_QUEUE:141-151, 451-472 | Nullable seat fixing a type argument; `export use` from the root; a component reading its own name; `E = never` | Not checked one by one | Four short specs for lane TEST |
| Two enums of one name in one package break `catch` arms | SERVICES:50 | Old defect | Not checked | One spec |
| `fmt` loses `export` on `export state` | STORYBOARD:486 | Old defect | Not checked | One case for FMT |

## Std library, services, settings

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `@std/config`: declared settings, secrets, sources | CONFIG:471-584 | Built, C1 to C4b | PART: the package stands; avra3 reads the environment raw (avra3/src/main.av:55,75,76; std-engine/src/engine.av:1182; std-native/src/memory.av:2102; `getenv` in llvm_wrapper.c) | Declare avra3's switches once, as a table |
| A bad value in the environment | CONFIG:588-592 | Silently the default; a switch trapped | PART: same raw reads | Say the bad value |
| Durable queue | DURABLE_QUEUE:202-235, 423-435 | Built Q0-Q6. Take: 50,342 -> 376 SQLite steps; drop oldest: 50,123 -> 126 | Library stands | Owed: `explain flow`, `queue peek`, a CI witness |
| Request inputs: one `@Input` record, one 422 | INPUTS | Owner 11-27; library half built | Library | Open: 422 answers holes by name; `@form` (:45) |
| Services table | SERVICES:21-63 | Built :21-39, open :41-63 | Library | TLS KeyUpdate waits on upstream |

## Tools, tests, keepers

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| One internal tool in place of make targets and scripts | WISP_INVENTORY:11-39 | 143 targets, 267 tools, 279 variables, 42 commands (11-25) | PART: wisp2; docs/2026_12_10_WISP2.md has the list | REDONE knowingly; 182 `tools/*.sh` stand today |
| A keeper is never judged by the compiler it tests | WISP:49-54 | Decided | Same rule as "by a compiler that passed" | Hold in `prove` |
| Flags, not variables | WISP:56-67 | Decided | PART: see settings | With the table of switches |
| One form for a differential test, eight conditions | WISP:69-89 | Designed | PART: `prove` has cores, warm, stopped, compiler | Compare the eight with `prove`'s rows; not done here |
| What each keeper holds | KEEPERS:33-111 | Sorted 11-26 | PART: a list for the owner stands (wisp/01) | First 8 |
| No Python | NO_PYTHON:7-111 | 63 files then, 47 at train 49 | 14 today: 9 in `tools/`, 5 benchmark baselines (owner asked, :111) | The 9 go with the old compiler. Ten shell scripts then with Python inside still stand (census, db_corpus, store_attacks, warm_edit_bench and others) |
| Storyboard: states, snapshots, nine families of claim, each with a mutant | STORYBOARD:219-579 | Built, slices 1-9 | Library on the old compiler | "Each check has a mutant" is worth keeping for `prove` |

## UI

None of it compiles on avra3 for a page or a phone: avra3 has no such target.

| What | Where | Number, date, result | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Phone bar, simulator, 10,000 rows | UI:480-535 (11-25) | Cold start: UIKit 778 ms, ours 971 -> 816. Memory 32.6 against 50.1 -> 38.6 MB. Toggle 21.9 against 136 -> 25.2 ms | Not run | The bar stands |
| A plain `for` in a list must window by itself | UI:443-478 | The board as written, 10,000 rows: 37.8 s and 3.5 GB | std-ui/src/tree/rows.av; not judged here | First check at restart |
| Text measure remembered | UI:480-535 | 270 -> 1.9 us | Library | none |
| First page paint | UI:480-535 | 1,416 -> 706 ms at 120 ms / 4 Mbit | Library | 318 KB module never broken down |
| Octets a button | UI:1844 | 78 -> 61 -> 23 B; 100,000 listeners -> 1 | Library | none |
| One differ for page and phone, ours | UI:443-478, 355-360 | Owner 11-27; replaces the plan at :2322 | Library: std-ui/src/realize/native | Ignore Appendix A's earlier choice |
| Where a frame's time goes, 40 leaves | UI:2416-2517 | Build 19.9 us, plan 10.6, frame 48.9, diff 50.6 | Library | Writing the frame costs most |
| Percent sizes | UI:559 | Was not landed | Stands now: std-ui/src/place/solve.av:188 | Drop from the waiting list |
| Contrast proven for every theme pair | UI:273-345 | 49 pairs, lowest 3.08:1 | Library | none |
| Dev loop | UI:1299, 2299 | Cold 2.7 s, one line 1.1-1.6 s, most of it `wasm-opt -Oz` | No dev loop on avra3 | No `-Oz` while developing |
| Server kept inside the compiler | UI:1845 | Cold 1,972 -> 2,177 MB; one-file edit 339 -> 637 MB | NOT NEEDED now | First 9 for the cause |
| Phone shells: UIKit, Compose | UI:351-371 | Decided by a spike | Library | none |
| Waiting experiments: wasm unwinding for `defer`, hot channel, canvas | UI:687, 827, 845 | Unwinding +8,056 B on the board | LACKS | When UI restarts |

## Rows of SPEED_PRIOR_ART to change

| Row | Change |
|---|---|
| Rank 9 and line 58, toolchain files pinned | Add DURABILITY_DEFERRED:25-36: no wall moved in the old compiler, at most 0.8% of a no-op. The 5.4 -> 1.5 ms is for stamping 1,000 files alone. |
| New row | Map walk without a copy: built in the runtime, not called by avra3 (First 1). |
| New row | Refusal cases over one store: 1,770 -> 750 cpu-s (First 4). |

## Read

Read whole, 22 of 22, all in `docs/`: 2026_11_16_UI, 2026_11_17_SERVICES, 2026_11_18_DURABLE_QUEUE, 2026_11_24_CONFIG,
2026_11_24_DURABILITY_DEFERRED, 2026_11_24_GATE_SPEED, 2026_11_24_MAPS_AND_SETS_DESIGN, 2026_11_24_ONE_ANNOTATION_SPELLING,
2026_11_24_STORYBOARD, 2026_11_25_TARGETS, 2026_11_25_WISP, 2026_11_25_WISP_INVENTORY, 2026_11_26_C_IMPORTS, 2026_11_26_KEEPERS,
2026_11_26_NO_PYTHON, 2026_11_27_INPUTS, 2026_11_29_CASE_KEYING, 2026_11_29_COST_KEYED, 2026_11_29_ONE_TIME_WORK,
2026_11_30_A_PLACE_IN_ANOTHER_FILE, 2026_11_30_PIPELINE (a 16-line pointer to 2026_12_02_BUILD.md), 2026_11_30_STATIC_GRAMMAR.

Not read: none of the list. The patch messages were read in part only: the first 29 KB, then test/02, 03, 07, warm/w1-image,
warm/const, wisp/01 and 05. "No patch does it" for First 1 rests on a search of every patch for `avra_map_walk`.
