# HANDOFF — spec-harness lane (avra-lane-r2-spec-harness), 2026-11-29 18:07

## Goal
Owner P0: the whole gate in one runner in under 5 minutes. My part: `avra test` (and `tapes --program-runs`)
uses every core, as processes bounded by memory slots, with output in deterministic order. Plus #1404 (a flaky
suite) and the in-worker memory work coordinated with std-config.

## Tickets
- #1404 — compiler_print_adversarial_test flake. FIXED on lane/spec-harness/print-flake (see below); cause and
  fix commented on the issue.
- owned pins `.197` (18 lines in tools/gate/std-avrac.names: private_tests ×11, workspace ×3, program_files ×2,
  code_hash, dependency_bin, packages) — NOT STARTED; the lead put them after ledger-reads/parallel work.

## Branches (remote avra-lang/avra) and tips
| branch | tip | base | state |
|---|---|---|---|
| lane/spec-harness/parallel-cases | 13ba16d0 | program 1e78eacc (old trunk) | the parallel-test stack, OUT of the gate queue until alloc's cache-writes lands |
| lane/spec-harness/parallel-cases-cw | 18b34214 | alloc's lane/alloc/cache-writes ae981ba2 (merge) | the cache-writes conversion of the stack (as of aee15d44, i.e. WITHOUT 13ba16d0's trace/cap commit) — for test/review only |
| lane/spec-harness/print-flake | f2c9e92b | program 9ddae04c | #1404 fix, ready to gate on its own |
| lane/spec-harness/ledger-reads | (landed earlier) | — | done |
| handoff/20261129-1807/spec-harness | this push | gh/program (or 1e78eacc if the rebase conflicted — see the commit) | WIP snapshot |

## Done (parallel-cases stack, commits over 1e78eacc, oldest first)
- 034424b6 `avra test` makes its suite via `program_worked` (work ahead across cores).
- 5308b045 `ahead_count` = min(cores, MemAvailable/AVRA_SLOT_MB), no MOST_AHEAD cap; AVRA_SLOT_MB declared (3500).
- 42f50c22 program tests worked apart (`each_apart` in std-program worked_ahead.av; `TestRan` @codec, fold in order).
- 74a2c7f9 suite cases run as shards (AVRA_CASE_SHARD=k/n:dir; runtime avra_case_begin/verdict; merge in cli).
- 2d161199 shards work whole FILES (units), e693fbd5 warm-edit work rows accepted, 3251cf81 empty `Cost:` trailer.
- 3bf04082 shards claim units first-come (<dir>/unit-<u>.claim).
- 56e4b2d9 suites run in a fresh image (heavy phase hands off via `handed_off`; light phase `suite_heard`).
- ac93cb7e once-fn baselines (store_beside/share_merge/wave_share) — saves ~nothing, honest message.
- 07089ddf rule_self_match_probe judges the smallest package holding idioms.av: 74 s → 16 s.
- 7768928b tapes --program-runs passes stores; every each_apart decline speaks.
- 1d7…/0f5ea576 per-item time+label in <i>.v; nested roots worked apart, each enters its own places.
- aee15d44 longest-first: runtime walks cases, runs units in <dir>/order (from .avra-cache/tapes-build/unit-costs).
- 13ba16d0 each_apart traces deals under AVRA_QTRACE; forks no more processes than items.
Measured (4 cores): warm `avra test packages/cli` 312 s / 2.8 GB → 74–75 s / 1.05 GB; cold 941 s → ~731 s.

## Half-done
- NOTHING uncommitted in the tree except `packages/.print-adversarial/` (probe copies of build/avra, ~100 MB each,
  from #1404 reproduction) — deliberately NOT committed (binaries); left on disk, safe to remove by hand.
- The cache-writes conversion lives only on parallel-cases-cw (18b34214) and lacks 13ba16d0.

## Next (exact)
1. When alloc's cache-writes lands on program (gate-speed tells you; check
   `git grep -c 'export fn run_placement' origin/program -- packages/std-avrac/src/compiler/build.av`):
   `git checkout -B parallel-cases-landing origin/program && git merge --no-ff --no-commit lane/spec-harness/parallel-cases`
   then resolve tapes.av exactly as in 18b34214's diff (suite_placed with `run`, hand off `run`, `<run>.after`,
   `<run>.shards/`, light phase removes placement, judge by published name, run_key on outcomes/tallies,
   text_published for unit-costs), `make try`, compare std-sqlite/std-json/std-ui outputs to a serial run,
   push as lane/spec-harness/parallel-cases, send the head to the lead and gate-speed (it goes first after cache-writes).
2. When std-config's `QueryEngine.spilled()` lands: call `asking.get().spilled()` in `ran_in`'s `worked(i)`
   after each test (no N, no byte mark), trace the count under AVRA_QTRACE; re-measure std-avrac
   `tapes --program-runs` (lowering-quality will send the before-trace).
3. The 18 `.197` pins.

## Open questions / coordination
- gate-speed (session_01QBqJukUxe2gPU6jRuvLncD): parallel-cases out of queue until cache-writes lands; then first after it.
- alloc (session_01QBqJuoHuTBtph9ProJUnqR): placement shape `build/suite.<run_key>.staged`; light phase owns removal.
- std-config (session_01QBqJuk4UyPEosAmA1GXFi3): spilled() verb; I answered: root workers keep no frontier
  (spill may drop reads if saved_alone doesn't need them), nested-root workers DO keep one (root_ran).
- lowering-quality (session_01QBqJuoiUZecUgmtrQes9Jm): re-running std-avrac 729 with AVRA_QTRACE on 13ba16d0.
- memory_slots: when no-python's `@std/process.memory_slots()` lands, ahead_count = min(cores,
  memory_slots() × pool-slot-MB / AVRA_SLOT_MB); asked for a `memory_slot_mb()` beside it.

## Runs in flight
None of mine (no live `work run`).
