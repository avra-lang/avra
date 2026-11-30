# alloc lane — handoff

Every branch below is on origin. The shas are the branch heads at handoff.

## READY (sent to gate-speed)

- `lane/alloc/kept-before-compaction` 8ce8eba95, off program a6462e04. Queued for 9e. It moves
  compiler source (std-program). The fix: `LayeredStore.saved`/`saved_alone` now write the
  shared store's kept file BEFORE the save. A save that compacts keeps only what that store's
  frontiers and kept files name, so the questions it had just shared were dropped. The
  package frontier then stood on answers with no question or record ("it stands on an answer
  no record of its question holds"). This is store-fuzz-1's red: laid std answers plus a
  single-process build (a 1-core share slice). Witness: the case in
  `packages/std-program/src/tests/layered_store_test.av` that grows a shared store until a
  save compacts. Without the fix it re-works 10 questions; with it, 0. Warm reviewed it.
  Expect store-fuzz-1 green. store-fuzz-1-laid stays red on warm's stale regress-4 patch,
  which is separate.
- `lane/alloc/pool-rest` a57eadc28. Queued for the next candidate after 9d. Its top commit
  splits `AVRA_COMPILE_SLOT`'s two meanings: a grant (`held:<cores>`) no longer suppresses the
  machine-wide compile slot. A process inside a grant takes a slot itself, and its children
  are told `held:<cores>/<slot>`. tools/compile_slots.sh holds 14 rows; the grant row fails
  without the fix. Store-fuzz was shown not to be pool-rest's (runs 46520652392,
  46521884619).

## Half done

- Identity piece 2: `lane/alloc/identity-readers-3` 0d44b309c is not yet rebased onto
  `lane/alloc/identity-marks-4` cfad942c3. Next: `git rebase --onto
  origin/lane/alloc/identity-marks-4 <old base> lane/alloc/identity-readers-3`, then make
  try and READY.
- (1) The driver's own cold growth: about 2.9–3.0 GB before any child, when a program test
  suite runs cold. Not started; the case-buckets work (landed via emit-speed's stack) took
  the warm runs to about 130–160 MB.
- `lane/alloc/test-objects-b9` 747031c2d: a rebase of shared-test-objects onto batch-9.
  It's unneeded, since batch-9b carries it via emit-speed's stack. Drop it.
- `lane/alloc/wip-kept-on-9c` be93e83d4: the same fix as kept-before-compaction, on 9c's
  tree. It's the repro base only; don't land it.

## The store-fuzz repro (for the next reader)

On tree 119898b0, with compiler pack f46fff6c (artifact `gate-pack` of run 46521137039) and any
std answers in build/answers:

    AVRA_MEM_POOL_MB=0 AVRA_WORK_AHEAD_OFF=1 ./wisp store_fuzz --compiler build/avra \
      --fixture packages --replay 'seed=1 ops=seat:211589'

It fails before the fix and holds after. The trigger needs both: no laid answers holds, and
AVRA_WORK_AHEAD_CORES=2 holds.

## Next command

    sh tools/work status   # then rebase identity-readers-3 onto identity-marks-4 (above)
