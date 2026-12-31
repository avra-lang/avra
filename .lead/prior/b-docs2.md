# Prior work: list b-docs2 (49 documents, 2026-09-07 to 2026-10-04)

Read 12-11, all 49 whole. avra3's source was read and searched, never run: "LACKS" means the search named in the row found nothing in
`packages/{avra3,std-avra,std-engine,std-native,std-syntax,std-c,std-graph,std-prelude,std-meta,wisp2}`. File names are in `docs/` with the
date's year left out; `SPA` is `.lead/SPEED_PRIOR_ART.md`. Lines of avra3 are of the tree at ccef034ee4.

## First

| # | What | Where | Why today | Do |
|---|---|---|---|---|
| 1 | A walk verb still makes a list and calls a closure an element | 09_30_COLLECTIONS:161-175, 476-489, 578-604 | Measured on the old compiler: `filter.map.sum` 6.9x Rust, `map` of a dying list 9.2x. avra3's `map`/`filter` are comprehensions over `f` (std-prelude/verbs/List.av:4-5), each element by `avra_array_get`. SPA:107 and MEANING 132 hold the fusion alone | Give MEANING 132 the four others too: lambda lowered in place, list's data and length read once, the list reused where it dies, sizes known ahead. Time avra3 on C1-C4 first; `benchmarks` has the programs |
| 2 | `avra3 fmt` does again what two documents settled | 09_21_FORMATTER_DESIGN:143-189; _KICKOFF:84-97; 09_14_GRAMMAR_NAMES:470-536 | REDONE. FMT has found most of it again: printed from the grammar, item by item, read again before it is written | Take the parts it lacks: wrong spellings accepted by the grammar and mended (`@foreign`, DESIGN:127-141), and a rewrite shown safe by equal IR (DESIGN:143-156) |
| 3 | An error union types, and nothing lays it out | 09_25_ERROR_UNIONS_PHASE1:114-135 | `A or B` is typed (types_spec.av:2187-2240); layouts.av:40-49 has no layout for a union and no lowering spec has one. The trap is written down: `f()?` from `Result<_, A>` into `A or B` must box again, or the caller reads the wrong member silently. `variant_taken` (lowers.av:6150) compares a variant's number alone, and A's first and B's first are both 0 | When unions are lowered: a tag saying which member, a lift at every `?` whose two types differ, and that document's program as the first spec |
| 4 | Sort is a radix sort for ints only | 09_30_COLLECTIONS:514-522, 590-596 | `sorted` takes `List<int>` (List.av:103), `sorted_by_key` an int key (:137); so a `collect` may order by name only ("another key waits for text ordering", lowers.av:5882). Old numbers: 31x Rust random, 564x on sorted input | Write the one stable merge with an inlined comparison (text, records); it also opens `collect … by` any key |
| 5 | A remedy is words; no fix a machine can apply | 09_24_DIAGNOSTICS:68-131, 180-208 | `AvraVoice` has `help`, no edits. CHECK is writing `avra3 check` now, so the form is being set now | Decide the form once with CHECK: identity is the kind word (owner), one channel of edits, and being sure is not being proved (about 1 rewrite in 10 could be proved) |
| 6 | The list of what the language refuses, run as a test | 09_24_DOCUMENTATION:630-676 | 63 files ran in 2.3 s; 3 of 47 entries were already false. avra3 has voices_spec.av, but no list of refused programs with their words was found | Let TEST or CHECK run `std-avrac/src/compiler/tests/subset` under avra3: it tells in seconds where the two compilers differ. Match by words, one claim a file |
| 7 | A library left open to the host needs a check of its open names | 09_07_S2C_DESIGN:120-153, 162-170 | REDONE in link/04. Its one copy of state matches the old finding (a second copy settles a `once fn` twice). `-undefined dynamic_lookup` (std-c/src/library.av:91) also lets a misspelled name link and fail when called; no check was found in link/04 | Ask LINK for one case in its spec: a name neither the library nor the host defines is refused at the link |
| 8 | `state` and `isolated` are read and mean nothing | 10_04_SHARING_MODEL:47-178; 09_22_FIBERS_DESIGN:411-420 | The grammar takes both (avra.av:241, 264, 333). `let_`'s lowering has no row for `state`, so it looks bound as a plain `let`; nothing names `isolated` after parsing. Read, not run | Refuse both by name until they are built: a `state` nothing keeps is a wrong program that builds |
| 9 | WebAssembly: what the old back end had to change | 10_02_WASM32:8-64; 09_29_WASM32_SPIKE:8-17 | std-c knows the target (way_spec.av); std-native has no word of it, and 17 of 48 programs failed on settled data alone | When the target starts, take that list whole: pointer cells as two 32-bit words, no hot leaves, no merged fns, entry name, the target in the store's key |
| 10 | Strings matched by a pattern with holes | 09_07_STRINGS_LANDING:25-63, 619-647, 1226-1269 | Built in the old compiler: 90 ns against 73 by hand; a table of 300 routes 23,427 -> 346 ns. avra3's `pattern` takes plain text (avra.av:726-727), so packages using holes cannot move over | Count who uses it, then port or drop it on purpose before the old compiler goes |

## Speed: programs and the compiler's own code

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Several walks as one loop, each element through every stage | 09_30_COLLECTIONS:18-31, 469-477, 705-709 | decided by the owner 09-30 | LACKS (`fuse`, `stage`) | owed: MEANING 132, SPA:107 |
| A lambda at a verb's seat lowered in place | :476-481 | design; chain 1.01 s, comprehension 0.51, Rust 0.22 (3M ints x 100, Mac) | PART: the closure stands in the caller's frame (lowers.av:6074), still called through it unless LLVM sees through; not measured | owed, First 1 |
| Element read as a load, read once outside the loop | :483-489 | goal 1.2x Rust | PART: `avra_array_get` is a hot leaf LLVM may inline (avra_hot.c:64); `walked` (lowers.av:3704) reads each turn | owed, First 1 |
| `%` and `/` by a constant inline | :488 | part of the 4.0x | HAS std-native llvm_emit.av:369-370 | |
| Lists sized ahead | :491-494 | | HAS `roomed`, lowers.av `comp_walk`, `comp_if` | `take`, `drop` walk every element (List.av:9-10): `slice` is there |
| The list written over where it dies | :496-512 | C3 9.2x Rust (8-core Sprite) | LACKS for walks; a write to a lone list is in place | owed, First 1 |
| Map: seeded hash, safe against chosen keys | :152-159, 524-532 | built; insert 0.73x, mixed 0.99x Rust | HAS runtime `hash_seeded` (avra_runtime.c:3796), shared by both compilers | |
| `m.set(k, f(m.get(k)))` as one look | :529 | built | HAS lowers.av:210; witness map_one_probe | |
| `group_by` by joining lists | :597 | 56x Rust | HAS a better form, `grouped_by` (List.av:69); not timed | |
| A read of a map held too long copies it | 09_22_F2047_RESIDUE:186-191 | a tenth of each compile, old compiler | NOT KNOWN: no count of copies by place on avra3 | owed: WORK's recorder could list them |
| `Cell<Map>.put` in place | :120-126 | was missing | HAS `cell_put`, lowers.av:6561 | |
| A fn's frame checked page by page | 09_22_FIBERS:208-235 | built | HAS std-native llvm_wrapper.c:339 | |
| One look-up of a C name kept | 09_07_S2C_DESIGN:403-434 | 200,000 calls 1.12 -> 0.58 s | NOT NEEDED: no evaluator in avra3 | |
| Every package's C linked into the compiler | 09_07_S2C_DYLIB:85-120 | refused | NOT NEEDED | |
| Sqlite's C compiled once and kept | :31-39 | 13.6 s cold, 2 MB | HAS std-c object.av, by content | |
| Time on a shared machine measures the queue | 09_07_S2C_DESIGN:287-297 | 503 s against 12 s for equal work | HAS as a rule (instructions counted, work/01b) | REDONE |
| Cost of a program shown as a model | 09_21_COST_MODEL:5, 258-267 | never built; about 100 ms to work out again | NOT NEEDED now | |

## Store and queries

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A kept answer also rests on the list of files | 09_24_DB_REDESIGN:263-278 | found live: a new third file declaring the same name moved nothing the answer had read | HAS `listing`, a question (package.av:227) | check one spec: a new file of a module repeats a name, the kept answer must move |
| `docs` from the store | :19-24 | 8.05 s -> 0.037 s second call; check 11.27 / 0.042 | NOT YET a command | when ported, a question like the rest |
| A doc's text moves the item it stands over | 09_24_DOCUMENTATION:424-440 | built, after stale words were served | HAS: an item's print is its text, doc included (items.av:553; cut_spec.av:15) | its cost is SPA:77: a comment in a body types it again |
| Relations and queries marked, rows replaced by owner | 09_26_ADDING_A_PROJECTION:28-76, 191-249 | built in std-program | HAS as `@question`, `@input` (std-engine marks.av) and rows (rows.av) | |
| A query writes no rows | :59-72 | law | HAS PART: an answer is a value; `allocs`, `audit.av` tell a wrong one, after the fact | |
| `formatted(file)` a question; nothing changed about 30 ms | 09_21_FORMATTER_DESIGN:180-189 | design | IN FLIGHT fmt/01, per item | REDONE, and finer |
| A slow step and a stuck one told apart by CPU and lines | 09_29_LAND_TRAIN:276-288 | built then retired | LACKS in xk/run.sh by its rules in README (a time limit alone) | take it: a beat alone is no progress |
| Instruction counts of two kinds of machine do not compare | :139-161 | measured | NOT IN wisp2's text | one line for `measure`: Mac and MBP are two kinds |
| The whole landing train | :3-7 | not built, retired | NOT NEEDED | |

## Linking, C, targets

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Library opened for itself, its names hidden | 09_07_S2C_DESIGN:24-64 | built | HAS std-c library.av | |
| One copy of the runtime's state | :120-153 | law | IN FLIGHT: link/04's message says "its state one copy" | REDONE, agrees |
| Open names held to what the host gives | :162-170 | built, seen to fail first | LACKS | First 7 |
| `@std/a-b` and `@std/a/b` make one file name | :393 | refused | NOT FOUND in std-c library.av; names there carry a print, so likely harmless | |
| wasm: target, entry, data, runtime | 10_02_WASM32:8-113 | built; 48 programs three ways alike | PART: std-c alone | First 9 |
| wasm: own number printing, no instruments | :42-65 | about 10 KB of code a module | shared runtime HAS it (`AVRA_INSTRUMENTS`) | |
| Debug words are most of a plain link | 09_29_WASM32_SPIKE:204-223 | four fifths | NOT MEASURED on avra3's images | worth one look at the image's 85 MB |
| `brew install` moved LLVM and broke the compiler | :33-43 | happened | THE RISK STANDS: avra3 loads that LLVM at run (README, link/06) | set `HOMEBREW_NO_INSTALL_UPGRADE=1` on both Macs |
| A C value changed through a seat | 09_22_S2C_CELL_SEAT:7-10, 214-265 | changing the call's form refused; `Cell<T>` is the answer | HAS | |
| TLS library chosen | 09_29_HTTP_ROADMAP:235-284 | mbedTLS 4.1, 464 KB, handshake 4.0 ms against 0.5 | stays std-tls | |
| Taking C away altogether | 09_30_ALL_THE_WAY_DOWN:9-78 | plan; runtime about 5,500 lines | NOT NEEDED now | |

## Language and sugars

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Union of errors, `or` (owner's spelling) | 09_25_ERROR_UNIONS_PHASE1:18-110 | design, then built in the old compiler | PART: typed, not laid out | First 3 |
| `Result<T, _>` worked out | PHASE2:53-68, 185-247 | design | PART: typed (types_spec.av:2228), narrower fills wider | with First 3 |
| Binding by `is` in a condition | 10_01_FIRST_OF_AND_IS:3-14 | landed, `if` only, made a `match` at parse | PART: `is` tests, binds nothing (avra.av:425). fmt/06 is on hold and wider: after `&&`, `!`, `return` | REDONE in fmt/06, by narrowing; keep the old specs as cases |
| `find_map` | :3-14 | landed | HAS List.av:25 | MEANING:279 still lists it as wanted |
| Named types: closed at a seat, open at a read | 09_14_NAMED_TYPES:3-29, 199-270 | built | HAS types.av:98, 134-141; lowers.av:1894 | |
| Its gaps: generic names, match over a named enum, `with` | :322-356 | left out | NOT CHECKED | |
| Named arguments, trailing blocks | SUGAR_1:13-33, SUGAR_5:9-52 | built; a hidden receiver refused | HAS types_spec.av:936, 1617 | |
| A method as a value | SUGAR_6:16-61 | built | HAS `method_valued`, lowers.av:7398 | |
| A type written as a type in a pass | SUGAR_2:11-68 | built, 87 places | NOT NEEDED: avra3 compares heads | |
| Runtime calls as typed methods | SUGAR_3_LANDING:95-159, 299-401 | built, 91 rows | OTHER FORM: `@rows("…")` marks and `row_called("…")`, names as text in lowers.av; verb_rows_spec, host_rows_spec hold them | fine as it is |
| Making a register and its instruction in one call | SUGAR_4_LANDING:31-141 | built | HAS `minted`, `chosen` (lowers.av:3745) | REDONE, agrees |
| `collect` | 09_22_COLLECTIONS:37-51, 112-146 | built: in, as, by, keyed, dense; one owner a type | PART: `in self`, `in closure`, by name alone (collects_spec.av; lowers.av:5882). `dense` parsed, no lowering found; the rule on who may add from another package not found | First 4; `dense` owed or refused by name |
| Word blocks by a grammar of one's own | 09_14_SUBLANGUAGES:289-322 | landed 09-14 | HAS worded.av; avra.av:558-559 | |
| `grammar X = "…"` reads and prints | 09_07_STRINGS_LANDING:712 | built | PARSED (avra.av:559); lowering not found | with First 10 |
| Holes in string patterns, typed ones | :25-63, 190-207 | built | LACKS (`string pattern`, `TextPat`) | First 10 |
| Octets as settled data | :1688-1694 | asked | NOT FOUND (`octet constant`); WARM's "consts as data" is near | tell WARM |
| Field spread in a type: copied, never in the head | 09_30_FIELD_SPREAD:3-64 | decided, built | PART: parsed in `field` (avra.av:284); `..` in a record literal refused as not lowered (lowers.av:5973), in a map too (:7193) | owed, said honestly |
| A trait with arguments, impl chosen by them | 09_30_GENERIC_TRAITS:26-73 | built | HAS types_spec.av:1461, types_adversarial_spec.av:70 | `dyn X<A>` not checked |
| `let`, `mut`, `state`, `once`: three words kept apart | 10_04_SHARING_MODEL:47-178, 223-243 | owner; one word for two refused | PART: `state` parsed only | First 8 |
| An `ambient` seat, one a request | :247-372, 529-563 | decided, not built | OTHER FORM: `ctx.name` (avra.av:332, contexts_spec.av) | the document is behind the code |
| Tasks, deadlines, cancel | 09_22_FIBERS:10-30, 143-340 | built; switch 12 ns (Go 132), spawn and join 126 (Go 333) | HAS tasks_spec, task_law_spec, within_spec, unwind_spec; same runtime | |
| `isolated` and several cores | :387-458 | `isolated` owner 09-23; 43.8k / 86.7k / 165k requests a second on 1 / 2 / 4 cores | PARSED only | First 8 |
| `all`, `race`, `atomic` | 09_22_FIBERS_TOUR | never built | LACKS | not owed |
| Laws proved, work shared by the machine | 09_22_BEND:99-130, 399-481 | full dependent types ruled out; native code, no detour by C | NOT NEEDED now | |

## Grammar, tools, words to the writer

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Rule names the node it makes | 09_14_GRAMMAR_NAMES:1-263 | built in part: 5 named, 230 by hand | HAS, whole: avra.av has no builder fns | REDONE, better |
| A printer needs layout the grammar did not say | :470-536 | finding | IN FLIGHT fmt/01: two words, `tight` and `flat` | REDONE |
| The right test of a printer is nothing lost, not "twice is once" | 09_21_FORMATTER_KICKOFF:84-87 | every `//` was lost and the wrong test passed | fmt/01 has `gives_back`: words, comments, nodes | agrees |
| Wrong spellings read and mended (`|`, `and`, `;`) | 09_21_FORMATTER_DESIGN:127-141 | design | LACKS (`foreign`) | First 2 |
| House rules as declarations, with cases both ways | :30-103; KICKOFF:91-97 | built in the old compiler | LACKS (`"rule"`, `idiom`) | owed with CHECK; about 1 rewrite in 10 was provable |
| Kind word is the identity, no numbers | 09_24_DIAGNOSTICS:68-131, 259-268 | owner | PART: `AvraVoice` has a cause (Law, Follows, Defect), no kind word seen | First 5 |
| Why a refusal follows another | :151-176 | design | PART `AvraCause.Follows` (lowers.av:5689); fix/297 is a draft | REDONE in fix/297 |
| A marked exception takes no mending | :206-216 | decided | comments `LICENSED` stand in avra3; nothing reads them | with the rules |
| Docs: examples, no `@param` | 09_24_DOCUMENTATION:34-157 | owner; examples teach (8.06% against 1.23%) | NOT YET a command | keep as the rule for `avra3 docs` |
| Where a doc belongs (a blank line parts it) | :389-422 | built, attacked | HAS the cut (cut_spec.av:15); on members not checked | |
| Cold start: can a model write it from the docs | :709-742 | 9 of 10 against 2 of 10, not clean; 868 tokens is the least | LACKS | later |

## Standard library (stays as it is; only what touches avra3)

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `@std/db` models | 09_24_ORM:5-699, 1028 | built; `find` 650-700 ns, C 350-450 | library; needs `Declared { made, problems }` of `@std/meta` | check avra3 takes a derive that answers problems |
| `@std/validate` | 09_30_STD_VALIDATE:484-606 | valid 10,185 -> 1,494-2,041 ns, Rust 1,689-1,785; refused 5,017-6,674, Rust 2,139-2,621 | library; witness validate_marker | about 1,100 instructions a message go to joined text |
| HTTP: laws, routes, numbers | 09_29_HTTP_CONFORMANCE:400-412; HTTP_ROUTES_DX:90-146; HTTP_ROADMAP:8-24 | 330k requests a second in a row on one core, C 1.14M; gaps listed | library | gaps are std's |
| What the platform lacks of the language | 09_30_PLATFORM_MAP:137-168 | list | `break`, `continue` HAVE (avra.av:375); the rest not checked | |
| Licences, receipts, autonomous systems | 09_29_AUTHORITY; 09_24_AUTONOMOUS | design only; old permissions stand, new ones need a mandate (owner) | NOT NEEDED now | |
| Remote runners | 09_16_SPRITE_SESSIONS | retired | NOT NEEDED | |

## Read and how

All 49 files of b-docs2.list whole; none left. Not checked, and said so in their rows: gaps of named types, `dyn X<A>`, docs on members, what
the old platform list still wants.
