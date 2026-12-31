# Prior work in the g-branch3 list (read 2026-12-11)

Docs are named by their line in `g-branch3.list`: `01:553` is line 553 of the first doc. Short names:
01 DESIGN_typed, 02 api_surface, 03 avra_ffi_spec, 04 bytes_blob, 05 core_value_cost, 06 extern_host, 07 interp_extern_host, 08 numeric_tower,
09 numerics, 10 orm_substrate, 11 prior_art (01-11: the September sqlite research, all 2026-09-05), 12 UI_LESSONS, 13 INLINE_HANDLER, 14 r2-first-paint, 15 web-first-paint,
16 laws-fusion, 17 db-07a, 18 std-compress, 19 std-http, 20 std-net, 21 std-sqlite, 22 std-tls (READMEs), 23 parity-types, 24 parity-values,
25 replay-wrong-answers, 26 std-config, 27 storyboard, 28 c-imports, 29 first-paint, 30 ui-choice, 31 ui-frame-format, 32 TRAITS_CENSUS,
33 RELEASE, 34 sched-wake, 35 UI_EMIT_PROBE.

"avra3 today" is from reading and searching the trunk at 9b6a7de360. Nothing was built or run. Paths without a prefix are under `packages/`.
Docs 01-11 stand in no checkout, only on `recover/stash-lane-sq-driver--54`.

## First

| # | What | Where | What to do |
|---|---|---|---|
| 1 | **A handle of the OS closes itself at its last release.** Owner ruled all four questions 11-29. The runtime and the old compiler have it; avra3 knows only the box. An extern answering `Handle<R>` would be read as a ready box, and no closer runs. | 33:198-209 (rulings), :236-260 (the crossing) | Add to std-avra: wrap an extern's `Handle<R>` answer (`avra_handle_made`, row at std-ir/src/rows.av:3345), unwrap it at a seat, lower `h.close()`. Take the old tests as they are: std-avrac/src/compiler/tests/handles. Same slice as the extern laws in `b-docs1.md` First 1-3 |
| 2 | **Two leaks named on 11-29 still stand.** The server drops a connection accepted while draining; a TLS connection whose `end()` fails never closes its socket. | 33:160-192; std-http/src/server.av:361-362; std-tls/src/tls.av:532-536 | Two small mends now: close `next` before the return; close the socket whatever `end()` says. Row 1 later makes both impossible |
| 3 | **A disk that refuses writes is silent in avra3.** The engine counts what it could not keep; no program reads the count. The old store had the same hole, and said nothing when the record of the failure was itself 0 bytes. | 25:22-41; std-engine/src/engine.av:931 `unkept` | Have avra3 say one line at the end of a run when `unkept()` is above 0. Witness: the store on an 8 KB disk |
| 4 | **Judge the checker: plant faults and see them found.** The old store fuzzer had 6 planted faults, all found (2,063 s). The random worlds of `seeds.sh` have no planted set seen. | 25:12-16; 29:30-34 | Give `wisp2 prove` a short planted list, one fault a law. Keep the trap 29 met: a fault can stop being visible after a change, and then proves nothing |
| 5 | **Time a forked core by the host's clock.** The tasks' clock stands still across a blocking wait: 0.5 s read against 18.5 s true. | 29:59 | avra3's `--time` uses `spent_by_now` (avra3/src/times.av:54), which is right. Keep WORK's and PAR's new counts off `now_ms`. The cores' table (8ad-fc-cores) must say wait apart from work |
| 6 | **The longest list of reads, kept as a number per question kind.** One old question read 34,438 answers. | 24:56-60, :66 | Add it to `wisp measure` beside WORK's counts: it finds a wide read before the program is large. The old mend, one summary a body, is the form to copy |
| 7 | **Ten kinds of edit, checked and built, each a limit.** 4,440 rows; over 300 ms was flagged. It found shipped answers 2 to 5 times slower than none. | 24:30-34, :45-48 | `lead/03-warm-edits` holds ten build edits. Add to `measure`: the same edits under `check`, one edit read by many files, and a broken one. Measure before shipping std answers: 3.5 s against 0.85 s with nothing changed |
| 8 | **The C laws measured on two machines.** Read an `int` answer as 64 bits and -1 is 4294967295; call a variadic C fn as a fixed one and Apple arm64 reads garbage where x86-64 works. | 06:24-32, :442-524, :539-627 | avra3 has `i32`, `u32`, `i64`, `f64` seats (std-avra/src/layouts.av:326). It does not refuse a variadic. Take these as the test cases of the header check (`b-docs1.md` First 1) |
| 9 | **SQL checked at compile time against the real SQLite.** Prepare and describe, never run. Counting the holes against the arguments is nearly free. | 01:1598-1605; 11:784-824; 10:773-798 | Not now. When std-sql or std-db is next worked: first the count of arguments, then column types with an override for nullability in the same landing. `sqlite3_error_offset` places the fault inside the text |
| 10 | **`trait_family`, the rule that stops a verb spelled once a type.** Built in the old compiler; 33 families, 15,851 top-level fns, 5,099 receiver-first. | 32:27-60, :111-123; 16:39 | Give it to lane CHECK's list of rules. avra3's own source: no `same_*` left, 16 fns of the `_word/_text/_json/_line` shape. Interpolation calling `Show` is ruled and unbuilt (16:7) |

## Handles and what the OS holds

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| A handle is a counted box; its last release runs its closer once | 33:198-209 | Owner ruled 11-29; a design then | PART. Runtime: avra_runtime.c:6411. Old compiler: std-avrac/src/features/fns/lowers.av:78, item_handle_cycles.av. std-avra: the layout only (layouts.av:203) | First 1 |
| A handle named by its resource: `Handle<A>` never fills `Handle<B>` | 33:203 | Ruled | PART: the mark `resource` is in std-meta/src/meta.av:583, read by no file of std-avra | First 1 |
| No test ends holding more handles than it began | 33:205 | Ruled; built in the old runner | LACKS: std-test and std-avra searched for `handles_open`, nothing seen | With lane TEST, after First 1 |
| No handle in a type that can hold itself | 33:206 | Ruled; built in the old compiler | LACKS | First 1 |
| A child's closer kills and reaps | 33:209 | Ruled | Not checked past the runtime's presence | Check when std-process adopts handles |
| Old mappings never closed: 14 GB, 50 live views of one pack | 33:13-31, :160-175 | Measured 11-29 | NOT NEEDED: a segment is mapped with room to double (`segment_mapped`, std_engine_store.c:326), so the old maps left standing are few; tiers are unmapped | none |
| 22 kinds of holder and how each leaks | 33:160-186 | A sweep, at 9ddae04c | PART: std-net, std-tls, std-sqlite, std-io, std-process, std-compress name no `Handle<` | The order of adoption, after First 1 |
| A value that closes by itself, spelled `opaque type T @free_with(f)` | 03:149-187 | Proposed | NOT NEEDED: `@resource` took its place | none |

## Calling C

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Externs checked against the C header | 28:1-60 | Built in the old compiler; 94 runtime rows | LACKS: std-c/src/header.av reads a header; nothing outside std-c asks it | Already `b-docs1.md` First 1 |
| Ask clang of the named fns alone, not the whole header | 28:42-45 | Built, not gated then: 32 MB to 33 KB for @std/tls | HAS: std-c/src/header.av:107-111, declared.av:50 | done; take the judge, not the reader |
| Each header's answer keyed by every file it reads | 28:51 | Built | HAS PART: headers and compiles are inputs; META's row names what is not (the archiver, `nm`, two manifests, a generator's C) | In work, META |
| A 32-bit C answer read as 64 bits | 06:24-32, :442-524 | Measured on arm64 and x86-64; 157 of 284 SQLite fns | HAS the widths: layouts.av:326 `WIDTHS`, four words | No check that the right one is written: First 8 |
| Variadic C | 06:539-627; 02:706-713 | Measured: wrong on Apple arm64. Refused; one narrow C fn a shape | LACKS the refusal. declared.av:92 knows a variadic; std-avra has no mention | First 8 |
| An extern never answers `string` or `bytes` it does not own | 01:1411-1449; 04:599-606; 11:944 | Decided in three docs | LACKS: std-avra takes a boxed answer as a pointer (lowers.av:1322) | `b-docs1.md` First 2 |
| Two call shapes serve 273 of 284 fns in an interpreter | 06:15-27; 07:259-293 | Measured | NOT NEEDED: avra3 runs no interpreter over C; a const's run and a tool are compiled | none |
| A vendored C archive also built as a library to load | 06:33-41, :855-925 | Measured: a static object cannot be loaded | HAS: std-c/src/library.av | none |
| Unused C symbols are dropped from the program's own table | 06:877-885 | Measured | NOT NEEDED for the same reason; matters if link/04's loaded overlay looks a symbol up by name | Tell lane LINK |
| `-> List<int>` on an extern swallowed the next line | 06:81-101 | A defect then | Not checked in avra3's grammar | One parse case |
| A C fn that fills a place: `@out(n)` | 02:1225; 03:220-265 | Proposed; `mut` seats were chosen | LACKS (`b-docs1.md` First 3) | There |
| Nine lifetimes a C pointer can have | 02:1002-1093 | A table | Read by std-sqlite's wall | Reference for header work |
| A package says how its own C is built | 01:2017; 02:854-892 | Asked for, then built | HAS: `[link]` in avra.toml, std-c/src/way.av | none |

## Store, query engine, speed

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| Store fuzzer against a model, 6 planted faults | 25:12-16 | Built; all found, 2,063 s, 11-25 | PART: graph_spec's random worlds and `seeds.sh`; no planted set seen | First 4; REDONE in kind |
| `cache check`: the whole store read and judged | 25:12 | Built | HAS PART: `verify.av`, `audit.av` in std-engine | META holds meta/19, a check that looks in order |
| A read of the world inside a question is refused | 25:12, :49 | A keeper; 47 reads undecided | Not seen as a refusal. Searched messages of patches 1209 and 1210 and std-avra for `input` laws | A rule for lane CHECK: only an `@input` reads the disk or the clock |
| Disk full | 25:22-41 | The next build said nothing | PART: an object not kept is refused (avra3/src/objects.av:333); a lost answer is only counted | First 3 |
| One message is one write | 25:25 | Built (`said_line`) | Not checked | With First 3: cores print side by side |
| Nothing changed: the base lists its inputs, a stamp is decoded once | 25:18-20 | -26.8% instructions | HAS another form: a kept frontier | The compiler at 62-124 ms with nothing changed; lanes PAR and META |
| Shipped answers slower than none on a small edit | 24:45 | 2-5 times; 3.5 s against 0.85 s | LACKS shipped answers | First 7: measure before building them |
| Longest read list | 24:56-60, :66 | 34,438 and 15,419 reads | No count seen (std-engine, wisp2 searched) | First 6 |
| An open question copied its list of reads each time | 24:26-27 | -2.9 to -11.4% of copies | Not checked: no like cost in the lanes' tables | none |
| A question in the wrong engine dies on "absent value" | 24:63 | Defect | HAS the refusal's opposite: one engine, and a question is known by its package | none |
| Durability levels | 24:18 | Measured, put off | `a-compiler2.md` First 5 holds it | none |
| Several cores wait on one shared read | 29:60 | 5.4-6.1 s each of three cores; a wave for the reads first: 22.0 to 19.1 s | HAS: `read_in_common` before the cores fork (std-avra/src/reached.av:283) | Use the number as what to look for in the cores' table |
| Cold build's timeline, 71 s wall | 29:37-42 | 16 s at the end on one core | avra3 cold is 179 s by another shape | The same table of waves is worth having: where is one core alone? |
| Context survey settled at its fixed point | 29:15 | Laws 38.6 to 13 s | NOT NEEDED: another design | none |
| Counts moved with the digits of the process id | 29:24 | Found and mended | Not checked in `measure` | A law for WISP: no path with a pid in a counted run |
| The store's own directory counted as an input | 29:25-29 | Mended | Not seen as a fault: avra3's store stands outside a package | none |
| One table of facts a node, derived | 23:25-31 | Step 1 built: copies and boxes -1% | HAS its own form: std-syntax/src/columns.av, std-avra/src/facts.av | none |
| A longer grammar costs every edit | 23:24 | +0.19% string compares | Not measured | none |
| Eager minting of every held file taken out | 17:13-22, :41-46 | Landed 10-14; no test could see the fault it guards | NOT NEEDED | Its lesson stands under First 4 |
| 56 settings, one declaration; 69 reads moved | 26:11-35 | Built, not landed; +0.148% on laws | LACKS: avra3, std-avra and std-engine read 8 `AVRA_*` names by hand | WISP2 holds it ("flags, never environment variables") |
| Build and check kept answers apart | 28:15 | Defect .260 | HAS: check/01 shares one question a file | in work |

## Language and checks

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `==` by value for every type whose parts compare | 16:27-37 | Built 11-25; a walk of the box's mark was unsound and taken out | HAS: std-avra/src/lowers.av:7158, :8266; equality_spec.av | none |
| `x in xs` and `index_of` by the same law | 16:27 | Built | HAS: lowers.av `index_in` | Mends D2 (30:30) too |
| `"${x}"` calls `Show` | 16:7; 32:102, :141 | Owner's ruling; unbuilt | LACKS: no `Show` outside tests in std-avra | Owed to the language list; std-derive/src/derive.av:33 has the trait |
| One trait for an enum's word | 16:7-8; 32:65, :103 | Ruled: fold `Words` into `Worded` | HAS PART: `@Words` in std-derive/src/words.av; `Worded` still in std-avrac | The old one goes with the old compiler |
| `trait_family` | 32:111-123; 16:39 | Built (std-avrac idioms.av) | LACKS | First 10 |
| 27 matches that call one fn a kind | 32:33, :133 | Counted 11-25 | Not counted in avra3's source | Same rule, its third row |
| Order of the trait sweep | 32:125-137 | Plan: codec, `Eq`, `Show`, words, matches, receivers | `Eq` done | The order for lane CHECK |
| A method's first seat by name of its type: 5,099 fns | 32:30, :134 | Counted | avra3's source is written as methods | Old packages only |
| A child's `wait` never wakes while a task waits on signals | 34:5-12 | Defect .257, four probes; b and d hang | Not proven mended: no case of this shape in runtime/tests (searched `SIGCHLD`, `wait`) | Run `pb` once on avra3: `avra dev` takes this shape |
| A default on a generic field, `T.every()`, answers [] | 30:31 | Defect D3 | Not checked; avra3 types defaults another way | One case in seats_spec |
| A generic component with `state` refused | 30:27-29 | Defect D1, cause and mend written | Waits with UI | std-ui/src/tree/view.av |
| A component with `fn check()` hides its row `key` | 27:29-33 | Defect in std-avrac's repeated.av | Waits with UI | none |
| An import took another file's private name | 31:60 | A merge fault | HAS a spec of the subject: imports_spec.av | none |
| An inline handler needs a fn reachable before typing ends | 13:95-117 | Probed 10-04: the value works, the call cannot be reached; a later expansion is wanted | HAS the ground: generators and lambdas are lowered after typing | Try it when UI moves to avra3 |

## Numbers and octets

| What | Where | Built, measured, decided or refused | avra3 today | Redone or owed now |
|---|---|---|---|---|
| `==` on floats ordered, `!=` unordered, no fast-math | 05:678-706; 08:713; 09:534-562 | Decided | HAS: std-native/src/llvm_emit.av:350-355 | none |
| A float is no `match` pattern | 09:534-562 | Decided | By reading, accepted: `rule pattern` takes any `number` (std-avra/src/avra.av:727). Not run | Refuse it, or rule again |
| Sort floats by a total order | 08:379-395; 09:578-587 | Decided | LACKS: `total_cmp` found nowhere | With `Ord` |
| Float to text: shortest of 15, 16, 17 digits | 05:1009-1047 | 0 failures in about 500,000; 15-then-17 is a digit long in 11.1% (09:804-842) | HAS a better form: `float_spelled` in the runtime | none |
| A float literal read by C's `strtod`, under the C locale | 08:315-328; 09:990-1009 | Law | HAS: avra_float_bits (avra_runtime.c:5744); nothing sets a locale. A program whose C calls `setlocale` breaks it | Low; a note at the fn |
| Float to int is guarded | 08:555-571 | Decided: answers `int?` | HAS guards: lowers.av:6444 | none |
| `0..10` and `1.f()` still read beside `1.5` | 08:236-274 | Decided | HAS: pattern_spec.av:32 | none |
| int and float never mix by themselves | 05:1053-1096; 08:204 | Decided | Not tested here | none |
| A text with a NUL kept whole as a const | 05:727-760 | Defect then | HAS: llvm_emit.av:158 passes the length | none |
| A decimal is a library, not core; no bare `/` | 05:1473-1566; 08:745-808; 09:1053-1069 | Decided | LACKS: no `@std/numbers`, no decimal | Design is complete when wanted: base 10^4 limbs (08:833), money as whole minor units (09:1099) |
| `19.99m`, a literal that keeps its digits | 09:364-386, :413-451 | Proposed | LACKS | With decimal |
| `Bytes` shares the text's box under its own kind | 04:237-245 | Decided | HAS | none |
| A list of ints as a blob | 04:87 | REFUSED: 9 bytes a byte | none | none |
| A slice of octets copies | 04:173-181 | Decided: a view keeps the whole alive | HAS copy; `Saved` views are another thing | none |
| No byte literal | 04:743-752 | Put off | LACKS; avra3's source spells octet numbers | Ask again when a parser of octets is written |
| A process's words as octets | 04:804-812 | Asked | std-process not checked | none |

## SQLite and databases

Built on these docs: std-sqlite, at the version and flags of 02:892-960 (avra.toml:20-60). What stands is not repeated; below is what does not.

| What | Where | Built, measured, decided or refused | Today | Owed |
|---|---|---|---|---|
| NaN bound as a float is stored as NULL | 01:814; 08:925-958 | Decided: refuse it | LACKS: `bind_real` (std-sqlite/src/stmt.av:265) hands it over, and its doc says the stored value is the bound one | Refuse NaN, with a case. Small |
| `ATTACH` gives any SQL the file system | 21:19-41 | Said; `set_authorizer` scheduled | LACKS: only named in c/CENSUS.md:306; waits on C calling back | With callbacks |
| Decimal text in a `DECIMAL` column becomes a real, silently | 08:970-993; 09:1205-1253 | Measured on 3.51 | std-db: no decimal | A column for decimals is TEXT (01:879); refuse ORDER BY and SUM on it (09:1302) |
| Reading a row | 01:545-745 | One checked ladder: class, value, length, copy | HAS: sql.av, stmt.av | none |
| Statements kept per connection | 01:153-159; 10:123-152 | Decided | HAS: open.av:496 `cached` | none |
| Transactions within transactions, by savepoint | 10:293-300; 11:556-598 | Decided: the driver names them | LACKS: error.av:187 says a later slice | When std-db nests |
| The schema read by asking (`pragma_*`, `table_xinfo`) | 01:1524-1553; 10:46-76 | Decided | PART: std-db/src/apply.av:320 asks `pragma_table_info`, which hides generated columns | `table_xinfo` when migrations are worked |
| `foreign_keys` does nothing inside a transaction | 10:626-642 | Trap | apply.av:68 turns them on for each table it claims; inside a transaction that would do nothing. Not followed to its callers | One case |
| SQL checked while compiling | 01:1598-1605; 11:784-824 | Design | LACKS | First 9 |
| No SQL builder language | 11:784-824 | REFUSED | HAS std-sql, which reads SQL | none |
| Log the text and how many values, never the values | 10:321-326 | Decided | Not checked | none |
| A blob read and written in parts; a copy of a live database; changes as sets | 04:672-688; 02:510-568 | Ranked late | LACKS | Only when asked for |
| 84 of 357 entry points declared; 59 waited on a handle answered by a place | 21:11-17 | Counted | c/CENSUS.md is the list; the `mut` seat is the way | `b-docs1.md` First 3 |

## Other std packages (READMEs, 18-20, 22)

| What | Where | State | avra3 today | Owed |
|---|---|---|---|---|
| zlib 1.3.1 and brotli 1.1.0, one object a unit | 18 | Built | Same package | none |
| HTTP: strict framing, one app a core | 19 | Built | Same package | First 2 |
| Net: who may be reached is judged on the resolved address | 20 | Built | Same package | none |
| TLS: mbedTLS 4.1.1 with HACL's X25519 | 22 | Built | Same package | First 2 |

## UI (waiting)

| What | Where | Built, measured, decided or refused | Today | Owed when UI restarts |
|---|---|---|---|---|
| Serialising is the cost of a paint: 48.9 of about 69 µs, for 40 leaves | 35:8-32 | Measured 10-04 | No skip of an unchanged part seen | First speed work: do not plan or write a part that cannot have changed; needs an identity a site |
| A part is constant only if it reads nothing from outside | 35:34-51 | A wrong plan found and mended | In the old compiler's read_set.av | Carry the four cases over |
| Wasm: skip memory packing | 14:4 | 99,647 to 94,811 B | HAS in the old build (std-avrac/src/compiler/build.av:152); avra3 builds no wasm | With targets |
| Where the page's bytes go | 14:13-16 | 317,647 B raw; about 2 ms a KB | none | No `printf` (-9 ms), CSS split (-11 ms), own float reader (-5 ms) |
| A tap before the page is live is lost, 3 of 3 | 14:6-11 | Prototype of 1.2 KB; four rulings asked | LACKS (`avraHeld` not found) | Ask the owner the four |
| The server draws the first paint | 15:5-9, :36-42 | Landed; cold about 300 ms, warm about 165; usable about 785 against 600 | HAS: std-ui/src/realize/html/writer.av:86 | Usable time |
| One binary frame for web, replay and stories | 31:1-50 | Built, 1,177 tests; not landed then | LACKS: no `dom16` in std-ui | On `avra-lane-ui-frame-format`; take it, do not write it again |
| `choice`, one value of many | 30:1-45 | Owner approved 11-27; six rulings wait | LACKS | docs/2026_11_28_CHOICE.md on its branch |
| Every view in every state | 27:19-26 | 29 views, 570 frames, 9 of 9 planted faults, 78 s | HAS: std-ui/src/tree/story.av | none |
| A control always has a name; text takes some inks only | 27:9-10, :25-37 | Ruled; the second unbuilt | PART | Both |
| The owner's rulings on views, 11-18 to 11-24 | 12:6-27 | `shown` displays only; `@over`, `@sets`; `@seeds` dropped; no `derived` word | HAS: std-ui/src/tree/view.av:17-18 | none |
| Lessons: 96 green claims, and the owner met 3 defects | 12:34-53 | Recorded | none | Run under every setting of the OS; a refusal needs a place |

## Where the docs no longer hold

- 33 says nothing is built. The runtime, the old compiler and its tests have since landed.
- 03, 05 and 06 describe a compiler with no floats, no octets and no narrow widths. All three stand.
- 28's narrow reader reads as unfinished. It is std-c today.
- 16's `avra_value_same` was taken out as unsound: do not bring a runtime walk of a box back for `==`.

## Read

35 of 35 files read whole. None left out.
