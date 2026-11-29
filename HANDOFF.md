# wisp lane handoff, 2026-11-29 18:07

Lane: wisp (the internal CLI `./wisp`, packages/wisp). Takes direction from the lead. READYs go to the lead only, naming the branch plus its sha copied from `git ls-remote`. Program head when this was written: 9ddae04c.

## Branches (origin)
| Branch | Tip | State |
|---|---|---|
| wisp/closure | 70addd8ad5 | READY, queued by the lead (`avra explain --closure` S1–S4). Proof: run 46242998557 green, 17/17 |
| wisp/traps | 048b2e5416 | needs one green tp.sh proof, then READY (see Next) |
| wisp/layers → clock-holds → shards → rules-1-group | 40ae31af80 / d07879d05d / e193a05535 / f4ad26a92a | rules stack, last READY on 777ae6b2. Re-gate or rebase when the lead asks |
| wisp/text-keepers | 6bfe286d8c | doc only: the text-scanning keepers sweep (NO_PYTHON doc) |

## Done this session
- closure: `--since` fixed. A path absent both now and at the ref is unchanged; present on one side means changed; outside a git tree the answer is unknown (`since_unknown`). Records are read through their accessors; each store is read under its writer's print.
- traps rebased onto 32e40a10. Program's ecaf25e4d5 had added key paths to tools/traps.py, so they are ported to trap_marks.av: a `KeyPath`/`Hand` enum, the walk keyed by (fn, path), 5 key-path cases. 18/18; breaking `.Plain` on purpose turns 2 red.
- runtime/avra_rt.h's AVRA_RT_TRAPPING block was missing the 15 `avra_map_g_*` rows (run 46242944500 red on rt-header and trap-marks). The runner's generator (run 46244580472, regen.sh) answers a header IDENTICAL to 048b2e5416's, so the committed header is the generator's.

## Next (exact)
1. `cd ../avra-wisp-traps && sh tools/work run --for 50 sh tp.sh`. All 4 steps should be rc=0: rt-header, trap-marks, test wisp, check std-avrac.
2. If green: `git rebase origin/program`, push wisp/traps, then send the lead READY with the new sha and the run id.
3. Parallel branch (owner order: every wisp verb that loops over files, packages, suites or keepers runs across every core, bounded by memory slots, output in deterministic order). Build it on `@std/process.memory_slots()` + `pooled(cs)` from no-python 30e984a8 once that lands. Its own branch off origin/program, applied to closure and trap_marks first.
4. Queue: .209 (wisp --key over wisp's whole closure via explain --closure); inputs.av SPAWNERS replaced by a closure answer; S5 `Reach.Spawn` after query-door (no rung); the text-keepers sweep; rules slices 2–5.

## Runs in flight
None. tp5 (46244443775) was cancelled by the lead's order; regen (46244580472) completed.

## Open questions
None pending with the lead.

## Rules this lane works under
No delete words in commands (use `find -delete`); no stash; no hard resets; never push main or program; no compiler rebuilds and no package-scale runs on the Mac (runners only); no new Python; flags, not env vars; no hand lists; identity, never words; no rungs; every proof script records a per-step rc and fails if any step failed; never cancel a running proof, except one whose answer is already known (the lead's ruling).
Proof scripts: tp.sh and regen.sh (here), wb.sh (../avra-wisp-closure). Subagent a47d20533e6cc2ffa did closure.
