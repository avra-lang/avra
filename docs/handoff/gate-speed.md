# Handoff — gate-speed lane (2026-11-29 18:07)

## Goal
I run the gate queue through the queue manager. My jobs:
- Diagnose red gates and send their words to the owning lanes through the lead.
- Fix the gate tools and the wisp judge, landing those directly with witnesses.
- Make the gate faster within the owner's limits: never more than today's 84 jobs, and the critical path within its targets.
- Finish the dev cut and the Sprite removal (#41).

## Base
- program at c8506bb56 ("wisp cost: the accept and the judge read one question of a ledger row"). All of my landed work is on it.
- The local branch avra-lane-r2-gate-speed (cc6f2222b) is an ancestor of program. It has no unlanded commits and its tree is clean.

## Queue manager (leave running)
- Background task **bxrs3i8jq**: `sh /tmp/claude-0/-home-user-avra/005a1a63-df12-554f-9c45-afdbbbc34928/scratchpad/qman.sh`. Its log is `/tmp/claude-0/-home-user-avra/005a1a63-df12-554f-9c45-afdbbbc34928/scratchpad/../tasks/bxrs3i8jq.output`.
- Its files are in `/tmp/claude-0/-home-user-avra/005a1a63-df12-554f-9c45-afdbbbc34928/scratchpad`:
  - queue.txt: the ordered queue. Line format: `<hold|now> <push|rerun> <branch|run-id> <name>`.
  - queue.done: names already released.
  - queue.cm: gate branches of compiler-moving items in flight.
- Rules:
  - A compiler-moving item (`moves()` = cost_moved's paths) releases only when queue.cm has nothing live.
  - "Live" means the run is in progress, or it is green and its head's subject is not yet in program's last 150 subjects. A red run counts as dropped.
  - Each item is rebased onto program at release.
  - Holds: after-va, after-au, after-ct, after-osu, after-lc. after-osu clears when the subject "a directory is held by the names it lists, less the store" lands on program; after-lc is cleared.
- **Lesson:** edit queue.cm by removing only the named entry, never by emptying the file. Emptying it released dev-cut beside cache-writes-4 at 17:52; I cancelled that run (46292026405).

## In flight
- **cache-writes-4**: gate/lane-cache-writes-4-306d76b5, run **46291368255** (in progress, started 17:45). Lane branch lane/alloc/cache-writes, tip db19004a0. It is compiler-moving.

## Next releases, in order (compiler-moving go one at a time)
1. **dev-cut**: lane/gate-speed/dev-cut-6, tip f33baf11a. It was removed from queue.done and will re-release once cache-writes-4 lands or is dropped.
   - **Caveat:** if program hasn't moved, its rebased sha is unchanged. The gate branch gate/lane-dev-cut-f33baf11 still exists because the proxy refused the delete with a 403, so the push is a no-op and no run starts.
   - In that case run `gh run rerun 46292026405`.
2. **dead-typing**: lane/parity-resolve-2/dead-typing-d4, tip 7a6a8b6b5 on d4bb51b13, with its Cost: commit. It deletes about 15.3k lines of the old typer. Slice 2 (lowering) follows when the lead sends it as READY.
3. **print-flake-2** (lane/spec-harness/print-flake f2c9e92ba) and **handle-leaks-2** (lane/replay-defects/handle-leaks 8c9b4ace5): **held** behind after-osu.
   - Reason: the cost record mixes drift-high laid-noop with good-host check-cli-laid, so about 3 of 4 hosts would hold the train.
   - They wait for own-store-unstamped (lane/r2-first-paint/own-store-unstamped d4f5548b1), which went red (store-fuzz-laid, keeper-inputs) and is back with first-paint. Requeue it when first-paint sends a fixed head.
4. Then the rest of queue.txt in file order (full copy below). Lines already listed in queue.done are skipped.

## Pending tickets
- #45: re-run the six-jobs simulation once gates report `anon=` in measured lines.
- #46: deal the avrac families by parallel-cases' unit costs once parallel-cases lands. Queue parallel-cases right after cache-writes-4 when the lead sends its head.
- #41: once sprites-route-retired lands, a plain follow-up deletes the Sprite code in tools/work, the sprite-*.sh files, the remaining Makefile/doc lines, and THE_PIPELINE's `make sprite` lines. CLAUDE.md changes only on the owner's word; list its stale lines instead.
- Watch the next landing's run for a gate-builder-store artifact.
- #42: case-level keying. #43: cost keyed per workload.

## Open questions
- None blocking. Whether to release print-flake-2/handle-leaks-2 before the stamp cure was the lead's question; I answered hold.

## Exact next command
`tail -5 /tmp/claude-0/-home-user-avra/005a1a63-df12-554f-9c45-afdbbbc34928/scratchpad/../tasks/bxrs3i8jq.output; gh run view 46291368255`. When cache-writes-4 ends, check that dev-cut released and that its run started.

## Full queue.txt
```
now push lane/spec-harness/print-flake print-flake
now push lane/r2-first-paint/stamp-window stamp-window
now push lane/alloc/cache-writes cache-writes-2
now push lane/replay-wrong-answers/warm-patches warm-patches-3
now push lane/c-imports/rows-on-4776d22d c-imports-rows-3
now push lane/parity-values/mutations-ceiling mutations-ceiling
now push lane/alloc/cache-writes cache-writes-3
now push lane/r2-first-paint/own-store-unstamped own-store-unstamped
now push lane/alloc/cache-writes cache-writes-4
now push lane/gate-speed/dev-cut-6 dev-cut
now push lane/parity-resolve-2/dead-typing-d4 dead-typing
after-osu push lane/spec-harness/print-flake print-flake-2
after-osu push lane/replay-defects/handle-leaks handle-leaks-2
after-lc push lane/c-imports/rows-on-4776d22d c-imports-rows-5
now push lane/laws-fusion/std-unpinned std-unpinned
now push lane/warm/store-save store-save
now push lane/gate-speed/stack-generators-reads generators-reads
now push lane/r2-first-paint/survey-settles-2 survey-settles
now push lane/replay-wrong-answers/warm-patches warm-patches-4
now push lane/c-imports/rows-on-4776d22d c-imports-rows-4
now push lane/parity-types-needs-from-refusal needs-from-refusal-3
now push lane/no-python/json-reader no-python-3
now push lane/gate-speed/sprites-gone sprites-gone
now push lane/gate-speed/accept-uncounted accept-uncounted
now push lane/replay-wrong-answers/warm-patches warm-patches
after-au push lane/r2-first-paint/census-twice census-twice-2
now push lane/parity-values/alone-mutations alone-mutations-2
now push lane/gate-speed/accept-no-source accept-no-source
now push lane/replay-wrong-answers/cost-invariants cost-invariants-2
now push lane/std-config/pack-readers pack-readers-4
now push lane/replay-wrong-answers/warm-patches warm-patches-2
now push lane/c-imports/rows-on-4776d22d c-imports-rows-2
now push lane/parity-values/dev-sigterm dev-sigterm-3
now push lane/std-config/pack-readers pack-readers-3
after-au push lane/parity-values/dev-sigterm dev-sigterm-2
now push avra-lane-syntax-layer-waves-go-on waves-go-on
now push lane/parity-types-needs-from-refusal needs-from-refusal-2
now push lane/laws-fusion/path-identity path-identity-2
now push lane/gate-speed/sprites-route-retired sprites-route-retired
now push lane/std-config/pack-readers pack-readers-2
after-va rerun 46247144667 path-identity
after-va push lane/gate-speed/six-jobs six-jobs
after-va push lane/gate-speed/runs-per-run-2 runs-per-run
after-va push lane/std-config/memos-one-engine memos
after-va push lane/std-config/pack-readers pack-readers
after-va push avra-lane-syntax-layer-serial-head serial-head
after-va push lane/parity-values/dev-sigterm dev-sigterm
after-va push lane/laws-fusion/kind-twice kind-twice
after-va push lane/parity-types-needs-from-refusal needs-from-refusal
after-va push lane/r2-first-paint/census-twice census-twice
after-va push lane/gate-speed/keyed-reuse-2 keyed-reuse
after-va push lane/c-imports/rows c-imports-rows
now push lane/parity-values/keepers-parallel keepers-parallel
now push lane/parity-resolve-2/spec-pins-197 spec-pins-2
now push avra-lane-syntax-layer syntax-layer-2
now push lane/gate-speed/pss-guards pss-guards
now push lane/parity-values/alone-mutations alone-mutations
now push lane/warm/changed-keepers changed-keepers
now push lane/replay-defects/handle-leaks handle-leaks
now push lane/lowering-quality/handle-kind handle-kind
now push lane/alloc/identity-marks identity-marks
now push lane/laws-fusion/set-lang set-lang
now push lane/std-config/fmt-export-let fmt-export-let
now push avra-lane-syntax-layer-sugar-door sugar-door
now push avra-lane-syntax-layer-payloads payloads
now push avra-lane-syntax-layer-flags flags
now push lane/replay-defects/walk-under walk-under
now push lane/replay-defects/joined-wants joined-wants
now push lane/replay-defects/grown-key grown-key
now push lane/replay-defects/census-minted census-minted
now push lane/replay-wrong-answers/query-door query-door
now push lane/replay-wrong-answers/narrow-reads narrow-reads
now push lane/replay-wrong-answers/text-hole-pattern text-hole-pattern
now push avra-lane-ios-reused-row ios-reused-row
now push lane/replay-defects/join-note join-note
after-va push lane/replay-wrong-answers/cost-invariants cost-invariants
now push lane/laws-fusion/laws-own laws-own
now push svc/impl-trait-params impl-trait-params
now push lane/replay-defects/connect-race connect-race
now push lane/laws-fusion/whole-clock whole-clock
```
## queue.done
```
pss-guards
dev-sigterm
kind-twice
path-identity
six-jobs
runs-per-run
witness-cpu
memos
pack-readers
told-flake
serial-head
needs-from-refusal
census-twice
accept-uncounted
pack-readers-2
warm-patches
no-python
keyed-reuse
c-imports-rows
census-twice-2
pack-readers-3
dev-sigterm-2
alone-mutations
changed-keepers
cost-invariants
alone-mutations-2
pack-readers-4
no-python-2
accept-no-source
cost-invariants-2
warm-patches-2
c-imports-rows-2
sprites-gone
dev-sigterm-3
serial-head-2
needs-from-refusal-2
stamp-window
cache-writes-2
warm-patches-3
c-imports-rows-3
joined-wants
mutations-ceiling
handle-leaks
print-flake
c-imports-rows-4
cache-writes-3
own-store-unstamped
cache-writes-4
```
## queue.cm
```
gate/lane-cache-writes-4-306d76b5
```

## Later hold (after handoff)
- **set-lang** (lane/laws-fusion/set-lang 05d8d125c) is HELD, at the lead's word.
  - Defect: `set(k, v)` on a Set checks clean, then segfaults natively.
  - Fix: de18bd02, the `type.set_valued` refusal, on handoff/20261129-1807/laws-fusion.
  - How it is held: the name `set-lang` is in queue.done, so the manager skips it (I didn't edit the running script).
  - Release when the set-lang head contains de18bd02: delete the `set-lang` line from queue.done.
