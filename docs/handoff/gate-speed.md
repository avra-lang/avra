# gate-speed handoff

State at handoff. No gate is in flight from this lane and nothing is landed.

## Branches

- `lane/gate-speed/batch-9e`: 9d's tree (cde40de0) plus
  - alloc's kept-before-compaction 8ce8eba9, as ac00b3e4 (strikes t-8kav);
  - warm's regress4 23ff2d3b, as d5f91e76 (strikes t-0385);
  - store-fuzz's two owed lines struck (a2a20729);
  - the cost laws (acb1ec08): an accept refuses a row more than 10% over its baseline unless the cause
    names it as `<key>`; a record file names its `# snapshot:` and a judge refuses a file over another
    snapshot than the pin. wisp tests 111/111 on a runner, fmt clean;
  - census-twin admitted as a slice name (7371674a), which 9d's gen2 job refused.
  It carries no cause commit yet. HELD: 9d's laid rows (below) wait on warm's reading.
- `lane/gate-speed/batch-9d2`: 9d as gated (ae575609, run 46531997852, ended red).
- `lane/gate-speed/cost-rerecord`: program be80fcec, untouched. The planned re-record (COST_PART=warm
  accept of check-cli, noop-check and ledger-check-cli over 535900f0) was NOT started, by order.

## 9d's reds (run 46531997852)

- keeper-compile-slots (keepers-a2-1): `[: -ge: unexpected operator`, the slot counter read empty while
  written. An A/B (run 46537343404) showed compile_slots holds 12 contracts with AVRA_WATCH_HELD=1 and
  without, so the flag is not the cause; a race in compile_slots.sh `joined()`, alloc's.
- ui-browser and keeper-ui-browser: "`avra dev` never said where it serves" within 60 s. Unexplained;
  the lone-runner A/B could not run `avra dev` (no wasm runtime archive there).
- store-fuzz and store-fuzz-laid OWED (struck in 9e); keeper-defects did not hang.

## 9d's cost rows over +10%

batch9d-cost-over10.txt: 103 rows, each with old, new, and the snapshot each side stands on. Three record
files stand on ea25dd42 (census/check-cli, ledger/check-cli, census/noop-check) since batch-5's accept
left cost-warm unrecorded; their rows compare across snapshots. The rows that need explaining are
laid-noop and matrix-check-laid-none/-std (laid std answers redoing work), asked of warm.
batch5-accept-jumps.txt: the 182 rows batch-5's accept moved by over 10%. It is a row list, not a
regression finding.

ledger-edit-* has run in no slice since 053f05eb removed the ledger slices; cost/ledger/edits.cost was
last written by 2c94787f. The owner decides whether the warm-edits parts carry the ledgers or the rows go.

## The counting A/B (run 46538320435)

`make census CMD="check packages/std-program"` on the 9e tree, with 98e52ed7's runtime half as is and
reverted:

- Counting as in 9d (98e52ed7 in): `rc: 6344156 retains, 29387428 releases, 9966222 reclaims`,
  `alloc: 11032888 boxes, 620066 list buffers`, `rc: 231666961 list reads, 35238423 list writes`
  (census over the tree's own std-program, not the cost snapshot's, so not comparable to a ledger row).
- Counting reverted: NOT MEASURED. The leg failed `fatal: bad revision '98e52ed7f'` / `REVERT-FAILED`:
  a lane run's checkout is the worktree as one commit, without history, so `git show 98e52ed7f` has
  nothing to read. A rerun must carry the reverse patch as a file in the tree, or revert it locally
  first. The second number is still owed.
