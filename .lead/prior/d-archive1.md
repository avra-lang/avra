# d-archive1: what the November archive already holds (read 12-11)

59 files of `.lead/archive/2026-11/`, all read whole. They are about the OLD compiler (std-avrac, std-relation, std-program, cli), October
to early December 2026. `archive/…` below is that directory; `lanes/…` is inside it. "cli" = `packages/cli`, about 504 files.
"Sprite" = the rented 8-core Linux machine. avra3's column is the trunk at ccef034ee4, read as source; nothing was built or run.
Rows already in `.lead/SPEED_PRIOR_ART.md` are not repeated. REDONE = today's work does it again. None of SPEED_PRIOR_ART's rows was found wrong.

## First

| # | What | Where | Today | Do |
|---|---|---|---|---|
| 1 | An independent check that what the memory pass placed is sound (each value released once, none read after) | lanes/l2.md:3-68; lanes/squeeze.md:348-450 (a real read after release, found on two machines, invisible to every run) | LACKS. Searched `soundness`, `sound_check`, `use after` in std-native, std-ir, avra3. The same kind of fault was paid by hand on 12-09/10 (meta/04 raw pointers) | Port the law, not the code: a second reading of `memory()`'s output in std-native, on in `prove` and `avra3 test`. The old one's 152 false alarms came from re-deriving the pass's own map: hand it that map |
| 2 | One package built from two checkouts, then every kept file that holds a checkout's path named | ONE_PATH_2026_10_31.md:95-98; `tools/path_leak_attack.sh` still in the tree | PART, REDONE. meta/03a and link/11 (.331) each mended one path by hand. Specs hold single questions (places_spec.av:138, clang_spec.av:55), no whole build does; `prove`'s draft has no such row | Add the row to `wisp prove`: the same source in two directories over one store gives one program, and no record holds either path |
| 3 | Two builds that differ are told apart by the first QUESTION that differs, not by the file | lanes/lower-regress.md:211-259, lanes/lower-cold.md:47-89, CLAUDE.md's tracing law; weeks went on guesses (HANDOFF_FABLE:117: three wrong hypotheses) | PART. Built and unused: std-engine/src/derivation.av:24 `where_apart`, why.av:29 `moved_reads`; only engine_spec.av calls them | `prove`, on a failure, prints `where_apart`. One call |
| 4 | Found answers worked again, a sample each run | CENTRALIZE_AUDIT_2026_10_31.md:21 | PART. std-engine/src/audit.av:21 `audited` stands; avra2 calls it (commands/building.av:96), avra3 never does | Call it in `prove` and in the aside job, never in the build's own time (MEANING 38 says why) |
| 5 | An answer cheaper to work out than to read back is not kept; nor one whose reads can never stand in a later process | HANDOVER.md:43 (lower 52.5 -> 20.3 s cold, 178 MB a run less); lanes/db06.md:45 (a small scan: 35 us to restore, 34 to work out); db06.md:2-3 (two such questions kept: +2.5 and +2.9 s cold, no edit gained) | LACKS. Every question is kept; `EngineTrace.micros` (engine.av:103) already holds the cost and only `audit.av` reads it | META's "next cut of what a build writes": list each question by octets kept against micros to work out, and stop keeping the losers |
| 6 | An edit's receipt is taken with a fn added ABOVE, every answer's hash compared between two processes | lanes/db-land.md:49-155 (16,617 of 16,617 equal), lanes/lower-cold.md:47-89: two runs of the same text agree 100% and prove nothing | PART. `grow.sh`, `law.sh` and `prove` use a body edit; they compare counts or the last file | One more edit kind in `measure`: fn added above; "worked for the same answer" must be nil |
| 7 | One whole-program walk turned into one answer a declaration can cost more than it saves | lanes/lower-cold.md:239-272: which fns write, per declaration: cold bodies 6.7 -> 17.1 s, nothing gained on an edit, dropped | REDONE in shape: `parks`, `reads_of`, `reads_context` (std-avra/src/package.av:1287-1318, `@least`), and WORK's table has `parks` growing with the program (wisp/NEXT.txt) | Before work/12: take the cold price too. The cost was N askers each walking the same summaries again |
| 8 | Idiom rules in the compiler | lanes/edit-path.md:9 (5.9 s of a cold check, 504 files); lanes/squeeze.md:111-120 (a filter by node kind wins under 1%: the time is the rules' own bodies) | LACKS. Nothing in std-avra or avra3 runs a `rule`; avra3's check drops them when the old compiler goes | Say it in the retirement list; when built, one question a file, off in `build` (edit-path.md:24: check after build 21.7 -> 89.3 s when the build left them undone) |
| 9 | Time is in how often a thing is asked, or in first reads, not in octets; a count alone does not tell | WARM_PATH.md:3-9; lanes/items-kept.md:37-74,180; lanes/lower-regress.md:14-17 (7.35 M walks removed, no gain); lanes/db07-runs.md:142 | Same choice is open in WARM, META, PAR | Before building: work/01's instructions and WORK's "worked twice" table, three runs, the middle one |
| 10 | A store filled from a DIFFERENT tree must never make a build slower than an empty one | lanes/slow-gen1.md:31-58 (149 s empty, 991 s filled by another tree); CI_RULE.md:47-50; ONE_PATH:95 | Unmeasured. The cause (whole attempts thrown away) is gone, but a new worktree resumes no frontier: main.av `resumed(BUILT, root: …)` is kept by directory | One timed row: the compiler built from a second directory over the shared store, against an empty store |

## Warm edits

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Edit table, cli, by kind | lanes/scenarios.md:13-29 | 10-12, Sprite: body 7 s, comment 6.4, fn added 72-88, signature 34-86, field 45-55; build after a body edit 50-69 s | HAS the same question: `.lead/patches-20261210/warm/edits.sh`, wisp `warm_edits`; 3 lines 28-159 ms | kinds missing there: rename of a local; a file deleted |
| The first edit after a store is restored reads high | lanes/scenarios.md:44; items-kept.md:184 | 19.5 s against 6.4; one sample misled twice | grow.sh makes one edit before the one it counts | done |
| Text constants that hold code hashes moved other objects | lanes/edit-path.md:62-67 | 30 of 63 objects remade -> 1 by giving them one place, 10-12 | HAS: objects.av:261 `codes_object` | REDONE 12-10 as link/07 (411 objects -> 1) |
| Closures and literals named by their place in the FILE moved neighbours | lanes/edit-path.md:234-319 | named by content and turn, 672e5a18 | HAS: items.av:1041 `~lambda${it}`, lowers.av:2309 `~data${e}`: by the node within its own definition | nothing. The old attack first proved nothing: its literal had been inlined |
| A whole-program "who refers to whom" answer read by each unit | lanes/edit-path.md:113-153 | 11,525 of 14,631 units lowered again for one body; 57 after | HAS: one unit an answer (objects.av `unit_print`, code through its print) | nothing |
| An impl's outline hashed its bodies | lanes/lower-cold.md:13-23 | 114 -> 8 s for one method edit | HAS: a definition is read by its signature (package.av:1711) | nothing |
| A body read its file's whole list of names | lanes/lower-cold.md:91-196 | 16 changed -> 1 | PART: check/02 "names one at a time" waits | REDONE: owed in CHECK |
| Places beside the declaration, never in an answer | lanes/decl-lower.md:44-71,139-157 | valid answers 0 -> 491 of a body edit | HAS: package.av:2560 `moved`, spans from the item | nothing |
| An id of this process inside a digest | HANDOVER.md:57-72,114; decl-lower.md:124 | nothing stood until gone | HAS: types and symbols are spelled | nothing |
| What a change reaches, by a backward index | lanes/db06.md:97-100 | 15-19 ms first call, 2-3 after | HAS PART: std-engine/src/frontier.av; par/10-16 | in flight |
| A suspect list alone gives no time | lanes/items-kept.md:180 | measured, no gain while the rest is walked | par/10-16 take the walk away too | keep both together |
| Discarded attempts, held files, guessed first sets | lanes/decl-lower.md:161-220; items-kept.md:113; lower-regress.md:261-339 | 36.7 s over four attempts; guessing 69 -> 22.8 s | NOT NEEDED: avra3 makes one attempt | nothing |
| A remembered read set keyed by the entry | lanes/lower-regress.md:297-339 | refused: reads too much | NOT NEEDED | nothing |
| References kept per key | lanes/decl-lower.md:31 | refused: 8.95 -> 10.7 s | - | do not retry |
| One verdict for a whole program | WARM_PATH.md:51 | refused | avra3 has `program_refused`, a question over its files | nothing |
| A live process asked again | lanes/db06.md:66-76 | 10-13: 15.2 s for a body against 8.5 fresh, +0.70 GB an ask | NOT NEEDED: refused today too (SPEED_PRIOR_ART:155) | nothing |

## Nothing changed

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Every leaf an input names, in one row | lanes/noop-row.md:5-34 | 235 -> 159 ms, #669; the compiler's own name by stamp -23 ms | HAS: the frontier holds inputs with stamps | nothing |
| Its attacks, 34 | lanes/noop-row.md:15-34 | listing unread: 5 fail; any leaf unread: 13 | PART: places_spec, left_spec; a variable a manifest spells, and an object a manifest names, were cases there | check those two exist once meta/12 lands |
| Another package's tests are no input | lanes/slow-gen1.md, report 15 | 1,470 -> 565 files, 171 -> 114 ms, #762 | HAS: package.av:360 `library` | nothing |
| An image that stands is not placed again | lanes/batcher.md:43 | 0.57-0.73 -> 0.36-0.50 s, #699 | HAS: the image is a question, `left` in image.av | nothing |
| Octets digested, never decoded text | lanes/nodes-derives.md:23-28 | -36% instructions, #624 | HAS: files.av `octets_at`, read only where the stamp moved | nothing |
| A stamp taken within two seconds is no stamp | lanes/nodes-derives.md:11 | size, times, inode; null when young | HAS: std-io/src/io.av:181 `stamp` | nothing |
| Mapping the store instead of reading it | lanes/db06.md:88 | saves 12 ms at most there | HAS: std_engine_store.c:333 | nothing |

## Cold builds, the parser

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| One table of operators in place of a ladder of rules | lanes/op-rule.md:20-43,168-240 | 10-14: 34-38% off a parse; a ladder costs about 79% of attempts (db07-runs.md:32) | HAS: folds with tiers, std-syntax/src/compiled.av:271 | nothing |
| Postfix links read by one loop | lanes/op-rule.md:109-127 | designed, -190 lines | HAS in another form: chains in the grammar | nothing |
| Literal ids, capture frames, a wider memo | lanes/db07-runs.md:117-145 | refused: 2.5%, 4-6%, nothing | NOT NEEDED: another parser | nothing |
| Files parsed twice | lanes/db07-runs.md:103-113 | 145 of 505; 3.5 s | HAS: an item is one answer by its text | nothing |
| Two parsers held to each other over the tree and broken copies of it | lanes/db07-runs.md:2-7; op-rule.md:75-83 | 1,775 files and 16 sets of broken copies, no difference | PART: std-syntax/src/fuzz.av, reparse_spec | take the cut and doubled tokens for FMT's and the partial parse's proof |
| A grammar that stops half way accepted in silence | lanes/op-rule.md:196-223 | refused since #752 | not looked up in std-syntax | a spec, if none |
| Cold profile, old compiler | lanes/db06.md:228-253 | counts and frees 26% of a check; LLVM's merging of equal ends of blocks 6.3% of a whole build | avra3 compiles each unit at level 2 (objects.av `OPT`) | a one-line trial: that one LLVM step off in development builds |
| Consts worked out at compile time | lanes/nodes-shape.md:11-22; slow-gen1.md:90-135 | 20.8% of a cold check; the evaluator itself 0.5%, the rest bookkeeping; half the consts are plain literals | HAS PART: lowers.av:4101 `folded`, `laid_down`; consts as data is WARM's | literals straight from the node, first |
| A per-const step that redid the file's whole read list | lanes/slow-gen1.md, reports 8-13 | 41.5 -> 3.7 s | NOT NEEDED; `reached` grew x4.2 at 2N for the same reason | REDONE by WORK (work/11) |
| Type shapes spelled out as a tree where they share parts | lanes/edit-path.md:4; lower-regress.md:104-123 | one shape 3 MB; 182 -> 105 s once named by hash | PART: a symbol is its spelling with its arguments (objects.av `u.symbol.spelled()`); no size was ever taken | one count: the longest symbol and their sum in the compiler |
| Two types of one shape shared a row | lanes/edit-path.md:50 | 74 of 4,394 wrong | HAS: the symbol names the types | nothing |
| A generated program of many bodies kept as 16, 32, 64, 256 objects | lanes/edit-path.md:70; batcher.md:38 | 32 won: emit 9.7 -> 1.9 s; 64 more objects cost the link nothing | avra3: one object a unit | the number for SPEED_PRIOR_ART's "many fns in one object" |
| As many emitters as cores | lanes/edit-path.md:71 | 37.4 -> 25-29 s at 8, +0.1 GB | HAS: `processes_at_once` | nothing |
| Where the old compiler could split over cores | lanes/par-scope.md:12-30 | only parse; ids by arrival blocked the rest | HAS: no such ids; reached.av:254 | nothing |
| One annotation's work repeated 173 times in a file | lanes/nodes-self.md:1-9,82-111 | 257 settles -> 86, busiest file 3; -23 s | HAS: what a generator makes is one answer (generated.av) | nothing |

## Memory and code generation

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| An octet's two digits built as text each time | lanes/squeeze.md:304-321 | a table: 154 M boxes fewer, 26% of a cold check's | HAS: std-engine/src/hash.av:20 through `word_hex` | nothing |
| Octets pushed one by one into a writer | lanes/squeeze.md:66-75,136-190 | in runs: cold -5.2%, small questions dearer; dropped. Copy and set back: +23.5% | std-engine/src/encoding/writer.av, not measured | do not retry the second |
| Values read after the block that owns them closed | lanes/squeeze.md:388-450 | a spec's failure words; mended by keeping the block open | not looked up | row 1 of First would say |
| Walks with their closure placed inline | HARVEST_ADDENDUM:52 | old branches capture-inline, walk-inline | LACKS: MEANING 5 of the running list wants it | owed, as "chains with no lists" |
| Calls that keep the frame pointer, so samples name callers | lanes/db06.md:215 | `AVRA_FRAME_POINTERS=1`, #726 | HAS: std-native/src/c/llvm_wrapper.c:249 | use it: nobody's script sets it |
| A recursion guard in every pass | HANDOFF_FABLE:163 | 6,000 deep broke a pass | HAS: std-syntax/src/parser.av:22, 1,000 deep and refused in words | nothing |
| Code by templates, copy and patch, a C target, live programs, superoptimiser, fork-join from purity | HANDOFF_FABLE:95-110 | OWNER-APPROVED plan 11-10, nothing measured | LACKS | the owner's word stands; no list of today names it whole |

## The store and the engine

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Change-only deltas, compaction from the newest frontiers | HANDOFF_FABLE:47-52 | built in std-program | HAS: frontier.av | REDONE once already; meta/18 keeps one |
| Frontier roots never expired | HANDOFF_FABLE:163 | a defect | HAS: by age, meta/06 | nothing |
| One file held open, three writes a record | lanes/db06.md:388-402; squeeze.md:202-243 | 13,301 opens -> 1. Holding records back for one write refused: other processes read them | HAS: one segment a process | nothing |
| Sealing in one sort and one pass | lanes/db06.md:370-378 | 14.5% -> 1.4% of a check | HAS: std_engine_store.c:894 | nothing |
| A question is never keyed by a long text | lanes/db-old-prs.md:176-201 | a 137 KB key cost 82 s; bound 4,096 octets | PART: a key is a hash, but the arguments are stored and hashed each ask, with no bound. `typed_items(path, texts)` and `item_tree(text, …)` take texts | a count of argument octets an ask; META's "arguments kept once" (57 of 316 MB) is the same cost |
| A question with a number for its key | lanes/db-old-prs.md:23 | 1,195 instructions against 18,140 for text | not measured | with WORK's per-ask numbers |
| Rows of one run handed to other machines | HARVEST_ADDENDUM:12,82 | `avra cache export`, ~100 lines, never ported | LACKS | only if a build is split over machines |
| `cache log`, `show`, `gc` with age and size | lanes/db-05c.md:15-33 | drafted, #816 | PART: main.av `--collect --tell`, `--verify` | nothing |
| Served and worked, time and traffic a family | lanes/db06.md:139-150 | `explain --stats` | PART: `--time` (times.av), work/01 | in flight |
| Why a thing was worked again | lanes/decl-lower.md:161; tools-fix.md | `explain --why` | PART: why.av, no command | with row 3 of First |
| A cycle's inner readers read what the first pass gave | lanes/nodes-self.md:82-110 | settles 257 -> 86 | HAS: `@least`, par/07, par/16 | nothing |
| The old one-mechanism law: one spelling of a key, one way to judge | ONE_PATH:22-37; CENTRALIZE_AUDIT:13-28 | nine codecs, five read lists, 45 hand keys, ~8,000 lines | HAS: `@Encoded`, `EngineQuestion`, one trace | nothing |
| A saved thing about a file deleted since | lanes/lower-regress.md:356 | crashed | HAS: places_spec.av:278 | a build-level row for `prove` |
| An entry that did not read its own body | lanes/edit-path.md:160-192 | an old answer served | HAS: objects.av `entry_read` | nothing |

## Language and the compiler's shape

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Sugar as rules into a small core | HANDOFF_FABLE:54-57 | `??`, `if`, `for` live in std-avrac; names kept apart | HAS PART: `sugar … means` in std-avra/src/avra.av:730-736 and on, 11 lines; most forms lower directly | FRONT_END 132 asks for more |
| Nodes built by the grammar, not by hand | lanes/builders-inventory.md:18-31; nodes-records.md:59; nodes-step5.md:19 | 115 builders, 1,327 lines; 24 only refuse | NOT NEEDED: std-avra has no builders, `AvraPatterned` and views read trees | nothing |
| A field that is not part of what a node is | lanes/nodes-self.md:26; nodes-facet.md:10-57 | `@local`, `@facet` | NOT NEEDED: places are beside | nothing |
| A field's default crossing to a generator | lanes/nodes-field-default.md:7-9 | two landings: the field, then its reader | HAS the field: std-meta/src/meta.av:367 | the two-landing law holds for any grown `@std/meta` shape |
| A `once` answer or host fn in a module nobody read vanished from a warm link | lanes/host-fn-held.md:1-10 | fixed #664 | HAS: reached.av:133 `hosted` | a warm row in `prove` with a host fn |
| A compile-time argument that names a declaration skips its seat's check | lanes/db-01b.md:30-36 | a hole | not looked up in std-avra | one program to try |
| A law said only at another file's use is not judged again warm | THE_PLAN.md:40 | open | PART: `mistyped` is asked a file (package.av:1983) | CHECK: one warm case |
| `closure_entry_b` prints `[]` in a batch; `within_net` dies in a forked child | THE_PLAN.md:37-38 | open, old compiler | not run by avra3 yet | TEST will meet both |

## Tools, tests, process

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| A result is keyed by its inputs and worked out once; a test's verdict too | CI_PROCESS.md:42-80 | compiler keyed so; the verdict never built | PART: `avra3 test` asks `@question`s (patches-20261210/test/03, 04), not landed | take the rule as the proof of TEST: nothing changed runs nothing |
| A count of work, never time, on a shared machine | lanes/squeeze.md:53-54 | two trees' totals are not comparable; take both sides in one run | work/01b | REDONE, rightly |
| Attacks are proven by removing what they guard | lanes/noop-row.md:26; CENTRALIZE:21 | each fails without its check | `prove`'s draft says what each row caught | done |
| A script that clears a store clears only its own | CI_RULE.md:47-50 | stores poisoned by a neighbour | one shared store, a directory a run | nothing |
| `paths in two checkouts`, `digest compared`, `symbols held` as scripts | `tools/path_leak_attack.sh` stands; digest_diff.py, durable_symbol_attack.sh, parse_diff.py are gone from the tree | laws, not code | not in 2026_12_10_WISP2_TABLE.md | rows 2 and 6 of First |
| Grammar, gates, lanes, trains, Sprites | CLOUD_LANES, lanes/land-run, mega-integrate, db05c-reland, ci-wall, db-07e, tools-fix | process only | NOT NEEDED: replaced | nothing |

## Read

Read whole: all 59 of the list. Not read: none.
Also read, not on the list: lanes/tools-fix.md. lanes/store-tw.md is not on the list and was not read: it belongs to someone's list or to none.
"Not looked up" above marks what was read in a document and not searched in avra3's source.
