# Handoff — alloc lane (avra-lane-r2-alloc), 2026-11-29 18:07 UTC

Program head at handoff: `0f78dfc5`. Repo: avra-lang/avra. Worktrees: /home/user/avra (main clone), /home/user/avra-adm, /home/user/avra-cw, /home/user/avra-gate, /home/user/avra-prog.

## Goal
Owner orders: laws match by identity (.189), no rungs (each piece a self-hosting landing), everything parallel and bounded by memory slots. Current lead order: compile-admission, then avra-8sb5.260, then identity pieces 2+.

## Branches and tips
| branch | tip | state |
|---|---|---|
| lane/alloc/cache-writes | db19004a (remote) | READY; gating (gate 46278739385 failures fixed: layered keeps one binary, inputs licensed). On d4bb51b1. |
| lane/alloc/identity-marks | 01d72e93 (remote) | READY: identity piece 1, fixed point proven, on 5cab373f; queued by gate-speed. |
| lane/alloc/identity-readers | e747ecce (local, avra-gate) | piece 2: cherry-picks of old rung 2 (0e04cc65..4149caa9) onto piece 1, bridge kept in mark_binds. NOT built/proven. Tip message still has a `Rung:` line to drop. Built by piece 1's landed compiler once it lands. |
| lane/alloc/compile-admission | 345e76d8 (local) + WIP | WIP is this handoff's pushed commit (handoff/20261129-1807/alloc). |
| lane/alloc/builtin-words | 70a4be48 (remote) | on old identity 251c299d; rebase onto the LAST identity piece once it lands. |
| lane/alloc/explain-marks | 64b17092 (remote) | same: needs identity's tip (mark_binds with Known). |
| lane/alloc/identity | 7fe8c826 (remote) | the old whole stack (reference for re-split; do not land). |

## compile-admission (half-done — the pushed WIP)
Every compile holds the machine memory pool (runtime/avra_pool.c) for the peak it was measured at, LLVM's and forks' memory included:
- `avra_pool_admitted(where)` (runtime): once a process; key = argv[1] + where + compiler exe size-mtime; floor = recorded tree peak, else half the pool; capped below the pool; forks and children started by an admitted compile (`AVRA_COMPILE_SLOT` inherited) ask the pool nothing.
- Peaks at exit (atexit): parent tree = own ru_maxrss + max(cores × child growth, RUSAGE_CHILDREN); a fork records growth past its size at the fork (fixes the RSS-counts-shared-pages overcount that recorded 19 GB).
- The door: `@std/program` `program_store_at` calls `@std/io` `compile_admitted(directory)` — every engine-building command (fmt included) is admitted.
- Files: runtime/avra_pool.c, avra_runtime.{c,h}, avra_cores.c (avra_pool_cores), packages/std-io/src/{io.av,c/std_io.c}, packages/std-program/src/layered_store.av, packages/cli/src/commands/shared.av (back to program's).
- State: runtime compiles (-Werror). `make avra` with the last fixes NOT yet run to completion (earlier version hung in std_answers.sh by serializing — fixed by the three changes above).
- Stale bogus peaks under /tmp/avra-0/avra-pool/peaks are inert (new exe identity → new keys).

Next for compile-admission:
1. `cd <tree with this branch> && make avra` (twice for a fixed point); watch `tools/std_answers.sh` doesn't serialize.
2. Witness: 4 cold whole-package `avra check` at once (not single-file tests — those are one-core until spec-harness's parallel-cases lands) vs a pre-admission compiler: baseline OOMs (exit 137), admitted waits ("waiting for memory") and all pass. Use AVRA_MEM_POOL_DIR=<fresh dir>.
3. Rebase onto program, gate_changed, keepers-static, `Cost:` empty commit, send the head to the lead.

## avra-8sb5.260 (approved design, not started in code)
Measured: build and check share `.avra-cache/tapes` (tapes-build = outputs only); check after build reuses all laws. `run --eval` (`disk_evaluated`, cli/src/commands/tapes.av) opens a bare `query_engine` — no program_worked, no frontier, no save — so after a build EVERY eval recomputes law_findings ×2, file_items, 165 listing, 383 source_text (0.41 s / 900 MB vs 0.08 s / 254 MB after check).
Fix (lead approved): `run --eval` opens through `program_worked` (as check_program.av:81 does, store at `.avra-cache/tapes`), keeps the frontier and saves the store at exit; honour AVRA_QUERY_TIMES (done as an uncommitted edit in /home/user/avra-cw, committed to local branch `wip/260-eval-times`). Witness: build, then two `run --eval`, the second computing 0 laws (AVRA_QUERY_TIMES=1 time line).
Still open: why the bare eval engine doesn't reuse the build's law_findings (same key) — likely read verification without the frontier cutoff.

## Other pending
- syntax-layer asked (low priority): `/usr/bin/time -v build/avra fmt --check --staged` over cc154ac8's 13 files (10 std-avrac, std-db, std-meta, std-ui) in avra-gate's tree, the 13 paths, and a sized listing of the machine store (~/.avra/cache or $AVRA_MACHINE_STORE_DIR). The 4.7 GB fmt was seen with build/avra built-from 389135d5…  edited 2.
- identity re-split: pieces 2–5 each self-hosting (mechanism + markers its laws read + old word claims kept beside, `make avra` twice). `compiler.identity_by_word` rule was moved out of piece 1; it is saved at scratchpad identity_by_word.block.av and lands with the final adoption piece.
- Finding: a single-file `avra test` takes no compile slot and compiles cold on one core (fixed by spec-harness parallel-cases).

## Open questions
- None blocking; lead has approved all designs above.

## Runs in flight
None (the last `make avra` in avra-adm was stopped for this handoff). No GitHub lane runs.

## Pushed at handoff
- `handoff/20261129-1807/alloc` = 4d5d9f27 (compile-admission 2e4277ab + WIP 4d5d9f27), rebased onto program c8506bb5; carries this file as docs/handoff/alloc.md. Nothing in it has been built since the rebase.
- Local only, in the bundle: `wip/260-eval-times` 4d73d011 (on cache-writes db19004a); `lane/alloc/identity-readers` e747ecce.
- Bundle: /work/out/handoff.bundle (`git bundle create --all` from /home/user/avra).
