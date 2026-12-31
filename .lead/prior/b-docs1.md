# b-docs1: what 26 older documents already hold

Read 12-11 against the trunk at ccef034ee4. Nothing was built or run: "today" is from reading the source, and a row says so where only a run would prove it.

Short names. bR `benchmarks/README.md`, bRes `benchmarks/report/results.md`, seed `bootstrap/README.md`; under `docs/`: PS posix_substrate, PA prior_art, SL security_laws, PV STD_PROCESS_VISION,
BR BYTES_RUNTIME_DIFF, BS BYTES_SHAPE, EH EXTERN_HOST_SHAPE, QP sqlite probe_log, QS SQLITE_SYNTHESIS, QT SQLITE_TRAPS, QV SQLITE_VISION, SR STRING_REPRESENTATION, FT FOREIGN_TEXT_ADOPTION,
HF HTTP_FRAMING_LAWS, RS RESEARCH_process_state, RP RESEARCH_ptr_from_int, HD STD_HTTP_DESIGN, HR STD_HTTP_TYPED_ROUTES, PC PACKAGE_C_STANDARD. Skills: `.claude/skills/<name>/SKILL.md`.
In the code column a path with no package is under `packages/`.

## First

| # | What | Where | Today | Do |
|---|---|---|---|---|
| 1 | **avra3 never compares an `extern fn` with its C header.** A wrong width, a `double` for a `float`, or a variadic C fn is a wrong number with no word | PC:1668-1683, EH:129-149, :167-190 | LACKS. The reader exists (`std-c/src/header.av` `CPackage.declared`); in avra3, std-avra, std-native and std-build nothing calls it. The judge is in the old compiler (`std-avrac/src/compiler/item_c.av`, `item_externs.av`, `c_agree_test.av`) | Owed before the old compiler goes. One question a package, over `declared`; take the old judge's cases. `WISP2_TABLE:111` drops `externs` because "the compiler already reads the headers": true of the old compiler only |
| 2 | **avra3 does not refuse what cannot cross to C**: a record, list or map at a seat, or one answered; an extern that names a runtime row with other seats; a nullable at a row's seat | PC:507-522, :1464-1511, :1538-1552 | LACKS. `std-avra/src/lowers.av:1312` `host_row` answers none where a runtime row has the name, and turns any boxed value into a pointer (`crossing`, :1322). Searched std-avra for `host_seat`, `row_shape`, `.boxes`, variadic: nothing | Same slice as 1. The laws are written out, spelled as what is allowed, with the programs that broke both engines |
| 3 | **A `mut` seat of an extern** (C's `int*`) is not handed an address in avra3. `sqlite3_open_v2` has one, so `@std/sqlite` cannot open | PC:1230-1265 | LACKS, by reading: `hosted_rows` (`lowers.av:624`) marks every seat as no cell, and `handing` (:8038) expects the value handed back beside the answer, which C does not do. std-native still has the half that stores it (`llvm_emit.av:572`) | Owed before any sqlite program is built. Witness is written: `packages/width-witness`. The width must be read too: without it C's -1 reads 4294967295 |
| 4 | **`@resource(closer)`**, a handle of the OS closed by itself | RS:719-795, QS:378-402 (there `@free_with`) | LACKS. The mark is in `std-meta/src/meta.av:583` and the old compiler's `item_typed.av:340`; std-avra has no mention, so under avra3 the mark does nothing and nothing says so | Refuse it by name until built. `std-native/src/llvm.av:997` already lays out the closer table it needs |
| 5 | **A benchmark suite with one contract a row** exists, and `wisp2 measure` writes the contract again | bR:66-102, :141-185 | REDONE (wisp/03-measure.draft) | Take four things: a number is kept with its machine and toolchain; a machine with no kept number does not judge; a margin of its own for a noisy row; the limit seen to refuse on a planted row |
| 6 | **How fast the code we make is, beside Go, C and Rust** was recorded; the old compiler made that code | bRes:71-135, :189-341 | LACKS. `wisp/src/commands/bench.av:349` runs `build/avra`. Last recorded 11-24, of the old compiler | Run it once over avra3 before the old one goes: it is the only check that the new back half lost nothing. Start with fan-in (7.4x Go) and ping-pong (2.5x Go), red even then |
| 7 | **The seed is the old compiler.** A clone starts from `packages/cli` | seed:1-21 | PART. `wisp2/src/commands/seed.av` `OF = "packages/cli"`, and it asks `avra c` and `avra emit`, which avra3 does not have. Last made 12-08 | Owed for self-hosting. avra3 needs to say its C recipe and its code, or `seed` is to read both from the store |
| 8 | **Core alone makes a box**; a package's C answers words and addresses | PC:68-166, :1367-1371 | PART. Today's C keeps it; the check of C bodies is `wisp externs`, which asks the old compiler (`avra externs --json`) | Keep the law when `wisp` goes. A box made in a package's C leaks: 12 MB in 800,000 calls |
| 9 | **Two packages that define one C name** link in silence, the first winning | PC:1685-1694, :274-283 | LACKS, by reading: each package is an archive (`avra3/src/image.av` `archive`), and a linker takes the first that answers. `CPackage.defines()` lists the names, and nothing calls it | Small: compare the lists at the link. link/04 groups the same archives, so do it there |
| 10 | **The red-team and review skills name commands that are gone**: `make fuzz`, `make gate`, `make idioms`, eval beside native | red-team:22-31, review-round:106-162, feedback:116 | Stale: no `Makefile` stands, and avra3 has no evaluator | Rewrite the commands, keep the eight kinds of attack (red-team:28-68). The second engine's part is now warm beside fresh and two compilers alike (`wisp2 prove`) |

## C and the link

| What | Where | Built, measured, decided or refused | avra3 today | Owed |
|---|---|---|---|---|
| Typed link rows, no raw flags from a dependency | SL:693-774, PV:632-642 | Decided; the CVE it answers is 2018-6574 | HAS: `image.av` `manifest_words` makes `-L` and `-l` words, `std-c/src/way.av` `-I` and `-D`; no raw words | A key it does not read (`flags`, `frameworks`, `objects`) is dropped unsaid; no manifest has one today |
| The toolchain a declared input | SL:768-774, PV:1183-1203 | Planned | HAS for clang (`std-c/src/clang.av` `clang_path`, `clang_said`, by its stamp) | Archiver and `nm`: meta/12, in flight. REDONE in idea: the document's "reads, writes, hash" is the question engine |
| A manifest says what to link, never how it is built | PC:205-213, QP:90-107 | Decided 09-07 | HAS: std-c builds a package's `src/c` itself, every object kept | no |
| One object a file name, tree-wide | PC:252-272, :1696-1701 | Built; a case-only clash broke it | NOT NEEDED: objects are named by content | no |
| Our own C under `-Wall -Werror` | PC:222-227 | Built | LACKS: `way.av` `OPTIONS` has no warning words | One row of that table, for our C and not for vendored C |
| A text with a NUL is stopped at the crossing | PC:458-505, :613-629 | Measured on a shared Mac: 142 against 136 ns a call (128 octets); 25 us a megabyte | HAS: `std-native/src/llvm_emit.av` `crossing`, runtime `avra_str_crossing` | no |
| A seat with a length beside it is `Bytes` | PC:538-573 | Built; `string` there cut `"ab\0cd"` short | LACKS the check; it was the header keeper's | with First 1 |
| Two Avra declarations of one C fn agree | PC:1742-1771 near it | - | HAS: `std-avra/src/package.av:2189` | no |
| The evaluator's C caller: word frame, staging, `dlopen` | EH whole; PC:977-1290; PC:962-975 | Built for the old evaluator | NOT NEEDED: avra3 has no evaluator | If a generator is ever run without machine code (SPEED_PRIOR_ART ranked 6), this is its design, with four defects already found |
| An integer made a pointer | RP:103-168; BS:254-276 | Decided: a named fn, `ptr?`, never a cast; landed 09-06 | HAS: `avra_ptr_at`, `std-ir/src/rows.av:5011` | RP:245-252: a fn-pointer sentinel is safe only while C never calls it |
| Pointer to integer | RP:218-229 | Refused until something forces it | not offered | no |
| A migration must move who holds the value | PC:575-594 | Two cases found | law, no code | It applies to a text lent to `sqlite3_bind_text` |
| A symbol removed from the runtime breaks the seed | PC:775-786 | Paid once | NOT NEEDED: the kit holds its own copy of the C (`seed.av`) | no |
| Vendored sqlite compiled | QP:62-88 | 13 s CPU, 526 MB, 2.1 MB object, this Mac 09-05 | kept once by std-c | A cold build that reaches `@std/sqlite` pays 13 s in one clang; start it first |

## Values, text and memory

| What | Where | Built, measured, decided or refused | avra3 today | Owed |
|---|---|---|---|---|
| A string is a pointer to a counted box; short strings not stored inline | SR:19-32 | OWNER decided 09-05; inline refused | HAS: one runtime, `LANGUAGE_TYPES` in `std-avra/src/layouts.av` | Do not reopen |
| One copy of equal literals | SR:27 | Put off until a profile asks | not looked for | no |
| Box size by kind, `Bytes` among them; `Bytes` counted apart | BR:72-150, BS:279-299 | Built | HAS: `runtime/avra_runtime.c:1770`, :263 | no |
| Length read from the header, zero believed | SR:85-109, BR:116-150 | Built | HAS: `str_len`, :1755 | no |
| UTF-8 checked by the lead byte's range | BR:252-334 | Built | HAS: `utf8_bad_at`, :6153 | Reads one octet at a time; no time was ever taken |
| Foreign octets copied into a box, one fn | FT:79-104 | Designed; a negative length refused | HAS: `avra_bytes_adopted`, :5957; used at `std-sqlite/src/stmt.av:452` | no |
| Out of memory reads as an empty text | FT:113-121 | Found | not checked here | sqlite's column read is to ask the error code |
| No column lent without a copy | FT:149-166 | Refused | not offered | no |
| A C row that fails answers a negative or null, its reason a second row | BS:336-360 | Decided | HAS, same rows | no |
| `Result` in registers, not a box | QS:2116-2134 (ASK 15) | The one box left a cell read | HAS where each side is one word: `layouts.av` `result_layout` | Two-word sides are boxed still |
| `once fn` cache: cap of 256 and a scan | RS:848-852 | Found | HAS, better: it grows and is hashed, `avra_runtime.c:3005-3038` | no |
| No mutable global, ever; `once fn` over a `Cell` | RS:653-715, :817-826 | Decided; the name `Mut<T>` was proposed and `Cell<T>` kept | HAS: `once` in `avra.av:245` | no |
| A cell in the compiler only if clearing it changes no answer | RS:827-832 | Proposed, with GHC's and Go's history (:488-599) | PART: `living` and generators' cells; nothing clears them in a test | One row of `prove`: the same build with every held table dropped |
| State enters by the diagnostics first | RS:841-845 | GHC's history | not looked for | a reviewer's question |

## Processes and files of the machine

| What | Where | Built, measured, decided or refused | avra3 today | Owed |
|---|---|---|---|---|
| A command is words, never a shell line | PS:17-60, SL:88-117 | Decided, built | HAS: `std-process/src/process.av` `cmd`, `flag`, `path`, `after_options` | no |
| `posix_spawn`, signals reset, no descriptor leaked | PS:66-95, :154-221 | Built; about 1 ms a spawn (PS:1015) | HAS: `std-process/src/c/std_process.c:358-408` | On Linux the close-on-exec is set pipe by pipe; `close_range` is not used |
| A fork costs more as memory grows | PS:73 | From others' reports, no number of ours | avra3 forks for objects and pieces (`objects.av:153`) | SPEED_PRIOR_ART already holds the freeze, no gain |
| A child's end heard as an event, no turn of a clock | PC:801-805; PS:314-347 | Built | HAS: `exit_fd_of` (kqueue, pidfd), `heard_within` | no |
| Two orders, not a tuned wait: drain, then declare | PS:620-680 | Built | HAS: `ticked`, `graced` | no |
| Capture bounded, the bound tested while reading | PC:1374-1377, PA:1431-1460 | 1,002 octets kept, where 52 MB were | HAS: `landed`, `bite` | `std-c/src/clang.av` `finished` does not read `truncated`, though its words say a part is never an answer. Small |
| Output gathered once, not joined a piece | PC:1372-1373 | 64 MB: 0.97 -> 0.46 s | HAS for a run to its end (`gathered`, process.av:1324). A child pumped turn by turn joins text each turn (`took`, :780) | no |
| Output that is not text is told, never emptied | PC:753-757 (files: `IoError.NotText`) | Built for files | LACKS for children, by reading: `gathered` answers "" for output that is not UTF-8, and `took` drops a whole turn's output where a letter of several octets falls across two reads | A defect to file. Every user of `Command.start` has the second half; clang's words have the first |
| A small environment by name | SL:642-689, PS:686-751 | Built | HAS: `minimal`, `with_var`; clang runs in it, so no setting of the shell reaches an object | Generators are built and run in the whole environment (`generators.av:314`), and nothing records what they read of it |
| Race, parallel, scripted and planned runs | PV:1235-1263 | Built | HAS: process.av:1487-1657 | `scripted` would test avra3's clang and tool runs with no clang |
| A `cmd"…"` text, tools minted from a manifest | PV:1266-1317 | Planned v2 | LACKS | Waits, no ask |
| Rights sealed (Landlock, seccomp), rights compared across versions | SL:525-583, :608-629 | Planned | LACKS | Waits |
| A terminal handed to a child | PS:422-448 | Refused for v1 | LACKS | no |
| `defer`, `errdefer` | PV:1390 | Landed 09-05 in the old | HAS: `avra.av:354`, `lowers.av:2485` | no |
| "A model writes this API right first time" | PV:1529-1535, SL:1230-1236 | A bet, never measured | never measured | no |

## SQLite

`@std/sqlite` stands whole and was built by the old compiler. No document of December says avra3 built it (searched README, FRONT_END, MEANING, SPEED_PRIOR_ART); First 1, 3 and 4 stand before it.

| What | Where | Built, measured, decided or refused | Today | Owed |
|---|---|---|---|---|
| Vendored, never the machine's | QP:62-88, QV:414-419 | Decided: here 3.51.0 beside 3.53.4 | HAS: `vendor/`, its words in avra.toml | no |
| Defaults: foreign keys on, busy 5 s, no double-quoted strings | QS:429-489, QV:479-489 | Decided | HAS in avra.toml and `open.av`; the journal is left as found (`Journal.Keep`), where the paper wanted a write-ahead log | A choice made since, not a loss |
| How safe a write is, said at open | QT:232 | Built | HAS: `open.av:40-50` | no |
| Many writes in one transaction | QT:248 | 134x, this Mac 09-05 | a caller's to do | no |
| Write-ahead log on small writes | QT:249 | 4x, this Mac | offered | no |
| Statements kept and used again | QT:250, QS:112 | No number | not looked for | no |
| Empty path, `file:` path, NUL refused | QT T125, T130; PC:1637 | Built | HAS: `open.av:286`, `boundary.av` | no |
| No pool | QS:1538, :1983 | Refused | none | no |
| SQL checked while compiling, over a database in memory | QS:1931-1938, QV:250-380 | Planned v2 | LACKS in avra3 | It would be a question whose input is the schema's file |
| A decimal type | QV:509-513 | OWNER put off 09-05, a core value | LACKS | no |
| 174 traps, each with who must answer it | QT:1-277 | A checklist | suites by the old runner (`*_test.av`) | Port with the package, MEANING 196 |

## HTTP

Built by the old compiler in `std-http`, `std-http_message`, `std-http_session`. MEANING 134 (12-08) counts 57 red specs of std-http under the new front end, all the front end's own.

| What | Where | Built, measured, decided or refused | Today | Owed |
|---|---|---|---|---|
| Strict framing; every lenient reading refused | HF:13-17, :424-493 | Decided; 58 cases, each with its test (HF:719-782) | HAS: `frame.av`, `wire.av` | no |
| Every bound and deadline a field with a default | HF:784-843 | Built: line 8 KiB, head 64 KiB, 100 fields, body 1 MiB, head 10 s, idle 75 s | HAS: `frame.av:112` `Limits`, `server.av:116` `Timing` | no |
| HTTP/2 and its header packing | HF:495-670 | h2spec 2.6.0: 146 of 146 over TLS, 145 in the clear, and why the one is right | HAS: `h2.av`, `hpack.av` | `h2spec` ran by `make`; its row goes to std-http (`WISP2_TABLE:129`), no run by avra3 |
| A gigabyte up and down one connection | HF:566-587 | in 3 MB | program stands, `benchmarks/http/h2_gigabyte` | Run once under avra3: a leak shows there first |
| A body streamed | HF:694-699 | 1 GiB at a 2 MB peak; up, under 1 MB | HAS: `body.av`, `http.av` | no |
| Parser speed of others | HF:257-269 | pico 366, llhttp 279 ns a request | ours never set beside them here | no |
| The scanner's recipe: one class table, offsets, never slices | HF:306-329 | Written 09-06 | HAS in spirit for Avra itself: `std-syntax/src/c/scan.c`, 256 classes and skip rows | no |
| The client's interim answer | HF:778 | a gap, avra-8sb5.1.30.5 | Closed by reading: `client.av:411` passes 1xx over | HF row 54 is stale |
| Routes ranked by how narrow they are; overlap refused at start | HR:115-163 | Built, PR 1117 | HAS: `route.av:707` `route_faults`, a trie (:381) | Refusing at `check` waits on avra-8sb5.11.388 |
| A query read into a record | HR:68-72 | Built | HAS: `typed.av`, `from_keyed` | no |
| One typed format that both reads and prints a path | HR:17-63, :87-113 | Planned | LACKS; `"/ideas/{id: int}"` matches as plain text (HR:216-238) | Waits |
| An `api` block that makes server, client and tool | HD:42-66 | Planned | LACKS | Waits |
| Retries, replay, partial input: eight laws | HD:82-106 | Decided as laws | PART, not checked one by one | WIP_PROJECTS, services |

## Numbers of what we make, beside Go (the old compiler's code, `avra 0.0.1`)

| What | Where | Avra | Go | Machine |
|---|---|---|---|---|
| 10,000 messages, bounded | bRes:71-79 | 52.0 ns | 48.0 | AMD EPYC, 8 cores, Linux |
| Many senders to one | bRes:95 | 475 ns | 64.2 | same |
| A waiting task | bRes:117 | 5.1 kB | 2.6 | same |
| Ping-pong | bRes:135 | 772 ns | 314.5 | same |
| A task begun | bRes:157-158 | 276 ns | 489.8 | same |
| Map of texts, found, 1,000 | bRes:189-203 | 16.3 ns | 8.6 | Xeon 2.10 GHz, 4 cores |
| Map, removed, 1,000 | same | 71.4 ns | 40.2 | same |
| Map, built, 100,000 | same | 80.4 ns | 116.3 | same |

The target was 2x Go on time and 3x on memory a task, judged within one run (bR:162-185); ping-pong was red, 2.6x on the older machine.

## Tests and tools

| What | Where | Then | Today | Owed |
|---|---|---|---|---|
| A failed case prints only its name | QS:2161-2176 | true of the old runner | Mended: `@std/test` `same` says both values | no |
| A trap ends every later case | same | true | Mended: a child a case, `std-test/src/child.av:67`, `run.av:47` | no |
| A test alone in a process | PV:1314-1316 | Planned | HAS, the same code | no |
| Agreement of two engines is not rightness | PC:1174-1185 | 5.28e-315 from both | avra3 has one engine; two generations alike has the same blind spot | `prove` needs rows with the right answer written down |
| Search the makers of programs for callers, not only sources | PC:845-850 | A deletion list wrong three times of eight | the rule "search users before deleting" | no |
| Wall time on a shared machine measures the queue | PC:1431-1437 | one build 503 s and 12 s, CPU 12.4 both | work/01b counts instructions | Agrees with today's work |
| A bench that repeats its argument measures nothing | PC:631-636 | a false 385x | - | Take into `measure`: vary the input, work out the bandwidth |
| A refusal comes before the work | PC:1192-1204 | Five crashes | law | no |

## Corrections to what is written today

- `docs/2026_12_10_WISP2_TABLE.md:111` says the compiler reads the headers. avra3 does not (First 1).
- SPEED_PRIOR_ART.md: no row was found wrong by these documents; they hold few speed ideas, and none of the compiler's that it lacks.
- HF:778 (row 54) and the "gap" it names are closed in `std-http/src/client.av`.
- SR, FT and PC name `tools/externs.py`, `tools/vocab.sh`, `make`: `externs` is `packages/wisp/src/commands/externs.av` now and the Makefile is gone.

## Read

All 26 files of the list were read whole, to the last line. None is left unread.
