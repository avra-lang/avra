# What was already done: the list `e-lead1` (98 files)

Read 12-11 against the trunk at ccef034ee4. Nothing was built or run. Words: HAS, PART, LACKS, NOT NEEDED, as the brief says.
REDONE = today's work makes again what a document here holds.

Short names for files, all under `.lead/`:
PD = PROGRAM_DESIGN.md · L13 = handoff/LEAD_2026_11_13.md · L17 = handoff/LEAD_2026_11_17_parity.md · R22, R24 = handoff/RECOVERY_2026_11_22.md, RECOVERY_2026_11_24_STATE.md ·
`h/<lane>` = handoff/20261129-1807/<lane>/work/out/HANDOFF.md · `a/<name>` = handoff/avra-lane-<name>.md · SPA = SPEED_PRIOR_ART.md.
"Old" = the compiler before avra3 (std-avrac, std-program, cli). Machine: a Linux box of 4 cores unless said. Lines of avra3's packages are below `packages/`.

## First

| # | What | Where | Number | avra3 today | Do |
|---|---|---|---|---|---|
| 1 | The build answers before its store is saved; a forked process keeps it | PD:324 (batch 34, 16db910c5a) | 9.6-12.8 s off a cold build | REFUSED 12-11 for avra3 (PRIOR_ART section 3, meta/23): par/22 keeps in 0.04-0.10 s. Before it: avra3/src/main.av:88-97 keeps the frontier, then prints the binary's path. Tonight's own logs (`~/.avra/front/done/8ab-s-x-link-rest.sh.out`:14, 42; `8ab-s-v-set-link.sh.out`:26, 86): keeping is 0.49-0.54 s of a 2.9-3.9 s compiler edit, and 7.0-11.2 s of a cold build | Port the old form: print first, let the fork keep, the next build waits for it. No row in SPA, no patch. The two rules it needs are in row 6 |
| 2 | Level 0 against level 1, both measured whole | a/switch-rehearsal-2x2-3d35d216:8-16, 27-32 | cold cli 70.2 s at O0, 109.8 at O1; one warm edit 3.09 against 9.39 s (its bucket's emit 0.2 against 6.0 s). A compiler made at O0 then works 22-31% slower | LACKS: objects.av:33 `OPT = 2` for every build | Take it as the answer to SPA's idea 3: O0 for what is being edited and for tools, optimized for the builder. Its known cost is the 22-31%, not SPA's 19.5 minutes. Also L13:340: O2 and O3 gave nothing over O1 |
| 3 | A standing library and an overlay | a/emit-speed-3:13-29, 41-47 | Linux, lld: one overlay 0.04 s, same run time. One library a bucket: 25-32% slower running, refused | In patch link/04 | REDONE. Take three things: the refusal, "link time follows the size of the OUTPUT", and its rule: the standing file may never hold a unit the overlay holds, or it goes on calling its own old copy (link/04 answers that with filled slots: check that case) |
| 4 | Tests run side by side | h/spec-harness:24-37 | warm cli tests 312 -> 74-75 s, 2.8 -> 1.05 GB; cold 941 -> 731 s | test/07 has no such thing (searched its patch: cores, parallel, longest) | Lane TEST: take the dealing: whole files as the unit, claimed first come, the longest first from times kept |
| 5 | Layouts and declarations asked by a type's number, remembered a process | L13:56; PD:1384 | old cold cli: 6.53 M asks -> 0.37 M; layout 6.7 -> 1.7 s; CPU 81-92 -> 69 s | PART: types are numbered (std-syntax/src/types.av:80), and no table by type stands in front of a layout | Count avra3's asks a type first (`--time` has the counts); it is the one front-end idea here with whole seconds behind it. See "Front end" |
| 6 | The frontier kept as what changed, and its two defects | PD:636-645, 685 | old: 125 -> 14-16 ms a warm write; folded at 4 in a chain or a quarter of the base | PART: frontier.av:293 `delta`, no limit on the chain's length | REDONE by META and PAR. Take: the chain's limit of 4, and both defects: a question with no code hash is read afresh like an input; a compaction before the frontier is written leaves it naming what is gone |
| 7 | 133 one-line refused programs and 8,307 told cases, sorted by kind | a/type-refusals-differential:5-148; a/spec-harness-differential:60-220 | of the 133: 49 were accepted wrongly, 55 not built, 18 the same | PART: avra3 refuses from its own rules; nobody ran these against it | Lane CHECK: use them as its list of cases. They are already written and each names its kind |
| 8 | A later `let g` changes what an earlier call `g(..)` means | h/replay-wrong-answers:16-49 (avra-8sb5.264) | silent in check, the two engines differ | Not known: avra3 finds names by scope (std-syntax/src/scoping.av), and no spec holds this program | One spec case with the witness there (15 lines). Cheap |
| 9 | What not to try again | PD:231-353; L13:41, 355 | each with a number, table "Measured and refused" below | - | Read that table before a speed idea. PD:349 already holds the walk told in waves, PD:342 the parse only when asked |
| 10 | Every question is a fact a body reads: compute coarse, let go fine | PD:1413-1419, 1403-1411; handoff/ITEM_PHASE_DESIGN.md:37-69 | old bodies' wave: 95 CPU-s, of it 50 the engine's own book-keeping, 42 work | PART: questions are a definition's (package.av:1782); the split is not measured for avra3's 57 s front end | Take the same split from avra3 once: engine's own against work. If the engine is half here too, PAR's columns are worth more than any front-end cut |

## Warm edits and the engine

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Warm builds of the old compiler, at its best | R24:10 | 11-24: cli with nothing changed 10.3 -> 0.13-0.2 s; body edit 12.9 -> 0.2-0.24 s (in flight that day); signature 0.3 s | 2.9 s a leaf edit | The bar: a program of this size was edited in a quarter second, on Linux |
| Where a warm edit's time went | L13:137 | 11-13, 6 s: bfd 2.2-2.6, readers kept backwards 0.8, frontier 0.55, settling again 0.5, the reached program read 0.35 | `--time` says the same for avra3 | Same order of parts today: link, frontier, taking up |
| An item is known by its name, never its place | handoff/ITEM_PHASE_DESIGN.md:8-35 | a declaration added above: 303 questions again against 148 below; designed, 3-10 an edit | HAS: package.av `item_names` (kind, name, which of them) | Done in avra3 |
| Its ~25 small law questions an item folded into a few | same:37-103 | 211 kinds -> about 12, design only | PART: package.av has 87 questions by the count of `@question` | The design's table of which parts an answer needs is worth reading for PAR |
| A remembered answer tells the engine what it read, at each hit | L13:85 | a hit that records nothing gave a stale warm build; mended the same day (L13:124) | HAS: engine.av:1066 `live_found` notes the read | The law for any new table in front of a question, row 5 of First among them |
| Work ahead forks only with no frontier, or over 8 moved inputs | L13:47, 53 | nothing changed went 0.13 -> 2.2 s before it | PART: parallel.av:22 drops what stands already, then forks if one is left | Cheap to read off `--time`: does a leaf edit fork? |
| A refusal of the whole program is a kept answer | L13:47 | the cause of that 2.2 s | HAS: image.av asks `image` as a question | - |
| One stamp rule; the store sealed once a process | handoff/L-engine.md:6-12 | cold cli's keep 14.3 -> 9.7 s; leaves written once, 35% off the store | HAS, the stamp; the frontier is written once | - |
| Reads kept one a name are most of what is kept | L-engine.md:15 | 7.6 M of 8.3 M leaves | LACKS a module's names as one read; check/02 asks names one at a time | The opposite move: it is right for an edit, and it is what grew the old store. Watch the traces' size when 02 lands |
| A file's path is in no key | L-engine.md:22; handoff/L-hold.md:34 | an absolute path stops sharing; a tree-relative key collides between trees | HAS: `EnginePlace`, and meta/03a, link/11 | REDONE: found twice |
| A question's key is never used as a place in another's answer | PD:1387 | defect | PART: compiled by review only | A rule for reviews |
| Fold forward over the last answer, the whole computation as oracle | PD:1298 | built for `program_reached` and code hashes, a switch checks both | LACKS | Only if a whole-program question shows on an edit after next-slice (18 questions now) |
| Answers of std trusted by one 128-bit list beside them (the vouch) | h/warm:25-28 | cold check of the cli 14.5 -> 9.9-11.4 s; boxes 37.1 -> 18.4 M | LACKS | In SPA. L13:339, owner: a shipped std store is "cheating", cold must be fast without it |
| A wave's answers taken as sorted runs | h/warm:33-37 | the plan; the sort is 9.3 M pushes, all keeping 0.82 s | LACKS: after a fork each question is asked again here (parallel.av:27) | Look at once PAR's columns are in |
| Kept findings ended a no-op check | h/warm:14 | 3.3 -> 0.25 s | check/01 makes one answer a file | REDONE, same shape |

## Cold builds

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Where 172 CPU-s went | L17:10-14, 37 | parse 10, generators 39, bodies 80, emit 16, link 1.5; what cannot run side by side about 7 s | front end 57 s, code and link 55 s, tools 21 s (SPA) | avra3's code and link is the part that grew: 16 -> 55. Its cause is 12,112 objects (SPA) |
| A wave that reads every file before the bodies | h/std-config:17 | cold check 22.0 -> 19.1 s; waiting for another's answer 18.5 -> 1 s | HAS: reached.av `pieces_ahead` reads the common part first, on one core | The old one did this wave on all cores. In avra3 it is the serial head of each wave: measure it |
| The context survey stops as soon as it settles | h/first-paint:15 | laws 38.6 -> 13 s | NOT NEEDED: contexts are read by name (package.av `contexts_seen`) | - |
| How many workers | a/held-items-workahead:9-14 | off 187 s, 2: 154, 4: 133-137, 8: 140; held to 80 MB each +95 s | cores as the machine says (`processes_at_once`) | REDONE by WORK's "how many cores" (8ad-fc). Expect little past 4 |
| Bodies worked ahead that nothing reaches | PD:1443 | 2.8 K lowered and 1.2 K typed that nothing reaches, 5-6 CPU-s, for 162 -> 78 s wall | NOT NEEDED: avra3 walks in waves and asks only what is reached | PD refused waves at 0.9 s a barrier. avra3's cost a wave is not said anywhere: count the waves of a cold build |
| Objects split among forks by instructions | a/emit-speed-report:16-18, 22 | 15.5-18.3 -> 12.2-14.9 s; LLVM's threads reset in a child | PART: forks, in file order (objects.av:153) | In link/04 as "heaviest first" |
| Heaviest first | PD's table, row 113 | no gain for generators | reached.av sorts, objects.av does not | Only worth it where one piece is far larger than the rest |
| A starter program measured the whole heap each time | a/emit-speed-report:13 | 25% of emit was one `mv` an object and the heap walk before it | LACKS a guard: image.av `placed` names each of 12,112 objects, with no process | Check that `avra_mem_settle` is not run a fork |
| Three hot spots that read every item for every item | L13:60; a/rc-elision:6-10 | holes 16.6 -> 1.8 s; bodies 12.1 -> 0.6; default methods 11.4 -> 0.3; then two more, cold 107.7 -> 91.7 s | not known | `wisp2 scaling` at N and 2N is the tool |
| How often each fact is asked | L13:355 | a file's marks 564 times a file, its declarations 389, 25.5 M asks a build | not measured | REDONE by WORK (work/01 counts asks). Take these as what "too many" looked like |
| Answers written octet by octet | PD:322 | 491 M pushes a build; a byte builder ended it | HAS: std-engine/src/encoding/writer.av over C | - |
| A cold run empties the machine's cache too | PD:1103 | cold numbers before it were wrong | HAS: an empty store | - |
| A store another compiler filled is worse than none | a/ci-speed-2:33-41 | 110.4 s and 11 GB against 93.8 s and 4.5 GB | PART: a code hash moves with what it reaches; link/09 | The reason link/09 matters. After it: one run over another compiler's store |
| Deleting the old path from the old compiler | handoff/DELETION_REHEARSAL.md:9-24 | cold check 92.3 -> 83.7 s, warm 9.72 -> 8.21 | NOT NEEDED | - |

## Front end

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A type's number as the key of every type fact | L13:56, PD:1384 | see First, 5 | PART | Owed: count, then one table. Obey L13:85 |
| Names as numbers, read once a file | handoff/NAME_DESIGN.md:3-58 | design: 47 sites in 30 files; PD's table row 9 gives 1.5-2 s | LACKS: names are text (`AvraDef.name`, facts.av:23) | Not before a sample shows text compares |
| A parse kept, against parsed again | PD:365-474 | old: parse 4.2 s, read back 1.9 s; one scan a file about 1 s | PART: each item's tree is an answer (package.av:409) | Parsing at 31.5 MB/s costs less than it did then; measure reading back against parsing again |
| A long list literal was joined at each element | PD:471 | 40,000 copies and 3.6 GB -> none | HAS PART: SPA "held list in place" | A 20,000-element literal is a cheap test of avra3's parser |
| Bodies parsed only when asked | PD:342, 467 | no gain cold: 99.998% of nodes are read | LACKS | Refused for cold. For an edit, `reparse.av` is the answer |
| Very deep nesting | PD:179 | 6,000 brackets crashed the old one | HAS: std-syntax/src/parser.av:22 `DEPTH` 1000, refused with its place | - |
| An import under another name, in an `impl` | PD:207 | read as no impl, then ran for ever | not known | One spec case |
| Work an annotation does is laid in layers | handoff/DELETION_MAP.md:100-109 | 5 cycles -> 0: a generator reads what is WRITTEN | HAS: package.av `written_names`, `written_homes` | - |
| A table of made members outlived the compiler that made it | DELETION_MAP.md:111-114 | stale derives served | HAS: named by what it holds | - |
| `--time` itself costs about 1 us an ask | L13:56 | timers made a run look slower | not known | Say it beside any number taken with `--time` |

## Memory, store and code made

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Held answers let go by a clock | handoff/20261125-1144/mem-hunt.md:3-15 | cold memory halved at 64 MB; a warm build 73% slower; unfinished | LACKS: marks.av:129 holds every answer to the end. A compiler build peaks at 1.4 GB (tonight's logs) | Not now. Refuse the clock for edits, its price is known |
| Memory taken by a machine-wide pool, at the peak measured last time | h/alloc:19-36 | built, not finished | PART: the pool is linked and cores are lent by it | Not now |
| A pool that never gave its slots back | PD:964 | 6.9 GB held, 0.5 in use | not known | If runs queue while memory is free, look here first |
| Blocks of one size from pages of our own | a/unboxed-values-2:30-32, 411-413 | memory was 35% of a run; mimalloc -9 s; the pages of our own 71 -> 62 s (L13:204) | HAS: runtime/avra_runtime.c:241 | - |
| Empty list as data | a/hot-writes:12-16 | boxes 459 -> 402 M, 12.6% | not found in `lowers.av` as its own case; `laid_down` (2305) takes lists of literals | Check by one program whether `[]` takes a box |
| 45% of boxes die within three of their birth | a/unboxed-values-deaths:13-20 | frame boxes first put at 7.6%, then measured 0.59 s and dropped (L13:234) | PART: closures only (`FrameBox`) | Do not redo for speed alone |
| Memory a question: freed all at once | handoff/REGIONS_DESIGN.md:4-22 | 90.3% of boxes die in their question, 58% of counts; design; PD's row 107 puts the gain at 15-35% at most and sets it aside | LACKS | The only document with numbers for SPA's "memory regions". The counts also allow writing in place, so they cannot all go |
| Fewer counts | L13:64, 108, 340 | 331 M fewer of 1,353 M, and under 1 CPU-s | PART: std-native/src/memory.av | Refused for speed on that machine |
| A leak only the static check saw | L13:169, 220; a/soundness-cells-report:24-40 | nine conditions a lent answer must meet | LACKS: no such check in std-native (searched: sound, lent) | WORK's "leaves' rule" moves counts: run its result under the runtime's guard AND read these nine |
| Values in a cell by a mark | a/unboxed-values-report:14-18 | 70 M fewer boxes, 2% of CPU at most | PART: enums as words, layouts.av:112 | Not for speed |
| Nullable pairs | L17:26 | 0.9% fewer boxes, wrong code; parked | HAS another form: layouts.av:52 | - |
| A system handle closes itself at its last release | h/lowering-quality:4-40 | owner ruled; layer 1 ready, 2 half done; 50 opened, 50 closed | PART: layouts.av:203 knows a handle; `@resource` is read nowhere in std-avra | Owed to the language. Design: docs/2026_11_29_RELEASE.md |
| A closed number used again is never watched | h/replay-defects:34-41 | a hazard read, never seen | PART: `avra_fiber_fd_closing` forgets it, and net, io and process call it. std_net.c:146, 210, 230 close without it on the failed path, before any watch | No defect seen; leave |

## Language and library

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `Set<K>` beside `Map` | h/laws-fusion:19-52; R24:12-17 | owner decided; 35 of 35 findings were true sets; 83 places changed, not landed. `set(k, v)` on a map of nothing passed check and crashed | LACKS: no `Set` in std-prelude; std-avra itself writes `Map<.., bool>` (reached.av:200, facts.av:114) | Owed. The change of 83 places is on the old tree only |
| Typed ids | h/typed-ids:25-31 | 64 bits cost nothing; leaving out bounds checks saves 0.15 ns a read in order, 7% at random: refused as a reason | LACKS `id<T>` (searched std-prelude, std-meta, std-avra) | Design stands, five rulings were asked |
| A pattern that takes less than one above it | handoff/FORMATS_DESIGN.md:51-93 | built: std-meta/src/meta.av:1310 `format_subsumes` | LACKS: coverage.av does not judge such patterns | The function is there to call |
| `select` as a meaning over what can wait | PD:981-993 | built in the old one | HAS: avra.av:616 | - |
| A fate for each failing handler | handoff/FATE_MARK_DESIGN.md:1-90 | proposal: three marks in place of a fixed list | LACKS, in old only | With @std/queue on avra3 |
| An `impl`'s free parameters, four laws | HANDOFF_SERVICES_INPUTS_2026_11_29.md:15-29 | 7 of 7 tests, 50 packages, no overlap | not checked | For lane services |
| `\|` binds closer than `<<` | PD:209 | open | not checked | Say it once for the grammar |
| A dropped `match` | PD:199 | is `void` | not checked | A spec case |
| Every named top-level instance is a declaration | R22:50 | owner decided | HAS PART: components compile | - |
| 35 known differences of the old switch | handoff/KNOWN35.md:6 | triaged: the new answer right in 28, to change in 2, a ruling owed in 5, a stale pin in 2 | - | Cases for `prove` |

## Tools, tests, check and fmt

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Warnings: idioms and their list | a/check-baseline-flip:28-30; -coverage:23-29 | on in the old one; a file imported by its own path silenced its warnings | LACKS: no warning in std-avra (searched "warn") | CHECK: refusals first. Take the coverage defect as a case |
| Where a table of laws spends | R22:57 | cold check 98.8 s: law findings 27%, item tape 19%, names 8% | - | For after check/01 |
| fmt not settled in one pass | PD:188 | a long one-line body with `+` | FMT reads its output again and refuses (fmt/01) | Give FMT that body as a case |
| Work counted and held at none | h/replay-wrong-answers:13 (`invariant <counter> <value>` rows) | built: no accept may raise them; a no-op works 0 | LACKS | REDONE by WORK W8 and WISP `measure`. Take "a row no accept can move" |
| Why is this in the program | h/wisp:8 `explain --closure` | built in the old one | PART: std-engine/src/why.av has the answers, avra3 has no word for them | A `--why` costs a few lines; PAR and WARM do this by hand |
| Cases of a witness run shared out | h/parity-types:19-26 | 1,107 -> 486 s, the same octets, 7.0 GB | LACKS | With First, 4 |
| A driver that skipped 96 tests and said nothing | L13:156 | found late | test/07 | TEST: print how many it found |
| "One program a kind" hid 781 differing programs | a/spec-harness-differential:75; L13:384, 403 | a count by kind is no proof | `wisp2 prove` compares octet for octet | HAS |
| Same-program proof over edits | L13:85 (`witness_program_edit`) | warm equals cold, edit by edit | wisp2 `warm`, then `prove` | REDONE; the edit that broke the old one was a test's count |
| C headers: one filtered dump | h/c-imports:42-46 | @std/tls 32 MB -> 33 KB | HAS: std-c/src/header.av:113 | - |
| Gate numbers on shared runners | a/ci-speed-2:51-73; a/ci-speed:13-35 | shards, 8 minutes | NOT NEEDED now | - |

## UI

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| One binary frame for page, phone and tape | h/ui-frame-format:20-31 | 1,000 rows 374 -> 113 KB, 16 -> 4 boxes a row, 942 -> 524 ns | old compiler only; std-ui is in the tree | Nothing to do before std-ui builds on avra3 |
| Rows read by cell, not whole | handoff/20261125-1144/READ_SETS_RULING.md | rows described a toggle 32 -> 1; a window's move 48 -> 9 | same | - |
| Design calls open for the owner | UI.md:76-84; h/ui-lead:27-29; handoff/20261125-1144/UI_HANDOFF_2026_11_25.md:64-77 | not decided | - | Waits with WIP_PROJECTS.md |
| A page's module fetched twice by WebKit | handoff/OUTBOX_2026_11_25.md:6 | about 550 ms at a first load | not known | - |
| wasm without C's library, piece by piece | a/extern-seats-5:50-75 | a list of what is missing | LACKS a wasm target | For when avra3 makes wasm |

## Measured and refused: do not try again without a new reason

| What | Where | Why |
|---|---|---|
| Columns for the code's instructions | PD's table, row 109; L13:41 | under 1% of boxes |
| Generators as native programs (old) | PD's row 108 | 3 s. avra3 has them native; SPA's idea 6 is the other way |
| Same trees shared by their hash | PD:351 (row 119) | 3.6% |
| Hash table written in Avra | L13:355 | no gain over the runtime's |
| Levels 2 and 3 | L13:340 | nothing over level 1 |
| Packs left apart | L13:355 | 98 s against 74 |
| Placing memory inside each core | L13:355 | no gain |
| Object files joined by `ld -r`; a link done in increments | a/emit-speed-3:13-29 | no gain |
| jemalloc | a/unboxed-values-2:32 | no gain (mimalloc 11%, taken as our own pages) |
| Pieces asked ahead by guess, each minted early | handoff/L-hold.md:5 | 2.5 times the cold time |
| A process that stays; a file a record; a look at every file first | PD:91 | refused by design |
| A kept list of who read what | PD:91 | refused then; avra3 keeps one (frontier.av) and PAR rebuilds it as columns, so this refusal no longer holds |
| A whole reading set flattened a question | PD:91 | +62% cold, +216% an edit |

## SPEED_PRIOR_ART.md, where these papers add to it or differ

- It has no row for First 1, 4 and 5, nor for the held answers' clock, the survey, the common-reads wave.
- Idea 3's risk is put there at 19.5 minutes; the pair of whole runs (First 2) says 22-31%.
- "Memory regions" has no number there; REGIONS_DESIGN.md and PD's row 107 have.
- "Heaviest first" is told there as a gain only; PD's row 113 found none where pieces were even.

## Read and not read

98 of 98 files read whole, in order. Two rows also cite `unboxed-values-report`, which is in the list `e-lead2`. `a/check-baseline-flip` is the same, octet for octet, as the `avra-lane-flip.md` beside it.
Nothing was run, so each "HAS" is a fn found in the source, and "not known" or "not checked" means only that.
The numbers of the table `PD:231-353` are rows of it; "row 107" is the row so numbered, not a line.
