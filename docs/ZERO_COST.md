# Zero cost — the registry

The law (CLAUDE.md, "PERFORMANT BY DEFAULT"): idiomatic code IS the fast code. A writer never
hand-tunes a representation; the compiler chooses it, and the cost of what was written is visible
and gated. This file is the registry the law is held to: one row per technique, each with the
DETECTOR that finds its candidates. A technique without a detector is a wish, not a row.

## Detectors — how candidates are found

Five instruments, each reading what the compiler or the runtime already knows (P10). None is a
human reading code.

| detector | reads | finds | where |
|---|---|---|---|
| **census sites** | the runtime's exact per-site counters (boxes, retains, releases, clones, opens of an empty literal, string compares, list writes) over the fixed workloads | the hottest sites, each CLASSIFIED to the technique that would remove its cost (below) | `avra census --candidates` |
| **missed-optimization remarks** | the compiler at the moment a technique declines to fire | WHY a site paid, as a TYPED reason per technique (`Declined`: `DeferDecline`, `ProbeDecline`, `SettleDecline`, `ConsumeDecline`, `DynDecline`, `PackDecline`, and the memory pass's own `MoveDecline` and `BorrowDecline`, each filed at the instruction it met and placed at the node that emitted it), its words rendered by one voice fn | `avra explain --cost @fn`, grouped by reason and counted; `cost_remarks` is a query, so the remarks are facts in the DB. A build never notes them: zero cost unless asked |
| **shape rules** | the source, as `rule` declarations `avra check` finds | the patterns that cost by construction | `avra check`, ratcheted like idioms |
| **rework census** | the query engine's own record of every question it works out, and the reads each made | a question worked out twice in one run (`queries_recomputed`, held at 0), and the one question whose reads outweigh the rest (`query_reads_most`, its query on the `heaviest:` line) | `check --counts`: the counts line, its `recomputed:` line by query; a census row of every cold workload |
| **exact-count gate** | the census totals per cold workload, and the answers a warm run works out again after each fixed edit, over one pinned snapshot, against `tools/cost.baseline` | regressions: any counter that rose past tolerance, cold or warm | a gate slice (`make cost`); lowering a counter needs `make cost-accept` |

**The classifier** is what makes candidates automatic. A census site's SHAPE names its technique:

| site shape (from the census) | technique |
|---|---|
| a box freed in the fn that made it | stack records (escape analysis) |
| a free at rc 1 followed by an alloc of the same size | reuse in place |
| a retain whose release is the binding's last use | move at last use |
| an owned twin read (`avra_slot_get_owned`, `avra_array_get_owned`) and its release, in a fn whose borrow is read across a call handed nothing that can run code (`avra explain --cost`: `BorrowDecline.CalleeMayWrite`) | borrows across quiet calls |
| `avra_streq`/name compare callers | interned names |
| an open of the binary's empty literal (`[]`, `{}`) by a first write | fresh empties |
| a box of flat scalar fields pushed into a list | strided list |
| a slot box over a crossed box (`F?`) | nullable flat record |
| a list made and only walked once | deforestation |
| an indirect call whose target set is one fn | devirtualization |
| a `dyn` box laid with N code pointers | static method tables |
| a number's text minted in an Avra fn (`box text by avra_int_text`) | content keys |
| a list copied to append to (`box list by avra_array_concat…`, `box list by avra_array_opened…`) | appended in place |

`avra census --candidates` prints the top sites per technique with their counts and the source
line, so a ranked work list is one command. Run per batch on the gate's workloads, its output
diffed against the last run is how a NEW candidate appears without anyone looking.

`make cost` runs every compiler workload with the site tables on (`cold-with-store-fill` measures the store, not the compiler, and takes none), resolves each site to its symbol and
writes `build/cost/candidates.txt` (`avra census --candidates [--root <tree>] <report>…`, the top
ten per technique). A `(technique, fn)` that `tools/cost.candidates` lacks is NAMED, never failed;
`make cost-accept` rewrites that record. Deforestation and devirtualization have no census hook
yet, and borrows across quiet calls and moves at last use are found by the memory pass's own remarks (`avra explain --cost`), so
the classifier reads the other ten shapes.

## How work is assessed

- **Every PR**: the exact-count gate holds; a new shape-rule finding fails like an idiom.
- **Every new feature**: its design post names its cost (boxes, calls, copies per use) and which
  registry rows it relies on or adds. A feature that makes idiomatic code slower needs a row that
  removes the cost, or it is not ready.
- **Maintenance**: a finding from any detector is a row or a ticket at discovery, never a comment.
- **New techniques** join this table with their detector in the same change.

## Techniques

| technique | status | removes |
|---|---|---|
| packed lists of scalars | landed (batch 48) | a mark byte a cell, boxes per element |
| strided lists of flat records | in progress (alloc) | a box per element |
| nullable flat record as presence + words | designed (alloc (2), after the aggregate rewrite) | 2 boxes per `F?` |
| static method tables | done (lowering-quality, to land) | N code-pointer pushes per `dyn` box: one table per type and trait, laid once as data; a box is its value and its table |
| aggregates as leaf scalars, unfilled parts zeroed | in progress (parallel-main) | SelectionDAG fallbacks, undef words |
| release rows | landed (batch 48) | release call sites |
| interned names | proposed | string compares in lookups |
| interpolation in one buffer: a string's runs and holes appended to the thread's scratch between `avra_text_begin` and `avra_text_end`, builds nesting, the text minted once | landed (str_lit's `text_lowered`) | a box per number's spelling, the pieces' list and the join — one box per interpolation instead (`box text by avra_text_end` in the census) |
| content keys: a table keyed by a value folds it to a `ContentHash` over both lanes and probes a `HashKeyedTable` (or interns it), never a text built per lookup | landed for the cancel survey (`BodyAt.print`); the general form waits on maps keyed by any hashable value, and `compiler.text_keyed_probe` (lane/replay-defects/text-keyed-rule) turns on with it | a text, and a box per number in it, on every probe — `BodyAt.key()` minted 2.32 M of them on a cold build-cli |
| appended in place: `xs.concat([…])` of plain values pushes onto `xs` opened (`avra_array_opened`, itself where `xs` is held alone), never a list made of the literal; and `m.set(k, (m.get(k) ?? []).concat([…]))` under a key that is a name TAKES the slot's list for the write at the probe's word (`avra_map_value_taken_at`), so a list only the map holds grows in place | landed for the language's own `concat` and `Map` (`RowUse.Appends`, `grown_in_place`), and for a table a program declares that impls `@std.prelude.slots`'s `Slotted`: `t.put(k, (t.get(k) ?? []).concat([…]))` asks `slot` once, TAKES the value with `slot_taken` and writes it back with `slot_written` (`slotted_grown`); a key that is neither a literal nor a path (`readers_beside`'s `place_key(r)`) is read twice and still copies | a literal's box and a copy of the list on every append — on a cold `check` of the cli, 136.64 M boxes became 134.22 M and the peak 4753 MB became 4437 MB |
| shared sides: a concat with exactly one side empty answers the other side's own box, one reference more, and its reusing twin passes its consumed side through; the rows say their answer may be either seat (`aliases: [true, true]`, a column per seat that every trace in the memory pass reads through `rt_aliased_seats`) | landed (`avra_array_concat`, `_reusing`); its sites are the census classifier's `appended-in-place` candidates (`box list by avra_array_concat…`) | a copy of the non-empty side — 1.95 M of 18.12 M concat calls had exactly one side empty on a cold `check` of the cli (the rest: 15.36 M both empty, already free; 0.81 M neither) |
| reuse in place (Perceus/FBIP) | proposed | free + alloc pairs |
| fresh empties: a first write into `[]` makes its buffer, never a clone of the static | proposed | the open of the empty literal (`empty_opens`) |
| a comprehension sized by its source: one head over a list, a map, octets or a count makes its list with room for every turn (`features/lists/comp_lowers.av`'s `sole_head`); with a filter as well its room sits beside the box (`avra_array_reserved`) and `avra_array_fit` gives back what a list under half full never took | in progress (avra-8sb5.191) | the empty literal's open and every grow of a comprehension's list (`empty_opens`, `empty_grown`, `list_buffers` at its site); a sparse filter holds its kept count, not its source's |
| move at last use (borrow inference) | partial (params' consumes; a value read on a path that leaves the fn dies there — `Lives.leaves_after`, lowering-quality, to land). Detector: `avra explain --cost`, `MoveDecline.SiblingArms` — a retain of a value whose last reads stand in sibling arms of one region, the shape a move in every arm would remove | retain/release pairs |
| borrows across quiet calls: a borrowed read stands across a call whose callee writes no cell (`writes_no_cell`, read once of its own instructions) and is handed nothing that can run code | done (lowering-quality, to land) | a retain and release per borrowed cell read across an out-of-line scalar fn (`HashKeyedTable.position_at` with its slot arithmetic as a fn: 3 owned reads and 2 release runs a search); the callee's bit rides `BodySeen`, so a callee that comes to write a cell remakes its callers |
| an or-run of variants as one switch: a `match` whose arms are `or`-runs of an enum's variants lowers to one tag read and a `SwitchStart` over the variants, never a chain of nested `if`s each reading the tag again | proposed (avra-8sb5.256, found 11-29). `avra ir` of `match k { .A or .C or .E -> true, .B or .D or .F -> false }` over a six-variant enum shows three nested `if`s, each `r = r0.0` again, so a kind among N costs up to N tag reads. Detector: the census's list reads at a match's own site; `avra ir` of the fn | the compiler's `sugared` (`compiler/sugars.av`), 70 `Expr` kinds in two runs, asked of every expression a parse makes: 92 M instructions and 3.85 M list reads over 355,141 calls in a cold `check packages/std-http`, about 260 instructions a call |
| devirtualization | proposed | indirect calls with one target |
| deforestation | partial (walk chains) | intermediate lists |
| scalar replacement / stack records | proposed | boxes that never escape |
| arenas per query | proposed | per-temporary frees |
| set/switch lowering of `x in [literals]` | proposed | linear scans over constants |
| column layout for List<Record> read by field | proposed | strided reads of one field |
