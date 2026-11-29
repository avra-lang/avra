# Handoff — lowering-quality (2026-11-29 18:07)

## Goal
The owner-ruled release design, `docs/2026_11_29_RELEASE.md` (branch `lane/lowering-quality/release-design`): an OS
handle is a headered box (`KIND_HANDLE`) whose last release runs its closer, with five landings L1–L5 (§6). Now in
**L2**: `Handle<R>` in the program layer, the crossing, and the closer table (the lead chose option (a): a closer
list on `LoweredFn`, thunks and `avra_program_closers` in the entry's module).

## Branches and tips (all on origin = avra-lang/avra)
- `lane/lowering-quality/handle-kind` @ `77a8b8c17` — **L1, READY, queued** (one compiler-moving item at a time). On program `5109ac925`.
- `lane/lowering-quality/handle-type` @ `29bd476c4` — **L2 WIP** (L1 + 3 commits), on `5109ac925`.
- `handoff/20261129-1807/lowering-quality` — this handoff: `handle-type` + the uncommitted L2b step below, rebased onto program if the rebase applied cleanly (see "Base").
- `lane/lowering-quality/release-design` @ `9811c1072` — the design doc (+ rulings + plan). **Owed:** spell `@resource(closer: …)` as `@resource(closer_extern)` (positional; the lead approved).
- `lane/lowering-quality/pins-194-r2` @ `757a85add` — waits for parity-types 53d4a78c; then rebase, drop duplicate @lacks e7502d92, test against parity-types' `lacks_test.av`.

## Done in L2 (committed, `handle-type`)
- `OwnType.Handle`, `BoxKind.Handle` (17 BoxKind arms, 9 OwnType arms), `owned_by_language` (one definition, item_signatures.av), `own_params` read in item_applied_types.av.
- `@resource(closer_extern)` in `@std/meta` (meta.av), read by `resource_of` (item_typed.av) via `CheckedProgram.resource_of`.
- Crossing in features/fns/lowers.av: `Handle<R>` answer → C call for the raw word + `avra_handle_made(raw, closer, resource, absent_at_zero)`; `Handle` seat → `avra_handle_raw`.
- Runtime closer table by NAME at open (box keeps the index): `avra_closer_set`, weak `avra_program_closers`/`avra_program_closer_count` (runtime/avra_runtime.c, avra_box.h). `runtime/tests/handle_test.c` 116 checks.
- Evaluator: `RtHost.HandleMade` arm (`handle_made_val`, interp.av) registers the closer through `avra_ffi_closer_set` (ffi.c, uniform frame); `Val.H(at)` — retain/release are the runtime's. Annotation args naming a declaration by bare name read no value (`declarations_named`, item_refused.av).
- Witness (scratch, `avra run --eval`): 50 mappings opened+dropped → `handles: 0 open at exit (50 opened, 50 closed)`.

## Half-done (uncommitted, in the WIP commit)
L2b step 1–2 of 8: closers threaded
- `LoweredProgram.closers: Cell<List<string>>` (core/lowering.av) + made in item_lowered.av; `Lowering.closes_with(closer)` (reached + noted); `LoweredFn.closers` copied in `unit_lowered`.
- `handle_opened` records the closer via `closer_called` (features/fns/lowers.av).
- `UnitFacts.closers` + `FactsAt.closers()` (item_program.av). Builds (`make try` rc 0).

## Next (exact)
3. Walk gathers closers: item_program.av `Walked`/`Walk`/`WalkedProgram`/`ReachedProgram` gain `closers: List<string> = []`; gather from `facts.closers()` in the walk loop (~line 2700, beside `externs.push`), carried at lines ~167/210/296/1082/2749/2816.
4. `ShapeAt.closers()`; `BucketAsked` gains the closers' rows for the entry bucket (rows already come from `extern_rows`, closers are reached externs).
5. llvm backend (compiler/backend/llvm.av, precedent `host_symbol_defined` ~:937): in the entry's module only, per closer a C-ABI thunk `void avra_closer$<name>(void* ctx, i64 raw)` calling the closer with its row's true signature, then `avra_program_closers` (`{const char* name, fn, ctx}` array) and `avra_program_closer_count`.
6. Program tests under e.g. `packages/std-avrac/src/compiler/tests/handles_dropped/` (`.expected`), `closed_twice`, `read_closed` (`.refuses`): eval == native. Scratch probe: `/tmp/.../scratchpad/hprobe` (`avra-try run --eval .` and native).
Command to resume: `cd /home/user/avra && make try` then edit item_program.av step 3.

## Known, not mine (fail identically on base 5109ac925, separate worktree /home/user/avra-base)
features/annotations rules_test (3), features/fns contained_test (2), generics_test, provided_test, spread_named_test, variadic_test (1 each).

## Later-let defect (avra-8sb5.264) — exact shape for wrong-answers
In `packages/std-avrac/src/features/fns/lowers.av`, `impl Lowers for Call { fn lowered(...) }`: line 43 reads
`let named? = called(cx, self, e) else { return crossed(cx, self, e) ?? cx.missed_as(uncalled(cx, self, e)) }`
(calling the file's fn `crossed`, line ~341). I added, later in the same body, `let crossed = handles_crossed(cx, handed, args)`
(then used `crossed` in `cx.call_c(answer, callee.symbol, crossed)`). Typing passed; `make try` then failed the program-traps
gate: `program.trap @std/avrac/src/core/nodes.av.Expr.lowered` and `…Expr.lowered_dropped`, both "a method that may write
its receiver: `self` handed to `crossed`, whose seats aren't read". Renaming the local to `seated` cleared it (now in
29bd476c4). To reproduce: in 29bd476c4 rename `seated` back to `crossed` at its two uses in `Call.lowered` and `make try`.

## Open questions
- Lead: confirm the doc's corrected spelling `@resource(closer_extern)`.
- spec-harness: wants the std-avrac `tapes --program-runs` trace on their `13ba16d0` with `AVRA_QTRACE=1` (`grep '^apart:'`) — deal-line timestamp + per-worker counts. Not run yet (~45 min, whole container).

## Runs in flight
None. (Earlier GitHub lane runs 46245120730, 46247176807, 46252698655 are finished.)

## Base
`5109ac925` (program at L1's branching). Program is now `d4bb51b1`; the handoff branch is rebased onto `gh/program` if that applied cleanly, else pushed on `5109ac925` (noted in its commit message).
