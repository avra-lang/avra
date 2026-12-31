# `layer_entry`: half the graph, and 86% of it says "not here"

**Ask: approve step 1 (names bound locally are not looked up), then step 2 (one question a file and name, over each layer's set of names).**

Counted on the compiler's own graph, patch 22, by `~/.avra/par-lane/lay`. "est." marks arithmetic on those counts; nothing here is built.

## What it is now

A file sees 5 layers of its own and 1–2 of the prelude. Each definition looks each name it reads up in every layer, nearest first, one question a layer and head.

| | Links | Questions |
|---|---|---|
| whole graph | 3,255,055 | 316,593 |
| reads of `layer_entry` | 1,597,706 | 107,029 |
| of them answered "nothing" | 1,367,367 (86%) | 89,186 |
| of them for a name no layer declares | 752,513 (47%) | |

Who reads it, and what each needs:

| Reader | Questions | Links | Names (reader + name) | Names no layer declares |
|---|---|---|---|---|
| `piece` | 6,700 | 702,267 | 110,691 | 50,481 |
| `typed_file` | 4,699 | 461,655 | 81,787 | 37,190 |
| `resolution` | 6,801 | 433,062 | 76,974 | 33,136 |

- All three need one thing of a name: the nearest layer that says it, and what that says.
- A name costs 6 links on average, where 1 would do.
- `names_read` gives every reference, locals too: `s`, `out`, `p` are looked up in every layer, as are `head_in` and `unwritten` for them. The scoping already says which definition a reference reads (`SyntaxResolved.definition`, -1 for none), and `names_read` drops it.

## Options

An added fn here is one in `std-avra/src`, the largest directory: 3,504 heads asked of its layer, 1,268 of them absent.

| | Links to names' places | Questions | An added fn puts in doubt |
|---|---|---|---|
| today | 1,597,706 | 107,029 | 6,979 `layer_entry` (directory and beyond), then readers of that name alone |
| **0.** locals not looked up | at least 845,193 (est.) | fewer | as today |
| **1.** one question a file and name: the layers that hold it | 650,000 (est.) | +18,711 | as today, then that name's question in each file reading it |
| **2.** a layer's absences by one set of names | 374,000 (est.) | -88,273 | **9,422 of 18,268 readers: refused** |
| **3.** 1 over 2 | 650,000 (est.) | -69,562 | that directory's file-and-name questions (at most 18,711 in all), each stopping there; then readers of that name alone |
| **0 and 3** | between 380,000 and 650,000 (est.) | fewer still | as 3 |

- **Est. for 1 and 3:** 269,589 (reader + name) + 230,339 (entries that are there, read as today) + 8 layers × 18,711 (file + name).
- **Memory:** a link is 12 octets. 3 saves about 11 MB of the graph's 40, and 69,562 questions with their keys; 0 saves at most 9 MB alone. They overlap.
- **The answer of 1 is places, not entries:** copying entries would keep each layer's content once a file.
- **A signature edited, under 3:** no set of names moves, so nothing absent is asked again. In `std-avra/src` that is 2,311 entries instead of 6,979 (est.).
- **Not a large gain in edit time by itself:** telling all 107,029 moved took 115 ms, and one edit moves far fewer. The gain is the graph's size, what is taken up at each build, and re-asking absences.

## What it must not get wrong

1. A local and a package's fn of one name in one definition: the free read must still be looked up. One free reference keeps the name.
2. A name read before its local is bound, in a template's hole, or in a block seen whole: the scoping decides, no second rule.
3. A name added to a nearer layer than the one that held it (an import over a directory's): its places move, so its readers do.
4. A name taken away from one of two layers, and from both.
5. An entry present yet "nothing": the set holds a head only where its entry is not the empty one. Both must come from one fn.

Each is a case, shown failing first. Then worlds, two compilers the same, and one over an empty store.

## Who does each

From what I know of them; I have not read their sources for this page.

- **1, names asked singly, absence kept as a dependency:** Swift's fine-grained dependencies record a top-level name looked up, found or not. Zinc keeps the names each class uses and redoes it only where one of them changed. redo's `redo-ifcreate` is the same for files.
- **2, one set of names:** Roslyn asks a merged set of declared names before it walks declarations. It is a fast test there, not a dependency, so it does not pay our cost.
- **3, a wide answer behind a narrow question whose unchanged answer stops the wave:** Salsa and rustc's red-green both rest on it.
- **0:** every resolver looks in local scopes first.

## Prior

`sh .lead/prior.sh` on `layer names`, `names by layer`, `negative dependency`, `absence`, `shadow`, `name index`:

- PRIOR_ART row 8: the old compiler made thousands of name reads one read of a digest, its longest list 15,807 → 3,420. Never landed. It is option 2, and has its fault.
- `a-compiler1` (DB:1235): "an EMPTY bucket that was read is a read". 3 keeps that law.
- `d-archive2` row 2: cases for an added fn (a name that shadows the prelude's, one that collides with an import). They become specs here.
- WARM's `reached.md`: `reached` reads neither `layer_entry` nor `head_in`.

## Order

1. **0**, one line of `names_read` and its cases. Count the graph again: it says how many of the 752,513 were locals, and what of `unwritten` (107,484 links) and `head_in` (182,313) goes with them.
2. **3**, only if what is left is still worth it by that count.
