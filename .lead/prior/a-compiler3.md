# a-compiler3: what the December design documents hold

Read 12-11 over the trunk at ccef034ee4. Nothing built or run. `HAS`/`LACKS` is told by reading and searching the code; where a program
would have to run to know, the row says so. "Prior art" is `.lead/SPEED_PRIOR_ART.md`: its rows are not repeated.

Short names: BUILD = docs/2026_12_02_BUILD.md, FRONT = docs/2026_12_02_FRONT_END.md, MEANING = docs/2026_12_03_MEANING.md,
SAVED = docs/2026_12_08_SAVED.md, TYPING = docs/2026_12_08_TYPING.md, COST = docs/2026_12_09_COST_INVENTORY.md,
IDENTITY = docs/2026_12_09_IDENTITY.md, WISP2 and TABLE = docs/2026_12_10_WISP2.md and its `_TABLE.md`, ZERO = docs/ZERO_COST.md.

## First

| # | What | Where | Why now | What to do |
|---|---|---|---|---|
| 1 | Kept answers worked again after each build and compared | BUILD:2665-2670 | Built, and avra2 runs it after every build and test (3 answers, small budget). avra3 never calls it: `audited` is only in std-engine/src/audit.av:21 and avra2. The store, graph and code keys change daily now | Call `audited` at the end of avra3's `ran` (avra3/src/main.av), aside from the timed part; a row of `wisp2 prove` with a large budget |
| 2 | Order can change a type: the solver guesses, then patches | TYPING:60-105, 198-260; MEANING:1014-1016 | Four defects in a day. The owner answered and put it after the compiler builds itself; that came 12-09 (MEANING:1072). No lane has it, and no row of the README says it waits | A README row. Its step 0 is small: type each spec's program under 16 orders of its rules and list what differs |
| 3 | A trailing block's body is not held to its seat | MEANING:1012 (126a), 1016; TYPING:296-299, 323 | Ordered to land "now", 12-08. std-avra/src/avra.av:495 `trail` still ends in `it = L`, a type nothing binds; no spec gives a wrong body | The two constraints TYPING gives, and the spec `p.each(1) { x -> "s" }` refused. First run it: not run here |
| 4 | Marks the new compiler reads nothing of: `@sealed`, `@must_use` | MEANING:765-769, 816-819 | 24 types outside the old compiler are `@sealed` (`EngineHash`, `CacheKey`'s kind). std-avra has no such law, so with the old compiler gone nothing holds them | Two laws in std-avra, before avra2 and the old `check` go. Same list: rows under "Laws" below |
| 5 | Test results kept: what was measured, and the fault met | BUILD:2194-2206, 2076, 2669 | Lane TEST writes this again. avra2: std-text unchanged 75 ms, one case edited 159 ms, a compiler body edited and its test 1.71 s (this Mac, 12-01) | Hold `avra3 test` to these numbers. Its kept result must hold no time of a case: that was the fault |
| 6 | Work counted: the old rows and what each is worth | FRONT:966-986; ZERO:18-19; MEANING:1100 | REDONE by lane WORK, knowingly (work/00-what-we-had.txt). What is not taken up: a failing limit. Today the counts are said and nothing refuses | Give `answers worked twice in one run = 0` and `same answer again = 0` a `wisp2 measure` row as work/01 lands |
| 7 | Lists and map buckets copied to grow | COST:17-22, 196-202; ZERO:73 | 27 places still stand: std-syntax 13 + 2, std-native 2 + 3, std-avra 1 + 5, std-ir 2, others 2 (my search, one-line forms). work/13 mends one file. The map form (`avra_map_value_taken_at`) is a row avra3 never calls | Not 27 edits: lower `x = x.concat(y)` as `extend`, and `m.set(k, (m.get(k) ?? []).concat(v))` through that row, in std-avra's lowering |
| 8 | Big answers cut into shared parts, after a count of what that saves | SAVED:161-195; MEANING:1102 | Each build writes hundreds of MB and META is at "arguments kept once" (57 of 316 MB). The count that decides the cut is written and lies in worktree avra-lane-y | Run that count once before META's next cut; it says which size pays |
| 9 | The old `check`'s laws that avra3 says nothing of | BUILD:2333-2356; MEANING:886, 1246-1247 | 475 laws in the old compiler. avra3's coverage spec counts grammar, not laws. Lane CHECK lists only the warnings | One list: each law, HAS, port, or drop by name. Rows 3 and 4 show what is lost without it |
| 10 | What decides whether `id<T>` work may start | IDENTITY:287-304; MEANING:1056, 1228-1231 | Agreed and due at the switch. Type and symbol names are still compared as text: 4 places in package.av and lowers.av, and ~3% of a cold build | Step C0 alone now: a record with an unused type parameter is flat and keys a map. It gates everything after |

## Store and engine

| What | Where (file:line) | Built, measured, decided or refused; its number and date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Self-audit | BUILD:28, 2665-2670 | built 12-02; 3 answers a command | PART: audit.av:21, called by avra2 and a spec | owed (First 1) |
| A build that can be proved: its derivation written beside the binary, `verify` makes it again over an empty store | BUILD:28, 2716 | built 12-02 | PART: std-build/src/link.av:46 writes it and avra2's verify.av reads it. avra3's `--verify` counts lost blobs, another thing | `wisp2 prove` (wisp/05) compares builds and covers the use. The file beside a release is owed only when we ship |
| Why an answer moved | BUILD:794-799, 2808 | `Engine.why` built 12-02; a command was only an idea | PART: why.av:19, no command asks it | work/01's "the read that woke it" is the same question: read it off `why`, not a second record |
| A question may touch the world only through an input | BUILD:32, 1343-1353; MEANING:1048, 1064 (1) | decided, a refusal; three hidden inputs in one day, 12-09 | LACKS: no such law in std-avra | PART REDONE: meta/12 puts C files and tools behind inputs, with a search by `wisp inputs`. The refusal in the compiler is the half still owed |
| One question an object, not one a build | BUILD:2392-2398 | 87-91 -> 13-14 ms, 22,400 bodies | HAS: objects.av `unit_object` | - |
| A large answer (over 64 KB) in a file of its own | BUILD:2469-2477 | built 12-02 | HAS: std_engine_store.c | - |
| Once per value: equal parts of one answer written once; lists of small numbers packed | SAVED:79-81, 145 | built 12-08; std-text answers 9,304 -> 4,403 KB, store 19.6 -> 14.1 MB | HAS: std-engine encoding | - |
| Reading without a copy saves little; the decoding is the cost | SAVED:147 | measured 12-08: 551 KB fewer copied, time within noise (0.385 -> 0.375 s) | HAS the view; each wrapper still decodes whole | a warning for PAR and META: count decoded octets, not copied ones |
| One answer never holds another's answer; no hand-made memory beside the engine | SAVED:71-84 | decided 12-08 as two rules; 6 hand memos counted then | LACKS: no rule | owed; the first stops the growth META is cutting by hand |
| Big parts of answers shared between answers | SAVED:161-195 | designed; waits for a count of parts by size | LACKS: searched `engine_cut`, `ENGINE_NODES`, `Asked<` | owed (First 8) |
| Answers made in the store's own memory, no writing pass | SAVED:124-126 | decided 12-08, not built | LACKS | after PAR's columns, which change the same code |
| An input with no stamp lets go of all its readers, each process | MEANING:821-827 | ~3,000 checks for 400 fns unchanged, 12-06 | PART: par/10 says what moved by the graph; meta/05 finds an answer as it was | REDONE by those two; nothing more to take |
| Sweeps that wait for every open build | MEANING:1130 (184) | 1.0 -> 2.7 GB in ten minutes, 12-10 | HAS: meta/08, 11, 14 landed 12-10 | done; 184 can be struck |
| The store's index in C, to be written in Avra | MEANING:1134 (186); BUILD:2791 | owner asked 12-02 and 12-10 | C: std-engine/src/c/std_engine_store.c | after META's cuts |
| A question asked by one that calls itself goes as deep as the program | MEANING:838, 1217-1219 (220) | traps at 100,000 | PART: a question that reaches walks a list | waits for its own trigger |
| A question's name is one text, read apart by ten readers | MEANING:791-795 | 12-06 | LACKS a record for it; `QuestionId` text stays | take it when PAR's columns change the store's format, not after |
| Filing rows straight, not by search | MEANING:1473-1475 | 1.08 -> 0.48 s for 11,613 rows, ~40 us a row; other key forms gained nothing | HAS: package.av `filed` | - |
| System memory taker, forks | MEANING:1390-1394, 1417 | refused: freezing the heap before a fork | - | in prior art; a core's pages given back is "written, no lane" in the README |
| Two processes of one lane on one store | MEANING:901; 957-961 | found and paid 12-08: a fork inherited open files | HAS: store keyed by process | - |
| A compaction that writes far more than it frees | MEANING:941 (91), 925 (83) | 15 KB of store a source line, 12-08 | REDONE: META | old numbers are the old cache's; do not compare |

## The front end: typing, parsing

| What | Where (file:line) | Built, measured, decided or refused; its number and date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A solver whose answer no order can change | TYPING:198-310; MEANING:1014-1016 | designed 12-08; owner: local only, refuse two arms with no common type, a type named once refuses the grammar | LACKS: typing.av:902-913 still holds `followers`, `forcing`; searched `permut`, `shuffl` | owed (First 2) |
| Cost of typing in a long fn | MEANING:1024 (b) | 0.5 ms a node; 4,000 statements 9.6 s; each wait looked at every round | PART: tree links kept (9d5e3b05a1) | not measured since. A time row with one long fn finds it; today's growth programs add fns, never lines |
| Each definition typed once | MEANING:1098 (169) | 92% of piecing was repeated; 1,416 -> 915 s | HAS: package.av:1190 `typed_items` | - |
| A binder over a payload that may be absent | MEANING:879, 897 | open type, 12-07 | PART: patterns .307 in flight | FMT's 00 and 00b are this; check their specs hold `Result<int?, E>` |
| Parser decisions learned and shared | FRONT:754-800 | 14.3 -> 1.9 s; 104 M -> 98 M steps at compile time | HAS; learned tables landed 12-10 | WARM's "parser as data" is the last part |
| Long walks are faults of the grammar, not the parser | MEANING:1004 (122) | a cap on depth refused: 18% less memory, twice the time; shorter by default refused, broke 7 specs | HAS: `predict.av` | do not try the cap again |
| Avra parse speed, JSON speed | FRONT:569-598, 724, 810 | 1.5 -> 47.8 MB/s; JSON 59 -> 614 MB/s | HAS | no row holds them: one line of `measure` would |
| Parse in place after an edit | FRONT, P19 | built apart, never called | LACKS | in prior art |
| A refusal worded by its law, not by the solver | MEANING:877 (59) | decided 12-06, a name on the constraint | LACKS: searched `said:` in avra.av's constraints | owed; goes with the solver |
| A refusal that carries its edit | MEANING:995 (118) | put off until the compiler builds itself | LACKS: searched `AvraEdit`, `fix:` in std-avra | due now by its own words; `avra fix` dies with the old cli otherwise |
| Broken text costs one item | BUILD:2593; MEANING:871, 939 | 12-08 | HAS: .310 landed 12-10 21:49, fmt/05 | - |
| A type name that meets a generated view's name | MEANING:975 (108) | every view of the file vanished, nothing said | not found in declarations.av: run it | owed a probe |
| A formatter that keeps meaning: parentheses, `if !(x is .V)` | BUILD:941, 1173; MEANING:983 (112) | three faults of the old fmt | in flight: fmt/01 reads its own text again and refuses a changed tree | REDONE well. Take the three programs as cases; also `fs[0]()` (MEANING:675) |
| Printer read off the grammar | FRONT:264, 282 | designed 12-02 | in flight, lane FMT | REDONE as designed |

## Laws avra3 lacks or may lack (old `check` holds them)

Only the first two were searched in full. The old compiler still builds and checks these packages today, so nothing is open until it goes.

| What | Where (file:line) | Built, measured, decided or refused; its number and date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `@sealed`: made only where declared | MEANING:816; CLAUDE.md | in the old compiler | LACKS: no `sealed` in std-avra | owed (First 4) |
| `@must_use`; a comparison dropped | MEANING:765-769 | in the old compiler | LACKS: no `must_use` in std-avra; used in std-test | owed (First 4) |
| A host fn's laws: one name once, none the platform has, who opens it | MEANING:760-763 | one seat law paid 12-06 | lowers.av:1312 `host_row` answers none for a seat of no one word; no refusal found by `host_seat`, `twice` stands for a module's names only | owed with a build for a page |
| A raw pointer that leaves the fn its owner lives in | MEANING:1140 (189) | 12-10 | LACKS, recorded | trigger is another landing |
| `?.f(x)` skips the two-seats law | MEANING:1044 (142) | found 12-09 | lowers.av:4778 `asked_method` does not call `exclusive` (its three callers are 4422, 4473, 4494) | likely open: one program says |
| A `dyn` seat takes any type | MEANING:1362 | found 12-04 | HAS a rule: types.av:119 `holds: IMPL` | check the case has a spec |
| `join` over numbers | MEANING:1445 | printed an empty line, 12-05 | prelude says `List<string>` (List.av:174); not run | one spec |
| Warnings | MEANING:1180-1181 (205), 1246 | refusals only | LACKS any warning | CHECK knows |

## Generators, C, the link, the back end

| What | Where (file:line) | Built, measured, decided or refused; its number and date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A generator's answer named by all its tool reads | MEANING:873 (57), 999 (120) | wrong answers kept, 12-06 and 12-08 | PART: check/04 landed; C of other packages still not (.305) | REDONE four times under four names (par/02, par/04, check/04, fmt/02 + meta/12). meta/12 should close 57, 120, 203 and .305 together |
| No path in an answer about C | BUILD:1713-1725 | learned 12-02 from `@std/c`'s own index | in flight: meta/03a, link/11 | REDONE: the same lesson, second time |
| C: one key, headers found by the compile, object found with no process | BUILD:1534-1628 | TLS 4.9 s -> 59 ms, SQLite 15 s -> 72 ms | HAS: std-c/src | - |
| Nearest name said for a missing C name; `--c` | BUILD:1602-1610 | built | LACKS: searched `nearest`, `c\.undefined` in std-c, avra3 | small; after the link |
| `__has_include` of a header that comes later | MEANING:1167-1168 (200) | 12-10 | LACKS, recorded | - |
| Tools' trees read less: asks by file | MEANING:1068 (154) | 241 asks, most for a dependency's tests; 582 of 1,274 s | HAS: generators per file | WORK's "cut" is the next step of it |
| A tool that cannot be built fails its own asks alone | MEANING:997, 1114 (177) | built 12-09 | HAS: generators.av | - |
| The grammar in a package of its own | MEANING:1203-1206 (216) | a parser tool 23 -> 15 packages, 206 -> 95 files | LACKS | waits on `@std/build` letting go of the old compiler |
| Many fns in one object when cold | MEANING:1213-1216 (219) | measured 12-11: 4.05 -> 2.20 s and 5.69 -> 2.78 s on one core; refused for now, since an edited build would no longer be the same bytes | LACKS on purpose | Prior art row 4 says "none" measured and "could be most of 55 s": out of date, it is about half |
| LLVM's version in an object's name | MEANING:1030 (135) | owed 12-08 | HAS: llvm_wrapper.c:559 `avra_llvm_emitter`, objects.av:181 | strike it |
| One wrapper file for LLVM | MEANING:1010 (125) | two copies broke a build 12-08 | two, alike today; `tools/twins.sh` holds them | goes with the old compiler |
| A list written whole costs its square | BUILD:2531-2556 | 8,000 calls 2.52 s; 1,000 0.27 s | PART: `dead_here` reads every register of the scope at each instruction, std-native/src/memory.av:1449 | owed; a `measure` row with a 4,000-item list shows it. The test runner met it (BUILD:1909) |
| `ruled` copies its list of spans a node | MEANING:1024 (c) | 12-08 | stands: lowers.av:3681 | one line; WORK |
| `calloc` after a fork is not zero on macOS | BUILD:2599 | measured, 2 of 9,601 tables | HAS: cleared in the runtime | - |
| Bodies that never leave the frame; loops over a list joined | ZERO:82-83; MEANING:1024 (a) | joining map, filter, length 5.2x | frame closures yes, joining no | in prior art; its design was in a scratch folder, not the tree |
| Uniform boxes for wide values | MEANING:903 (72) | refused by the owner 12-07 | HAS inline layouts | do not try again |
| Wide map keys inline | MEANING:1001 (121) | 30 -> 8.5-9 ns a probe; text keys 18.5 | HAS: lowers.av `filed_keys` | the staged key's two calls still owed |
| An absent part may hold any word | MEANING:1006 (123b) | unprobed | not found | one program: two equal keys with an absent payload |
| Run a program, change a fn in it | BUILD:373-380, 816-823 | built 12-02 | PART: std-build/src/child.av:51; avra3 has no `run` | LACKS `run` at all; after the overlay, which is another way to the same end |
| Warning on inlining that never happens | MEANING:1006 (123a) | a leaf at 270 against 225 | LACKS | WORK's leaves' rule; add its check as a spec |
| `once`, `ctx`, `within`, unwinding | MEANING:643-666, 923; 1752-1843 | built 12-05 to 12-08 | HAS: lowers.av:3082, 2469, package.av:1287 `parks` | `yield`, `channel`, `select`: grammar only, no lowering |

## Tests and tools

| What | Where (file:line) | Built, measured, decided or refused; its number and date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Tests kept by what they reach; speeds | BUILD:824-836, 2194-2206 | table above; also one std-avrac case 0.92 s | in flight, lane TEST (test/03) | REDONE (First 5). Same shape: each test's image a question, files looked at read by it |
| Ask each file for its cases, never one list | BUILD:1899-1912 | 24 ms against 2.1 s for 18,278 cases | test/03 reads `cases.av` a file | take the shape; see `dead_here` above |
| One process warm, forked a test | BUILD:1917 | 0.4 ms a fork at 1 or 500 MB | test/03 starts a program a file | measure first; macOS checks a new 85 MB image (MEANING:1138) |
| A test stopped after 30 s silent | BUILD:2088, 2095 | built | test/03 has it | - |
| A signal is said, never an exit code | MEANING:991 (116) | paid 12-08 | test/03 has `stopped_short` | - |
| Budgets of reads in a spec | BUILD:2155-2161 | decided | LACKS: no `costs(` in std-test | goes to `measure` by WISP2's rule 1 only if a package asks |
| A package whose tests never ran | MEANING:1060 (150a), 963 (102) | std-graph "no spec cases", std-meta red | not known | TEST: refuse a package that has tests and ran none |
| Specs that read beside the folder they start in | MEANING:1062 (151a) | 106 false failures, 12-09 | test/03 runs at the package's root | take the loud reader too |
| `eval == native` | MEANING:1232 | the second engine goes with avra2 | LACKS by choice | say by name who holds the memory pass honest after: the guarded run (`AVRA_RC_GUARD`) over the specs |
| Four commands, one table each | WISP2:14-35; TABLE:74-105 | agreed 12-10 | in flight, wisp/03-05 | - |
| What tests a change reaches | TABLE:94-99 | `affected` | HAS: wisp2 affected.av | branch `wisp/closure` is named as older work to read |
| The 45 C tests of the runtime | TABLE:25 | not run since 11-30 | wisp/04, its spec not run | first of wisp2's list |
| Runtime settings from a declaration inside wisp | TABLE:62 | the runtime needs it | stands: runtime/avra_settings.h | wisp cannot go before it moves; the owner picks where |
| Seed: how to make it | BUILD:1438-1509; MEANING:985 (113) | one file, not pieces; 82 s cold; not optimised 2 s against 15 | PART: wisp2 seed.av | REDONE: take that recipe and 113's list of steps (build twice alike, once over nothing, placed by a move) |
| Runs that time need the machine alone | MEANING:1092 (166) | 12% of a core beside a suite, load 184 | README's one heavy run | PART; light.sh still runs beside a timing |
| Test a new law over an empty store | MEANING:1054 (147) | a law passed every suite, then refused std-syntax | README: each landing builds over an empty store | HAS |
| An instrument's numbers for avra3, phase 2 of the cost list | COST:204-210 | owed, never run | WORK's counts replace it | strike it |

## Language and library asks still wanted

Wanted by the compiler's own code, each with its line. `count`, `max` and `sum` stand in the prelude; `count(test)` does not.

| What | Where (file:line) | Built, measured, decided or refused; its number and date | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Built then for the old compiler: `r catch null`, method values, `extend`, `Ref<T>`, a keyword as a field, a named number as an index | BUILD:1014-1099 | 12-02, 12-03 | HAS `extend`, `Ref`, method values by search; others by the std packages that use them and build | - |
| `xs.present()`, `count(test)`, `keyed_by`, `sorted_by`, `scan`, `trim_end`, a list with room | BUILD:866, 883, 1195; MEANING:875, 910, 917, 943, 1038 | `present` 22 places by hand; `sorted_by` written three times | LACKS all: searched std-prelude, std-text | MEANING:1038 lands them once the new compiler builds every package: one pass, with their sites |
| A map comprehension; `Set<T>` | BUILD:870, 1158; MEANING:565 | asked twice each | LACKS | COST S3-S5 (45 slow searches) want `Set` |
| `?.` carrying on to the end of its chain; a static fn or a variant's maker as a value | BUILD:928, 939, 1162 | - | not all probed | - |
| A trap answers `never`; `!` on a `Result` | BUILD:1080-1083 | - | LACKS `Never` in avra.av; TYPING:364 wants it too | with the solver |
| A lambda that writes through a caught `self` writes a copy, nothing said | BUILD:1222; MEANING:277 | - | `exclusive` is another law; not found | one program; MEANING:1034 asks for its voice |
| An import of a name that is not there, unused; an unread `let` | BUILD:1189, 1206 | silent | not found: searched `does not export`, `unread` (about contexts) | into the list of First 9 |
| `_` in a pair walk, unary `~`, a nullable fn type, a program as a literal | MEANING:927, 929, 945, 1022 | - | LACKS `~`; others not probed | - |
| Generated names that meet a user's | BUILD:905; MEANING:1082 (161) | put off until builds are fast; wrong code with no word where the types fit | half written on lane/ii-hygiene | its trigger has come: cold went 1,274 s on one core (12-09) to 179 s on three (12-10) |
| Columns by a mark (`@arena`) | BUILD:1097 | - | LACKS; PAR writes columns by hand | REDONE by hand: par/10-14 are its witness when it is built |
| One `id<T>`: two words, minted or derived; `index<T>` in a process | IDENTITY:59-76, 287-304 | agreed 12-09, 12 steps | LACKS: searched `id<`, `index<`, `Interner` | owed from C0 (First 10) |

## Where the documents are out of date

- Prior art row 4 (many fns in one object): measured since, about 2x, refused 12-11 (MEANING:1213).
- MEANING:1030's last line (LLVM in an object's name) and MEANING:1130 (sweeps beside builds) are paid, not said so.
- ZERO:19-20 and its classifier (ZERO:22-49) name `make cost`, `avra census` and `tools/cost.baseline`: they run the old compiler only. No
  instrument today finds a new place of any ZERO row in a program avra3 makes but `wisp2 allocs`.
- COST's counts (12-09) have fallen by the mends of 12-09 and 12-10; its line numbers no longer hold.

## Read

All ten files of the list were read whole: BUILD, FRONT, MEANING, SAVED, TYPING, COST, IDENTITY, WISP2, TABLE, ZERO. None is left unread.
The waiting patches were read by their messages' heads, and whole only for check, fmt, meta/12, wisp, work/01 and the comments of test/03.
