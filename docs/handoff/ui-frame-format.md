# Handoff — ui-frame-format (session avra-lane-ui-frame-format)

## Goal
Make the neutral UI frame ONE shared binary format, generated from the same tables as the web wire.
It serves the browser page, dev tools, record/replay and storyboard parity; in-process (iOS) hosts keep calling directly.
Proposal and measurements: `docs/2026_11_27_UI_FRAME.md`. UI lead's rulings: web moves to `dom16` on the shared kinds,
`@derive(Frame)` (not a hand registry), and `snapshot.av` folded in. All of that is done.

## Ticket ids
None were assigned. The lane is named `avra-lane-ui-frame-format`.

## Branches and tips
- `avra-lane-ui-frame-format` (pushed to gh): **8a39c4a7**, on program cb4fce09. This is the reviewed, gated tip.
- `handoff/20261129-1807/ui-frame-format` (pushed to gh): the same 10 commits, rebased cleanly (no conflicts) onto
  program **c8506bb5**, plus one commit adding this file as `docs/handoff/ui-frame-format.md`. The rebased tip before
  the doc commit is 63d1da12. The pre-flight has NOT been re-run on this base.
- Waiting on: `avra-lane-ios-reused-row` d3b34df6 (in the solo queue, not landed as of c8506bb5). It conflicts with this
  branch in `packages/std-ui/src/realize/native/patch.av`.

## Done
- `packages/std-ui/src/frame/`: kinds, Dialect table (dom15 is refused by name; dom16, neutral1, tape1, snapshot1),
  `@derive(Frame)`, shape rows and lines with `held_to` (growth is read, a move is refused by name), the JS reader
  generator, tapes, and each dialect's standing shapes.
- The web wire is on dom16 (`realize/dom/*`, `runtime/dom/frame.js`, `wire.gen.js`, `bootstrap.js`). NativePatch, Fact,
  Scalar and Said derive Frame; replay is in `realize/native/replay.av`; the snapshot is Snapshot1.
- Witnesses: round trip against the source; eval == native program tests; a per-(op, slot) mutant sweep; record and
  replay producing identical frames.
- Last runner run (46097189470, on 8a39c4a7 over cb4fce09): std-ui 1177/1177 tests, 90 programs, 4 refusals;
  ui-board 78 claims; ui-host-test bootstrap 135/135, dev 18/18, pinned corpus 30/30, seeds 16487 and 17002 checks,
  all holding.
- READY was posted for 8a39c4a7. Measured bytes and times are in the doc's "Built" section.

## Half-done
Nothing is uncommitted. The work is complete; only the rebase over ios-reused-row remains.

## Next
When ios-reused-row lands on program:
```
git fetch gh program
git rebase --onto gh/program cb4fce09 avra-lane-ui-frame-format
```
In `packages/std-ui/src/realize/native/patch.av`, keep ios-reused-row's side: the `use realize.diff.hearing.{Bound}`
import, the `heard_under` helper with the `heard` field in `drawn`/`kept`, and the removed early return in `kept`.
Keep this branch's side too: `@derive(Frame)` on `NativePatch` with `@code(1..7)`, and `patch_line`.
Then, in your own container (GitHub runners belong to the gates):
```
./avra test packages/std-ui
build/avra check packages/std-ui --baseline tools/idioms.baseline
make ui-board
make ui-host-test
sh tools/gate_changed.sh --no-keepers
```
Push, and post READY to the compiler lead with the pushed sha and the pass counts. There are no trains; each branch
gates alone on program.

## Open questions
- No `Cost:` trailer is expected: no compiler source moved, and the only cli files touched are tests. If the gate holds
  the branch for one, add it as an EMPTY commit (`git commit --allow-empty -m "cost: …" -m "Cost: …"`); never amend.
- Keepers with `gate_changed.sh` exceeded a 90-minute bound on a runner. They are left to the gate.
- Reported to the compiler lead: name-keyed resolution picked forms' private `Signup` in `model_form_test`. The test
  record was renamed `Enrolment`; the underlying resolution issue is the compiler's.

## Runs in flight
None.

## Base
The gated tip sits on program cb4fce09. The handoff branch sits on program c8506bb5.

## Note on the shallow clone
`git fetch --depth=50 gh program` left this repository shallow, so `git merge-base` answers nothing. Name the base
(cb4fce09) explicitly when rebasing.
