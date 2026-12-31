# Earlier speed work, and what avra3 has of it

Read-only audit, 12-11, branch pipeline-rebuild at b6e094c9e9. Nothing was built or timed for it.

**How to read it.** THEN is the older number in its own setting; none is a claim about avra3. A state was looked up in avra3's
source (`packages/avra3`, `std-avra`, `std-engine`, `std-native`, `std-syntax`). "No such code" means a search of those found none.
A patch that is written and not landed is LACKS, with the patch named.

**Not read whole**, only in part or searched: COMPILER_DB, MEANING, COMPILER.md, THE_PIPELINE, and the commit log (chosen commits only).
An idea said in none of the parts read could be missing here.

**avra3 tonight (the lead's numbers).** 3-line edit 109 ms; 140 lines 277 ms; a compiler leaf edit 2.9 s (link 1.0 s); cold 151-179 s on 3
cores: front end 57 s, machine code and link 55 s, eight generator tools 21 s. Those three sum to 133 s; 18-46 s have no name here.

Short names: BUILD = docs/2026_12_02_BUILD.md, FRONT = docs/2026_12_02_FRONT_END.md, COMPILER = docs/2026_09_21_COMPILER.md,
DB = docs/2026_10_06_COMPILER_DB.md, MEANING = docs/2026_12_03_MEANING.md, ZERO = docs/ZERO_COST.md.

## 1. The table

### Machine code
| Idea | Written | Measured then | avra3 | Where in its source |
|---|---|---|---|---|
| Development builds compiled without optimising | commit edb21b954b; `BuildProfile`, std-build/src/build.av:13; BUILD:1501 | test binary's link and optimise 6.6 -> 1.1 s CPU, same run time; seed 15 -> 2 s on 8 cores | **LACKS** | avra3/src/objects.av:33 `OPT = 2` for every build, tools too. The C takes level 0 (llvm_wrapper.c:1875, 1919); nothing asks it |
| Many fns in one object (one group a ~4,000 instructions) | BUILD:342-353 | 18-49 ms a module whatever its size, about 75% of it a scan since removed (2c2a8d8052) | **LACKS** | objects.av:1 "one a unit": 12,112 units (link/04b-design.md). COMPILER:516-527 had refused one object a fn, for object count and lost inlining |
| Code from ready-made pieces, no LLVM (copy-and-patch) | BUILD:1397-1433 | never measured here; "us a fn" is the papers' | **LACKS** | no such code |
| Several objects compiled at once | d3e23d365a9; COMPILER:121 | cold cli 20 -> 13 s | HAS | objects.av:153 `objects_ahead`, forked processes. FRONT:961 still lists it as owed |
| The heaviest object first | e7fb1448c8 | emit 13.5 -> 9.4 s on 4 cores | **LACKS** | objects.av:153 hands units in file order; parallel.av:19 leaves order to the caller. In patch link/04. The front end does sort (reached.av:265) |
| Bodies found by index, not scans | 2c2a8d8052 | cold cli 60 -> 57 s | HAS | objects.av `emit_index` |
| Same code compiled once | BUILD:1856; "cache bitcode per unit" MEANING 145 | 99.9% of code shared between programs | HAS | objects.av `module_object`, named by the bitcode's hash |
| Small fns carried to be inlined | BUILD:306 | no time given | HAS | objects.av `carried_by`, 3 calls deep, 32 bodies. It is also why one edit compiles several modules |
| Hot runtime leaves linked only where called | MEANING 167 | about 290 s of a 1,416 s build | HAS | llvm_wrapper.c:1747 `hot_wanted` |
| LLVM loaded at first use | b3de93d01e (static, 11 ms a start); link/06 | 140 lines 406 -> 277 ms; cold 210 -> 179 s | HAS | std-native/src/c/llvm_load.c:142 |
| LLVM loaded on a thread beside the front end | MEANING 210 | 7 of 109 ms | **LACKS** | put off: a fork while it loads must be shown safe |
| Link-time inlining across objects | LENT_ACCESSOR_INLINE | not measured | DOES NOT APPLY | carried bodies do this job |
| Small readers inlined before counts are placed | LENT_ACCESSOR_INLINE | 57 M counts, under 1% of a cold run | **LACKS** | no such code; carried bodies are inlined after memory.av has run |

### Link and first run
| Idea | Written | Measured then | avra3 | Where in its source |
|---|---|---|---|---|
| A standing library and a small file of what moved | FRONT:873-877; BUILD:1838-1871 | by hand on the compiler: link 33-37 ms, first run 24 ms | **LACKS** | image.av `link` gives clang every object each time. In patch link/04 |
| Linked in memory, calls through slots | BUILD:371-380, 2519 | 18 objects 16 ms; a piece 0.2 ms; all 1,674 objects 9 s (refused whole) | **LACKS** | no such code |
| The linker run directly, no clang driver | e5486a02fd (wasm only); COMPILER:516 | 5 ms; refused then as too small | **LACKS** | image.av `link` runs clang. Two Apple programs start now: 27 of 109 ms |
| One big image patched in place | MEANING 188 | link 5-10 ms, then macOS checks it 630 ms at 85 MB | DOES NOT APPLY | dropped for the overlay |
| A binary not relinked when nothing moved | BUILD:1677 | no-op 60-100 ms | HAS | image.av `image` is a question |
| The old binary replaced, never written over | memory of 12-08 | a kill, not a time | HAS | image.av `renamed` |

### What is kept, and what an edit looks at
| Idea | Written | Measured then | avra3 | Where in its source |
|---|---|---|---|---|
| Ask again only what read what moved | BUILD:141-161 | 1,000 files, nothing changed: 9 ms | HAS | std-engine/src/verify.av, frontier.av |
| The graph of reads kept backwards, as flat number columns | 700318bf9a; FRONT:908-946 | cli edit 4.7-7.1 -> 2.9-3.4 s; memory 708 -> under 30 MB is a goal | HAS PART | frontier.av:98 keeps readers and halves for them, but as records of 128-bit names. Columns are patches par/10-16 |
| Keep only what changed | FRONT:903-921 | 6.9 s a keep, goal under 1 ms | HAS PART | frontier.av:290-312 writes a delta, after walking everything held, and all inputs whole |
| Answers the change cannot reach stand without a look | 2abf0b42c3; par/10 | 4.4 -> 3.9 s | **LACKS** | verify.av lets every reader go, then checks each. The bench of 100k questions: 5.0 -> 2.3 s landed, 0.2 s with par/10, not landed |
| A kept answer carries the packages it read | 66fe8c1709c, 6a25c9d6980 | warm edit 994 -> 265 ms | **LACKS** | `EngineTrace` (engine.av:98) holds its reads alone |
| Same answer, so stop there | BUILD:141 | - | HAS | engine.av:113 |
| Several past answers kept, so an undo is instant | COMPILER:133 | - | HAS | engine.av:107 |
| Cycles solved as one value | BUILD:311 | - | HAS | engine.av:68; package.av:2357; code_hash.av:152 |
| Toolchain files never looked at on disk | BUILD:1355-1372; DB 6.2 | 1,000 files 5.4 -> 1.5 ms | **LACKS** | built (files.av:228 `pinned`), called only by a test |
| One disk call a directory, not one a file | FRONT:959 | 2,080 files 3.7-4.8 ms | **LACKS** | no such code |
| Inputs listed beside their stamps, read once | 12a5e56065a | 19.6% fewer instructions, nothing changed | HAS PART | frontier.av:544-560 lists them, then reads each path from its own blob |
| Answers read where they lie | BUILD:238; ZERO:87 | load 890-920 ms, mostly decoding | HAS PART | `Saved<T>` exists (encoding/answers.av:10); each question's wrapper still owns its answer whole (marks.av:98) |
| Answers held decoded inside a build | BUILD:1266-1276 | a held ask 2,837 -> 75 ns | HAS | marks.av `living` |
| Store index in tiers, opened without a scan | DB 6.1; BUILD:258 | start 110 -> 1.5 ms (avra3's own) | HAS | std_engine_store.c |
| One store for all checkouts | BUILD:2194; DB 11 | second checkout: 0 of 1,609 objects compiled | HAS | store.av:147 `machine_store`, files named by package and path |
| Std's answers shipped with the toolchain | dc6b3a08f8; 10309a437a | cold check of the cli 14.5 -> 9.9-11.4 s | **LACKS** | no such code |
| A store others fetch from | BUILD:283, 2807 | never built | **LACKS** | no such code |
| One process works it out, others wait | BUILD:1889, 2188 | eight at once 0.33 s against 0.05 s filled | **LACKS** | parallel.av shares only inside one build |
| Old answers packed (zstd) | BUILD:238; DB 6.4 | no time given | **LACKS** | saves disk, not shown to save time |
| Clean-up beside builds | COMPILER:133 | - | HAS | main.av `collect_aside` |
| A code's hash follows what it reaches, not the compiler | BUILD:1376; FRONT P9 | an edited compiler starts warm | HAS PART | code_hash.av. The default engine lists every question, so 124 of 133 move together; patch link/09 |
| A hash called by name, so an edit remakes one object | link/07 | 5.0 -> 2.9 s | HAS | objects.av `codes_object` |
| Answers named by the code a run really entered | FRONT P9 | never worked: a misspelled name | DOES NOT APPLY | deleted 12-10; MEANING 194 says what would bring it back |

### Front end
| Idea | Written | Measured then | avra3 | Where in its source |
|---|---|---|---|---|
| Each item its own question, places left out | HANDOFF_WARM_EDIT §8; 1fb40ce165 | comment edit 5.0 -> 1.64-1.79 s | HAS PART | package.av:1775 keeps text apart from place. A comment inside a body still types that body again; unit_print stops it there |
| Only what is reached is read | BUILD:1648 | - | HAS | reached.av |
| Front end on every core | FRONT P11; d35fd6049b | std-avrac 7.1 -> 3.66 s; avra3 2.8 cores busy | HAS PART | reached.av:249 `pieces_ahead`; shared reads run on one core first |
| Only the changed stretch parsed | FRONT P5, P6 | 8.4 ms an edit of 740 KB, goal 50 us | **LACKS** | written (std-syntax/src/reparse.av:18), and no build calls it |
| A lexer generated per language | FRONT P3 | 210 MB/s, goal 500 | **LACKS** | still table-driven |
| Grammar lookups remembered; tries | FRONT P1, P4 | 1.5 -> 31.5 MB/s | HAS | std-syntax/src/predict.av |
| The parser laid in the binary as data | MEANING 192 | 17.5 ms of an edit | **LACKS** | std-avra/src/avra.av:754 calls a fn in every process. Lane WARM is writing it |
| Text walked a character at a time | FRONT P17 | about 9% of samples | **LACKS** | open in the plan |
| Memory taken and counted | FRONT P18; ZERO:84 | about 9% of samples | **LACKS** | no memory region a question |
| Tests left out of a build | 54e0d55620; 9966ce2791 | check 171 -> 114 ms | HAS | package.av:360, 956 |
| Work done twice counted and held at none | ZERO:18 | 92% of piecing was repeated (MEANING 169) | **LACKS** | `--time` counts runs, nothing fails on them |

### Generators
| Idea | Written | Measured then | avra3 | Where in its source |
|---|---|---|---|---|
| Asks handed as data, so a tool is built once | FRONT P22 | tools 287 -> 42 s, cold 645 -> 379 s | HAS | generators.av `ran`, `TOOL_ASKS` |
| Tools built side by side | BUILD:325 | - | HAS | generators.av `built_as` |
| Run the generator without compiling it | BUILD:325-340; FRONT P8 | no number | **LACKS** | generators.av builds a program, at full optimising (OPT = 2) |
| Live children kept ready | BUILD:325 | a run 0.6 ms after a fork | DOES NOT APPLY across builds | a process that stays is refused; inside one build it would be allowed |

### What the compiler makes of Avra code (speeds the compiler itself)
| Idea | Written | Measured then | avra3 | Where in its source |
|---|---|---|---|---|
| Literals laid as data | CLAUDE.md | - | HAS | lowers.av `laid_down` |
| Text built in one buffer | ZERO:71 | - | HAS | lowers.av:2096 |
| Closures in the caller's frame | ZERO:83 | 5-7 M boxes at each of three sites | HAS | lowers.av:6074 `FrameBox` |
| Flat records side by side in a list | ZERO:65 | - | HAS | lowers.av:1424 |
| One table of methods a type | ZERO:67 | 994 tables remade an edit (DB 7.2) | HAS | lowers.av:7455 |
| A lone list joined in place | ZERO:73-74 | 136.6 -> 134.2 M boxes | HAS PART | memory.av:477 writes a list held alone; the map form `avra_map_value_taken` is called nowhere |
| `xs = xs.concat(..)` in a loop; buckets rebuilt | COST_INVENTORY S1, S2 | 26 and 10 places; seconds never taken | HAS PART | as above |
| Chains of map and filter with no lists between | MEANING 132; ZERO:81 | 5.2x on map, filter, length | **LACKS** | no such code |
| Small records on the stack; boxes reused; known calls made direct; `x in [..]` as a switch | ZERO:75, 80, 82, 85 | none has a time | **LACKS** | ZERO names avra3 as the witness for two; no such code |

### Not about avra3's speed
GATE_SPEED (one builder, one census) and COST_KEYED (44 of 204 commits needed no recount) are gate tooling. OBSERVATIONS_CACHE is the web
client's cache. **DOES NOT APPLY.**

## 2. The ten it lacks, ranked

"Up to" means the whole of the part it touches: a ceiling, not a forecast.

| # | What | Warm edit | Cold build | Basis |
|---|---|---|---|---|
| 1 | Standing library and small overlay (link/04, written) | **3 lines: ~24 ms of 109. Compiler leaf: up to ~0.9 s of 2.9** | none, or a little worse | lane's estimate 109 -> 85; by hand 33-37 ms + 24 ms against 1.0 s. Built into avra3: not measured |
| 2 | What cannot be reached is not checked; columns (par/10-16, written; par/16 is a fix still being proved) | **compiler leaf: most of the other 1.9 s, share not measured** | worse: 8% more work at last measure | an edit on a bench of 100k questions 2.3 -> 0.2 s; the older compiler 4.7-7.1 -> 2.9-3.4 s |
| 3 | Development builds not optimised, nothing carried to inline | **140 lines: part of the module time, 216 of 389 ms before the faster LLVM** | large part of 55 s, for development builds only | 6.6 -> 1.1 s and 15 -> 2 s, both older. On avra3: not measured |
| 4 | Many fns in one object when building cold | none | **could be most of 55 s** | inference, not a measurement: 12,112 modules x 16 ms (one module, MEANING 191) = 194 s of CPU, 65 s on 3 cores |
| 5 | Parser laid as data (being written) | **17.5 ms of every edit** | nothing to speak of; once a process | sampled on avra3 |
| 6 | Generators run without machine code | none, unless a generator moved | **up to 21 s** | size of the part; an interpreter's own cost is not measured, and avra3 has none |
| 7 | Code without LLVM | 140 lines: up to the module time, as 3 | up to the machine-code share of 55 s | not measured here; 1-2 weeks by the document |
| 8 | Heaviest object first (in link/04) | a little, where several modules compile | a few seconds | 13.5 -> 9.4 s on 4 cores, where one object was huge. On avra3: not measured |
| 9 | Toolchain files pinned; std's answers shipped | about 4 ms at 2,080 files | about a quarter of a check, then; avra3 not measured | 3.7-4.8 ms; 14.5 -> 9.9-11.4 s. Shipping changes what "cold" means |
| 10 | Text walks, memory regions, chains without lists | not measured | up to ~10 s of the 57 s front end | two lines of about 9% of samples each; never all of it. Chains: not measured |

3, 4 and 7 cut the same 55 s, so their savings do not add. 1 and 3 each land on different parts of a warm edit, so theirs do.

**Cheapest to try first: 3.** The level is one constant, the C already takes 0, and it would also shorten the eight tools' builds. Its risk is known: an
unoptimised compiler emitted every unit in 19.5 min (MEANING 143), so the compiler that is shipped or used as builder stays optimised.
Whether the 45 s goal means the optimised compiler is the owner's to say: if it does, 3 gives nothing there and 4 is the one.

## 3. Is there one mechanism that removes most of it?

**No.**

- **Cold.** The front end alone is 57 s, above the 45 s goal. If machine code, link and tools all cost nothing, cold is still
  57 s plus the 18-46 s with no name. Two things are needed: the 55 s cut AND the front end about halved. No earlier idea with a
  number halves the front end; the two sampled shares together are 18% of it.
- **Small warm edits.** Link is 50 of 109 ms, parser 17.5 ms, LLVM's load 7 ms; taking out the overlay's 24 and the parser's 17.5 gives
  about 67 ms. So 3 lines can pass under 100 ms with the two pieces already written or being written. 140 lines at 277 ms cannot: it needs the module time gone too.
- **Compiler leaf edit.** 1.0 s is link; 1.9 s is looking at and keeping answers. Different causes, different mechanisms.

**The nearest to one** is code made without LLVM and placed in memory through slots: it takes out module time, link, the
new-file check by macOS (205 ms at a new file's first run), and the tools' compile. At best that is 55 + part of 21 of about 160 s cold, and it touches neither
the 57 s nor the 1.9 s. It has no number measured here.

## 4. Refused already
| What | Where | Why |
|---|---|---|
| A compiler process that stays alive between commands | COMPILER:523 "the owner's word"; FRONT:879; DB D7 | "a defect to fix, not a reason to stay resident" |
| A patched 85 MB image | MEANING 188 | macOS checks it 630 ms |
| All objects linked in memory each time | BUILD:1838 | 9 s |
| Memory frozen before a fork | FRONT P12 | no gain, over 6 GB |
| The front end forked level by level | MEANING, running list | 1,473 s against 994 s on one process |

## 5. Found on the way
- FRONT:961 says objects are made one at a time. avra3 makes them side by side; the line is out of date.
- COMPILER refused one object a fn for its count. avra3 took it, for good warm reasons, and no document says what it costs cold.
- The pin for toolchain files and the partial parse are both written and tested, and no build calls either.
