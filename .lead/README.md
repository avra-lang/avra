# START HERE: the one page

Printed at every start of a session by a hook. What is true now is here or in what this page names, nowhere else.
Changed at each landing and whenever a lane stops.

## Goal (owner, 12-10)
Warm edits of every kind under 100 ms, the compiler's cold build under 45 s, warm first; check and fmt as fast. Everything on
avra3. CODING_GUIDELINES.md strictly. Tuned on `~/.avra/lead-if` (3 lines), then `~/.avra/small` (140), then the compiler.

## Where each thing is said, once
| What | Where |
|---|---|
| **The migration: where this tree is, why it got messy, and the order out** | **MIGRATION_DEC_2026.md; THE ONE compiler epic is `avra-35ol` (landing `avra-4abg` is its first phase)** |
| The plan and every speed idea | docs/2026_12_02_FRONT_END.md §20, §22 |
| What is put off, and what wakes it | docs/2026_12_03_MEANING.md, the running list |
| Defects and tasks | `.tasks/avra.db` (`TASKS_DB=$PWD/.tasks/avra.db tasks list`) |
| What was already done, refused, or decided by the owner, in every document ever written | PRIOR_ART.md, its tables in prior/; ask it by `sh .lead/prior.sh <word> [word…]` |
| What the owner sees | plan_tree.html, published as artifact 355fd77d (new account 12-13) |
| The next landing, patch by patch | BUNDLE.md |
| Work written and not landed | the two tables below |
| UI, services, inputs: waiting projects | WIP_PROJECTS.md, UI_HANDOFF_2026_11_29.md, HANDOFF_SERVICES_INPUTS_2026_11_29.md |
| Older than December | archive/ — history, never orders |

## Which compiler answers (measured 12-11)
TWO COMPILERS STAND IN THIS TREE, and a probe's meaning depends on which one answered.

| binary | what it is | its source | can do |
|---|---|---|---|
| `~/.avra/shared-builder` | **avra3**, the new compiler (10.4 MB; LLVM loaded at first use) | 53b5b83313c2 since 12-13 21:45: the trunk's code at 97b44fcd47 (with WARM 06, 07), proven by q224/q225; the ones before: shared-builder.30a84ccb2297, .36af191de9f8 | `build` only |
| `build/avra` | **avra2's CLI** (53 MB, static LLVM); `./avra` execs it | 12-09; 1 commit since touches `packages/cli`, 7 touch `packages/std-avrac` | check, run, fmt, test, build, ir, db, emit, … |
| `build/avra3` | avra3 built with static LLVM (85 MB, not executable) | 12-09 | `build` only |

- **A BUILD** of the tree or a package is the shared builder's: that is what every lane script calls.
- **A CHECK, FMT, RUN or TEST** is `build/avra`'s, and it answers for the source of 12-09 — say so where a result is quoted, or rebuild it first.
- `build/.avra-built-from` is a SOURCE-CONTENT KEY (`<hex> edited <n>`), NOT a commit sha: `git cat-file` refuses it. `build/.avra.print`/`.avra2.print` are compiler CONTENT PRINTS, in a third vocabulary. Never compare one to a commit.
- `packages/cli/src/main` and `packages/avra3/src/main` are UNTRACKED BINARIES left inside source directories (22.8 and 53.4 MB); `build/avra` is byte-identical to the first. A grep reports them as `Binary file … matches`.

## Rules
- NO CHANGE WITHOUT A TICKET (owner, 12-11: "NEVER do ANYTHING without a ticket"). A change to the tree starts as a ticket in `.tasks/avra.db`; a ticket names its exit condition; work found on the way becomes its own ticket. Reading and grepping need none; an investigation does, because what it finds is otherwise written nowhere.
- BEFORE ANYTHING IS DESIGNED, WRITTEN OR MEASURED: `sh .lead/prior.sh <the idea, in words>` (owner, 12-11: stop reworking). The patch's message says what it found, or "prior: none"; I do not land one that says neither.
- A LANDING OF MORE THAN ONE PATCH RUNS ONE std-avra SPEC OVER ALL OF THEM TOGETHER, by `OWN=1 sh ~/.avra/mbpspecs.sh` (12-11: the seven landed at 06:37 looked broken for an hour. They were sound: avra2 reads stale typing from its shared store when the set of questions changes, so a red OR a green there proves nothing about such a patch; OWN=1 opens a store of those questions alone).
- WHAT IS COPIED OR COMPARED IS BUILT WITH `link=whole` (12-11, with link/04). A plain build is a development image: a copy of it exits 2, and two of them in one tree can be the same octets though the code differs.
- AVRA3 JUDGES A CHANGE BEFORE ANYTHING LONG: specs by avra2 do not show what avra3 refuses (three queue turns lost on 12-11). Where a small program reaches the change, the shared builder builds it first through light.sh; where only the compiler does, the front job's first step is the tree's own build, which refuses in about a minute, and the job ends there.
- One heavy run at a time on this Mac, only through `~/.avra/xk/run.sh`. One small run beside it, under 1.5 GB, through `~/.avra/xk/light.sh <secs> <command>`. Both are kept in .lead/bin. The MBP: `../avra-mbp/src/main run`.
- EVERY heavy job is a script in ~/.avra/front (one that waits on the lock itself may wait for hours); `sh ~/.avra/xk/front-run.sh` runs the queue in a session nobody ends, and a `lockf` in ps may be its holder: `pgrep -P` before ending one, run by name order under the lock whoever holds it; its words and how it ended in front/done. It starts only with 4 GB of disk free; `xk/share-copies.pl --do` holds equal large files of the lanes once.
- The old compilers build and test nothing new once `avra3 test` lands (guidelines 2); until then:
- Specs run from their own package's directory: `sh ~/.avra/leadspecs.sh <tree> <package>/<spec>…`; from the tree's root half of them fail for a missing module. One core always: with more, avra2 rewrites its whole 3 GB store beside the old one.
- Look in packages/std-program, packages/std-avrac and the docs for how it was solved before, then design.
- A set lands when two compilers in a row are the same AND one built over an empty store is the same: a warm store hides an answer kept wrongly.
- A lane can hang on a command that never comes back (three did for an hour, 12-10): watch each lane's last step, and past 15 minutes stop it and resume it.
- A lane that stops gets its row below the same minute. Every landing: take its row out, then `sh .lead/backup.sh`.
- NO COMPACTION of a shared store, and no `--collect` by a compiler of the new set, until every builder holds meta/08: it finds none of the
  frontiers an older compiler kept and deletes all they reach (seen on a copy, 12-10). hold-jobs.pl holds this Mac, hold1.pl the MBP.
- Never push, never delete a worktree or the shared store, without the owner's word.

## In flight (12-10)
SEVEN LANDED 12-11 09:44 (link/13, work/15, test/06, fmt/10, 12, 09, warm/asks; ccaa12e15e..52e52a4cc8): 36af191de9f8, THE SHARED BUILDER SINCE, from itself twice and over an empty store, nine specs over all seven green; cold 168 s, 3,367 MB held; one private fn added to the compiler 2.4-3.7 s less.
THE SMALLER SET LANDED 18:20 (ae2e0e8e10..d96bd491a3, four commits: par/08, warm/next-slice, names-and-recorder, check/04): 124 spec files, s2 = s3, the same over an empty
store, 231 edits against an empty store. The landed tree built twice, one compiler (u1 = u2, 8190d9b5e9e5), the shared builder on this Mac since 18:20; the one before: warm-lane/builder-before-u2.bin.
META/08 + 11 LANDED 19:02 (639d2774a8, 0e9c007cfa): v1 = v2 = over an empty store, 5324313d891d; the one before: warm-lane/builder-before-v2.bin. The first compaction here (19:38) stopped part way; with meta/14 the second ran 20:49-20:52: store 16.8 GB to 8.3, nothing kept is missing before or after. No third before every builder holds meta/14.
THE PLACING MEND + THE LEARNED TABLES LANDED 19:22 (86affa77ac, f51f90fbbd): w1 = w2 = over an empty store, 9e439d6278a8, the shared builder since; the one before: warm-lane/builder-before-w2.bin.
CHECK 13, RD, RD3 LANDED 12-11 09:16 (a3b7a13a03, 6db89fd734, 6cb72c3ddc): fd476d577ace, from itself twice and over an empty store; a three-line edit 40 questions, 155 ms, as before.
META 24, A SEGMENT IS OPENED TO BE READ, LANDED 12-11 09:04 (81873d6ffc): d94146101861; 190 s cold, 3,073 MB held. Every tree built over the shared store carries it: an older engine expands each packed segment it reads.
PAR 22, THE GRAPH OF READS, LANDED 12-11 07:36 (48b216abf1): built by itself over the shared store and an empty one, ba45e94b5dfe. The compiler: nothing changed 0.09 s, a body 1.9 -> 0.35-0.55 s, a generator's body 5.8 -> 0.97-1.09 s, a fn added 9.6 -> 5.1-6.4 s; cold 181 s, 2,960 MB held (was 4,059). Two faults known in it, both mended in .347's tree, next.

SEVEN TOGETHER LANDED 06:37 (983e61cd03: work/11, 14, link/12, 14, 04, WARM's instance-homes and a-name-alone): k5 = k6, k5 over an empty store, 92219531344f, the shared builder since; in the compiler a private fn added 88 -> 11.7-14.0 s, a new parameter 28.3 -> 21.7 s. Next: PAR A (proof running), META 12 + 23, WISP 04.
PROVEN READS LANDED 04:58 (cacac3839e): shared builder 41e0eab889b2, the one before kept as shared-builder.792822d7a70e.
FOUR TOGETHER DID NOT LAND (21:00): the patterns (.307) make a compiler that cannot build itself (an `or` over one slot; FMT, probes/rt307/kids). META 13 + 14 LANDED 21:17: y1 = y2 = over an empty store, cdf8eee264fc, the shared builder since; 9,000 worlds 0 wrong, 20 engine specs; the one before: warm-lane/builder-before-y2.bin. Every engine landing runs warm-lane/seeds.sh <tree> 0 3000 100 first. par/10-16 answers wrongly at graph_spec seed 12105: PAR solves a cycle again whole; WARM waits for it.
BROKEN FILES (.310) LANDED 21:49 (8163a503af): z1 = z2 = over an empty store, e69a866df603, the shared builder since; 104 spec files; the one before: warm-lane/builder-before-z2.bin.
A COMPANION IS SPELLED ONCE + A SEAT READS ITS KEPT TYPING LANDED 22:38 (a480774072, 143a4aea17): c1 = c2 = over an empty store, 043fbe780c37, the shared builder since; 104 spec files; cold 279 -> 210 s on three cores; the one before: warm-lane/builder-before-c2.bin.
THE FASTER LLVM LANDED 22:50 (5072b69286): v1 = v2 = over an empty store, 89d4c6714338, the shared builder since; std-native and std-c specs green; cold 210 -> 179 s, a compiler leaf edit 6.45 -> 5.0 s. It loads /opt/homebrew/opt/llvm/lib/libLLVM at the first module: after a `brew upgrade llvm` no builder since runs; the last with LLVM inside it: warm-lane/builder-before-v2b.bin, never delete it.
A COMPILER EDIT REMAKES NO ASKER OF A CODE HASH LANDED 23:53 (link/07): h2 = h3 = over an empty store, 26f6f17b8a34, the shared builder since; 69 spec files green; a compiler leaf edit 5.0 -> 2.9 s; the one before: warm-lane/builder-before-h2.bin. THE STORE COMPACTED 23:50: 18.1 -> 12.3 GB, nothing in use missing, small over it as over none. MBP back 23:31, backed up; its hold not yet back.
C IS TOLD FROM WHERE ITS PACKAGE STANDS + THE ENGINE KNOWS NO QUESTION BY ITSELF LANDED 03:27 (a9224bdbfe, 482a7c26a7, 7e79c64043: link/11, 08, 09): its own build = the one before = over an empty store, 792822d7a70e, the shared builder since 03:43; cold 223 s on three cores beside other work, 3.8 GB held; the one before: warm-lane/builder-before-land11.bin.
JSON's one `quoted` landed 20:20 (68d79b709f; no compiler source). par/10 12 13 14 READY on the engine alone, landing with the code-hash mends once WARM brings their cost down (an edit +10%).
Next, in order: the patterns (.307) + 00b, the code-hash mends with par/10-16, meta/12, consts as data (WARM), TEST, CHECK's rest, link/04.
THE MBP HAS BEEN OFF THE NETWORK since 18:10: nobody builds there before META has put the hold up again.
DEFECT on the trunk (.305): the C of a generator's package, and of another package's fn (.305), moves no kept answer.
On it: 3 lines 28-38 ms with nothing changed, 159 ms a body; the compiler 62-124 ms, 3.3 s a leaf body, 31 s a library body, 141 s a fn added to the prelude; cold 330 s on two cores.
Later: `Said` (check/09), meta/09, test/02.

| Item | Where | State |
|---|---|---|
| The slice after it: an edit after a compaction | lane WARM, next | body edit of the compiler 654 pieces -> 0, 24,309 questions -> 18; 3 lines 99 ms, 140 lines 252 ms (module_object 83, image 52) |
| `avra3 check`, one question a file shared with the build | 20261210/check/01-check.patch | building on the MBP |
| `avra3 fmt`, printed from the grammar's own layout | lane FMT, ~/.avra/fmt-lane | 96% of files within 100 columns print byte for byte as before, two layout words; avra3 built with it queued |
| No C answer holds a path (03a) | meta/03a-no-c-answer-holds-a-path.patch, over 02 and 02b | std-c green; std-build queued |
| `avra3 test`: the new compiler runs its own tests | lane TEST, from patches-20261209/test/07 | rebasing; ends every use of avra2 |
| A build keeps only what moved: first the count, then mapped columns | lane META; design in FRONT_END §22 | first step being written |
| Frontier kept in what moved, then demand order | lane PAR | bench of 100k: an edit 5.0 -> 2.3 s landed; part 1 (par/10) 0.2 s and 2 MB, 0 wrong of 3,600 worlds; cold 8% more work; next the cold cost; TAKEN UP 12-11 03:15: an edit of a tool's body looks at 108,673 answers for ~70 worked; 10, 12-16 cut again over the trunk, the old proof job is 8i-par.sh_held |
| Generator asks as data, and a tool known by its own code | par/01, 02, 04 -> lane CHECK as check/04 | why any std-avra edit remakes an 8.4 MB companion; cold tools 287 -> 42 s |
| Wasted work counted, and an edit's never grows with the program (W8) | lane WORK, ~/.avra/work-lane, patches-20261210/work | table of what we had written; counts going into the engine; holds lanenn/02 |
| C read as inputs: the gaps | lane META after 08 | compiles and headers are right; the archiver, `nm`, two manifests and a generator's C are not |
| wisp2 on purpose: `measure`, `prove`, `owed`, `seed` | docs/2026_12_10_WISP2.md, agreed 12-10 | `prove` landed 12-11 (c80f31621a), its second set of rows 06:24 (fc8a75f701); 04 the 45 runtime C tests landed 07:04 (b8f68154c3); lane WISP: work/01 + 01b recut as one over PAR, then `measure` |

## On hold
- 12-14 avra-35ol.38 step 2 (COLD3, tool builds forked warm): parked, a forked core inherits the main's view of generators_run(); same two-views problem as 60.9. Restarts with 60.9 (after avra-vvmd S1).
- 12-14 avra-35ol.60.9 (GEN, generators-off Bare view): parked, slower than the child it replaces until per-declaration reads exist. Restarts when avra-vvmd S1 lands.
The one place. Whatever stops is written here in the same minute, with the day and hour it stopped, where it lies, and what starts
it again; its row goes when it starts. `sh .lead/held.sh` says each row's age, and fails on a held job of ~/.avra/front with no row here.

| Held since | Item | Where | Starts again when |
|---|---|---|---|
| 12-11 09:48 | FMT: avra3's patterns_spec, 15 cases that run a pattern in a pattern; the job runs them as a program till then | .lead/patches-20261210/fmt/00-patterns.avra3-spec.av_held | avra3 formats |
| 12-11 09:46 | FMT: the formatter's own specs over the trunk | ~/.avra/front/8af-fmtspecs.sh_old, tree fmt-lane/fmt2 | fmt/01 is recut over the trunk, after CHECK's 01 |
| 12-11 09:53 | CHECK: the cut (patches 01-10 over the old engine), its build and specs | `re2` in ~/.avra/check-lane/t-cut; patches check/; 9c-cut.sh_ | recut over the trunk, after rd4, rd5, rd7 and .372 |
| 12-11 08:22 | FMT: patch 11, a value a test found present is read as what it holds | .lead/patches-20261210/fmt/11 | typing ends "present" at a call through a `mut` seat, a method writing `self`, and inside a lambda over a written name |
| 12-11 08:21 | CHECK: avra3 generators_spec, read by no runner (avra2 refuses avra3 source, trunk alone too) | avra-8sb5.10.370 | avra3 runs specs |
| 12-11 10:10 | META: the collection of the shared store, on the lead's word: waits ten minutes for meta-lane/plan.ok, which META writes once each row of the plan is accounted for | ~/.avra/front/8aa-b-collect.sh | runs right behind 8aa-a-plan; where it ends NOT COLLECTED the store is as it was, and its last line says what to mend |
| 12-11 03:07 | WORK: the leaves' rule `reads` (the compiler 11.3 -> 7.4 MB, 5% fewer instructions); owes the landed row for LLVM and the guarded run | table in front/done/8ab-s-x-rules.sh.out; not yet a patch | level 0 landed |
| 12-11 03:07 | WORK: the rework recorder, work run twice found in one run of the compiler | work/07; 8ab-s-y-count.sh_held | level 0 landed |
| 12-11 03:07 | WORK: the cut, a tool reads what it needs and gives its turn back; 1 of 4 cases mended, specs on the MBP | work/08, 09; 8ad-fa-cut.sh_held | level 0 landed |
| 12-11 03:07 | WORK: the compiler built by its own profile (PGO) | 8ad-fb-pgo.sh_held | after the cut |
| 12-11 03:07 | WORK: how many cores a cold build takes | 8ad-fc-cores.sh_held | after PGO |
| 12-11 03:07 | WORK: `answer_saved` written once; `read_viewed` | work/10 | with the recorder's numbers |
| 12-11 03:07 | WORK: a box filled where it is made | work/06; 8ad-f-fill.sh_held | after the leaves' rule |
| 12-11 02:00 | LINK: avra3 built on the MBP | its spec slots are open, its builds are not | LINK runs it now, 983e61cd03: one build there over an empty store |
| 12-11 03:17 | META: 17 a frontier names no asker let go, 18 a frontier kept once, 19 a check looks in order, 20 traces read as they lie, 15 + 21 | meta/15, 17-20, 21.design; 8ad-b-patch15.sh_held, 8ad-c-verify19.sh_held, 8ad-d-tcnt.sh_held (which of eight traces answers) | PAR's graph in columns (A) landed; cut again over it, what it made needless dropped |
| 12-11 02:38 | META: the next cut of what a build writes, arguments kept once (57 of 316 MB) | meta-lane/fill/table.compiler.out | PAR's A landed |
| 12-11 02:45 | WISP: an edit's counts equal at N and 2N, and no family past x3 cold | wisp/NEXT.txt; .lead/bin/grow.sh is the rule today | `prove` and work/01 + 01b landed |
| 12-10 21:03 | FMT: the patterns' tree over an empty store, and `is` | 8aa-empty.sh_held, 8ae-is.sh_held | .307's one build (8ad-r-307.sh) says |
| 12-11 07:20 | CHECK: the specs of .332 | 9b-a-332.sh_held | .332 rides the rd job; let go when it lands |

## Written, and no lane on it
| Item | Where | State |
|---|---|---|
| Cost: canon's `not` read in one pass | patches-20261209/cost/02 | applies |
| The self-build gate, `wisp2 selfbuild` | patches-20261209/sb/0001, lane/sb | conflicts |
| Pages of a slab given back; a core's own pages | lane/core-pages, 2 commits | memory; never measured on avra3 |
| Node census: what each blob of the store costs | worktree avra-lane-y (std_engine.c) | SAVED §10's cut waits on it |
| A held list appended in place | patches-20261209/inplace, lane/inplace | a draft |

## Looked at and dropped
Heap freeze (par/02, measured, no gain). lane gg, gg2, gg3, dd, z*, stage*: landed in another form. qq, qq-engine, qq-recut: landed
but for the rework law above. Autumn worktrees: the old compiler.

`perl .lead/landed.pl <patches>` says how much of a patch the trunk holds.
