# Handoff — lane parity-resolve-2

## Goal
avra-8sb5.258 (P1): delete the dead old typing and lowering pipeline (`TypeCx`, `LowerCx`, `compiler/typing/*`,
`compiler/lower/state.av`/`walk.av`, the features' `TypeCx`/`LowerCx` impls), each slice proven by a build without
it, landing in slices, each a fixed point with an empty `Cost:` commit; measure the laid cold `check packages/cli`
before and after each slice.

## Branches (all on origin = avra-lang/avra)
- `lane/parity-resolve-2/dead-typing-d4` @ 7a6a8b6b (dc3e8124 + empty Cost commit), base d4bb51b1 — SLICE 1, DONE,
  queued by the lead. Proof: gen1 == gen2 size, `wisp test packages/std-avrac` verdict 0, 9932/10054, the 122
  failures = the 122 pins.
- `lane/parity-resolve-2/dead-lowering` @ aea5c795 (on slice 1) — SLICE 2, committed, pre-flight HALF-DONE (see
  below). NOT pushed before this handoff; pushed now inside handoff/20261129-1807/parity-resolve-2.
- handoff branch `handoff/20261129-1807/parity-resolve-2` = slice 1 + slice 2 + this WIP commit, rebased onto
  gh/program if it rebased clean (else on d4bb51b1 — see the commit message).
- Older, all pushed and pre-flighted, waiting on 085b0fdc (spec-pins-197) to land, then rebase onto program in order:
  `lane/parity-resolve-2/spec-pins-197` 085b0fdc (in gate-speed's solo queue), `library-law` 442552b8,
  `reached-pins` ab3b2cba, `multi-file-fix` 73a9687d (each with an empty Cost: commit; together they strike all 18
  .197 pins).

## Slice 1 measurement (laid cold check of the cli, one census compiler, COST_SNAPSHOT=d4bb51b1 vs dc3e8124)
decls 24017 -> 23122; queries 143560 -> 139019 (-3.2%); boxes 211.2M -> 207.3M; retains 333.8M -> 329.0M;
list reads 2950M -> 2904M; peak 1226 -> 1207 MB; 63 s -> 57 s. Logs: /tmp/claude-0/cost-d4-before, cost-s1-after.

## Slice 2 state (worktree /home/user/avra-dt2, branch dead-lowering)
Done: LowerCx and every fn taking one, PatSemantics, the tables' lower/caught columns, 68 orphaned fns, the runtime
namespace (core/rt_namespace.av + test, cli runtime-namespace, features/rt.av, `make rt-ns` + its tools/gate.sh
rows), 12 retired rules per the lead's ruling (raw_rt_call x2, raw_mint_emit x9, emit_then_error) + their licenses,
DOGFOODING lines and 3 idioms.baseline rows. gen1 == gen2 (99,955,760 B). Passed: make voices, make witnesses,
make keepers-static. The WIP commit adds docs/VOICES.md regenerated (one count line).
NOT yet run: gate_changed.sh --no-keepers (killed mid-run), the whole std-avrac suite, the after measurement, the
trial rebase onto program (c8506bb5 or newer) — slice 2 touches Makefile and tools/gate.sh.

## Next (exact)
1. In a worktree of the handoff branch: `make try && make avra` (needs build/avra of the tree for the hook).
2. `sh tools/gate_changed.sh --no-keepers`, then
   `./wisp --compiler build/avra test --avra=build/avra packages/std-avrac` (expect verdict 0, only pins failing).
3. `COST_SNAPSHOT=<slice-2 sha> COST_PART=laid sh tools/cost.sh` in a tree whose build/avra is gen2 of itself;
   compare to /tmp/claude-0/cost-s1-after (or re-measure slice 1).
4. Empty `Cost:` commit on slice 2; trial-rebase onto program; READY with the CLAUDE.md list below.

## Open questions for the lead
- KEPT pending his word: the 8 bracket rules (if_start_raw, loop_start_raw, arm_end_raw, region_end_raw,
  loop_cond_raw, loop_end_raw, scope_enter_raw, scope_exit_raw) — they guard the LIVE `Lowering`
  (core/lowering.av, 16 licensed emissions "this IS the verb"); only their words name the deleted emit.av verbs.
  Proposed: keep, reword to Lowering's verbs. Also free_state_verb (guards live Workspace/Decls/Builder/Body; live
  licenses in decls.av, llvm.av, store.av) — proposed keep.
- Slice 3 approved: dead type clusters that only name each other (emit.av Walk/Keyed, pipeline.av
  Source/Step/Clause/Sink, …) — the once-spelled sweep can't see them.
- CLAUDE.md stale passages (line numbers at d4bb51b1): 109 (the 320-verb sweep's `cx.open_region`); 265–290 (A BODY IS
  TYPED UNDER ITS SIGNATURE: walk_under/target_type/seat_type); 430–440 (callee_binding, def_type_of); 1493–1535
  (THE EMISSION VOCABULARY, whole); 1549–1556 (A TYPE IN A PASS: TypeCx, LowerCx receivers); 1565–1576 (A feature is a
  directory: check.av/lower.av, type_of/lower); 1577–1588 (A pass CONTEXT: TypeCx, compiler/typing.av); 1657–1668 (A
  defer's FRAME: LowerCx, cx.scope_enter); 1881 (AVRA_QTRACE: named_type in compiler/typing/declare.av).

## Runs in flight
None (the slice-2 pre-flight was stopped for this handoff). No GitHub lane runs.

## Tools (in the session scratchpad, not in the tree)
typing_slice.sh / lowering_slice.sh (replayable slices), dropcx.py, orphans.py, orphans2.py, dropfn.py,
cut_unexported.py, ptest.sh (memory-slot parallel runner; AVRA_SLOT_MB=6500 for std-avrac test files).
Known: parallel `avra test` of one package collides on .avra-cache/tapes-build/suite (owner: alloc's cache-writes).
