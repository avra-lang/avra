# What the list `d-archive2` already holds

Read-only, 12-11. 68 files of `.lead/archive`, each read whole. All of them are about the OLD compiler (`std-avrac`, `cli`).
Nothing was built or timed here. "avra3 today" was looked up in `packages/{avra3,std-avra,std-engine,std-native,std-syntax,std-c,wisp2}`.
Every number is THEN, in its own setting; none is a claim about avra3. A fact from `.lead/SPEED_PRIOR_ART.md` is not repeated.

Short names, all below `.lead/archive/`: NL = plans_2026_11_05/NIGHT_LOG.md · NL17 = plans_2026_11_05/NIGHT_LOG_2026_10_17.md ·
TW = 2026-11/lanes/store-tw.md · MF = 2026-11/status/nodes-means-fix.md · CI = 2026-11/status/ci-design.md ·
GA = 2026-11/status/db-gather.md · ST = plans_2026_11_05/STATUS_2026_11_05.md · HO = plans_2026_11_05/HANDOVER_2026-10-13.md ·
SW = plans_2026_11_05/SMALL_WINS.md · HS / HH = 2026-11/survey_2026_10_30/harvest_store.md / harvest_hold.md.
"cli" = a check or build of `packages/cli`; "Sprite" = the rented Linux machine of that time.

## First

| # | What | Why it counts today | Do |
|---|---|---|---|
| 1 | **The memory soundness check was lost in the copy.** Old: `std-avrac/src/compiler/soundness`, called from its `memory.av:86`. `std-native/src/memory.av` is a copy of that file and has no such call | NL:757-764: it found a real read of freed memory that every passing test hid. NL:780: 152 findings the first time it ran over the old suite; L2_BACKLOG: 142 "still alive", 10 reads across a region, not all sorted into real and false | Bring the check over to `std-native`, on in specs and off in builds. Ask it of the compiler itself once |
| 2 | **Adding a fn: the names-a-file-writes key, and its list of attacks** | REDONE by check/02 and check/07. Then: 76 -> 7.2-7.6 s (TW:55, :86). `tools/fn_add_attack.sh` holds 43 checks | Keep check/07. Take the eight cases of TW:32 and the two of TW:96, :105 as specs: a name that shadows the prelude's, a method added to an `impl`, a name that collides with an import, a name only generated code writes |
| 3 | **Answers worked out again and held to what was kept: built, and nothing runs it** | HH:228 and NL:484: the same check found stale answers then. avra3 has it, `audited` (std-engine/src/audit.av:21); only engine_spec calls it. It finds the fault no spec was written for: a key that misses a read, META's and PAR's whole risk | Call it from `avra3 --verify`, or after each edit of a `prove` row |
| 4 | **A cold build's machine code starts only when the front end has ended** | SW:31: the main thread stood idle 13.5% of a cold build while emit ran. avra3: `image.av` `linked_units` starts after `reached` is whole | Hand a wave's objects out while the next wave is read. No row of SPEED_PRIOR_ART has it. Not measured on avra3 |
| 5 | **A closure is named by its node's number in the definition** | `lambda_of` (lowers.av:4173), spelled `~lambda<n>`. A line added above a closure renames it, so each later closure of that definition is made and linked again (read from the code, not run). Then: NL:771, and DB_LANDING_PLAN:69-76 says what to name it by | Number closures by their order in the definition, not by node. Small |
| 6 | **Wrong answers met once, as cases** | Each is a defect class that came back: table "Wrong answers met" below. avra3 has specs for most | Write the rows marked owed there (host fn edited warm, a shape moved under one name, a cycle of types, a tool that never ends) as rows of `wisp2 prove` |
| 7 | **Test results kept by what the test read, not by the compiler** | CI:36-39: 330-630 s of each group was programs run again. TEST's patch keys a run by its image, so a compiler edit that moves the image of a test runs it again | Right as it is (native has no evaluator). Mend the hole the patch itself names: a test that reads a file when it runs is not run again when that file moves |
| 8 | **A cycle's inside answers are for the asker alone** | REDONE by par/07 and par/16. PROVISIONAL.md:3-17 is the law; HO:208: one question on a cycle ran 173 times, 3 after (cold 132 -> 109 s) | PAR has the law already. Take the count: how often one question of a cycle runs in a cold build. WORK's recorder can say it |
| 9 | **Every kind of edit, one table** | REDONE by work/00, work/01 and wisp/03. NL:389 has the kinds with a time each | Nothing to build; hold W8 to that list, with "a declaration added" and "an exported const's value" in it (the two slowest then) |
| 10 | **Sources trusted by their stamp: the owner's word went both ways** | HO:19 and HS:53: sources always read and hashed; a stamp-first check (90 -> 56 ms) refused. NL:327: a guarded stamp allowed on 10-12; HS:53 (later) says no again. avra3 trusts the stamp (files.av:92, :235) with a guard for young files | Ask the owner once and write it down. The text is what FRONT_END §22 rests on |

## Wrong answers met

| What | Where | Then | avra3 today | Redone or owed |
|---|---|---|---|---|
| A `collect … in closure` answered another program's members | MF:198-203 | fixed: the members are in the key | HAS: `linked_fns(mark, entry)` (package.av:1442), `gathered_for` (reached.av:285); collects_spec | - |
| A deleted file's reads refused instead of answering "not there" | TW:78 | built | HAS: `ABSENT` stamp, text none (files.av:60, :239) | - |
| A name looked for and not found must be a read too | TW:99-106 | built | HAS: an answer of none is kept like any | - |
| The root package's top-level file missed: an old object, a silent wrong program | DB_NODES_HANDOVER_2026_10_22:24-30 | fixed | HAS: `entry_calls`, `unit_object` with `at: null` are questions | prove's warm rows edit it |
| A host fn kept as a stub AND as a body under one name | NL17:146, :156 (#893) | fixed; "never keep an object LLVM refuses" | HAS the second half: every module is verified (llvm.av:492). Host fn with a body edited warm: LACKS a case (host_rows_spec has none) | owed, one row |
| An exported const's value moved and another file kept the old one | NL:212, :484 (#597, #658) | fixed | HAS: warm_adversarial_spec (h), (i) | - |
| A cycle of types hashed by which was asked first | NL17:244 | fixed by the component's own key, 5.4 -> 1.2 s analyze | HAS for code: `cycle_hashes` (code_hash.av:165). A cycle of types: not looked for beyond layouts_spec | owed, one case |
| One type's shape changed under the same name, an instance kept | INST_FACTS:24-27 | attack written | HAS by asking: a layout is a question the instance read. LACKS the case | owed, one row |
| An expansion cut by a limit said nothing; `Expr` lost its methods | MF:107-116, NL17:241 | fixed: the run pays only for its own memory, and speaks | HAS: a tool is a process; `Stopped(why)` is said at the item. NOT there: no time limit on a tool that never ends | owed, small |
| A check reused over another compiler's store read "0 errors" | ST:23-24 | found | HAS: code in every key | - |
| A short method table kept while an `impl` was still being made | MF:77-81, HH:160 | "answer it, do not keep it" | NOT NEEDED: no table is filled while it is read; each is a question | - |
| A partial parse taken as whole | NL:738 | fixed | HAS: `unread` says it (package.av:1156) | - |
| `float !=` with the wrong compare: not-a-number | NL17:216 | fixed | HAS: `!=` is UNE, unordered (llvm_emit.av:17) | - |
| A formatter printed `(x \|> f)?` as another program | NL17:108 | fixed | FMT prints from the grammar's layout; its patch's specs were not searched for this form | owed, one case to FMT |
| A compile must end as a fixed point of its own writes | DB_NODES_HANDOVER_2026_10_22:97 | law | HAS: the builds s2 = s3 of each landing; wisp/05 `compiler` row written, not run | - |

## What an edit works out again

| What | Where | Then | avra3 today | Redone or owed |
|---|---|---|---|---|
| One fn added moves the module's surface for every file | TW:17-25 | 118 s private, 77 s exported, cli | PART: names are asked one at a time (`layer_entry` package.av:1035, `declaring`); the surface still holds every name until check/07 | REDONE: check/02, /07 |
| A declaration numbered by how many stand before it | TW:52; ST:38-64 | named by package, module, name; then no answer was reused across processes | HAS: `AvraItemName`, `AvraSymbol` | - |
| A definition asked by its own text, places apart | ST:38, NL17:40-47 | a comment at the end of a file asked 975 questions | HAS: `definition_texts` (package.av:1778) | - |
| A question keyed by a file's TEXT | NL:461 | +82 s cold; "key by name" | PART: `item_tree(text, …)`, `signature(text, …)`, `typed_file(file, texts)` are keyed by item text (package.av:409, :1181, :1187) | look at what those keys weigh (META: arguments are 57 of 316 MB) |
| A const's outline holds its type, never its value | GA:18, :22 | 14 -> ~4 s | HAS: `unwritten` types it alone; `const_fold` apart (package.av:1508, :1952) | - |
| An `impl`'s outline is its signatures, not its bodies | NL:528, :550, :582 | a method edit 131 -> 29 s | HAS: `signature` and `piece_calls` without code (reached.av:127) | - |
| Interfaces judged by stored stamps, not rebuilt | GA:5-7 | 674 -> 60 ms; 56,000 -> ~700 lookups | HAS PART: the frontier; still 108,673 looked at | REDONE: par/10-16 |
| A lowered unit that can never be checked again is not saved | ST:27 | 178 MB a run; lower 52.5 -> 20.3 s cold | not needed as built: every key lasts. `held_here`/`vouched` hold a few in this run only | - |
| A `dyn` value reaches its trait's whole set | MF:182-190 | by trait name: 26,206 -> 19,887 reached | NOT NEEDED: a `dyn` box holds the table of its own type; the hash follows that table (code_hash.av:125) | - |
| One pass at a unit's end dropped whole attempts | NL:697 | 771-991 s against 149 s | NOT NEEDED: no attempts; a question is asked again alone | - |
| Whole-relation reads counted, named, held to a number | NL17:21, :34, :38 | 15 -> 2 (#844) | LACKS: `by_name`, `homes`, `definers`, `sources` read a whole package and nothing names them | owed to WORK: one count |
| Two ledgers of what is valid drift apart | ST:82 | a decision named wrong | HAS one: the engine's traces. The frontier is a second thing to be kept equal | PAR's graph_spec is the guard |

## Cold build, machine code, link

| What | Where | Then | avra3 today | Redone or owed |
|---|---|---|---|---|
| Where a cold suite goes | CI:34; nodes-operators:8-10 | 160 s on 4 cores: emit 70, analyze 25, lower 23, parse 16, keep 13 | `--time` says steps (times.av) | the cold's unnamed 18-46 s is still owed |
| Emit by buckets named by what they hold, 32 of them | NL:530, :565, :590 | one-edit emit 9.7 -> 1.9 s; build 41 -> 33 s | LACKS: one unit a module | a middle way for cold: buckets by file. Same row as SPEED_PRIOR_ART's "many fns in one object" |
| Objects as wide as the machine's cores | NL:590 | cold emit 37.4 -> 25-29 s | HAS: `processes_at_once` | - |
| Scans over every fn, a module: 75% of making LLVM code | NL17:106 | one index a batch, -12 s cold suite, same octets | HAS: `emit_index` (llvm.av:142), and a module holds only its own bodies and stubs | - |
| LLVM's merge of equal code | SW:30 | 6.3% of a cold build | on here: merge-functions and one extra pass before the pipeline (llvm_wrapper.c:1900-1905) | owed: time one-unit modules with both off; a module of one fn has little to merge |
| `lld` in place of the system linker | db-measure:19 | 1.69 -> 0.20 s on Linux (GNU ld) | LACKS on Linux: clang picks the linker (image.av `link`); macOS unaffected | for Linux, one word |
| LLVM linked whole: start 24 -> 12.6 ms | NL17:214 | relocations 260,000 -> 2,000 | NOT NEEDED: loaded at first use (link/06) | - |
| Seed built unoptimised | GOAL_2026_10_10:61 | link 58 -> 9 s | PART: gen0 stays so by rule; avra3's `OPT` is one constant | SPEED_PRIOR_ART row 3 |
| What does not standing cost: memory mapped files, asking again inside one process | HO:135-144, NL:621 | no gain (12 ms; +0.7 GB) | - | do not try again |
| A rule's finding for each node kind in one dispatch | GA:17-19 | 344 ms on one edited file: 29,259 runs over 1,568 nodes | HAS in check/01: "every one is tried in one walk, each at the nodes of its own kind" | REDONE, rightly |
| Rule findings worked out across cores | nodes-operators:13-15 | 3%; shelved | - | do not try again |

## Memory and store

| What | Where | Then | avra3 today | Redone or owed |
|---|---|---|---|---|
| A store bounds itself | TW:8-11; NL17:234 | one reached 14.8 GB; after: 2.1 GB -> 427 MB | HAS: `outgrown`, `collect_aside` (main.av:120) | META: 08, 11, 14 landed |
| New values added at the end, all written again only past 2x dead | TW:8 | cold 283-312 -> 175 s | HAS: segments; written again past a quarter dead (store_spec:1075) | - |
| Lists of reads shared, not copied, an answer | MF:158 | 243,000 lists of ~55: 127-145 MB; ~5% to win | LACKS: each trace has its own (engine.av `EngineTrace`) | REDONE: par/12 "what was read is one run" |
| The index opened without reading it, and found by halving | NL17:251; db-warm:20, :27 | a linear look made a cold build 480 s against 105 | HAS: tiers read by slots (store_spec:246, :327) | - |
| Octets written one at a time into a cell of eight each | MF:135-143; NL:713-717 | peak 4,475 -> 2,657 MB; then -5.3% instructions in chunks | HAS: encoder in C (`std-engine/src/encoding`) | not re-measured |
| Hashes kept as 16 octets, never as hex text | HO:171; SW:14 | reading hex 5.2% | HAS: `EngineHash` two words (hash.av). `AvraUnitId` the same. `worked_ahead` still compares by `.spelled()` (parallel.av:26) | small: `distinct_by(it.key())` |
| Text hashed a character at a time | SW:13 | 7.6% | HAS: BLAKE3 in one call | - |
| Names kept once in a table | SW:25 | 8.2% of a cold check | PART: names are text in every symbol; `symbol.spelled()` is made again at each look (reached.av:117, :129) | WORK: count `spelled` calls |
| Counting and freeing | SW:32 | 26% of a cold check, 11.7% of a cold build | as SPEED_PRIOR_ART says: no region | - |
| Leftover state after a test kept alive | MF:122-130; WAKE_REPORT:54 | 4,444 -> 985 MB | avra3: each spec file a process | NOT NEEDED |
| A list of reads grown past what is asked of it | NL17:202 | a read written down while reading: no end | HAS: an edge once (verify.av:46) | - |
| Answers worked out again and compared, every one | HH:228; NL:484 | found two stale answers | HAS, but nothing runs it: `audited` (audit.av:21) is called by engine_spec alone | owed: call it from `avra3 --verify` or a `prove` row. Cheap, finds keys that miss a read |

## Tests and tools

| What | Where | Then | avra3 today | Redone or owed |
|---|---|---|---|---|
| The browser check passed by skipping | NL17:134; errors-cascade:12 | a skip says its reason; a missing browser fails | old tools only | law for `wisp2 prove`: a row that built nothing fails. wisp/05 says it does |
| Programs broken by machine, 1,350 of them | NL17:60 | no compiler defect; `make defects` | LACKS over avra3: no such verb in wisp2 | cheap check of FMT .310 and the parser's holes |
| Every message seen once by a test | errors-cascade:14 | 137 -> 64 unseen | PART: voices_spec | - |
| Time judged by processor time and instructions | MF:145-152; MAIN_GATE_2026_11_02:79-83 | wall off 2.5x by machine; counts within 2% | REDONE and better: work/01b, instructions within 2.2% | - |
| The same edit twice is found, not worked out | db-measure:23-24 | use an edit never made before | wisp/05 says an undone edit is one of its cases | law for every timing |
| A formatter's verdict kept a file | nodes-fold-design:5 | 1.45 s over 1,439 files | HAS in fmt/01: `formatted`, `printed_item` are questions | REDONE, rightly |
| `explain --stats`: how many of each question were found or worked | TW:151-169 | #747 | HAS: `--time`; counts in work/01 | REDONE |

## Language and library

| What | Where | Then | avra3 today | Redone or owed |
|---|---|---|---|---|
| `..` in lists, maps, calls, patterns | NL17:225, :233 | landed | in the compiler's own grammar (avra.av); `[..xs, ..ys]` is used at names.av:21 | - |
| A derive per instance asked alone, stopped where its text is the same | NL17:206-213 | owner: yes; design | HAS: companions printed as text (generated.av), a tool's ask as data | - |
| A cell knows when it was last written | NL17:195-217 | owner: yes; a design for a running program | not looked for in `@std/engine`; it is the UI's | waits with UI |
| Task scope, `within`, unwind | ui/studies/context_avra_facts:7-187 | built | HAS: within_spec, unwind_spec, tasks_spec | - |
| `ambient` seat | context_avra_facts:358-389 | decided 2026-10-04, unbuilt | HAS another form: `ctx` and `contexts_spec` | the study's word is out of date |
| A read parked on a closed socket waits for ever | NL17:180 | fixed in the runtime (#904) | same runtime | - |
| Daemon | HO:18; NL:598 | owner: none | none | refused |

## UI (waits by the owner's order; only what would be lost)

| What | Where | State |
|---|---|---|
| iOS on UIKit with SwiftUI inside it; Android on Compose; one differ, many appliers; our solver places, the platform measures | studies/native_rendering_prior_art:20-51, :848-883 | a recommendation of 2026-11-17, not a decision |
| Recolour, do not restyle; background and text colour in pairs, contrast proved when built; light, density and contrast apart | studies/theming_prior_art:835-962 | study |
| Half of `Style` (elevation, text size, line height, tracking) reaches no target | studies/ui_where_we_are:475-478 | as of 2026-11-16; not looked up again |
| A mounted page never follows the system's dark mode | same:479-482 | same |
| A repaint walks the whole view: the exact path is off | same:503 | still off unless `AVRA_EXACT` is set (std-ui/src/realize/dom/live.av:61) |
| `realize/dom/dom_event.av`, 1,639 lines, said to be a dead copy | same:579 | the file still stands, beside `tree/dom_event.av` |
| No `derived` or `query` words; WAL by choice; generic components yes | UI_LEAD_HANDOVER_2026_10_27:171-177 | owner's decisions |
| Router a component of a library; per-request values by guard and context | UI_LEAD_HANDOVER_2026_10_20:56 | owner's decisions |

## Read and not

All 68 files read whole; `NIGHT_LOG_2026_10_18.md` is empty. None left unread.
Not checked in avra3, and said so in its row: FMT's `(x |> f)?`, a cycle of types, the UI rows of 2026-11-16.
Papers of process only (gates, landing, rosters) gave no row: batcher, sched-orders, seed-run, LANDING_GUIDE, LANDING_RUN, REORG, LANE_BRIEF, HAIKU_RULES.
