> **12-13, owner: CONSOLIDATED.** `avra-35ol` is the ONE compiler epic. Its first phase is LANDING (`avra-4abg`, with the recovery from Pi's takeover, `avra-sgcq.1`); SPEED (P5) runs BESIDE every phase, never behind. Corrections to this page: worktrees are KEPT (pruning refused); level 0 LANDED as 0e9932c6e1. Process for every agent: `.lead/AGENT_RULES.md`.

# THE DECEMBER MIGRATION — where the rewrite actually is, and how it ends

12-11. Written for the epic `AVRA-MIGRATION-DEC-2026`. This page is the state of the migration and the
order it lands in; `.lead/README.md` stays the one page printed at session start, and points here for the plan.

## 1. What was asked for, in the owner's words

The framing that started it (11-30, session `3ef563ac`), still the frame:

> "rebuild our entire build pipeline from scratch … 1. EXTREMELY performant and fast 2. Reuse as MUCH work as
> possible 3. Shared build caches and effective reuse 4. No make anywhere 5. No python anywhere 6. Use wisp for
> compiler-specific tooling, and avra cli for user specific stuff 7. Remove any unnecessary checks/old ways …
> 9. Consolidate, centralize and generally improve the passes of the compiler itself"
> "go slowly and incrementally. Adding one little thing each time. Each step, we will check for performance"

The standing `/goal` at the end (12-11):

> "get warm edits of all types to <100ms and cold build of compiler to <45s. focus on warm. regularly read
> CODING_GUIDELINES.md and follow it strictly. the same work should also help check/fmt. they should be extremely
> fast as well. centralize, simplify, and do whatever it takes to make this a research level, world class compiler."

And the one that decides the migration (12-08): **"THE WHOLE GOAL IS TO USE ONLY THE NEW COMPILER AND FORGET
ABOUT THE OLD ONE!!!"**

## 2. What is actually built (measured, not claimed)

| Piece | Lines | State |
|---|---|---|
| `@std/engine` — facts as questions, saved answers, the store | — | rides `pipeline-rebuild`; par/22 landed 12-11 |
| `@std/avra` — the language as data: grammar on `@std/syntax`, lowering re-derived | 18,532 | self-hosts; `lowers.av` is 8,440 of it |
| `@std/native` — memory placement, LLVM emission | 4,921 | a copy of the old back half, generalised |
| `packages/avra3` — the new compiler's CLI | 1,549 | **`build` only** |
| `@std/avrac` — the OLD compiler (still the shared builder) | 292,183 | mid-surgery: its "program layer" |
| `packages/avra2` — the old CLI | — | still what builds, checks, formats, tests |

**The trunk is `pipeline-rebuild`, 1,585 commits ahead of `origin/program` (which stands at 11-30).** Nothing from
December is pushed.

**The builder is current, and `build/avra` is not it.** The compiler this tree works with is
`~/.avra/shared-builder` (12-11 09:45), which `.lead/README.md` names by its content print (`36af191de9f8`), standing
for commit `52e52a4cc8` — two *docs-only* commits behind HEAD. `build/avra` (53 MB, 12-09) is a different, older
binary, and `build/.avra-built-from` holds a *source-content key* (`3e5e62712b… edited 2`), not a commit sha. Reading
either as "stale by two days" is the mistake this paragraph exists to stop. OPEN: `./avra` execs `build/avra` while
every lane script calls `$HOME/.avra/shared-builder` — two binaries answering for one tree (`avra-35ol.1`).

### The hole that defines the migration

`avra3` today is **a build command and nothing else**. No `check`, no `run`, no `fmt`, no `test`.
Everything the project means by "a compiler" — refusals, diagnostics, warnings, formatting, running a suite —
is still `avra2`'s, over `@std/avrac`.

That single fact explains the rest:

- **232 laws are not held** (`.lead/LAWS.md`, 1,511 programs: HAS 77, PORT 232, DROP 10; **134 valid programs
  avra3 refuses**). PORT mostly means "no `check` to hold it".
- **85 specs are pinned red** on the program layer's path (`tools/gate/std-avrac.names` 79, `cli.names` 3,
  `dev.names` 2, `std-program.names` 1).
- **The gate is blind, but the replacement exists.** The `Makefile` went on 11-30 (`WISP2_TABLE`: 65 of 67 keepers
  were registered through it), and nothing has run them since. `wisp2` — the compiler's own tool, in Avra — already
  answers most of it: `affected` (the suites a change owes, derived), `prove` (every check built two ways, compared
  octet for octet), `budget`, `allocs`, `scaling`, `seed`. What is missing is not the instrument but the **binding**:
  no gate runs them, and `tools/gate/*.names` still holds pins nothing reads.
- **Speed work has no referee**: W8 says so itself — an edit's counts are the proof, and there is nothing to
  compare a fast wrong compiler against.

## 3. Why it got messy — five mechanisms, each fixable

Not a list of complaints; each one is a defect the epic has to remove, not work around.

1. **Three rewrites stacked on one trunk.** (a) `@std/engine`, (b) `@std/avra`+`avra3`, (c) a *program layer*
   rewritten in place inside `@std/avrac` (`core/checking.av` 5,103, `core/lowering.av` 1,696, `compiler/item_*`).
   (c) is the one nobody would start today: it is the old compiler being fixed where the old compiler is going to
   be deleted. It produced the 85 pins. **It must stop.** Its pins become avra3's acceptance list instead.
2. **Lane explosion.** 72 subagents, 365 worktrees, 3,233 branches. Unlanded work was lost twice (12-07, 12-09),
   and the durable medium became `.lead/patches-20261*` — where two-thirds of the queues still sit, half of them
   with no owner.
3. **The plan outgrew the code and the code stopped being readable.** `MEANING.md` is 288 KB / 231 numbered
   decisions against 18.5k lines of `std-avra`. The doc is the better half; the code is the half that compiles.
4. **One page, rewritten each landing.** `.lead/README.md` is a log, not a plan; its "In flight" table is 40
   landings deep. The owner's view (`plan_tree.html`) is a **Stage C tree from 12-07** and no longer describes
   the tree it sits in.
5. **Stale builders.** `build/avra` predates the source by two days of edits. Probes report against a base
   nobody named (CLAUDE.md: "A PROBE RESULT NAMES THE BASE THAT ANSWERED IT").

## 4. The plan

Order is the point. Each phase has one exit condition, and the phase after it does not start early.

### P0 — GROUND (exit: one named builder, one trunk, one ledger)

| # | Do | Why |
|---|---|---|
| 0.1 | **Name the builder**: record which binary answers for this tree, and make `./avra` and the lanes agree | two binaries answer today — `build/avra` (12-09) and `~/.avra/shared-builder` (12-11) |
| 0.2 | Decide the trunk: `pipeline-rebuild` is it. Push it, or rename it `program` (owner's word: never push without it) | 1,585 commits exist in one place, on one machine |
| 0.3 | Land or drop `language-programs` (3 commits, `~/.avra/test-lane/lang`): the 700 program tests move to `packages/language`; each program says what it ends on | newest unlanded work anywhere; it is `avra3 test`'s prerequisite |
| 0.4 | **Write the parity ledger** — one machine-readable file, one row per case: `LAWS.md`'s 1,511, `tools/program-refusals`' 1,216, the 85 pins, `MEANING` §4d's 97 witnesses. Columns: the program, the verdict wanted, the verdict today, the ticket | this file is the migration. Everything after is "make its rows green" |
| ~~0.5~~ | ~~Worktrees: prune~~ — **REFUSED BY THE OWNER 12-11: do not prune the worktrees.** Nothing is deleted or moved. 365 remain; the inventory live in `avra-35ol.5` | — |
| 0.6 | Freeze the program layer: no new `@std/avrac` surgery. Its remaining pins are moved to the ledger, not paid in place | it is the wrong side of the fork |

### P1 — `avra3 check` (exit: the ledger's refusal rows are green)

The design stands: `MEANING` → "THE TREE CHECK AS AN ENGINE COMMAND" (12-05). Refusals are rows a question writes;
`check` is a query over them; exit code and `path:line:col: words`.

| # | Do |
|---|---|
| 1.1 | `avra3 check <file/dir>`: parse + resolve + type, refusals as rows, the `told` form |
| 1.2 | The five **mend first** defects — they are soundness, not parity: ordinary programs reaching LLVM as bad code (`.356`), a trailing block not held to its seat (`.357`), `@sealed`/`@must_use` inert (`.358`), an extern held to nothing (`.355`), a const that traps / reads the world (`.360`) |
| 1.3 | A voice that warns (`MEANING` 205) — `type.alias_copy`, `type.receiver` and kin |
| 1.4 | Manifests (`.359`, 28 kinds held by nothing), declarations (`.361`), collects/annotations (`.362`), bodies (`.363`) |
| 1.5 | The parity harness: run the ledger in both compilers, report the diff. **This replaces the pins** |

### P2 — THE MISSING LANGUAGE (exit: the 134 refused programs build, and the tree parses)

**TWO GAPS, NOT ONE.** The 134 below are programs that *parse* and do not *lower*. There is a second gap nobody has
measured since 12-03: files avra3 cannot *parse* at all (FRONT_END §21 recorded 3038 of 3551 unbroken, 85.5%, and
that number has been quoted ever since without re-running). `avra-35ol.9` builds the corpus instrument that produces
the current list; **no syntax-family work is planned from prose — the table comes first.**

Grouped from `.lead/LAWS.md` "What it refuses and should build", ordered by how many other cases each unblocks.

| # | Family | Cases | Blocks |
|---|---|---|---|
| 2.1 | **spread everywhere** — record, map, call's named seats, patterns | `builds_spread_*`, `builds_literal_joins`, `builds_map_spread`, `decl_spread_lawful`, `call_spread_fills`, `spread_other_record_fills` | 8 |
| 2.2 | **unions of types** | `builds_union_*` (5) | 5 |
| 2.3 | **statics a trait/derive makes, called on the type** | `builds_enum_all`, `builds_prop_type_statics`, `builds_derived_static_from_json`, `builds_generic_refs`, `builds_db_model_*` | 7 |
| 2.4 | **generic methods & trait defaults** | `builds_generic_*`, `builds_match_arms_block_and_is`, `builds_from_two_impls` | 8 |
| 2.5 | **generic records' field defaults** (`a value of 'a has no layout` — the largest single voice) | ~15 cases | the most |
| 2.6 | **components**: slots, roles, re-exports, `check` on an instance | `builds_slot_*`, `builds_role_fills`, `builds_reexport_*`, `builds_component_*` | std-ui, packages/wisp, cli |
| 2.7 | **`dyn` dispatch** | `builds_dyn_*`, `builds_composition_body` | std-ui |
| 2.8 | **named types** (`Me`/`Maybe`/`Spanned.lo`) | `builds_named_*` | 8 |
| 2.9 | **state** — written through a seat/a lambda/a method | `builds_state_*`, `path_write_state` | 8 |
| 2.10 | **bytes & format literals** | `builds_byte_string`, `builds_format_*`, `pattern_format_lawful` | 7 |
| 2.11 | **select / task arms** | `builds_arm_waits_task(s)`, `builds_bounded_cache` | std-task |
| 2.12 | **annotations & collect** | `builds_annotation_*`, `gather_lawful` | std-meta, every derive |
| 2.13 | **top-level run-time bindings read from a fn body** (`builds_instance_*`) | 3 | component instances |
| 2.14 | **`ctx`** | `builds_ctx_*` | 2 |
| 2.15 | **six crashes/traps**: `builds_fold_seed_takes_the_seat`, `builds_generic_rest`, `builds_named_operands`, `builds_operands`, `builds_row_default_seat`, `builds_ordinary_widen` (timed out) | 6 | — |

Also owed, from `MEANING`'s running list, and genuinely blocking:
**17** unwind (no task test after a call; `within` not lowered) · **18** `produce`/`channel`/`yield` have no
grammar, typing or lowering; `select` grammar only · **declaring annotations** (T3's critical path) · **32** a
quote holding a `${…}` hole · **holes in quotes** (every `@derive`) · **64** `type.unknown_prop`,
`type.interp_hole`, `ctx.where` · **183** `?.Variant` over a nullable enum.

### P3 — THE REST OF THE CLI (exit: `avra3` can do what `avra2` does)

| # | Do |
|---|---|
| 3.1 | `avra3 run` — a program, and its last line's value |
| 3.2 | `avra3 test` — native only until an evaluator stands; the `eval == native` differential is the missing leg (`MEANING` "lane TEST") |
| 3.3 | `avra3 fmt` — printed from the grammar's own layout (FMT lane's design: 96% of files byte-for-byte) |
| 3.4 | 968 old `*_test.av` counted out of `check`, ported or deleted package by package (`MEANING` 196) |

### P4 — CUTOVER (exit: `@std/avrac` and `avra2` are deleted)

| # | Do |
|---|---|
| 4.1 | A machine with no avra3 gets one: the seed / C recipe (`MEANING` 229 — three refusals today, `@codec` unreadable) |
| 4.2 | wisp2 takes the tooling's name: `measure`, `owed`, `seed` (`docs/2026_12_10_WISP2.md`, `prove` already landed) |
| 4.3 | Delete `@std/avrac` (292k lines), `packages/avra2`, the program layer, the 85 pins, the dead `compiler/typing/*` |
| 4.4 | Refresh the docs that describe a compiler that no longer exists: `CLAUDE.md`'s "subset today", this page |

### P5 — SPEED (the owner's goal; it runs beside, not before)

Everything measured in `FRONT_END` §20/§22 and `PRIOR_ART` §1 is still true and still owed, and it runs **beside**
P0–P4, not behind them: warm-first is the standing goal and W1–W7 are not waiting on check. What speed work needs
from the other phases is narrow — a builder named by its sha (P0.1) so every number is measured against a named
tree, and the ledger (P0.4) so a fast compiler can be told from a fast **wrong** one. The warm-edit rows (W1–W8), the
`piece/calls/reached/placed/object/image` questions, link/04's standing library + overlay, WORK's counts, and
`avra3 check`/`fmt` held to the same 100 ms are the work — see `PRIOR_ART` §1 rows 1–16 for who and what state.

## 4b. The instruments (what is already here, so nothing is rebuilt)

| tool | what it answers | state |
|---|---|---|
| `~/.avra/shared-builder` | the compiler that stands, named by its content print | current: `52e52a4cc8` + 2 docs commits |
| `./avra` (the shim) | runs `build/avra`; takes the machine lock for any package-scale run and runs under `tools/watch.sh` | points at the OLD binary — `avra-35ol.1` |
| `./wisp2` (`packages/wisp2`) | the compiler's own tool, 8 commands, built by the avra3 that stands here | built; commands below |
| `./wisp` (`packages/wisp`) | the older tool, being replaced by wisp2 per `WISP2.md` | legacy |
| `./conjure` + `bootstrap/seed.tar.gz` | a working compiler from a clone and a C compiler, replaying the seed's recipe | the cold path |
| `tools/watch.sh`, `~/.avra/xk/{run,light,capped,front}.sh` | one heavy run at a time, under a cap, with the peak printed | the lock discipline |

`wisp2`'s eight, each with its own doc line:

- `affected` — **the suites a change owes, derived** from the files touched and every package reaching them.
- `prove` — **is it right**: each check is one program built two ways, which must come to the same file, octet for octet.
- `budget` — what the new compiler costs cold and warm, per workload, gated.
- `allocs` — what the new compiler makes, fn by fn, from the runtime's accounting, gated.
- `scaling` — what grows faster than the program: each question family's own time at N and 2N.
- `seed` — the seed refreshed: one file that makes a compiler where none stands.
- `recipe` — how the seed's C is compiled, for a machine with no compiler yet.
- `steps` — what a command says as it works.

**The consequence for this plan:** `P3.2` (a test runner) and `P4.1` (a cold bootstrap) are not greenfield — `prove`
and `seed` exist. Read them before designing either.

## 5. The decisions that are the owner's

1. **Push `pipeline-rebuild`?** It is 1,585 commits on one machine. `neither push nor delete` is the standing rule.
2. **Freeze the program layer?** Paying its 85 pins in place is real work that dies at P4.
3. **Opt-level for a build under edit** (link/04's `link=whole`; `PRIOR_ART` §1 row 4) — the product is 22-31% slower.
4. **`produce`/`channel`/`yield`** — build them, or declare them out of the migration's scope for now.

## 6. Where every half-finished plan lives (the index)

| Plan | Where | State |
|---|---|---|
| warm edits < 100 ms, W1–W8 | `FRONT_END` §22 | W1 partial; par/22 landed |
| the performance ledger, P1–P24 | `FRONT_END` §20 | 9 ✅, 15 open |
| deferred decisions 1–231 | `MEANING` "the running list" | the longest pole of P2 |
| what was already done/refused | `PRIOR_ART.md` + `prior/` | run `prior.sh` first, always |
| laws old-vs-new, 1,511 cases | `LAWS.md` | P0.4's ledger |
| typing (MLsub, order independence) | `docs/2026_12_08_TYPING.md` | owner answered in `MEANING` 128 |
| identity `id<T>` C0–C11 | `docs/2026_12_09_IDENTITY.md` | post-cutover |
| saved answers in place | `docs/2026_12_08_SAVED.md` | §9 built, §10 design |
| cost inventory, ZERO_COST | `2026_12_09_COST_INVENTORY.md`, `ZERO_COST.md` | phase 1 measured, phase 2 pending |
| wisp2's four commands | `2026_12_10_WISP2(_TABLE).md` | `prove` landed, rest queued |
| the missing `GRAMMAR.md` | owed by `MEANING` 127(b) | **does not exist** |
| patch queues per lane | `.lead/patches-20261209/`, `-20261210/` | `BUNDLE.md` is the ledger |
| UI / services / inputs | `WIP_PROJECTS.md`, `UI_HANDOFF_2026_11_29.md`, `HANDOFF_SERVICES_INPUTS_2026_11_29.md` | waiting projects, out of this epic |

## 7. The live perf lanes (12-11 cutoff) — each is a ticket now

The last four days were tuning, and every lane's queue survives in `.lead/patches-20261210/`. One ticket each:
`P5.PAR` (.40), `P5.WARM` (.41), `P5.LINK` (.42), `P5.META` (.43), `P5.WORK` (.44), `P5.CHECK` (.45),
`P5.FMT` (.46), `P5.TEST` (.47), `P5.WISP` (.48), and `P5.ELSE` (.49) for the 19 unsorted `patches-20261209/`
queues. Each ticket carries that lane's landed list, its next step, and what is held.

Two facts that decide how the lanes re-enter:

- **The cutoff was the API limit, not a decision.** The session died 12-11 18:32 with every lane returning 429.
  Nothing was abandoned; things were mid-run.
- **The last live finding was a quadratic** (owner, 12-11 11:13): about half an ordinary edit goes on looking up
  where each saved answer is stored, searching one long list 21,616 times, minting temporary objects to read one
  number. PRIOR_ART §1 rows 8 and 11 are the same item measured earlier (1.48 M of 2.92 M edges are `layer_entry`;
  6.5 M asks -> 0.37 M). It is `P5.PAR`'s next step and it is the cheapest large win on the board.

## 8. The backup, and why the push is not done

`~/avra-archive/avra-pipeline-rebuild-2026-12-12.bundle` — 98 MB, verified, `pipeline-rebuild` (305e083c80) and
`language-programs` (98f3cb03e6), requiring `be80fcec1c` from GitHub.

The push itself is **blocked, not refused**: `packages/avra2/program` is a 116 MB blob reachable from HEAD in 3
unpushed commits, and GitHub refuses anything over 100 MB. It was deleted in `f8fd299722`, so it is history-only —
nothing in HEAD's tree is over 50 MB. Pushing needs that path stripped from the unpushed range, which re-shas
1,585 commits. Safe (nothing is pushed), and it is the owner's call.

## 9. Warts — deferred, each with a short name

Per CODING_GUIDELINES §10, the put-off things are named at the end, not left loose. Wakes when the condition beside it holds.

| wart | what it is | wakes when |
|---|---|---|
| **W-corpus** | the parse-gap instrument (`avra-35ol.51`): 98.0% of 5,413 files read in isolation, an upper bound | P2's lowering families are done |
| **W-blockword** | what a sublanguage is, written into `docs/2026_11_30_STATIC_GRAMMAR.md` (`avra-35ol.54`) | with W-corpus |
| **W-optlevel** | `work/13-level-0` sets Development builds to `-O0` and a 640 KiB stack; it is decision 3, unlanded | the owner answers decision 3 |
| **W-quadratic** | the owner's 21,616-lookup quadratic is `layer_entry.md` options 1 and 3, unbuilt; prior art exists (`avra-4abg.8.25`) | after p23/24/25 land |
| **W-mbp** | several lanes waited on a second Mac that is gone; nothing may wait on it again | never — it is gone |
| **W-seed** | `bootstrap/seed.tar.gz` is 12-08, older than the builder; a cold clone makes an older compiler | P4.1 |
| **W-push** | 1,585 commits on one machine; the push is blocked by a 116 MB blob in 3 unpushed commits | the owner says strip it |

## 10. What the lead got wrong today — four, each already a law

Written down because a led mistake that is not recorded is repeated by the next lead.

1. **A content print read as a commit.** `build/.avra-built-from` holds `<hex> edited 2` — a source-content key — and I
   reported the builder "two days stale". Three vocabularies look alike and are not: a source-content key, a compiler's
   content print, and a git sha. Now a table in `.lead/README.md`.
2. **Truncated output read as absence.** CHECK's job printed the real cause 30 lines ABOVE the one I quoted; its own
   `head -60` cut them, and I wrote "two of the five add it" where the truth was "rd4's fn collides with the trunk's".
   CLAUDE.md's law is exact here and caught me: a `head` cuts the LAST errors, a `tail` the FIRST — and both ends can lie
   about what the other holds.
3. **A missing description read as "unnamed".** `agent-a76d620f57d0f1a22` has no `.meta.json` description in session
   ce6d80a5, so I filed its work under LEAD. The same agent file is described in session 3ef563ac as Lane PAR. An absent
   label is not an absent identity: ask the other session before naming a stranger.
4. **A parked runner read as a runaway.** A lane reported pid 35685 as "still alive and writing to the shared store", past
   its lockf bound, ENOSPC in ten minutes. Measured: zero files written in two minutes, disk breathing ±150 MB, and the
   whole tree was `front.sh` + one `sleep 10` — the queue runner in its disk poll. `lockf -t` bounds WAITING FOR THE LOCK,
   not the command's life. Killing it would have killed the thing that runs the queue while leaving the lock held by nobody.
   **A report that names a pid is a claim about a process; ps is the only thing that answers it.**
## 11. State at 12-12 evening, and the roadmap the owner asked for

**Seven landings, trunk proven at a fixed point** (`f1 62 s → f2 270 s → f3 328 s`, `SAME f2 = f3`):
`ab64feb815`, `15963c8226`, `164b2403ad`, `65b8852c87`, `9f08e09398`, `b8fa4d6cb9`, `0e9932c6e1`.

**The speed numbers, and what they are NOT.** `0e9932c6e1` takes the COLD build of the compiler from 162 s to 126 s (−22%) by
making a development image unoptimized. That is a cold build, never an edit; the optimised builder compiles the tree in 62 s
and the unoptimized image it produces takes 270 s. **No trustworthy WARM-EDIT number exists for the compiler since the
rewrite.** The last one on record is 12-10 (nothing changed 62-124 ms, a leaf body 3.3 s) and the owner's own baseline — ~7 s
warm, sub-300 ms for a small program — predates it. `wisp2 measure` is now the instrument, and it says the clock spread on a
warm body edit is 6-13%, so only `k>1` runs can separate two changes.

**The roadmap, in order. Each step is blocked by the one above it.**

0. **UNBLOCK DISK.** `~/.avra/shared-store` is 53.7 GB and CANNOT be compacted — the compiler says so itself: "a compaction
   takes 1500 MB of free disk and 941 MB stand free", and a run after every lane frontier was deleted answered "Nothing is
   done" (88 MB). It is a CACHE: clearing it costs a cold build per lane, not a result. The owner's call, and there is no
   third option but the 62.5 GB of worktrees.
1. **FINISH THE 18 OPEN ITEMS** (`avra-4abg`). Six patches are already proven and waiting on room. CHECK's five are the
   urgent one: the compiler they produce MISCOMPILES at generation 2.
2. **MEASURE WARM EDITS.** The edit-type matrix (comment / string / signature / body / new fn / format) has never been run
   since the rewrite. `k>1` per case, `link=whole`, counts AND clocks AND peak RSS, every number naming its base.
3. **SPEED WORK, PRICED IN THIS ORDER**: (b) the C store index (`std_engine_store.c`, 27.5% of an edit, the largest single
   frame); WARM's `file_edges` (questions 16.7x, octets 28.8x, boxes 20-45x — designed and priced, not built); then memory
   (allocation is ~38% of an edit; builds peak 17-18 GB on a 16 GB machine).

**THE MEASUREMENT FLOOR, which every future claim obeys**: two runs of ONE compiler differ 0.15-0.5% on the big cases and
0.5-2.5% on the small; warm edit CLOCKS spread 6-13%. A count needs a `k>1` control baseline before any sub-1% move is
judged, and a clock cannot judge anything under about ten percent.
