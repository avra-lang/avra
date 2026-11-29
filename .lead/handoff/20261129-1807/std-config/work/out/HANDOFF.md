# HANDOFF — lane avra-lane-r2-std-config (controller: Lead)

**Base:** program `2486ea6d` (gh/program at handoff). **Pushed WIP:** `handoff/20261129-1807/std-config`
(build-let-go WIP, see below). **Bundle:** `/work/out/handoff.bundle` (every branch of /home/user/avra).

## Goal (P0 .252)
Cut the CI driver's memory (a std-avrac suite slice peaks at 5–7 GB, so a 16 GB runner packs one at a
time) and the cold check's idle cores. Report to Lead in `<to_controller>` blocks; push to
`lane/std-config/<what>` on `gh`; never push main or program, never `--no-verify`.

## Landed or queued (READY sent)
| Branch | Tip | State |
|---|---|---|
| memos-one-engine (.252 first cause) | landed as program ad5e1f6c/2486ea6d | LANDED |
| pack-readers | `d169ee20` | gating: map each pack/frontier file once per process (19.5 → 9.5 GB driver on spec-harness tip) |
| generators-widest | `46e880d0` | queued: reached files dealt widest first |
| reads-wave | `69f836e9` | queued, stacked with generators-widest: `file_reads` wave before bodies; laid cold check of the cli 22.0/22.3 → 19.1/18.8 s, claim waits 18.5 → ~1 s |
| fmt-export-let (fmt chain) | `b475052d` | READY, gates alone |
| roadmap-shelved | `bea74519` | ROADMAP entry for the two shelved branches |
| store-pack-cache | uncommitted in /home/user/avra-pc | passed on runner 46254737475 (store tests 23+1+1+6, gate_changed clean); NOT committed: commit + `Cost:` empty commit + push |
| suites-let-go `2e45aecd`, worked-phases `4e8b4f4a` | pushed | SHELVED (no per-slice gain, ROADMAP) |

## Half-done: (c) build-let-go (worktree /home/user/avra-bl; this WIP)
- Commit d5fe69c2: cherry-pick of suites-let-go (SuiteRead carries data only, each phase opens its own engine).
- WIP (in the handoff commit):
  - `tapes.av`: `suite_ran` split into `suite_placed` + `suite_run`; `suite_built` owns the build engine (`frontier_kept`, `store.saved()`, `engine_let_go`) before the binary runs.
  - `compiler/type_memos.av`: `engine_let_go(engine)` releases the standing memos plus views.
  - `item_view.av`: `views_let_go`.
  - `type_memos_test.av`: two new cases (4/4 pass with the earlier `type_memos_let_go` name; rerun after the rename).
- **PROBE CODE TO REMOVE before committing for real:** `caches_said`/`caches_cleared` (end of `item_view.av`) and the `AVRA_PROBE_EXIT`/`AVRA_PROBE_CLEAR` block plus the `caches_said, caches_cleared` imports in `tapes.av`.
- Measured, compiler slice, cold, laid:
  - The warm rerun reworks nothing (10,550 vs 10,434 answers worked out; 64/64 proofs).
  - At the handoff point, `engine_let_go` frees the engine itself (bytes 775 → 136 MB, ReadTable 143 → 0).
  - About 1.3 GB of `list boxes` stays live in process-wide caches: `held_items` −264 MB, `made_programs` −19 MB, `decoded_declarations` 0. The rest is unexplained.
  - **Next suspect: `@std/program`'s HeldValues** (held_values.av, a 512 MB encoded budget in two generations).
- **NEXT COMMAND** (in /home/user/avra-bl, cold caches moved aside):
  `AVRA_HELD_VALUES_BYTES=1 AVRA_PROBE_CLEAR=programs,declarations,items AVRA_PROBE_EXIT=1 AVRA_MEM_STATS=1 AVRA_BIN=$PWD/build/avra-try ./avra test packages/std-avrac/src/compiler`
  then read `mem: list boxes now` (1,294 MB with the three cleared; it was stopped mid-run at handoff).

## Next after (c)
1. (a) memo eviction, APPROVED: design at
   `/tmp/claude-0/-home-user-avra/699e7cfa-2d04-53d2-826c-7e256c538f65/scratchpad/memo_eviction.md` (copied below).
   - Verb `QueryEngine.spilled()`: spill the reads, keep the hash; rebuild entries from store records at `frontier_kept`.
   - 5 witnessed invariants:
     - I1: one answer per question.
     - I2: byte-identical frontier.
     - I3: no spill mid-ask.
     - I4: a read-only store spills nothing.
     - I5: a warm rerun after a spill works out the same count.
   - Plus spec-harness's two worker shapes: a package-root worker (spill, `saved_alone`, parent frontier) and a nested root (`root_ran`'s inner `frontier_kept`).
   - spec-harness (session_01QBqJuoNak6Q4iR1zWaGxbK) will call `asking.get().spilled()` in `ran_in`'s `worked(i)`; tell them the branch when it's up.
2. Then the draft-threshold lever (`UNMAPPED_OCTETS`), sized by (a).
3. Note: `engine_let_go` is where any further process-wide engine holder goes.

## Tickets
- #1401: fmt moves a comment out of a method chain.
- #1402: the frontier sort's wide grow.
- #1403: a `rest` pattern binder binds nothing.
- #1405: the wait counter reads the tasks' clock (~30× under); sent to laws-fusion.
- Gate pins: check_reuse "generic's body moved…" is owed (.194); frontier_adversarial read-only fails as root (environmental).

## Open questions
- Lead: memcap counting Pss_File (gate-speed has lever (b)).
- (c)'s final shape depends on what holds the last 1.3 GB.

## Runs in flight
None. The last one was stopped at handoff.

## Worktrees (/home/user)
| Worktree | Holds |
|---|---|
| avra-mp | pack-readers |
| avra-gw | generators-widest |
| avra-rw | reads-wave |
| avra-pc | store-pack-cache (uncommitted) |
| avra-bl | build-let-go WIP |
| avra-probe | detached probes |
| avra-sh | spec-harness tip + memos (detached, cherry-picked pack fix uncommitted) |
| avra-fmt | fmt chain |
| avra-sl | suites-let-go |
| avra-wp | worked-phases |
| avra-rm | roadmap |
## (a) design
# Memo eviction in the query engine — design (half a page, before code)

**What holds the memory.** One engine of one build keeps every answer it settled:
`settled_answers: HashKeyedTable<SettledAnswer>`, each `Learned(HeldEntry)` carrying the answer's
hash and its READS. The reads (`ReadTable.question_words`, `frontier.placed_reads`, `KeptRecord`'s
read words) are the bulk of the compiler slice's 3.4 GB. The answer hash is 16 bytes.

**What a later ask can still need of a settled answer, and what it can't:**
1. **Its answer hash, always.** Any later question may read it (`whole_read` records the hash as a
   read of the asker), and the engine answers one question once per process (`settled_held`). So
   the hash never goes, and a question is never settled twice. A second settling could answer
   differently if an input moved mid-build, which `edited_mid_build` only detects.
2. **Its reads, only at `frontier_kept`.** `learned_kept` walks every settled answer and hands the
   store its entry, reads included. Nothing else in a run reads them back once the answer is settled.
3. **Its bytes,** through `answer_to`, from the store by hash. They are already the store's
   (`held_answers` until the draft maps them), not the engine's.

**The rule: SPILL THE READS, KEEP THE HASH.** `SettledAnswer` gains
`Spilled(question, answer, read_set)`. A `Learned` entry is spilled once its record stands in the
store: written to this process's draft (`Segment.answers`/`questions`), so the store can hand it back
by question. `frontier_kept` then rebuilds each spilled entry's `HeldEntry` from that record
(`records_of(question)`), read from the mapped draft rather than from memory.

**When to spill:** at a unit boundary, never mid-ask. A worked-ahead unit, a suite's build or a
program's proof ends with no question open (`open_depth == 0`), and there the engine spills every
`Learned` entry the draft already holds.

**What is never spilled:**
- an **input**'s answer: never published, and its stamp must stay this process's (`stamps_seen`);
- a question **open** now, or in **`verifying`**: the cycle law reads them as in progress;
- a **root** (`asked_alone`): its entry is `rooted()` at keep time;
- anything whose store **cannot write** (`held_questions`, a spoiled draft, a read-only directory):
  there is no record to rebuild from;
- an entry another engine will copy (`settled_from`, `lent_settled`): the copy happens before the
  spill or carries `Spilled` as it stands.

**The invariants it must keep, each with its witness:**
- **I1. One answer per question per process:** an ask after a spill answers the spilled hash, never
  a re-run. *Witness: a query counting its runs, asked before and after a spill, runs once.*
- **I2. The frontier is unchanged by spilling:** the frontier a run keeps is byte-identical with
  spilling on and off. *Witness: a warm run after each works out the same count, zero.*
- **I3. No spill under an open question or a verifying walk.** *Witness: a spill requested mid-ask is
  deferred to the boundary.*
- **I4. A store that cannot write spills nothing.** *Witness: the read-only frontier attack keeps its
  answers.*

**Cost:** one record read per spilled entry at `frontier_kept`, mapped. Within the run, a spilled
answer costs only its hash. Expected effect: a slice's driver holds about one unit's reads at a time
instead of the build's, so up to about 3.4 GB of the compiler slice's peak.

**Open question for review:** the draft's in-memory side (`held_answers`, `unviewed`, 864 MB of
`bytes` at peak) is the store's, not the engine's. `mapped_again` already moves it out every
`UNMAPPED_OCTETS`. If it dominates once the reads are spilled, lowering that threshold is the second
lever, and it needs no new invariant.

## For first-paint (asked at handoff)
The per-unit host_ms probe is `docs/handoff/std-config-probe-host-ms.diff` (also `/work/out/probe-host-ms.diff`). It is the uncommitted diff of `/home/user/avra-probe` over program `2486ea6d`:
- one line per worked-ahead unit in `within_and_gone` (core, unit, host_ms from and to);
- one line per claim wait in `computed_answer` (query, holder, host ms);
- per bodies-wave unit, the file and its size, in `item_ahead`.

It also holds the experimental reads wave that became `reads-wave`. Use the probe lines alone.
