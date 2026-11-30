# warm lane — handoff

## Branches (each pushed; shas as `git ls-remote` reported at handoff)

| branch | sha | state |
|---|---|---|
| `avra-lane-r3-warm-std-keys` | `10309a43` | in 9d (gate run 46531997852). Std answers keyed per package. |
| `avra-lane-r3-warm-regress4` | `23ff2d3b` | regress-4 patch renewed against L; gate-speed takes it in the next candidate. |
| `avra-lane-r3-warm-laid-intact` | `6de4528d` | READY, queued with gate-speed and held with 9e. (a) census.sh lays and takes back only what it laid (`std_answers.sh --lay/--unlay`); (b) `inputs` = key + a sha256 per published file, and "unchanged" needs both. std_answers_attack (6) and (7) are its witnesses; (6) was witnessed failing with the stand test stubbed. |
| `avra-lane-r3-warm-p0-laid` | `90dc5e6e` | PROBE ONLY, not for landing: the machine layer never merges or compacts on a check's save. Never measured against anything. |
| `avra-lane-r3-warm-handoff` | this file | |

Owed on `laid-intact` (the lead's order): carry the same stand law into std-keys' per-package
`stands()`, BEFORE std-keys lands. A taken package also requires the prior pack, its kept files and its
key to read back. The verdict and vouch are rewritten on every run there.

## The one-at-a-time table (9d's matrix-check-laid-none / -laid-std)

**No rows were measured.** All four runs were stopped at the handoff while still laying std answers,
before any cold or `none` cell ran.

Set up, and where it stands on disk in the warm container (not on origin):

- Driver: `/tmp/claude-0/sp/laidnone.sh <tree> <compiler> <out>`. It mirrors cost.sh's `laid()` + `cell()` over
  snapshot 535900f0: git-archive the snapshot; copy the compiler to `src/build/avra`; run `<tree>/tools/std_answers.sh`
  over the std packages the cli reaches (cost.sh's `reached`); then the cold cell and the `none` cell. Each cell runs
  `taskset -c 1 build/avra check --counts --passes --passes-rows packages/cli` with HOME, AVRA_CACHE_DIR, AVRA_MACHINE_STORE=1,
  AVRA_WORK_AHEAD_OFF=1, AVRA_PROGRAM_NET=0 and AVRA_STORE_KEPT_HERE=1 as cost.sh sets them. It prints the `vouch:` and
  `decoded:` lines, and asks/rechecks for tape, typing, laws, summary, resolve and lower.
- Compilers, all gen-1 from ONE builder (the warm lane's build/avra):
  - program `be80fcec`
  - 9d `ae575609`
  - 9d minus warm-hole: 5dfb1ac9 + f89b5488 reverted by hand. The `asked?` line is dropped and the entry is `input: false` in
    `vouched_reads_settled`. The patch is below.
- Script variant: 9d minus std-keys = 6e674b32 reversed on `tools/std_answers.sh` only, with 9d's compiler.

| variant | removed | none: tape asks | laid-std: typing / laws asks | vouch count |
|---|---|---|---|---|
| program be80fcec | — | not measured | not measured | not measured |
| 9d ae575609 | — | not measured | not measured | not measured |
| 9d − warm-hole | 5dfb1ac9, f89b5488 | not measured | not measured | not measured |
| 9d − std-keys | 6e674b32 | not measured | not measured | not measured |

Untested: every row above, and these candidates:
- L (51cc2586 and its series; it also removes frontier-ranks 0ee9db17)
- answers-once (3eeefa29 in std_answers.sh; fe47e3da is gate-side)
- alloc's kept-before-compaction (`lane/alloc/kept-before-compaction`, applied)
- gate-speed's feed cde40de0. It is gate-only, so a local reproduction leaves it out by construction. If 9d shows no
  jump locally, the next step is to lay gate-speed's `gate-costrun-r1` cost-answers artifact instead of making answers.

9d − warm-hole patch (on ae575609):

```diff
--- a/packages/std-program/src/query_engine.av
+++ b/packages/std-program/src/query_engine.av
@@ -1069,7 +1069,6 @@ impl QueryEngine {
         while !pending.is_empty() {
             let read = pending.pop()
             if self.settled_held(read.question) != null { continue }
-            let asked? = self.store.question_known_as(read.question) else { continue }
             let record? = self
                 .store
                 .records_of(read.question)
@@ -1078,7 +1077,7 @@ impl QueryEngine {
                 question: read.question,
                 answer: read.seen,
                 reads: record.read_question_words(),
-                input: self.input_named(asked.query_name),
+                input: false,
                 root: false,
                 read_parts: record.read_parts(),
             }
```

## Measured, outside the table

- Cold `check packages/cli`, 4 cores, be80fcec source plus std-keys, std answers freshly laid for that binary and
  confirmed taken: user 65 s / wall 37 s, store-open 7.0 s, store-save 1.8 s. With no answers: user 118 s / wall 44 s.
  There is no before for these; lowering-quality's interleaved a6462e04 vs be80fcec (17.5–18.3 s vs 17.4–18.1 s with
  intact answers) is the regression verdict: none.
- The laid pack rewrite (not measured for cost): after one cold check over answers laid INTO the machine store, the
  laid 56 MB pack was gone, replaced by gen-15 key shares, 4 × ~43 MB. `merge_begun` (worked_ahead.av) counts and merges
  BOTH layers' packs. That happens once per machine store, which on a gate is ONCE PER SLICE, since every slice has its
  own store. Owed: the seconds and CPU of one such merge.
- Determinism keeper on std-keys: forked-2 and forked-4 differ by `read-list generated_parts 2251` vs `2250`, identical
  on base 53187a81. The lead ruled: ticket only, no pin.
