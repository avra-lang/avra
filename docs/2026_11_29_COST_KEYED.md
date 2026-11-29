# Cost keyed by what it measures (#43)

`cost_moved` (tools/gate.sh) runs every cost slice when a branch touches any
compiler path, any part of `cost/`, the cost tools, `tools/gate.sh` or
`packages/wisp`. Two of those inputs decide what a workload COUNTS; the rest
decide only how the counts are JUDGED. This splits the two. A cost slice
measures only when what it measures moved; otherwise it judges the counts the
last landing measured.

## What a count is a function of

Every workload runs the CENSUS COMPILER over the pinned snapshot named by
`cost/SNAPSHOT`, never over the branch's own tree (tools/cost.sh). So a
workload's counts are a function of these, and nothing else ("every count a
function of code"):

- The census compiler's source: `tools/compiler_paths.sh --key`, which leaves
  every `tests/` out because no build reads one. `tools/census_compiler.sh`
  builds it.
- The snapshot: `cost/SNAPSHOT`.
- The measuring tools: `tools/cost.sh`, `tools/std_answers.sh`,
  `tools/memcap.sh`.
- The edit table, which lives in wisp (`wisp cost edits`, WARM_EDITS in
  packages/wisp/src/commands/cost.av). The key takes `packages/wisp` whole,
  never just that table: a narrower path would be a second spelling of where
  the edits live.
- `tools/gate.sh`, which spells each cost slice's command and environment.

The rest of today's trigger is the JUDGE:

- `cost/` records other than SNAPSHOT;
- `tools/cost.candidates`;
- `tests/` directories under compiler paths.

None of these can move a count. They can only change what a count is held to.

## Per workload

The key is per workload because the measuring parts differ by family: the
matrix runs this tree's generation 2 uncounted, while `cost-laid` reads the
std answers. A family's key is the digest of the shared inputs above plus its
own `COST_PART` and parameters (`COST_EDITS`), as gate.sh's `splits` deals
them.

Narrowing the compiler half by the source each workload exercises is not
sound. The store is partitioned by the compiler's print, and a narrower key
would trust counts that different code worked out (GATE_SPEED.md, "Why the
answers' key cannot be narrower"). So every family carries the whole
compiler key.

## The run

- Each cost slice computes its key. When the key equals the one the last
  landing's gate measured under, the slice says
  `cost: <family> measured at <landing sha8> under this key — judged, not run`.
  It unpacks that landing's `build/cost/*.out` and runs the judge (`wisp cost`)
  over them against this branch's records.
- So a `Cost:` cause, a record edit or a candidate line is still judged on
  every branch. Nothing is deleted from the count; a reuse is said.
- The verdict's accept path is unchanged: it commits accepted rows onto the
  gated sha as `accept/<gate branch>`.
- The landing publishes each family's `.out` files and key with the
  `gate-builder` release, beside `cost-answers.tar.gz`. A gate reads only that
  release, never another gate's run.
- A miss (no published key, a different key, an unreadable pack) measures
  exactly as today.

## Payoff, measured

Over program's last 300 first-parent commits (to 2026-11-27):

| Commits that ran every cost slice | Of them, with the measuring key unmoved |
|---|---|
| 204 | 44 (22%) |

That count keeps both `packages/wisp` and `tools/gate.sh` in the key. Most of
the 44 touch only `tests/` or the records. A gate is one branch of several
commits, so per gate the share is lower; it is measured on the first gates
after the change lands.

A second payoff falls out: the queue's own test for compiler-moving
(`moves()`, cost_moved's paths) reads the same split. A tests-only branch
then stops holding the one compiler-moving slot.

## Order

- The change is `tools/gate.sh` and gate.yml, so it gates as a compiler-moving
  item, after the current queue's head lands.
- Before landing, two witnesses:
  - a branch that edits only a record judges without measuring, and that
    record's bad row fails;
  - a branch that edits a std-avrac `tests/` file runs no cost slice.
