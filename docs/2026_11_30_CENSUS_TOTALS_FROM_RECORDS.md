# The census's totals from per-site records: a design note

## Why

A census `check packages/cli` costs ~2.2× a plain one (no std answers, 4 cores, two interleaved
runs; ~1.6× before the quiet mark). Callgrind on `check packages/std-text`: 54.0 G instructions
against 21.6 G. The extra is not calls or table probes any more. Every counted op (retain,
release, read, push) carries ~20–30 instructions in place, inlined into every Avra fn: counter
read-modify-writes plus the per-box quiet test. `Lexing.step` goes from 122 M to 624 M instructions.
At ~10^10 ops per check, that is the 2×.

## The shape

ONE COUNT PER SITE, NEVER PER OP. Every emitted site already bumps its own record
(`AvraCensusRow`, avra_box.h): each runtime row it calls, each `Ins.Retain`, each `Ins.Release`.
A total becomes a sum over records, folded at exit by the row each record names:

- `list reads`: `avra_array_get`, `_get_owned`, `avra_slot_get`, `_get_owned`
- `list writes`: `avra_array_push`, `_push_owned`, `_push_moved`
- `retains`: `retain`; `releases`: `release`

The inlined leaves then count nothing. A census build inlines the SHIPPING leaves, so Avra code
runs as plain code does plus one add per site.

C ROWS KEEP THEIR OWN COUNTERS, so each total keeps its meaning. An op a C row makes (a concat's
pushes, `get_owned`'s retain, a release cascade) is counted in C, where it is counted today, out of
line, under the per-box quiet test. Every total is `records + C`. WHICH TOTAL A SITE FEEDS IS ITS
ROW'S, written into the record when it is emitted: a row's census column (`RtSig.counts`, a
`CensusTotal` or none) becomes the record's `kind`, and the runtime sums by that identity. Nothing
matches a row's name, and there is no second list of rows.

## What moves, said once

- A record counts a CALL; the leaf counted an EFFECTIVE op. `retain`/`release` of a null, a
  non-box or an immortal box were never counted and now are. `get_owned`'s retain of a managed
  element is C's, as before.
- Quiet: a record reads the quiet DEPTH, not the box. An emitted op on a box made under the mark,
  run after the mark closes, now counts. The quiet law (exp 5: counters byte-identical with and
  without the instruments) then holds only if an instrument's boxes die inside its own mark. exp 5
  is the witness; a red there names the instrument that leaks a box past its mark.
- Every count row moves once. One cost re-accept, its cause this note.

## Expected

Leaves inlined plain under the census runtime measured 1.42× on 230e1542 (vs 1.61× counting).
The rest is per-box: quiet born/died, the counted free path, MEM_STATS accounting. So (1) alone is
~1.4×. ≤1.2× also needs (c), quiet boxes in their own slab range, which makes born/died free and
the test a range compare, and a cheaper MEM_STATS path. Both come after (1), measured.

## Landings

1. Runtime: the row census column, the fold at exit, the C-side counters split from the leaves'.
   The census build links the shipping leaves. Cost re-accept with the cause.
2. Then (c), if the measured gap after 1 still wants it.
