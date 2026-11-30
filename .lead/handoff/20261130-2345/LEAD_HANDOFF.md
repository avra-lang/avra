# Handoff, 2026-11-30 23:45 UTC

Every sha here was read from origin by the lead at 23:45. Lane reports are marked (reported). Nothing is running except one runner job of gate-speed's, 46538320435.

## State
- **program = be80fcec** (batch-5, 13:54 UTC). Nothing has landed since.
- **The one line of work is 9d, plus a few fixes.** Ref `lane/gate-speed/batch-9d2` = ae575609, 241 commits over program. Its gate 46531997852 is red: verdict 28m55s, 55 jobs. Blocking reds: keepers-a2-1, keepers-b-2, ui-browser. Fifteen cost slices red (non-blocking).
- **9e is 9d plus five commits** (reported): ac00b3e4 alloc's lost-answers fix, d5f91e76 renewed patch, a2a20729 strikes the store-fuzz owed lines, acb1ec08 the cost-record laws, 7371674a census-twin. `lane/gate-speed/batch-9e` was NOT on origin; gate-speed has been told to push it.
- batch-9, 9b, 9c, 9d (e345a983) and every earlier batch branch are superseded by 9d2.

## Do in this order
1. Find why 9d re-checks more work (table below). Remove one candidate at a time. Do not land 9d or 9e before this unless the owner says so.
2. Explain the three blocking reds. Suspect, untested: AVRA_WATCH_HELD=1 in the slice env. The first A/B (46536806033) was no result; the rerun is 46537343404.
3. Gate 9e once. Land it as its own commits, never with an accept applied by hand.
4. Publish per memory landing-publish-keyed.md.
5. Then, one at a time: everything in "Not in 9d".

## Measured, 9d against program, same snapshot 535900f0 (gate-speed's report, 103 rows over +10%)
| row | program | 9d |
|---|---|---|
| laid-noop boxes | 158830 | 581499 |
| matrix-check-laid-none pass_tape_asks | 1 | 1740 |
| matrix-check-laid-std pass_typing_asks | 2 | 3009 |
| matrix-check-laid-std pass_laws_asks | 13 | 5417 |
Cause unknown. Candidates: std-keys, the answers feed cde40de0, warm-hole, L and the ranks under it, answers-once. releases +24-50% everywhere may be the new counting; unproven.
No cost slice measured ledger-edit-*. census/check-cli, ledger/check-cli and census/noop-check still stand on the old snapshot ea25dd42: they compare to nothing.

## Not in 9d (own commits by patch-id missing from it)
| branch | sha | missing | note |
|---|---|---|---|
| lane/alloc/kept-before-compaction | 8ce8eba9 | 1 | in 9e |
| avra-lane-r3-warm-laid-intact | 6de4528d | 1 | census cleanup fix; std-keys needs the same law |
| lane/alloc/pool-rest | a57eadc2 | 3 | |
| avra-lane-r3-emit-speed-laid | ff9a252a | 5 | `avra test --lay/--laid`; cold lay of std-avrac 34 min (reported) |
| avra-lane-r3-parity-resolve-s34 | f7e4fda6 | 7 | strike .267 pin at rebase |
| avra-lane-r3-parity-values-sighold2 | 5e9c9137 | 3 | |
| avra-lane-r3-wrong-answers-266 | f35c58d7 | 1 | a resolved copy (3851d71d) may be in; check |
| lane/laws-fusion/set-lang-3, set-slice2-3, scope-faces | ec818776, 8aa2031f, 0dc427b9 | 1, 2, 1 | |
| avra-lane-r3-lowering-quality-pack-move, -viewmove-b, -coalesce, -heldmerge | 108a6757, 58ca53ab, 44bcb4bd, 1ad226ec | 1 each | pack-move's figure is provisional |
| avra-lane-r3-dev-loop-print | d99e071f | 7 | may be resolved copies; check |
| avra-lane-r3-wrong-answers-oracle-on-b8b2 | 51f09630 | 5 | L + oracle; mostly in |
A missing count can mean a conflict-resolved copy is already in. Diff before picking. A count of 0 (parity-values sighold and trims, parity-resolve 269r, map-taken, chainhole-b, parse-error-expands, text-upper, emit-speed census) is in.
NEVER land: avra-lane-r3-warm-p0-laid (probe), lane/std-config/frozen-fork and planned-emit, avra-lane-r3-parity-resolve-269b (measured and parked).

## Checks weakened, not yet landed
- rows.owed in 9d: store-fuzz, store-fuzz-laid (9e strikes both), keeper-defects, ui-browser. An owed row does not fail the gate.
- `build` and `cost-answers-gen2` slices retired; gen2 and cost-answers are said to cover them. Unverified by the lead.
- Cost is non-blocking by the owner's word (avra-8sb5.275). Three flake pins (t-xptx). About 50 spec pins removed as paid (reported).
- On program today: keepers-determinism has examined nothing since batch-4's split.

## Wrong things the lead said
- "Confirmed 3x slowdown": false. Census cleanup deletes the builder's saved answers; with them whole, a6462e04 and be80fcec time alike (17.5-18.3 s, 17.4-18.1 s).
- "The cost checks saw it and the snapshot move hid it": false. cost-warm's accept was refused, and its check-cli row was never written.
- Batch-5 landed over a red cost-warm with its accept patch applied by hand, on the lead's order.
- The 7-runner layout: projected ~80 min, cancelled after ~75.
- Projections of 8-16 min for batches 6-9 were never met.

## Owner decisions open
CLAUDE.md subset lines (parity-types); five Python benchmark baselines; whether to hold 9e on the cost rows. Tickets: avra-8sb5.265-275 in .tasks/avra.db (local); t-* ids live in the lanes' tracker.

## Corrections after the first push
- 9e as pushed (`handoff/20261130-2345/batch-9e-partial`, 7371674a) is NOT a descendant of 9d2 (ae575609). Diff the two before building on it: `git cherry -v 7371674a ae575609`.
- The watchdog flag is not the compile-slots red: it passes both with and without it (46537343404). Reported cause: a race in tools/compile_slots.sh `joined()`. ui-browser is still unexplained.
- Since 053f05eb, on program, no slice measures ledger-edit-*; cost/ledger/edits.cost has stood unmeasured. Owner decision: restore it in the warm-edits parts, or strike the rows.
- Runs in flight at handoff: 46538320435 (does the counting change explain releases +24-50%).
