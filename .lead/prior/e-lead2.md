# Prior work: list `e-lead2` (handoffs, rescue 11-19, patches) and the recovery logs

Read against the tree at ccef034ee4, branch pipeline-rebuild, 12-11. Read only: nothing built, nothing run.
"avra3 today" is from reading and searching code, never from a measurement.

Short names: `H/` = `.lead/handoff/`, `R/<lane>/` = `.lead/rescue-2026-11-19/<lane>/work/handoff/`, `P9/` = `.lead/patches-20261209/`,
`P10/` = `.lead/patches-20261210/`, `L/` = `packages/std-avra/src/lowers.av`. Logs: `log <lane>` = the file in `.lead/recovery/compact/` named
at the logs' table. Old numbers are of the OLD compilers: Linux, 4 cores, unless a row says another machine. They rank; they do not predict avra3.

## First

| # | What | Where | Number | avra3 today | Do |
|---|---|---|---|---|---|
| 1 | Slot reads the type proves | log parallel-main:39413-39626, :40635-40665 | a list walk 40 → 13 instructions, its 2 calls → 0 (a pointer stepped, no test at all); 43-47% of guarded reads were box slots proven by type. The payload-read part alone moved no compile time (:42107) | HAS: landed cacac3839e (12-11): a small edit 31.5 -> 23.9 G instructions, 140 lines cold 31.1 -> 28.4 G | Split `slot_at`: `slot` (field, payload, tag) and the counted walk read the proven row, an index keeps the checked one. A walk is proven only where the list cannot shrink under it. Count instructions before and after |
| 2 | Consuming seats | R/lowering-quality/avra-lane-lowering-quality.md:89-107; R/spec-harness/ir-gaps.md:37 | 340 → 323 ms on its program | PART. The memory pass honours a `consumed` mark (`std-native/src/native.av:49-52`, memory.av), and only a spec sets one (`std-native/src/tests/rides_spec.av:223`): dead on real code | Infer the mark from a lowered body. `unit_face` (avra3 objects) must then carry it: a caller kept over a callee's old ownership crashed the old compiler (replayed/warm-ownership-repro.md) |
| 3 | Objects made beside the front end, one pool; a tool asks for cores again | P10/work/cold/cold.md:35 | at most 38 s of the cold build, after changes 1 and 2 there (3 cores, this Mac) | LACKS: P24 is planned, no patch; `objects_ahead` runs after `reached` (avra3/src/objects.av:153) | The largest cold item nobody has written. Share decoded answers first: splitting the old check over cores cost +43% CPU, cores decoding and merging each other's answers (log lowering-quality:29712-29719) |
| 4 | Memory returned a question at a time | log parallel-main:27246-27257, :29076-29080; log wrong-answers:15462-15516 | 90% of boxes die in the question that made them, with 52% of all counts | LACKS (`region` in std-engine/src, runtime/avra_hot.c: nothing) | Read the design, `H/REGIONS_DESIGN.md`, before any new allocator work. Its crux: a count of 1 licenses a write in place, so stage 1 keeps the counts |
| 5 | Std's answers shipped with the compiler | H/std-once-design.md:29-49, :83-98; log defects:6566-6601, :15860 | a json program: check 5.7 s → ~100 ms, build 6.1 s → ~460 ms. Design bound for the cli: 130 → 27 → 9 s | LACKS; SPEED_PRIOR_ART has the row with a smaller gain (14.5 → 9.9-11.4 s) | Take purity computed from each answer's own reads, not a list. Ship lowered bodies also: typed only took an http build 1.04 → 2.35 s (log defects:19531) |
| 6 | Many small kept answers cost more than they save | H/s-decl.md:14-17; replayed/avra-lane-replay-layer-commands.md:68-70 | keeping them added 17.5 s to a 25.9 s lowering; about 9 s of it was per-answer cost | REDONE risk: META's and CHECK's splits make more, smaller questions | Price one kept answer in avra3 before each split: time, bytes and edges |
| 7 | Laws for `avra3 check` | H/differential-2.md:204; R/spec-harness/subset-triage.md:17-25; replayed/SWEEP_RANKED_2026_11_23.md:6-35 | 284 codes: 84 same, 82 wrongly accepted; 1,191 fixtures swept: 118 accepted, 11 false refusals | PART: about 135 spoken refusals in std-avra; `check` is in flight | Use the fixtures as the new check's list. Start with the five forms accepted unjudged: two reached LLVM as bad code |
| 8 | Do NOT retry: lent answers and "Grown" | log parallel-main:6066, :27431-27437, :27572 | retains −0.13 to −0.39%, boxes +0.11 to +0.71%; parked | not there | R/parallel-main/HANDOFF.md:36-54 still calls them approved. That is out of date |
| 9 | Unboxing before WORK's layouts (work/06 on) | H/avra-lane-unboxed-values-report.md:239-277; H/nullable-pair-step0.md:15-39 | 70M boxes fewer (−13.4%) = 0-2% CPU; reads and counts are the cost. A nullable flat record as a pair gave a second-generation fault never found | PART: value enums in one cell and strided lists are there; a flat record's nullable is a one-slot box | Rank by reads and counts removed, never boxes. Read the ruled-out table before the pair is tried again |
| 10 | Quadratic appends in the std library | P9/check/growth-sites.md:3-8 | 40k appends to a field's list 5.9 s, to a local 2 ms (this Mac) | Two still stand for certain: `std-http/src/form.av:306`, `:317`; also listed `std-validate/src/formats.av:87`, `std-ui/src/realize/dom/exact.av:145`. The other eight were not opened | Fix the 12 in one small patch: write in place |

## Cold build

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Table of a cold cli build | H/cold-build-table.md:6, :13-26 | 130.6 s wall, 356 s CPU; floor 116 s at 4 cores, 76 at 8 | NOT NEEDED: another pipeline | `cold.md` is today's table |
| Emission at -O0 | H/cold-build-table.md:31, :49 | 130.6 → 82.7 s; emission 48 → 5 s | refused for avra3's gen 0 (`link=whole`, optimized); row in SPEED_PRIOR_ART | none |
| What a build spends on std | H/cold-build-table.md:43-45 | 96.5% of items were std's | LACKS | First, 5 |
| Cores times threads | H/cold-build-table.md:51 | 16 modules at once on 4 cores, 5.8 GB peak, same CPU | PART: cores are taken a wave | owed with First, 3: one count of cores for both |
| Laws read each item again | H/cold-build-table.md:52-54 | 24.4 s CPU | PART: `cold.md:36` names `seat_escapes`, 7-20 s, the same fault | REDONE: read the kept typing |
| Serial parent | H/cold-build-table.md:55-58 | about 40 s on one core | LACKS a whole answer; PAR's waves | owed |
| Objects by bucket | H/bucket-scheme.md:9-38, :42-43 | 512 buckets peaked at 9.7 GB | NOT NEEDED: one object a unit (avra3/src/objects.av) | do not return to buckets |
| Cold table, 12-10 | P10/work/cold/cold.md:31-40 | 279 s on 3 cores (this Mac); changes 1-4 end near 115-125 s, six cores 75-85 | changes 1 and 2 written (check/08, link/06), 3 not, 4 new | the 45 s goal needs more than this table holds |
| Generator asks | P9/lanekk/DESIGN.md:3-7, :15-19 | 52% of asks came from tests; one wave for all | HAS one run for many: `generated_ahead` (std-avra/src/generated.av:188) | check that no test file is asked in a build |
| Tools read too much | P10/work/MEANING-216.md | a tool reads 23 packages, 206 files, where 15 and 95 do | in flight with WORK | owed |
| Reach over cycles | H/lane-a3.md:4 | 5.3 → 0.9 s | HAS: `components` (code_hash.av:152, package.av:2357) | none |

## Warm edits and the engine

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Table of edits | H/warm-edit-table.md:15, :34, :49 | literal 3.50 s, body 6.62, signature 13.35 | another pipeline | the three kinds are still the right ones to time |
| Readers found by a pass over every edge | H/warm-edit-table.md:76-82 | 0.6-0.7 s an edit | in flight: PAR's graph in columns | REDONE: find readers from what moved only |
| Directories of tests walked | H/warm-edit-table.md:72-73 | 4,768 opens an edit | not measured here | count `open` on a warm edit once |
| Names of items that do not move | R/warm/HANDOFF.md:50-52 | planned: an item added before others 266 → ~8 laws rerun | HAS: `AvraItemName` (package.av:2045) | P10/train/REVIEW.md row 6: `definers` is still one map a package (:1810) |
| An item's summary as a firewall | R/warm/HANDOFF.md:54-55 | designed | HAS in shape: `signature`, `unit_face` | none |
| No key holds an index into another answer | H/lane-a3.md:2, :7 | a trap after a warm edit; sweep owed | not swept | owed: one read of every question's key |
| Compare oracle first | H/lane-a3.md:9 | the fold trapped before the oracle ran | not searched in avra3 | for `wisp2 prove` |
| Stale answer served by a warm check | H/hd-hold.md:25-27 | soundness fault, never to be re-baselined | not proven absent | `prove`: warm equals cold over edits |
| Packed read table | R/warm/HANDOFF.md:23 | boxes 725.3 → 704.9M | in flight: columns | REDONE, same idea |
| Names as dense numbers | R/laws-fusion/HANDOFF.md:29-31 | planned for speed | types are interned here | the logs measured it: CPU unchanged |
| Laws in one walk | R/laws-fusion/HANDOFF.md:43-46 | cli 92.7 → 83.2 s | in flight: check | take it: one walk for many laws |

## Memory and code made

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| `!` lends | H/lane-d2.md:3 | retains 118.1 → 30.9M | HAS the row and its owned twin (std-ir/src/rows.av:2174); emitted at L/:6636 | that the pass picks the lending one is not proven |
| A writing method holds its caller's box | H/lane-d2.md:4 | retains −17.5%, thaws 235.9M → 0 | HAS another way: `root_opened` (L/:7893) hands `self` on as it is, no row called | `avra_seat_opened` is not needed there |
| Where retains come from | H/lane-d2.md:5-6; R/parallel-main/HANDOFF.md:80-86 | 71.6M stores, 49.2M held views, 37.2M calls | no such table | a count by reason is worth having in `wisp2 allocs` |
| Strided lists of flat records | R/alloc-update/HANDOFF.md:38-48 | boxes 1226 → 1212M | HAS: L/:1395-1447 | none |
| Value enum in one cell | H/avra-lane-unboxed-values-report.md:239-253 | −70.28M boxes | HAS: `push_tagged`, `set_tagged` | none |
| Wider value enums | R/alloc-update/HANDOFF.md:65-100 | begun, not finished | LACKS: one word a variant at most (layouts.av) | after First, 9 |
| Range as two words | H/avra-lane-unboxed-values.md:4 | landed | HAS: `LANGUAGE_TYPES` (layouts.av) | none |
| A box without its 40-byte list struct | H/avra-lane-unboxed-values-report.md:10, :260-271 | planned; a record is 16 + 40 + 8 a slot; −35% of bytes by its estimate | LACKS | estimate only, the base is measured |
| `defer` lowered in place | R/lowering-quality/avra-lane-lowering-quality.md:30 | 877 → 36 ms | HAS: L/:2485-2540 | none |
| `m.set(k, f(m.get(k)))` in one probe | same :32 | 51 → 39 ms | HAS: `avra_map_set_at` (L/:6871) | none |
| Walk over `chars()` without a list | same :31 | 97 → 72 ms | not found by the searches made; not proven absent | time one loop |
| A unit for each settled `const` seat | same :109-119 | 790 → 61 ms | not confirmed | check with a pattern in a `const` seat |
| Unwind tests left out where nothing parks | same :191-196 | 42 → 33 ms | HAS: std-avra/src/parks.av; no loop tick is emitted at all | none |
| One method table a `dyn` | R/lowering-quality/HANDOFF.md:25 | built | HAS: L/:7455 | none |
| 32 shapes of IR that got worse | R/spec-harness/ir-gaps.md:8-39 | each with its program | not checked one by one | owed: use as cases for lowering, the first 12 first |
| `Ins.Box` | P10/work/MEANING-212.md:1-6 | written | on hold, work/06 | none |

## Check and laws

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Laws over kept items, not a whole workspace | H/check-baseline/avra-lane-check-baseline.md:28-33 | cli 245.62 → 126.21 s, 7.42 → 1.64 GB | in flight: check on questions | REDONE in kind |
| `law_findings` | R/parity-resolve-2/HANDOFF.md:32 | 40.8 → 23.0 s CPU | in flight | same lesson as `seat_escapes` |
| Forms accepted and never judged | R/spec-harness/subset-triage.md:17-25 | `(0..n).length`, a bare generic fn as a value, an empty-block arm, `fail` in a `catch` arm, a bound method as a value | not run on avra3 | First, 7 |
| Growth sites, judged | P9/check/growth-sites.md:6-15 | 158 found: 12 real, 16 bounded, 125 not growth | rule in flight with CHECK | First, 10 |
| Kinds of refusal by code | H/differential-2.md:204 | 284 codes | LACKS registered kinds: refusals are `said` texts, no `word.word` code found in std-avra/src | the owner's choice when check lands |

## Language

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Ambient `ctx` | R/ui-language/avra-lane-ui-language-ctx-step1.md:41-49, step3a:25-30 | built in steps | HAS: avra.av:319, L/:3049 | none |
| Defaults of type parameters | R/parity-types/HANDOFF.md:40-48 | built | PART: read (items.av:194, :799); a field's default in a generic record "not lowered yet" (L/:5961) | owed |
| `never`, pinned type arguments | R/parity-types/HANDOFF.md:52-74 | built | pinned calls: a `generic` rule (avra.av:615). `never`: searched std-avra/src and std-syntax/src, not found | owed if any program writes it |
| False refusals fixed | R/false-refusals/HANDOFF.md:36-39, :56-90 | a list with programs | not run | cases for check |
| The SQL grammar made once, not every call | .lead/services/CLEANUP_MANIFEST.md:12 | built | HAS: std-sql parser.av:944 | none |

## Link, tools, tests

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Rooms for moved bodies | P10/link/04b-design.md | designed and written for macOS | on hold, link/04 | see the log row on Linux below |
| Review of the train | P10/train/REVIEW.md:4-11 | 8 rows | rows 1-3 met: `emission()` in the object's name, failures not kept (avra3/src/objects.av) | row 6 half met |
| Exact counts as a gate | R/wrong-answers/HANDOFF.md:27-57 | 42 rows, band 0.05%, about 17 min | PART: `wisp2 budget` and `allocs` have tables and bands; no count of instructions, retains or reads (`census` in wisp2/src: only whole decodes) | owed: counts are steady where times are not |
| Runtime's C specs | P10/wisp/RUNTIME_SPECS.md:4-17 | drafted | LACKS (`c_tests` in std-build/src and every avra.toml: nothing) | on hold with WISP |

## Services and UI

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| Inputs, validate, http | .lead/services/HANDOFF_2026_11_25.md:17-61 | built on the old compiler | NOT NEEDED now: a waiting project, WIP_PROJECTS.md | none |
| Branches to clear | .lead/services/CLEANUP_MANIFEST.md:10-14 | the owner's leave needed | none | leave alone |

## From the recovery logs alone

No document of the list says these. Lines are of the log file in `.lead/recovery/compact/`:
parallel-main = cse_01QBqJupZAzei2S1S6XXPJDN, lowering-quality = cse_01QBqJuoEhUSvvQtKNy4jgeL, defects = cse_01QBqJunBfP8CSkAgkaCuvu3,
laws-fusion = cse_01QBqJumtjtriz9rDD1xjWYc, warm = cse_01QBqJummXpLNYcM2MzaYwF5, wrong-answers = cse_01QBqJuk1sDN2d7bA4Wx6k1D,
spec-harness = cse_01QBqJunmLveoUPzoVNUMNKB, parity-types = cse_01QBqJuoshSWsdEfYE13QV23, layer-commands = cse_01QBqJupGRwCftk5trAChaRB.
First's rows 1, 3, 4, 5 and 8 are not repeated.

| What | Where | Measured, decided or refused | avra3 today | Redone or owed |
|---|---|---|---|---|
| `if` as a sugar of `match` | parallel-main:32478-32503, :36149-36155 | 75% of rewritten nodes; lowering `if` itself −1.7 to −3.5 s CPU, retains −1.5% | HAS: `branch` (L/:4206) | never make `if` a sugar again |
| `for` as a sugar | parallel-main:38268-38457 | 12.6 nodes a site; −0.8 s | not checked | none |
| Leaf values and hash tables in packs | parallel-main:22672, :22736-22737 | −2.0% and −4.1% of wall, −7.5 s CPU, cold cli | not checked against the engine's segments | ask PAR with the columns |
| Answers read back | parallel-main:42170 | 12.5 s CPU, 1.26M asks; about 11 whole-file decodes a file | PART: `wisp2 budget` measures octets decoded whole | watch the decodes a file |
| A warm count that differed by hash order | parallel-main:13901, :16957 | 280 against 286 of the same source; the walk was made ordered | not checked | `prove`: one edit twice, one count |
| 1,024 objects by fn name | lowering-quality:7620-7635 | a leaf's emission 1.0 s → 41-49 ms, cold unchanged | HAS finer: one a unit | none |
| Frames counted from the item | lowering-quality:8770-8776, :33606 | a growing edit 0.31 s → 35-37 ms; +0.30% boxes cold | HAS in effect: places left out of `unit_print` | none |
| An emitter of our own | lowering-quality:3133-3157 | LLVM 11 of 269 s CPU there; saves ~0.55 s of 2.3; 8-15k lines | refused then; here LLVM is 85% of `image` (cold.md:25), so the old refusal does not carry | reopen only after link/06 |
| Heaviest, or most imported, first | lowering-quality:14789-14793, :15032, :28387 | gained nothing | SPEED_PRIOR_ART has heaviest first | the second failure is new |
| Check over many cores | lowering-quality:22036, :23262-23266 | 121.7 → 58.6 s, +43% CPU | in flight | REDONE: First, 3 |
| Store saved by a child after the answer | lowering-quality:29315 | cold check 62.7 → 55.2 s | not found in a search of the store; on hold rows do not name it | cheap on macOS too, if a second command may wait for it |
| Overlay linked by lld with no unwind index | lowering-quality:27804-27808 | on Linux a trap did not unwind and the program ended 0 | macOS only today | when Linux comes: `--eh-frame-hdr`, and a trap case |
| Size of shipped answers | defects:22910-22925, :11039-11046 | brotli 9: 91 MB, 5: 107.5; records 74% of bytes; 27 families never asked, 90 MB | LACKS | with First, 5 |
| Bodies lowered and never reached | defects:38100, :40151-40166 | 2,831; 5-6 s CPU; accepted | not counted | count once for avra3 |
| The timer itself | defects:40523 | 3.37 s CPU | not checked | time with the probe off also |
| Dense keys (phase, item) | warm:14871, :14906 | 1-2%; dropped | not there | do not redo |
| Walk of a node's children | laws-fusion:3159-3172 | −0.32% boxes; taken back | not there | do not redo |
| Names as numbers | laws-fusion:10180, :17717, :27774-27796 | compares −12 to −33%, CPU unchanged | types interned for other reasons | expect no time from it alone |
| A per-package cut taken out | wrong-answers:17447 | boxes +27.6% | none | a question that looks idle may be the cut: count before deleting |
| Runs at compile time | wrong-answers:15468 | 9.5% of a cold check's CPU | tools, not an interpreter | none |
| A walk over the store that never ended | spec-harness:33882, :33932 | a cycle hung a cold check past 1,800 s; law: such a walk ends whatever it holds | not checked | read PAR's walks for it |
| Gate questions asked per file | layer-commands:35327 | 4.0 → 7.6 GB, 188 s against 101 | in flight: check | REDONE risk: ask a package's law once |
| Two types of one name from two files | parity-types:36535 | one filled the other's seat, compared by spelling | identities, not spellings, by design; not run | one case for check |
| A prefix parsed twice | parity-types:35089 | `b.m<T>` became the main cost | `factored()` (std-syntax/src/shape.av:219) joins shared prefixes | none |
| A derive's imports catch the program's names | replayed/quote-hygiene.md:1-86 | never fixed | not run | one case: a program's own type named as the generator file's import |

## What was read

- The list: 66 files of 66, whole.
- `.lead/recovery/`: SEARCHED, NOT READ WHOLE. 38 markdown files: 14 large logs by their beginning, end and about 860 search hits in the agents' own words,
  with the text round the ones used here. The small reports in `replayed/` whole or nearly; `SWEEP_RANKED` to about line 180,
  `parity-resolve-2.cost-attribution` its beginning only. The 14 `.jsonl` files beside them were not read.
- "Not checked", "not run" and "not confirmed" mean what they say: no claim either way.
