# Cost inventory — the new compiler's closure (12-09, tip 7f68152d28d)

Scope: packages/avra3, std-avra, std-syntax, std-engine, std-native, std-ir, std-meta, std-relation, std-program,
std-process (79k non-test lines). Every number here is a source scan of this tip. MEASURED SECONDS ARE OWED: phase 2
(a traced self-build: `AVRA_ENGINE_TRACE=1` "Q worked <query> <micros> <octets> <own>" summed per family, plus
`AVRA_MEM_STATS=1` by site) has not run yet. It waits for the lead to clear the machine. Until it runs, rows rank by
complexity and by how close they sit to the per-definition hot path (MEANING 168: ~39 ms piecing, ~27 ms resolving per
definition).

Class A: the compiler can make the shape free, so the fix is a transform and a ZERO_COST row. Class B: only the author
can fix it, so the fix is a rule.

## Shapes found

| # | shape | sites | complexity | class | transform (research basis) |
|---|---|---|---|---|---|
| S1 | a list grown by assigning its own `concat` back (`xs = xs.concat(…)`), inside a loop, fold or per-node walk | 26 | O(n²) element copies | **A** | in-place append when the left side is the place's only holder: Perceus reuse, Lean 4 destructive updates, FBIP. `xs = xs.concat(ys)` → `extend` when rc==1 at the assignment. ZERO_COST already lists "appended in place" (census: `box list by avra_array_concat…`). This rule extends it to field places (`self.x = self.x.concat`) |
| S2 | a map bucket rebuilt to append (`m.set(k, (m.get(k) ?? []).concat(v))`) | 10 | O(n²) per hot key, plus 2 probes | **A** | the same one-probe RMW the map already has for `m.set(k, f(m.get(k)))` (CLAUDE.md, map law), plus in-place append on a unique bucket |
| S3 | distinct by position (`[x for i, x in xs if xs.index_of(x) == i]`, `!xs.take(i).contains(x)`) | 11 + 9 | O(n²) | **A** | recognise the idiom and lower it through a hash set in one pass (the comprehension's own seen-set). Needs `==`-derived hashing, which keys already have |
| S4 | membership test against a loop-invariant list inside a walk (`[… for e in xs if !ys.contains(e)]`, `filter(!named.contains(it))`, `queue.contains(n)` per item) | ~30 of the 85 scan hits | O(n·m) | **A** | loop-invariant set-ification: hoist `ys` into a hash set when it is invariant and the walk is longer than a threshold (classic LICM plus a representation change; cf. SETL's automatic data-structure selection, Schonberg–Schwartz–Sharir) |
| S5 | `seen.contains(id)` then `seen.push(id)` on a growing list (worklist dedup) | layout.av:110, fixpoint.av:236, others | O(n²) | **B**, A later | author: a `Map`/set worklist. A compiler transform needs S4 plus knowing the list grows. This is a rule today |
| S6 | `self.<field> = self.<field>.concat([w])` in the typer's per-expression path (typing.av:1278/1286/1301/1313/1756) | 5 | O(n²) over a body's expressions | **A** (S1) | as S1. The field is a Cell-held identity's, so rc==1 holds |
| S7 | an engine-side rework: one derived value worked out in two fns | 13 real of 134 fired (lane NN's census) | per call | **A** | once-per-build memo: make each derivation a question (the engine already dedups questions) |
| S8 | a process fork per item | 0 found. Every fork goes through `avra_cores_fork` pools (engine/par.av, worked_ahead.av, llvm.av:347). `avra_proc_spawn` is per tool, not per item | — | — | none owed |
| S9 | Cell read-modify-write copy (`mut t = c.get()` … `c.set(t)`) | 2 (std-engine rows.av:375, std-program bounded_cache.av:111) | O(size) per call | **A** | the existing `cell_get_copy` rule covers it. The transform is in-place when rc==1 (Perceus) |
| S10 | text accumulated by fold-concat (`runs.fold("".bytes(), (all, run) -> all.concat(run))`, frontier.av:1708) | 1 | O(n²) bytes | **A** | fold-to-builder: a fold whose accumulator is only concatenated becomes one sized buffer (deforestation, Wadler) |
| S11 | doctrine (std-avrac, the OLD compiler's rule engine, not the closure): `compiler.seen_accumulator` told authors to write `xs.index_of(x) < j`, which is S3 | 1 rule | made O(n) code O(n²) | — | RETIRED in patch 01 (rule, rules_table row, 5 baseline lines, 2 licenses, DOGFOODING entry) |


### Sites (full paths; every package is in avra3's closure: avra3 → @std/avra, ir, native, program, engine, process; @std/avra → syntax, relation. None is std-avrac.)

S1 `xs = xs.concat(…)` (26):
- packages/std-avra/src/package.av:2448
- packages/std-syntax/src/layout.av:111
- packages/std-syntax/src/layout.av:116
- packages/std-syntax/src/failures.av:53
- packages/std-syntax/src/failures.av:167
- packages/std-syntax/src/items.av:80
- packages/std-syntax/src/items.av:81
- packages/std-syntax/src/typing.av:1278
- packages/std-syntax/src/typing.av:1286
- packages/std-syntax/src/typing.av:1301
- packages/std-syntax/src/typing.av:1313
- packages/std-syntax/src/typing.av:1756
- packages/std-native/src/memory.av:1095
- packages/std-native/src/memory.av:1389
- packages/std-ir/src/ins.av:438
- packages/std-ir/src/ins.av:440
- packages/std-relation/src/db.av:826
- packages/std-relation/src/engine/fixpoint.av:235
- packages/std-relation/src/engine/fixpoint.av:236
- packages/std-relation/src/engine/fixpoint.av:254
- packages/std-program/src/query_engine.av:1113
- packages/std-program/src/source_facts.av:187
- packages/std-program/src/tape_schema.av:188
- packages/std-program/src/tape_schema.av:209
- packages/std-program/src/frontier.av:1251
- packages/std-program/src/store_check.av:53

S2 bucket rebuild (10):
- packages/std-avra/src/package.av:1726
- packages/std-avra/src/types.av:190
- packages/std-avra/src/types.av:193
- packages/std-avra/src/items.av:908
- packages/std-engine/src/frontier.av:204
- packages/std-engine/src/frontier.av:206
- packages/std-native/src/llvm.av:148
- packages/std-native/src/llvm.av:150
- packages/std-native/src/llvm.av:154
- packages/std-program/src/query_engine.av:2082

S3 distinct by position (20):
- packages/std-avra/src/package.av:817
- packages/std-avra/src/package.av:1844
- packages/std-avra/src/package.av:2336
- packages/std-avra/src/generated.av:356
- packages/std-avra/src/generated.av:628
- packages/std-syntax/src/shape.av:264
- packages/std-syntax/src/shape.av:266
- packages/std-syntax/src/lexicon.av:101
- packages/std-syntax/src/notated.av:221
- packages/std-avra/src/items.av:723
- packages/std-syntax/src/failures.av:53
- packages/std-avra/src/declarations.av:63
- packages/std-avra/src/declarations.av:180
- packages/std-avra/src/lowers.av:474
- packages/std-avra/src/lowers.av:483
- packages/std-avra/src/lowers.av:1604
- packages/std-avra/src/names.av:93
- packages/std-native/src/memory.av:915
- packages/std-native/src/memory.av:1477
- packages/std-syntax/src/scoping.av:90

S4 membership scan inside a walk (all 85 scan hits; ~1/3 are O(n·m) over non-trivial lists):
- packages/std-avra/src/package.av:331
- packages/std-avra/src/package.av:437
- packages/std-avra/src/package.av:440
- packages/std-avra/src/package.av:504
- packages/std-avra/src/package.av:816
- packages/std-avra/src/package.av:817
- packages/std-avra/src/package.av:1719
- packages/std-avra/src/package.av:1743
- packages/std-avra/src/package.av:1844
- packages/std-avra/src/package.av:1913
- packages/std-avra/src/package.av:2156
- packages/std-avra/src/package.av:2336
- packages/std-avra/src/types.av:917
- packages/std-avra/src/types.av:1445
- packages/std-avra/src/items.av:723
- packages/std-syntax/src/typing.av:229
- packages/std-syntax/src/typing.av:758
- packages/std-syntax/src/typing.av:1498
- packages/std-syntax/src/typing.av:1704
- packages/std-syntax/src/typing.av:2018
- packages/std-syntax/src/typing.av:2258
- packages/std-engine/src/frontier.av:410
- packages/std-avra/src/generated.av:337
- packages/std-avra/src/generated.av:356
- packages/std-avra/src/generated.av:432
- packages/std-avra/src/generated.av:628
- packages/std-ir/src/ins.av:485
- packages/std-ir/src/ins.av:1367
- packages/std-avra/src/lowers.av:474
- packages/std-avra/src/lowers.av:483
- packages/std-avra/src/lowers.av:686
- packages/std-avra/src/lowers.av:1604
- packages/std-avra/src/lowers.av:1664
- packages/std-avra/src/lowers.av:4690
- packages/std-avra/src/lowers.av:7550
- packages/std-avra/src/names.av:93
- packages/std-syntax/src/layout.av:88
- packages/std-syntax/src/conflicts.av:87
- packages/std-relation/src/relation.av:265
- packages/std-relation/src/relation.av:317
- packages/std-relation/src/relation.av:784
- packages/std-relation/src/relation.av:2088
- packages/std-engine/src/rows.av:150
- packages/std-native/src/memory.av:1477
- packages/std-native/src/memory.av:2070
- packages/std-relation/src/rows.av:67
- packages/std-syntax/src/shape.av:264
- packages/std-syntax/src/shape.av:266
- packages/std-syntax/src/lexicon.av:101
- packages/std-syntax/src/lexicon.av:425
- packages/std-syntax/src/notated.av:221
- packages/std-meta/src/meta.av:1195
- packages/std-program/src/tape_derive.av:122
- packages/std-program/src/query_times.av:148
- packages/std-program/src/frontier.av:930
- packages/std-avra/src/declarations.av:63
- packages/std-avra/src/declarations.av:180
- packages/std-syntax/src/scoping.av:38
- packages/std-syntax/src/scoping.av:52
- packages/std-syntax/src/scoping.av:55
- packages/std-syntax/src/scoping.av:69
- packages/std-syntax/src/scoping.av:79
- packages/std-syntax/src/scoping.av:90
- packages/std-syntax/src/scoping.av:244
- packages/std-syntax/src/scoping.av:325
- packages/std-syntax/src/failures.av:34
- packages/std-syntax/src/failures.av:51
- packages/std-syntax/src/failures.av:53
- packages/std-syntax/src/failures.av:125
- packages/std-syntax/src/failures.av:148
- packages/std-syntax/src/failures.av:197
- packages/std-syntax/src/parts.av:9
- packages/std-syntax/src/views.av:125
- packages/std-syntax/src/views.av:232
- packages/std-syntax/src/views.av:267
- packages/std-syntax/src/automaton.av:224
- packages/std-syntax/src/automaton.av:236
- packages/std-native/src/llvm.av:633
- packages/std-native/src/llvm.av:636
- packages/std-relation/src/engine/fixpoint.av:236
- packages/std-relation/src/engine/fixpoint.av:261
- packages/std-relation/src/engine/kernel.av:703
- packages/std-program/src/disk_store.av:1250
- packages/std-program/src/source_facts.av:125
- packages/std-program/src/store_check.av:89

S9 Cell RMW: packages/std-engine/src/rows.av:375, packages/std-program/src/bounded_cache.av:111
S10 fold-concat: packages/std-program/src/frontier.av:1708
S5 worklist: packages/std-syntax/src/layout.av:110, packages/std-relation/src/engine/fixpoint.av:236
S6 (subset of S1): packages/std-syntax/src/typing.av:1278,1286,1301,1313,1756
S4 headline: packages/std-ir/src/ins.av:485, packages/std-syntax/src/typing.av:229

## Rules (class B, and class A until its transform lands)

Patches: `.lead/patches-20261209/cost/00-cli-owned.patch` (the tip's cli break), `01-cost-rules.patch`. The rules live in packages/std-avrac/src/compiler/idioms.av because the OLD compiler's `avra check` runs rules; the sites they find are in the new closure:
- `compiler.concat_regrown`: `${xs} = ${xs}.concat(${more})` (S1, S6)
- `compiler.bucket_regrown`: `${m}.set|put(${k}, (${m}.get(${j}) ?? []).concat(${v}))` (S2)
- `compiler.distinct_by_position`: `${xs}.index_of(${x}) == ${i}` (S3, first form)

RUN for real by a cli built with them (patch 00 + 01, `./avra build packages/cli`, 13 min warm), `avra check` per package: 31 concat_regrown, 8 bucket_regrown, 7 distinct_by_position (46 sites, all baselined in patch 01). True positives by reading: concat_regrown 31/31 (every site grows inside a loop or a per-node method); bucket_regrown 7/8 (store_in_memory.av:75 is a test fixture); distinct_by_position 5/7 (ins_spec.av:19,33 are tests, kept since a test is code too). packages/std-avra (checked at 4b3baa1bbc8, 234 s, 4.3 GB): 1 concat_regrown, 5 bucket_regrown, 6 distinct_by_position, all baselined. 58 sites in all. The rules also caught multi-line forms the scan missed: typing.av:732,762,1226,2021; items.av:82; fixpoint.av:231; std-program frontier.av:1233. S4/S5 have no rule: a quote pattern cannot see "inside a loop over another list".

## Proposed ZERO_COST rows (class A), ranked by expected win pending phase 2

1. **Appended in place, places too** (S1, S2, S6, S9, S10): detector = census `box list by avra_array_concat…` per site, plus `compiler.concat_regrown`/`bucket_regrown`. Transform = rc==1 at the store means concat becomes extend (Perceus/FBIP).
2. **Distinct in one pass** (S3): detector = `compiler.distinct_by_position`. Transform = idiom recognition into a hash-set comprehension.
3. **Set-ified invariant membership** (S4, S5): detector = census of `avra_array_contains`/`index_of` callers by site, and their element-compare counts. Transform = hoist into a hash set.
4. **Derivation memo** (S7): detector = NN's rework law (`queries_recomputed`). Transform = a question per derivation.
5. **Fold-to-builder** (S10): detector = census `box … by avra_bytes_concat` inside a fold. Transform = deforestation.

## Measured (phase 2) — PENDING

Owed table: question family → own seconds, joined to the S-rows above by source fn; allocations by site (MEM_STATS),
joined the same way. Run: `cd packages/avra3 && env AVRA_ENGINE_TRACE=1 AVRA_MEM_STATS=1 AVRA_MACHINE_STORE_DIR=<fresh>
AVRA_WORK_AHEAD_CORES=8 AVRA_STD=<tree>/packages LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++
AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 sh tools/watch.sh 7000 build/avra3 $PWD 2> trace`, then sum field 6
of each `Q worked` line by `query.split(":").last()` (wisp2 scaling's `own_times`).
