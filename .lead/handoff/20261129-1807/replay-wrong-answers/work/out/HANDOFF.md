# HANDOFF — replay-wrong-answers lane (store soundness), 2026-11-29

Base: program c8506bb56f (avra-lang/avra `program`). Remote `origin` is avra-lang/avra.
Report to the lead in `<to_controller>` blocks; gate-speed is session_01QBqJukUxe2gPU6jRuvLncD (send_message).

## READY, waiting to land (all pushed, on avra-lang/avra)
| branch (lane/replay-wrong-answers/…) | tip | what |
|---|---|---|
| query-door | 4037240691 | the query-door law; leads 71; `Cost:` trailer, check-cli ~2% |
| narrow-reads | 461216a3ed | .247: a one-file module found by `file_present`, never its text; trailer |
| text-hole-pattern | 051dd2b8d4 | .98.25 (P0): a Text hole in a binder seat is a literal pattern; Float/Interp/Template refused; trailer |
| warm-patches | 1f83b5586d | store-fuzz regressions side by side (width from `wisp slots`); slot-wait note only to a terminal or AVRA_SLOT_WAIT_SAID; fuzzer builds AVRA_MAX_COMPILES=0; trailer |
| cost-invariants | 7459dfe04c | `invariant <counter> <value>` cost rows no accept moves; noop-check queries_computed 0; wisp defects WAITING filter deleted; ROADMAP entry for 3 parked fixes |
| regress-renew | 23d2ba3ab3 | regress-3 patch renewed + `store-fuzz-laid` gate row (was in 69 — confirm landed) |

## IN PROGRESS — P1 ticket .264: a later `let g` misreads the call to fn `g`

CONFIRMED SITE (lowering-quality's exact repro, from the lead): in `packages/std-avrac/src/features/fns/lowers.av`,
`impl Lowers for Call`'s `fn lowered` calls the file's fn `crossed` (line ~43, `return crossed(cx, self, e) ?? …`); a later
`let crossed = handles_crossed(cx, handed, args)` in the same body made `make try`'s program-traps gate fail two bodies,
`core/nodes.av` `Expr.lowered` and `Expr.lowered_dropped`: "a method that may write its receiver: `self` handed to
`crossed`, whose seats aren't read". Reproduce on lowering-quality's 29bd476c4 by renaming the local `seated` back to
`crossed`. It is the item_writes survey site below — the same voice the witness here speaks.
Branch: lane/replay-wrong-answers/later-let-callee (off c8506bb5) — pushed as handoff/20261129-1807/replay-wrong-answers with this file only; no source edits yet.

Found and reproduced (on a `make try` compiler built from c8506bb5), one real instance of the ask-a-binding law:
- `packages/std-avrac/src/compiler/item_writes.av`: `Survey.locals` = params + EVERY `let` name in the body (`ItemBodies.lets`, line ~356), asked by name in `named_evidence` (line ~569). A `let g` written AFTER `g(self.xs)` makes the call read as a local fn value whose marks are unknown.
- Witness program (both shapes, only the later let differs):
  ```
  type T = { xs: List<int> }
  fn g(mut xs: List<int>) { xs.push(1) }
  impl T {
      fn grown() -> int {
          g(self.xs)
          let g = 2          // with `let k = 2` instead: correct
          self.xs.length
      }
  }
  let t = T { xs: [] }
  let n = t.grown()
  println("${n} ${t.xs.length}")
  ```
  - without the later let: `check` warns `type.receiver` (`t` is not `mut` — `grown` writes through it); eval and native both `1 1`.
  - WITH it: `check` says NOTHING; `avra run` (eval) refuses: "the program layer doesn't build this program yet — a method that may write its receiver: `self` handed to `g`, whose seats aren't read, at the entry"; native builds and prints `1 1`. Engines disagree, check is silent.
- `Call.lowered` (features/fns/lowers.av) asks `cx.bound(self.callee.text())` by name, but lowering scopes fill in statement order, so it is not this bug.

Next: in item_writes.av, ask the binding in view at the call instead of the body-wide name list — keep `locals` as statements with positions (or ask `store` / the item's name-resolution for the binding that the call's ident resolves to at that site), so a `let` after the call never counts. Then add the witness as a program test (eval == native, and a `check` that warns type.receiver in both shapes), e.g. under `packages/std-avrac/src/compiler/tests/` or features/impls/tests/, and prove it fails without the fix. Build: `make try` in the worktree (seed build/avra from the gate-builder: `curl -fsSL -o gb.tar.gz https://github.com/avra-lang/avra/releases/download/gate-builder/compiler.tar.gz && sh tools/gate.sh unpack gb.tar.gz`). Pre-flight: `AVRA=build/avra-try sh tools/gate_changed.sh --refs origin/program HEAD --no-keepers`; `./wisp --compiler build/avra-try keepers --set static`. Commit with a `Cost:` trailer (compiler source) — as an empty commit on top if added after pushing; never amend a pushed branch.

Open: the lead asked lowering-quality for THEIR exact repro (found in `Call.lowered`); it may be a different site. When it arrives, write the witness from that shape first.

## Owed later
- Door marks asked by binding (`Known`), `worn_by` included, once alloc's identity lands (train70).
- ROADMAP "Three warm-answer fixes the store fuzzer cannot yet hold": regress-7 (494f8b5c40) back into tools/store-fuzz once the fuzzer waits out the stamp window; regress-8 (03adf3c092) needs a workers-over-shared-machine-store fuzz op; bda06bcf16 under `warm_cold --patches`. Parked patches: not in tree (regenerate from the fix commits; take-backs described in the ROADMAP entry).

## Rules learned this session
- No lane runs on GitHub runners except what the container can't do, at most one live per lane.
- `Cost:` trailer via an empty commit on top, never amend/force-push.
- Off trains: each branch gated alone on program; READY goes to gate-speed and the lead.

## Runs in flight
None of mine.
