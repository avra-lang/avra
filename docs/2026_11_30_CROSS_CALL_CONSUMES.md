# Consumption across calls — a per-fn summary, and a pack that moves (t-uir6)

Design, not built. The memory pass removes a retain/release pair when it can prove a value dies where
something else keeps it. R3 (docs/2026_09_23_REUSE_IN_PLACE.md §34) proved that for one body at a
time: a param seat is CONSUMED when the body keeps its bare value on every path. This page extends
the proof across calls, and adds the one representation change without which most of the win cannot
land: a pack that takes over a part dying there.

## §0 The cost, measured

Census, `make census CMD="check packages/cli"` over program a6462e04, move pairs (a retain whose
very next count is a release of the same box) that no single-body cut removes:

| pair | count | shape |
|---|---|---|
| `HashKeyedTable.added` → `QueryEngine.lent_settled` | 205,518 | `put(k, SettledAnswer.Learned(e))`: the fresh record goes `put` → `slot_written` → `added`, whose `held_values.push(value)` retains it in C (`avra_array_push_owned`); the caller releases its own count after `put` returns |
| `HashKeyedTable.added` → `QueryEngine.learned` | 74,575 | the same chain from a second caller |
| `Lexing.push` → `Lexing.step` | 182,489 | `self.push(plain)` keeps the token; `step` releases `plain` after reading `plain.span.hi` |
| `Lexing.routed` → `Lexing.scanned` | 75,797 | `routed(s)` answers `s` on some paths and a fresh step on others; the caller releases `s` |
| `DiskStore.unpublished_answer` → `rc_release2` | 120,554 | `saved_bytes_in_memory(held)` keeps `held` in `SavedSource.InMemory(octets)`; the caller releases `held` |

About 660K pairs, each a retain and a release: ~1.3M counts of a cold check's ~38M retains plus
~63M releases. The single-body cuts in flight (rc cut 1, cellmove, viewmove, heldmerge) remove the
larger families first, so this share grows as they land.

## §1 Why R3 stops at the body

R3's evidence "lives wholly in its own body" (consumes.av's header): declarations settle independently,
no fixpoint, a recursive callee needs no special case. A bare seat handed to ANOTHER fn is therefore
never evidence, even when that fn consumes the seat: `put(k, v)` hands `v` to `slot_written`, which
hands it to `added`, which keeps it. Each link is a different body, so no link is proved and every
caller retains. The same holds for a value kept by a runtime row the language owns:
`self.held_values.push(value)` is a row (`avra_array_push_owned` on the cell's list) whose `keeps`
column says it keeps seat 2, yet R3 counts only a fresh list or struct literal as keeping. And all
three links are METHODS: `unconsumable` (compiler/item_lowered.av) declines every seat of a body with a
receiver or a dotted name (`ConsumeDecline.Method`), since a dispatch may stand between a method and
its caller. §34's `under_trait_impl` and `taken_as_value` are gone from the tree; that one decline is
today's whole rule for methods, and a fn taken as a value is called through a wrapper that owes the
retains a consuming body asks (`keyed_objects`: "whether it consumes each seat moves the retains the
wrapper owes").

## §2 Decisions

**D1. A consumed seat is a SUMMARY, one query per callee unit.** `consumed_summary(unit) ->
List<bool>`, seat by seat, derived from the unit's own body plus the summaries of the callees it hands
the seat to. It is a fact of the callee's SIGNATURE side, the way `declared_marks` is: a caller asks it
by the symbol it calls, never by reading the callee's instructions. It never enters TYPE identity —
§34's architecture finding stands: `consumed` in `seat_mark` made `fn_fits` ask a whole-program fact
while typing the very site that would decide it, and refused ~90 of the compiler's own sites. The
summary is read at LOWERING, where R3 already reads `consumed_seat`.

**D2. The evidence grows by two positions, nothing else changes.** A bare seat is KEPT where it is,
in addition to R3's four positions (a `with` subject, a reusing row's subject — rc cut 1's narrowing —
a fresh list or struct literal's value, an explicit `return`):

- an argument at seat `j` of a direct call to a unit whose summary marks `j` consumed;
- an argument a runtime row the language owns KEEPS, read off the row's own `keeps` column
  (`rt_keeps`) through `own_row_of` — the registry's own word, never a verb name in the pass.

"Kept on EVERY path" is unchanged, and so is every exclusion `unconsumable` makes but the method
one, which D4 replaces: a host fn, a `once` fn or a case, and a `mut`, `const`, `state`, isolated,
spread or rest seat; scalar seats are never eligible, and the tail counts only through an explicit
`return`.

**D3. A cycle answers BORROWED.** The call graph's strongly connected components are the one place a
summary could depend on itself. The query kernel already detects the cycle (`Memo.ask` reports
`cycle`); a summary asked inside its own cycle answers all-false — the conservative reading, every seat
borrowed — and the summaries around the cycle settle from that. This is the LEAST fixpoint, and it is
sound with no argument about termination: a borrowed seat costs a count, never a free. (The greatest
fixpoint would be tighter for `f(x, n) = if n == 0 { keep(x) } else { f(x, n - 1) }` and is not worth
the proof it would owe; a ticket at discovery if a census ever names such a site.)

**D4. Methods become eligible; a static call reads its unit, a `dyn` call goes through a wrapper.**
`ConsumeDecline.Method` is replaced by the two ways a method is reached, each with one convention:

- a STATIC call names the monomorphic unit (`Slotted.put$for$…HashKeyedTable`, `HashKeyedTable.added`).
  Each unit is its own symbol with its own `Body.marks`, so its summary is per instance: `put` for
  `HashKeyedTable` consumes `v` exactly when that impl's `slot_written` does, and a default body
  instantiated for an impl is that impl's unit like any other;
- a `dyn` call goes through the type's method table, built from declaration facts, and treats every
  seat as BORROWED. Each table entry for a unit that consumes a seat is the wrapper a fn value is
  already called through, which owes the retain the consuming seat asks before it calls the unit. So
  one convention holds per call site, the static callers keep the whole win, and a `dyn` caller pays
  exactly today's count.

The alternative is a trait-wide summary — the seat-wise AND over every impl and every instance of
the default body, read by `dyn` call sites — so a `dyn` caller could hand over too where every impl
consumes. It needs the table and every static caller to agree on an AND no single unit computes, and
it lowers each impl that consumes alone to the trait's weakest. The wrapper is the mechanism that
already stands, so D4 takes it; the AND is a ticket if a census names a hot `dyn` site.

A fn VALUE (`.CallPtr` of a closure or a named fn taken as a value) keeps today's wrapper and reads
nothing new.

**D5. Prerequisite — a pack moves a part that dies there.** Consuming a seat helps only if the
callee can then keep the value without a count of its own. Today a `Pack` always retains its counted
destination (memory.av: "retain: a flat record's pack"), and a tagged enum's pack is identity — the
destination IS the part's box — so a consumed `octets` packed into `SavedSource.InMemory(octets)` is
retained by the pack and released at the seat's scope end: the caller's release moves into the callee
and nothing is saved. The memory pass already notes the shape as a candidate ("a flat record's pack of
a part dying there"). The rule: where a pack's counted part dies at the pack (`Lives.dies_at`) and the
innermost scope owns it (`owned_top`), the pack takes the part's reference — no retain, the part
disowned — exactly the `.Store` move that "A STORE MOVES what dies there" already makes. A part read
after the pack, or one the scope does not own, keeps today's retain.

**D6. L2 learns each move in the same change.** viewmove's red (gate run 46479959750) was a correct
move the soundness checker could not see: 359 "fresh box still alive" findings with no leak behind
them. Every new transfer this page adds is written into soundness.av beside the memory pass rule that
makes it: a `Pack` that moves a dying part spends the part (D5); a `.Call` handing an argument to a
consumed seat already spends it (§34's caller side). Each gets a hand-built witness in
compiler/soundness/tests that fails without the checker change.

**D7. A summary that moves remakes its callers.** A caller's lowering reads its callees' summaries,
so the query that lowers it depends on theirs; an edit that flips a callee's seat from consumed to
borrowed changes that summary's fingerprint and remakes exactly the callers that read it, the way
`BodySeen.writes_no_cell` already remakes callers when a callee comes to write a cell. The summary
rides `BodySeen` beside `consumed`, and the stub a held callee leaves (`unit_body … weak`) carries it.

## §3 Slices, in landing order

Each slice is its own branch, gated alone, a fixed point, a census line and its own `Cost:` cause.

1. **S1 — the moving pack (D5 + D6).** memory.av's `.Pack` arm; soundness.av's pack transfer; a
   memory witness (`memory/tests/pack_moved`: a part dying at the pack moves, a part read after it
   keeps its retain, eval == native) and two checker cases. Measured alone first: the census says
   how many packs of a dying part a cold check makes, before any consumption reaches them.
2. **S2 — row keeps (D2's second position).** consumes.av reads `rt_keeps` through `own_row_of` for
   an argument; no cross-body question yet. Witness: a seat pushed onto a Cell's list is consumed.
3. **S3 — the summary query (D1, D2's first position, D3, D7).** consumes.av asks callee summaries;
   a cycle answers borrowed. Witnesses: a two-link chain (`put` → `added`) consumed end to end; a
   mutual recursion borrowed; a callee edited from consuming to borrowing remakes its caller (a
   warm-edit witness, warm == cold).
4. **S4 — methods (D4).** `ConsumeDecline.Method` retired; a method table entry for a consuming unit
   is its wrapper. Witnesses: a trait with one consuming and one borrowing impl called through `dyn`
   and statically, every count balanced under `AVRA_RC_GUARD` and `AVRA_SOUND_CHECK`, eval ==
   native. S3's chain (`put` → `slot_written` → `added`) is all methods, so its pairs fall here,
   not at S3; S3 is measured on free fns (`unpublished_answer` through `saved_bytes_in_memory`).

## §4 Red team, before any slice lands

Each line is a program that must stay balanced, written as a witness before the rule it attacks:

- a consumed seat handed on by one path and read after the call on another (kept on EVERY path
  fails, so it stays borrowed);
- a callee whose summary consumes `j` called with the SAME register at seats `j` and `k`
  (`f(x, x)`: one reference moves, the other is retained — `dies_here`'s one-read rule);
- an argument that is a VIEW into a box the callee may empty (borrowed_params' `lent`): never handed
  over, whatever the summary says;
- a `dyn` call to a trait whose impls disagree (D4's wrapper path), and the same trait called
  statically per impl;
- a pack of a part that a sibling arm reads after the region (D5 must not move it);
- a generic fn whose instances differ in what they consume (per-unit summaries, D4);
- `AVRA_SOUND_CHECK=1 check packages/cli` at zero, from an empty store and cache, at every slice.

## §5 Deadline

D3's least fixpoint is sound only while a cycle's answer cannot be read before the cycle settles.
The query kernel answers a cycle at the point it is detected, so a summary asked from inside its own
SCC is all-false and stays so for that compile. If the kernel ever starts re-asking a cycle to a
fixpoint, a summary could flip from borrowed to consumed after a caller already lowered against
borrowed — a caller that retains handing to a callee that also releases: a double free. The
condition is named here so its expiry reads as one.
