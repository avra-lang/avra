# Handoff — parity-types lane

## Goal
Pay the `.194` pinned-red pins (owner `lane-parity-types .194` in `tools/gate/std-avrac.names`), and do the
tooling items the lead assigned: shard the refusal witness across memory slots, and make the `needs`
slices read their verdicts from `refusal`'s builds.

## Base
program `9ddae04c` at handoff. These were READY / queued, each pre-flighted:

| branch | tip | state |
|---|---|---|
| `lane/parity-types-impls` | `6db9659d` | the chain: 32 commits, `.194` pins incl. impls (trait members typed under an abstract `Self`), tasks wording. In the solo queue. Sits on `32e40a10`. |
| `lane/parity-types-pins-5` | `7ac2461b` | `.194` tasks (`Cancelled` arm, channel capacity `Seating.Bound`) + article helper `a_type` ("an `int`"). Queued. On `9ddae04c`. |
| `lane/parity-types-needs-from-refusal` | `45b883c9` | `build --needs-to`, the refusal witness writes the needs verdict, the needs witness judges packages only. READY sent. On `9ddae04c`. |

The chain and pins-5 both extend the same 18 or-runs in `compiler/item_refused.av`. Whichever lands second takes a union; a local trial built clean.

## Half-done: witness sharding (WIP commit in this handoff)
- Branch `lane/parity-types-witness-shards`, now `handoff/20261129-1807/parity-types` (one WIP commit).
- File: `tools/witness_program_refusal.sh`. Workers each claim the next case with `mkdir "$tmp/$name.claimed"`. Each writes `$tmp/$name.judgement`. Output is printed afterwards in case order. Each build runs with `AVRA_MAX_COMPILES=0`, because the compiler's own 3-compile gate printed "waiting for a compile slot" into the compared words.
- Worker count: `${WITNESS_JOBS:-$("$root/wisp" slots "${WITNESS_SLOT_MB:-2500}" | tail -1)}`. **`wisp slots` doesn't exist yet**, so leave the change uncommitted-in-spirit until it does.
- Proven: `WITNESS_JOBS=4` gives byte-identical output to `WITNESS_JOBS=1` over all 1204 cases, at 486 s against 1107 s, peaking at 7.0 GB.
- Lead's ruling (no new scripts): the one source is `@std/process.memory_slots()` from no-python `c0bb2b92` (on `gate/lane-no-python-c0bb2b92`, not landed at handoff).
- Next, once `c0bb2b92` lands: add the wisp verb `wisp slots <MB-per-job>`. It prints a bare count on its last line: `memory_slots() * 256 / MB`, never below 1 (the pool slot is 256 MB). That's the shape wrong-answers codes against. Switch `tools/watch.sh` to call it too. Then rerun `sh tools/witness_program_refusal.sh build/avra` without `WITNESS_JOBS`, compare with a `WITNESS_JOBS=1` run, commit and send READY.
- This branch and `needs-from-refusal` both edit `witness_program_refusal.sh`; take both.

## Still open in `.194`
- **fns placement (2):** spread_named, variadic.
- **subset (2), expr_spine (2), cli `check_reuse` (1).**
- The lead expects std-config's one-std-root (`3f2e5305`, train70) to free about 20 pins. Re-run the 62 when it lands: run each pin's test file on its own. A full std-avrac suite peaks above 13.5 GB, so each file alone keeps the run inside memory.

## Open questions
- needs-from-refusal: gen1 ≠ gen2 by 40 bytes from the gate-builder, while gen2 == gen3. The cause is unexplained (no codegen change).
- The two new cost candidates (`.254`) are filed by the lead.

## Runs in flight
None. No lane runs on GitHub; everything ran in-container.

## Next exact command
`git fetch origin program && git merge-base --is-ancestor c0bb2b92 origin/program && echo landed`. Then add `wisp slots` as above.
