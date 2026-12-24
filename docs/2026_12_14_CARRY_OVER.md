# Carry-over audit: std-avrac -> avra3 (avra-9nv2)

Read-only audit, 2026-12-14, branch `pipeline-rebuild`. Old compiler: `packages/std-avrac` (+ `tools/`, wisp keepers).
New compiler (avra3): `std-avra`, `std-syntax`, `std-ir`, `std-engine`, `std-native`, `std-prelude`.

Status words: **kept** (behavior found, evidence quoted), **partial** (some of it, or a different/weaker law),
**missing** (behavior not found), **unchecked** (not verified; never assumed). Home = where it lands under the
per-feature design (avra-ajhn, CODING_GUIDELINES §15): one directory per feature holding grammar, typing, lowering,
refusals, idioms and specs. Note: avra3 today is stage files (`avra.av` grammar rows, `types.av`, `lowers.av`,
`package.av`), so even a "kept" row still owes its move into a feature directory.

Method. Features: grammar rule + lowering verb + typing grep in std-avra. Refusals: every old registered kind
(`"kind" | "summary" | Remedy` rows, plus kinds used in code without a row) compared by hand against the 336
voice strings of std-avra/std-syntax (`fn … -> AvraVoice`, `said_at`, `strays`). avra3 voices carry no kind
(`type AvraVoice = { said: string, help: string? = null, labels: List<AvraLabel> = [], cause: AvraCause }`,
items.av:58), so a match is by meaning. A row marked missing had no voice of that meaning in the scan.

Filed (children of avra-9nv2): avra-9nv2.1 kinds/remedies/goldens · .2 typing laws · .3 manifest laws ·
.4 annotation/collect laws · .5 absent features · .6 idiom engine · .7 keepers · .8 tests.

## Summary

| Group | kept | partial | missing | unchecked |
|---|---|---|---|---|
| 1. Language features (43 dirs) | 34 | 7 | 2 | 0 |
| 2a. Registered diagnostic kinds (372) | 62 | 30 | 254 | 26 |
| 2b. CLAUDE.md laws (49) | 12 | 10 | 10 | 17 |
| 3. Idiom rules + keepers (65 `rule`s, 36 style.*, 8 keepers) | 0 | 1 | 108 | 0 |
| 4. Mechanisms (35) | 13 | 10 | 7 | 5 |
| 5. Tests | — | — | 769 program tests -> 18 | — |

Biggest losses: (1) the diagnostic registry — kinds, help/fix remedies, goldens, `avra voices` — and with it ~254
laws whose refusal no avra3 voice says; (2) the idiom engine: no `rule` declaration in avra3's grammar, so all 65
rules and the baseline gate are gone; (3) the 769 eval==native program tests (avra3 has 18).

## 1. Language features

| old features/<name> | avra3 | where / evidence | home / task |
|---|---|---|---|
| annotations | partial | `@derive` in generated.av; `rule annotation` in avra.av; WRAP directives and mark laws absent | features/annotations · .4 |
| asset | partial | grammar only: `rule asset_ { shape: shape { "asset" ident (":" ty)? "=" str } }`; no lowering/typing, no `embed`/`provided` | features/asset · .5 |
| block | kept | `rule block`; `lower { sequence(…) }` | features/block |
| bool_lit | kept | `yes:"true" \| no:"false"` in primary; `const_bool` | features/bool_lit |
| bytes | kept | `Bytes` in types.av/lowers.av/layouts.av; prelude | features/bytes |
| cells | kept | `rule cell`, `lower { cell` | features/cells |
| closures | kept | `rule lambda`, `lower { closure`; voice "a lambda writes no binding it caught" | features/closures |
| collects | kept | `rule collect_`, `lower { collected(…)}`, collects_spec | features/collects |
| components | partial | `rule component_`, `component_body`, `instanced`; events/check/expand laws absent | features/components · .4 |
| consts | kept | `rule const_`, `lower { constant`, consts_spec | features/consts |
| ctxs | kept | `ctx_`/`ctx_set`/`ctx_read`, four ctx voices | features/ctxs |
| defers | kept | `lower { deferred`, `errdefer` in avra.av/lowers.av | features/defers |
| enums | kept | `rule enum_`, `variant`, coverage.av exhaustiveness | features/enums |
| expr_spine | kept | `rule binary`, `unary`, `postfix`, `lower { bin` | features/expr_spine |
| expr_stmt | kept | `rule plain` floor `(ctx_set / instance / assign)` | features/expr_stmt |
| floats | kept | `ToInt` in prelude.av and lowers.av | features/floats |
| fns | kept | `rule fn_` with `"mut"\|"static"\|"once"\|"extern"`, `lower { unit(…)}` | features/fns |
| formats | missing | no `Format`/typed-hole pattern in std-avra (`grep Format` 0 hits in lowers/types) | features/formats · .5 |
| grammar_lit | partial | `rule grammar_` / `grammar_d`, `token body … after: ["grammar"]`; no lowering verb, handled in package.av | features/grammar_lit · .5 |
| if_expr | kept | `rule if_`, `lower { branch` | features/if_expr |
| impls | kept | `rule impl_`, `trait_`, `lower { methods`, dyn voices | features/impls |
| ints | kept | `wrapping` in lowers.av | features/ints |
| let_stmt | kept | `rule let_`, let-else voice | features/let_stmt |
| lists | kept | `rule list`, `comp`, `lower { listed`, `comp_walk` | features/lists |
| loops | kept | `for_`, `while_`, `lower { loop`/`walk` | features/loops |
| maps | kept | `rule map`, `lower { mapped`, `map_entry`; "a map walks as key and value" | features/maps |
| modules | kept | imports.av, names.av, `rule use_` | features/modules |
| mutation | kept | `rule assign`, `lower { store`, seat voices | features/mutation |
| narrows | partial | dyn seat voices; no type-test pattern lowering found (`narrow` 0 in lowers.av) | features/narrows · .5 |
| nullable | kept | `coalesce`, `absence`, `forced`, `!`/`?` voices | features/nullable |
| quote | partial | `quote_`, `templated`, holes; quote PATTERNS (`type.quote_pat_*`) absent | features/quote · .5 |
| ranges | kept | `lower { ranged` | features/ranges |
| results | kept | `try_`, `catch_`, `lower { tried`/`caught_by` | features/results |
| select_expr | missing | grammar only (`rule select_ { … "@fair"? "select" … }`), no lowering/typing verb | features/select_expr · .5 |
| specs | kept | `spec_`/`given_`/`then_`, `sugar spec_block`, tested.av | features/specs |
| stmt_spine | kept | `rule program`/`stmt` | features/stmt_spine |
| str_lit | kept | `rule str`, `interpolated` token, `const_str` | features/str_lit |
| structs | partial | `type_`, `record`, `fields_defaulted`; `@sealed` law absent (only std-syntax hygiene "sealed"), spread laws absent | features/structs · .2 |
| sublang | kept | worded.av ("A BLOCK WORD'S BODY, READ AS WHAT IT MEANS") | features/sublang |
| tables | kept | `table_`, tabled.av, row-arity voice | features/tables |
| tasks | kept | `spawn_`, `within_`, task_law voices, parks.av | features/tasks |
| type_expr | kept | `rule ty`, `targs`, `fn_seat` | features/type_expr |
| when_expr | kept | `rule when_`, "a `when` that answers a value ends in a `_` arm" | features/when_expr |

## 2a. Registered diagnostic kinds

Every kind std-avrac registers or emits (file-name artifacts and `test.*` fixtures excluded). Home is filled only
for non-kept rows. Task: avra-9nv2.1 (the registry itself), .2 (type.*), .3 (manifest.*), .4 (annotation/collect),
.5 (flow/select/format/quote).

| kind | old summary | avra3 | evidence | home |
|---|---|---|---|---|
| `annotation.ambiguous` | a word an annotation wears names one thing: a fn or a trait, never both | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.answer` | an annotation answers an effect | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.callee` | an annotation names a fn or a trait | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.derive` | `@derive` names a trait that declares `derive` | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.derive_spelled` | `@derive(X)` is `@X`: a trait's word is its derive | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.generated_taken` | an annotation generates a name the file already declares | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.kind` | an annotation's kind is a word — `[A-Za-z0-9_-]+`, like `E1` | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.mark_twice` | a member's mark binds one marker among those its declaration's traits read | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.meta` | the compiler crosses `@std/meta`'s own shapes | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.reads_marker` | a trait reads fns a member may wear | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.receiver` | an annotation's first seat says what it takes | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.said` | an annotation refused this declaration | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.seats` | an annotation's arguments fill its seats | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.unimported` | a mark names a fn its file imports — the `use` shows where it comes from | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.unplaceable` | a hole was filled with something no seat can hold | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `annotation.unread_mark` | every mark is read by something that claims it | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.unsettled` | an annotation could not run | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.warning` | a declaration's warning, spoken at a use | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.worn_on` | an annotation is worn where its fn says it may be | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.wrap_bodiless` | a WRAP directive over a declaration with no body | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.wrap_kind` | a WRAP directive over a declaration that is neither a fn nor a method | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.wrap_mismatch` | a WRAP directive's wrapper signature does not match | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.wrap_missing` | a WRAP directive's `source` names no matching fn | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `annotation.wrap_static` | a WRAP directive's wrapper for a `static fn` is a method | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `c.hot_leaves_unmade` | the runtime's hot leaves are inlined where this compiler's LLVM has a clang | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.no_clang` | a package that holds C is built where a C compiler stands | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.refused` | the C a package holds is C the compiler takes | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.stopped` | a C compile finishes | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.undefined` | an extern a program calls is defined by what it links | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.unheld` | the blob a kept C answer names stands in the store | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.unleased` | a C blob the store holds is handed out | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `c.unplaced` | a C object has room to stand | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `collect_enum.empty` | a collected enum gathers at least one member | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect_enum.member` | a gathered member's record cannot be a variant's payload | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect_enum.scope` | an enum gathers its own file or package, never a closure | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect_enum.self` | a trait method taking `Self` answers `bool` to be delegated over members | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect_enum.tie` | two members of a collected enum share an order key | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect_enum.trait` | every member of a `collect enum E: T` implements `T` | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect_enum.variant` | two collected members would name the same variant | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.dense` | a `dense` order is not unique and gap-free from 0 | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.fields` | a collect's projection does not fill its type's fields exactly once | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.kind` | a collect names a declaration kind it does not gather | partial | "`${name}` is marked `@${mark}` and gathered as a `${want}`, but it is a `${have}`" | features/collects |
| `collect.not_a_list` | a collect's declared type is not a `List<T>` | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.not_a_record` | a collect's projected type has no fields | partial | "a collect makes each member as its settings project it — `as T { … }`" | features/collects |
| `collect.order` | a collection declares its order — `by …` | partial | "a collect orders its members by their names — `by it.name`; another key waits" | features/collects |
| `collect.order_key` | a collect's `by` key names no field its kind answers | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.order_mixed` | a collect's `by` column mixes int and string kinds | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.order_uncomparable` | a collect's `by` key is not a value a comparison can read | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.path` | a collect's `it` path is not in its kind's vocabulary | partial | "a collect's `it` wears its name and its mark, never `${name}`" | features/collects |
| `collect.proj_type` | a collect's projection disagrees with its declared element | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.scope` | a collect names an unknown scope | kept | "a collect gathers the members of its own package — `in self` — or of every package" | — |
| `collect.self_read` | a member reads its own collection while compiling | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `const.budget` | a const ran past its budget | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `const.cycle` | a const's value asks for its own type | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `const.form` | a computed const has no compile-time value form | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `const.param` | a const cannot read a run-time parameter | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `const.reach` | a const cannot read the world | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `const.trap` | a const trapped while settling | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `ctx.cached` | a cached fn reads only a context that compares by value | missing | no voice in std-avra/std-syntax (corpus scan) | features/ctxs |
| `ctx.kept` | a question kept for every process reads no context but the engine it is asked of | missing | no voice in std-avra/std-syntax (corpus scan) | features/ctxs |
| `ctx.required` | a required context is set before the program reads it | kept | "the context `${name}` is required, and nothing set it before it was read" | — |
| `ctx.unknown` | `ctx.name` reads a context, and no `ctx name` is declared | kept | "`ctx.${name}` reads a context, and no `ctx ${name}` is declared or imported here" | — |
| `ctx.unread` | a context's set is read by something it is in force over | kept | "`ctx ${name} = …` changes nothing: nothing it is in force over reads `ctx.${name}`" | — |
| `ctx.where` | a context is declared at a module's top level and set inside a body | kept | "`ctx ${name}: …` declares a context, and a context is declared at a module's top level" | — |
| `engine.store_unkept` | every answer is kept where the disk the store stands on takes the write | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `flow.arm` | an arm waits on a task, a list of tasks, a source or a timer | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.arm_binder` | an arm binds what its head hands over | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.broken` | an `@unbroken` fn lets no other task run | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.callback_pointer` | a callback under a cancel answers zero, and this one answers a pointer the C would follow | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.channel` | `channel` answers `@std/task.Channel` | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.end_arm` | a source that can end says what happens when it does | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.fresh_deadline` | a timer made inside a loop starts over each turn | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.guard_binder` | a guard is read before its arm's head | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.never_ends` | a bare `channel` ends only at `close()` | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.no_fate` | a handler that can fail must name a fate for its failure | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.produce` | `produce` answers `@std/task.Source` | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.quiet_never` | a `Quiet` beside `else` is never taken | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.select` | a `select` waits on its arms, top to bottom | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.spent_arm` | a list arm is taken once, so no loop holds it | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `flow.unbounded_cleanup` | a waiting `defer` needs its own `within` | kept | "this `${word}`'s body waits, and no `within` it writes bounds the wait" | — |
| `flow.yield` | `yield` sends into the producer it stands in | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `lex.error` | collides with the builtin kind | kept | std-syntax failures.av: "expected ${self.wanted(expected, …)}" | — |
| `loop.jump` | `break` and `continue` end a loop's turn, so a loop must enclose them | kept | "a `break` or a `continue` stands in a loop" | — |
| `loop.label` | a `break` or `continue` label is the name a `for` binds | partial | "a `break` or a `continue` ... names no loop" (labels refused, not bound) | features/loops |
| `lower.component_checked` | a component's `check` judged this instance | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `manifest.bad_budget` | a `[lifted]` row is a count of at least 1 — `steps` in instructions, `memory` in MiB | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.bad_name` | a package name is `@scope/name`, or one bare word for a program | partial | "`${package}` is one word…" (use-site only) | compiler package layer (not a feature) |
| `manifest.bad_opt_level` | `opt_level` is 0–3, s or z | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.bad_path` | a path dependency points at a package directory | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.bad_profile` | a profile name is `[a-z0-9_-]+` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.bad_tool_from` | a `[process.tools]` row comes from `path`, `env` or `abs` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.bad_version` | a version is semver: `MAJOR.MINOR.PATCH` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.borrowed_raw` | `[link.raw]` is the program's own — a dependency names what it needs, never how to link it | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.build_flag` | a `[build]` flag is `true` or `false` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.cycle` | packages do not depend in a cycle | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.duplicate_package` | one package name is one directory | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.header_unread` | a header a manifest names is one clang reads | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.header_word` | a `[link]` header is a path from the package root, or a system header `<name.h>` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.lib_name` | a `[lib] name` is the stem its package's name derives | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.link_flag` | a `[link]` flag is `true` or `false` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.link_name` | a `[link]` name row is one library's name, a word | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.link_option` | a `[link]` row names an object, a directory or a library — the option letter is the compiler's to write | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.name_mismatch` | a dependency calls itself what it was keyed as | kept | "the package placed as `${placed}` names itself `${named}`" | — |
| `manifest.no_manifest` | checking a directory needs it to be a package's root, the one its `avra.toml` stands in | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.no_name` | `[package]` names the package | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.no_package` | a manifest declares `[package]` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.no_source` | checking a root needs a `src/` directory or a program file directly in it | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.no_target` | running a package needs a `[bin]` or `src/main.av` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.no_version` | `[package]` gives a version | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.prelude_floor` | the prelude depends on nothing | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.refused_link_variable` | a `[link]` word's variable the compiler makes is made | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.self_dependency` | a package does not depend on itself | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.syntax` | the manifest is TOML the compiler reads | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.tool_abs_at` | an `abs` tool names its `at` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.tool_env_var` | an `env` tool names its `var` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unknown_key` | an unknown key is ignored with a warning | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unknown_process_key` | `[process]` takes only the keys it reads — a typo there is refused, never ignored | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unknown_section` | an unknown section is ignored with a warning | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unscoped_dependency` | a dependency is named `@scope/name` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unset_link_variable` | a `[link]` word's variable is set wherever the hole is not the whole word | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unspellable_name` | a package's name is one a `use` spells: its scope and name hold no `-` | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `manifest.unsupported_dependency` | only path dependencies resolve; registry and git forms wait on their transports | missing | package.av reads `avra.toml` rows leniently (`parse_toml(text).entries.find(…) else { return null }`), refuses none | compiler package layer (not a feature) |
| `parse.blockless_collect` | `collect` gathers what a block's statements leave | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `parse.expected` | the parse needed a token that is not there | kept | std-syntax failures.av: "expected ${self.wanted(expected, …)}" | — |
| `parse.leading_pipe` | a continuing operator ends the line it continues | missing | no voice in std-avra/std-syntax (corpus scan) | std-syntax (engine) |
| `parse.select_catchall` | a `select` has no catch-all | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `parse.select_mark` | a `select` reads one mark, `@fair` | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `parse.spread` | a field spread is written `..R` | missing | no voice in std-avra/std-syntax (corpus scan) | std-syntax (engine) |
| `resolve.block_word` | a block word is the file's alone — no type, fn or binding may wear it | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.duplicate_case` | a group names each case once | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.duplicate_fn` | two fns share one name | kept | "`${name}` is declared twice in this file — a name is one declaration" | — |
| `resolve.duplicate_in_module` | an exported name declares once in its module | kept | "`${name}` is exported by two files of this module" | — |
| `resolve.duplicate_type` | two types share one name | kept | "`${name}` is declared twice in this file" | — |
| `resolve.export_kind` | `export` marks a declaration — a fn, type, enum or trait | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.immutable` | assignment needs a `mut` binding | kept | "the binding it starts at is no `mut` one — a write lands only where `mut` says it" | — |
| `resolve.impl_member` | an `impl` block holds `fn` declarations only | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.import_clash` | an imported name clashes with one already visible | kept | "`${name}` is imported and declared in this file" / "imported twice" | — |
| `resolve.kept_apart` | a private name two files declare is each file's own | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.module_ambiguous` | a module is a directory OR a file, never both | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.nested_fn` | fn declarations live at the top level | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.nested_impl` | impl and trait blocks live at the top level | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.nested_spec` | a spec lives at the top level | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.nested_use` | use lines live at the top level | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.no_module` | a `use` names a module the package does not have | partial | "} — and no module of it declares `${name}`" | features/modules (namespace) |
| `resolve.not_a_dependency` | a `use` names a package this package's manifest does not depend on | partial | "no package `${package}` stands here" | features/modules (namespace) |
| `resolve.not_exported` | a `use` names an item the module does not export | kept | "`${named}` keeps `${name}` private" / "declares no `${name}`" | — |
| `resolve.package_form` | a package is `@scope.name` — two segments | kept | "`${package}` is one word, and a package is named by its scope and its name" | — |
| `resolve.place` | a mutation lands on a place — a name, a field, or an index | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.private_apart` | a test reads a private name its module declares once | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.receiver` | `self` names a method's receiver | kept | "`self` is read only inside a method — an `impl`'s fn" (avra.av strays) | — |
| `resolve.reexport_cycle` | a re-export never closes a package cycle | kept | "`${name}` is passed on in a circle" | — |
| `resolve.reexport_twice` | a module's surface names each name once | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.reexport_unreached` | a re-export names a declaration | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.unpackaged` | a `use` line needs a package root (an `avra.toml` above the file) | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `shape.identity_clash` | two variants of one type fold to one identity | missing | no voice in std-avra/std-syntax (corpus scan) | driver / store |
| `source.dangling` | a source's link leads to a file | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `source.missing` | a source the package lists stands there | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `source.not_text` | a source is UTF-8 text | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `source.refused` | a source is one the host gives to read | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `type.alias` | an alias names one type that is not itself | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `type.alias_copy` | a `mut` local copies a place — a write through it will not reach the place | partial | "`${name}` is ${met} while a call writes it" (seat-aliasing law, not F2106 copy warning) | features/mutation |
| `type.applied` | a type applied to arguments it does not take | kept | "`${t}` takes ${takes} type arguments, and this `impl` fills it with ${given}" | — |
| `type.binding` | an annotated binding holds what it declares | kept | same generic seat voice "this is ${left}, and ${right} is wanted here" | — |
| `type.binds_twice` | a pattern binds each name once | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.builtin_name` | an impl on a builtin type adds names, never changes one | missing | no voice in std-avra/std-syntax (corpus scan) | features/impls |
| `type.case` | a `then` answers a bool | missing | no voice in std-avra/std-syntax (corpus scan) | features/specs |
| `type.catch` | `catch` recovers a Result, arm by arm | kept | "`catch` answers what a `Result` holds where it failed, and this is `${t}`" | — |
| `type.cell_list` | `push`, `set_at` and `taken_at` need a cell holding a list | missing | no voice in std-avra/std-syntax (corpus scan) | features/cells |
| `type.cell_map` | `put` needs a cell holding a map | missing | no voice in std-avra/std-syntax (corpus scan) | features/cells |
| `type.chain` | `?.` reaches into a nullable | kept | "`${avra_shown(t)}` may be absent, and a value that may be absent has no member" | — |
| `type.coalesce` | `??` answers a nullable with a value of its type | missing | no voice in std-avra/std-syntax (corpus scan) | features/nullable |
| `type.coalesce_never` | `??` on a value that is never absent | unchecked | — | features/nullable |
| `type.code_hash_named` | `code_hash` hashes a declared fn, named where it is called | kept | "`code_hash` hashes a declared fn, named where it is called" | — |
| `type.component_body` | a component's body is what one trait says a body is | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_check` | a component's `check` answers `List<Diagnostic>` | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_default` | a member's default reads only its component's plain inputs | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_event` | an instance hears the events its component declares | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_expand` | a component's `expand` answers the code an instance becomes | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_format` | a `Format` head is `@std.meta`'s pattern type | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_head` | the brace after an instance's head opens the instance's block | partial | "a `with` changes fields, and a child instance stands only in the block…" | features/components |
| `type.component_row` | a repeated row that keeps state wears a key | partial | "`${child}` stands in no list of `${parent}`" | features/components |
| `type.component_twice` | a template reads each of its instance's fields once | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.const_pattern` | a bare name in a pattern compares to a const of that name — and says so where it ends a match | partial | const_patterns.av reads a const in a pattern; the warning voice is absent | features/consts |
| `type.const_seat` | a `const` seat is filled by a value that settles at compile time | missing | no voice in std-avra/std-syntax (corpus scan) | features/consts |
| `type.contract_write` | a method writes only under a `mut fn` contract | kept | "`${name}` writes `self`, and only a `mut fn` writes its receiver" | — |
| `type.defer` | `defer` drops its body's answer — a `Result` there would fail unheard | missing | no voice in std-avra/std-syntax (corpus scan) | features/defers |
| `type.defer_inert` | `defer` runs a call or a block — a bare value does nothing | missing | no voice in std-avra/std-syntax (corpus scan) | features/defers |
| `type.derive_contract` | a trait's `derive` takes one declaration and answers `List<Directive>` | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `type.duplicate_field` | a struct's fields have distinct names | kept | std-syntax `distinct: ["word"]` on field: "`${n.name}` is given twice — a name stands once among its siblings" | — |
| `type.duplicate_param` | a fn's parameters have distinct names | kept | `distinct: ["bound"]` on param (same voice) | — |
| `type.embed_file` | `embed` answers a file's text — the file stands there and is UTF-8 | missing | no voice in std-avra/std-syntax (corpus scan) | features/asset |
| `type.embed_literal` | `embed` reads a file named in the source — its path is a literal, written where it is called | missing | no voice in std-avra/std-syntax (corpus scan) | features/asset |
| `type.embed_place` | `embed` reads inside its own package, through no link | missing | no voice in std-avra/std-syntax (corpus scan) | features/asset |
| `type.enum_all` | `all` lists an enum whose variants carry nothing | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.enum_decl` | an enum declares at least one variant, each named once | partial | `distinct: ["word"]` on variant; empty enum not refused | features/enums (patterns) |
| `type.enum_payload` | an enum payload holds a value | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.errdefer` | `errdefer` runs when the enclosing fn fails, so it needs one that can | missing | no voice in std-avra/std-syntax (corpus scan) | features/defers |
| `type.extern_header` | an extern its package's C headers declare wears the header's seats and answer — their count, widths, signs and pointers | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `type.extern_unheaded` | an extern of a package that names C headers is one they declare, or a runtime row | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `type.extern_value` | an extern fn is a C symbol, not a value — wrap it to hand it around | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `type.fail` | `fail` raises on a Result fn's failure channel | missing | no voice in std-avra/std-syntax (corpus scan) | features/results |
| `type.force` | `!` insists on a nullable | partial | "`!` reads what a nullable holds, and this value is laid out `${l}`" (layout, not type) | features/nullable |
| `type.format` | a format pattern reads text — a `string` or a `Bytes` | missing | no voice in std-avra/std-syntax (corpus scan) | features/formats / str_lit |
| `type.format_parse` | a typed hole parses through a type that reads text | missing | no voice in std-avra/std-syntax (corpus scan) | features/formats / str_lit |
| `type.format_repeat` | one name binds one span | missing | no voice in std-avra/std-syntax (corpus scan) | features/formats / str_lit |
| `type.format_shape` | two holes need a literal between them to be split | missing | no voice in std-avra/std-syntax (corpus scan) | features/formats / str_lit |
| `type.fraction_pattern` | a number pattern matches an `int` | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.guard_value` | `guarded` is lowered where it is called — handed on uncalled it would run nothing | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `type.handle_cycle` | a value that ends by its type's `defer` cannot hold itself | missing | avra-35ol.57.167; `Handle` is gone | features/impls |
| `type.host_absence` | a runtime row's seat takes no absence — core's C reads every pointer it is handed | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `type.host_fn` | a host fn defines the symbol its name spells — its seats and its answer are words and pointers a host hands over, plain | partial | "`${name}` is left to the host here as `${shown}`… a symbol names one fn" | features/fns (extern/host) |
| `type.host_seat` | a `mut` host seat wears a cell C may write, and is handed a local | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `type.identity_field` | an identity's field is a Cell, or another identity | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.impl` | an impl block serves one declared type | missing | no voice in std-avra/std-syntax (corpus scan) | features/impls |
| `type.infer_result` | `Result<T, _>` infers its failure type from a `fail` or `?` its fn contains | partial | "`?` hands a failure or an absence on, so it stands in a fn that answers a `Result`" | features/results |
| `type.interp_absent` | an interpolation hole prints a value that is there | missing | no voice in std-avra/std-syntax (corpus scan) | features/formats / str_lit |
| `type.interp_hole` | an interpolation hole prints as a scalar or string | kept | "`${t}` cannot stand in a string's hole — a hole shows text, a number or a truth" | — |
| `type.is_bind` | a payload `is` binds only in an `if` condition | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.isolated` | an `isolated` seat takes a fn that shares nothing with its caller — a lambda capturing no identity, a declared fn, or an `isolated` parameter | missing | no voice in std-avra/std-syntax (corpus scan) | features/tasks (+ select) |
| `type.kept_arm` | a kept arm answers one of what its collect holds | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `type.lacks` | only a record lacks a field — each once, and none it declares | partial | "`${t}` declares no field `${name}`" | features/structs |
| `type.lambda` | a lambda's parameters, body, and captures obey the closure laws | kept | "`${path}` is written, and `${name}` is a binding the lambda caught" | — |
| `type.let_else` | `let v? =` asks a nullable; its `else` must leave | kept | "a path through this `else` goes on past it, and the `let` holds nothing there" | — |
| `type.let_pattern` | a destructuring `let` stands inside a block | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `type.list` | a comprehension walks a list | kept | "`${t}` cannot be walked — a `for` walks a list, a map or bytes" | — |
| `type.list_element` | a list's elements share one type | missing | no voice in std-avra/std-syntax (corpus scan) | features/lists, maps |
| `type.list_pattern` | a list pattern matches a list | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.list_scalar` | a list holds scalars for now | missing | no voice in std-avra/std-syntax (corpus scan) | features/lists, maps |
| `type.map_entry` | a map's entries are the prelude's `Entry` | missing | no voice in std-avra/std-syntax (corpus scan) | features/lists, maps |
| `type.map_key` | a map's keys are one type of key | kept | "a map's keys are a type of key — text, a word, or a record…" | — |
| `type.map_value` | a map's values share one type | missing | no voice in std-avra/std-syntax (corpus scan) | features/lists, maps |
| `type.marks_named` | `marks` asks after a declared fn, named where it is called | kept | "`marks` and `marked` ask after a declared fn or trait" | — |
| `type.match` | `match` chooses over an enum, every variant exactly once | kept | coverage.av: "`${holder}` misses `${witness}`" | — |
| `type.match_opt` | the `v?`/`null` arms ask a nullable | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.member_pattern` | `.V as r` takes a gathered variant whole, as its member's record | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `type.method` | a method call resolves through the receiver's impl | kept | "`${name}` is called on a `dyn ${trait_name}` value, and `${trait_name}` declares no method" | — |
| `type.mismatch` | an operand has the wrong type | kept | "this is ${left}, and ${right} is wanted here — the two cannot be one" | — |
| `type.mixed_bitwise` | a run of bitwise operators uses one operator | missing | no voice in std-avra/std-syntax (corpus scan) | features/expr_spine |
| `type.mut_fn` | `mut fn` marks a method — it lives in an impl or a trait | kept | "`${name}` writes `self`, and only a `mut fn` writes its receiver" | — |
| `type.mut_fn_unused` | `mut fn` on a method that never writes | missing | no voice in std-avra/std-syntax (corpus scan) | features/mutation |
| `type.named` | a named type stands over one written shape | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.named_arg` | a named argument writes a seat its callee declares, once — only a declared fn's, method's or static's seats have names | kept | "the seat `${name}` is filled twice" / "no seat is named `${name}`" | — |
| `type.narrow` | a type pattern narrows a `dyn` to a type that implements its trait | partial | dyn voices: "`${t}` has no `impl ${of}`, which a `dyn ${of}` seat takes" | features/enums (patterns) |
| `type.not_offered` | a lambda takes a record seat's fields by name, and only the fields it offers | unchecked | — | features/closures |
| `type.once_fn` | a `once` fn takes no arguments and answers a value the runtime owns | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns |
| `type.or_binds` | every alternative of an `or` arm binds the same names at the same types | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.orphan` | an impl lives in its type's package, or its trait's | kept | "an `impl` of `${t}` for `${ty}` stands in neither's package" | — |
| `type.param_default` | a default fills a plain seat whose type names no type parameter, after every seat without one, and its seat accepts it | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns |
| `type.pattern` | a pattern fits the shape it tests: a variant of the enum, with exactly its payloads, or a literal of the type | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.place` | a mutation needs a mut place | missing | no voice in std-avra/std-syntax (corpus scan) | features/mutation |
| `type.plan_residual` | a filter over a whole relation hands its rows to a call with no index narrowing it | missing | no voice in std-avra/std-syntax (corpus scan) | features/tables |
| `type.plan_scan` | a relation a census counts past the floor is scanned whole for a compare no index answers | missing | no voice in std-avra/std-syntax (corpus scan) | features/tables |
| `type.plans_mismatch` | a planned lookup files by its field's own type | missing | no voice in std-avra/std-syntax (corpus scan) | features/tables |
| `type.propagate` | `?` passes absence to the caller | kept | "`?` carries on what a nullable or a `Result` holds, and this is `${t}`" | — |
| `type.provided_kind` | `provided` names its kind — the file's octets do not choose it | missing | no voice in std-avra/std-syntax (corpus scan) | features/asset |
| `type.quote_hole` | a hole takes what its seat takes | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_meta` | a `quote` answers a `@std.meta` value, which this program does not load | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_hole` | a `quote` pattern's hole names a fresh variable, not a written expression | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_mixed` | a `quote` pattern's binder is used at both a code seat and a name seat | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_run` | two run holes with nothing between them — no scan can split them | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_seat` | a `quote` pattern's hole cannot bind at this seat — an embedded name/binder hole, or an arm hole | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_shape` | a `quote` pattern matches one node — one statement, no arms | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_subj` | a `quote` pattern reads code — a `Code`, not this subject's type | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.quote_pat_type` | a `quote` pattern takes no hole in type position yet | missing | no voice in std-avra/std-syntax (corpus scan) | features/quote |
| `type.receiver` | a writing method is called on a `mut` place | kept | "`${arg}` fills a seat that writes through it, and a seat that writes is filled by a `mut` place" | — |
| `type.record_pattern` | a record pattern names the subject's record and its fields | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.registry_hole` | a hole under two or more answering arms forgets the next variant — spell them, or write `rest` | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.return` | `return` answers the enclosing fn | kept | "this `return` answers no value, and its fn answers one" | — |
| `type.row_shape` | an extern that names a runtime row wears the row's shape — its seat count, and the box each pointer seat reads | partial | "`${rule}` calls the runtime row `${row}`, which its mark does not name" (verb rows, not extern decls) | features/fns (extern/host) |
| `type.sealed` | a sealed type is built and rewritten in the module that declares it | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.seat` | a `mut` seat is handed a `mut` place, one root per seat | kept | "`${name}` is a seat, and a seat is written along a path from it, never replaced whole" | — |
| `type.seat_unused` | a `mut` seat the fn never writes through | missing | — | features/mutation |
| `type.seed_ring` | a seed at need never starts from a seed that starts from it | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `type.shift_count` | a shift count is between 0 and 63 | missing | no voice in std-avra/std-syntax (corpus scan) | features/expr_spine |
| `type.slot_shadows` | an instance's block names its component's slot before a component of that name | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.spread` | a spread places another record's fields | partial | "a record literal's spread or handler is not lowered yet" (a defect, laws absent) | features/structs |
| `type.spread_dead` | a field written before a spread that carries it is overwritten | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_field` | a spread carries only fields the literal's type declares, same types | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_generic` | a spread literal builds a record that takes no type parameters | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_list` | a list literal spreads lists | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_map` | a map literal spreads maps | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_missing` | a spread literal's entries cover every field without a default | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_nullable` | a spread source is never null | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_seat` | a `..` argument fills a seat that takes the rest of the arguments | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.spread_value` | a literal's spread is a record of the literal's own type or a subset | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.state_seat` | a `state` seat is a free fn's — a method has no caller's cell to reach | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.static_fn` | `static fn` marks a method with no receiver — a plain fn needs no mark | kept | "`${name}` is a `static fn` of `${head.name()}`, called on its name" | — |
| `type.static_name` | a `static fn` and a variant of the same type cannot share a name | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.struct_fields` | a literal provides each declared field exactly once | kept | "the field `${name}` is given no value, and it has no default" | — |
| `type.struct_scalar` | a struct field holds a value | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.struct_targs` | a literal's written type arguments pin the record's parameters | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.syntax_action` | a named grammar's action names a fn of its own module, with its arity | missing | no voice in std-avra/std-syntax (corpus scan) | features/sublang |
| `type.task_escape` | a task is joined by the block that spawned it | kept | "a task cannot outlive the block that spawned it" | — |
| `type.to_int` | a float's rounding answers the prelude's `ToInt` | missing | no voice in std-avra/std-syntax (corpus scan) | features/floats |
| `type.tparam` | a declaration's type parameters are fresh, distinct names | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns |
| `type.trait` | an impl-for answers every trait method, exactly | partial | "a `dyn ${trait_name}` box over `${t}` calls `${name}`, and `${t}` writes no `${name}`" | features/impls |
| `type.trait_member` | a trait names each member once | partial | `distinct` voice; not checked for trait members | features/impls |
| `type.unbranched` | a value of an @unbranched type is read, never chosen by | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.unknown` | a type annotation names no known type | kept | "`${name}` names no type — no declaration this program reads declares it" | — |
| `type.unknown_prop` | a property name nothing answers to | kept | "`${owner}` has no member `${name}`" | — |
| `type.unreachable_arm` | an arm after one that takes every value never runs | kept | coverage.av: "this arm is never reached — `${taker!}` above binds" | — |
| `type.variadic` | a `..` seat is the last, a plain list, and takes the arguments a call leaves, by position | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns |
| `type.variant_arity` | a variant carries exactly what it declares | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.variant_lit` | a `.variant` literal builds the enum the site expects | missing | no voice in std-avra/std-syntax (corpus scan) | features/enums (patterns) |
| `type.when_arms` | a `when` ends on its one `_` arm | kept | "a `when` that answers a value ends in a `_` arm" | — |
| `type.with_struct` | `with` copies a struct value | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.within` | `within` answers its block or the deadline it ran past | kept | "a `within`'s limit is a span" / "fails with `@std/time`'s `TimedOut`" | — |
| `annotation.derive` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/annotations |
| `block.parse` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | std-syntax (engine) |
| `build.command_failed` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.diagnosed` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.emit_failed` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.empty` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.failed` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.link_failed` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.module_unreadable` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.not_closed` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.object_gone` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.unpublished` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `build.wasm_unsupported` | (kind used in code, no registry row) | unchecked | driver/C/store layer: not audited against avra3 (std-native, wisp2, std-c) | driver / store |
| `collect.dense` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.fields` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.kind` | (kind used in code, no registry row) | partial | "`${name}` is marked `@${mark}` and gathered as a `${want}`, but it is a `${have}`" | features/collects |
| `collect.not_a_list` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.not_a_record` | (kind used in code, no registry row) | partial | "a collect makes each member as its settings project it — `as T { … }`" | features/collects |
| `collect.order_key` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.order_mixed` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.order_uncomparable` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.order` | (kind used in code, no registry row) | partial | "a collect orders its members by their names — `by it.name`; another key waits" | features/collects |
| `collect.path` | (kind used in code, no registry row) | partial | "a collect's `it` wears its name and its mark, never `${name}`" | features/collects |
| `collect.proj_type` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `collect.scope` | (kind used in code, no registry row) | kept | "a collect gathers the members of its own package — `in self` — or of every package" | — |
| `collect.self_read` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/collects |
| `language.defect` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | std-syntax (engine) |
| `list.rests` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/lists, maps |
| `lower.code_hash_const` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `lower.entry_only` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `lower.host_fn_answers` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `lower.host_fn_shadows` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `lower.host_fn_twice` | (kind used in code, no registry row) | kept | "`${symbol}` is answered here and in `${file.shown()}`" | — |
| `lower.host_fn_unasked` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `lower.host_fn_unhosted` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/fns (extern/host) |
| `lower.library_runs` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `lower.no_projection` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `nullable.if_null_ternary` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/nullable |
| `resolve.builtin_type` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.hole_bound` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.nested_type` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.paired` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.reserved` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/modules (namespace) |
| `resolve.runtime_binding` | (kind used in code, no registry row) | kept | "`${n.name}` is a run-time binding of the top level — a fn body sees declarations" | — |
| `resolve.unresolved` | (kind used in code, no registry row) | kept | "`${n.name}` is not defined — nothing in scope declares it" | — |
| `resolve.use_before_def` | (kind used in code, no registry row) | partial | "`${n}` is read before any binding of it was lowered" (a lowering defect, not a law) | features/modules (namespace) |
| `type.alias` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `type.coalesce` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/nullable |
| `type.component_named_head` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.component_setting` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/components |
| `type.defer` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/defers |
| `type.format` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/formats / str_lit |
| `type.list` | (kind used in code, no registry row) | kept | "`${t}` cannot be walked — a `for` walks a list, a map or bytes" | — |
| `type.match` | (kind used in code, no registry row) | kept | coverage.av: "`${holder}` misses `${witness}`" | — |
| `type.method_value_writes` | (kind used in code, no registry row) | kept | "a method that writes its receiver is not a value" | — |
| `type.method` | (kind used in code, no registry row) | kept | "`${name}` is called on a `dyn ${trait_name}` value, and `${trait_name}` declares no method" | — |
| `type.must_use` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `type.mut_fn` | (kind used in code, no registry row) | kept | "`${name}` writes `self`, and only a `mut fn` writes its receiver" | — |
| `type.named` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/structs |
| `type.seat` | (kind used in code, no registry row) | kept | "`${name}` is a seat, and a seat is written along a path from it, never replaced whole" | — |
| `type.spread` | (kind used in code, no registry row) | partial | "a record literal's spread or handler is not lowered yet" (a defect, laws absent) | features/structs |
| `type.trait` | (kind used in code, no registry row) | partial | "a `dyn ${trait_name}` box over `${t}` calls `${name}`, and `${t}` writes no `${name}`" | features/impls |
| `type.type_value` | (kind used in code, no registry row) | missing | no voice in std-avra/std-syntax (corpus scan) | features/type_expr (shared typing) |
| `type.unknown` | (kind used in code, no registry row) | kept | "`${name}` names no type — no declaration this program reads declares it" | — |
| `type.verb_value` | (kind used in code, no registry row) | partial | "`${name}` is a verb of …" | features/type_expr (shared typing) |

Old F-codes seen in std-avrac source (projected codes): F0100 F1002 F2000 F2013 F2030 F2031 F2039 F2040 F2048
F2056 F2057 F2075 F2088 F2092 F2106 F3000 F3005 F3012 F3023 F3105 F4000 F4099 — avra3 has no code projection
(no `F[0-9]{4}` in std-avra/src outside tests): missing, avra-9nv2.1.

## 2b. Laws in CLAUDE.md "Rules" the old compiler enforced

| law | avra3 | evidence | home / task |
|---|---|---|---|
| Layering core -> grammar -> features -> compiler; features never import features | missing | avra3 has no feature dirs (stage files) | avra-ajhn |
| `_ ->` over a registry counts answering arms (F2040, `rest ->`) | missing | `rest ->` spelled 39 files in avra3, nothing enforces it; no F2040 voice | features/enums · .2 |
| `is .Variant` on a registry enum; `make vocab` curated table | missing | tools/vocab.sh reads only packages/std-avrac (57 refs) | .7 |
| EXEMPTION LAW: `// LICENSED I<n>` read by `make idioms` | missing | idioms keeper gone | .6 |
| Node facts in side tables keyed by typed ids | unchecked | — | — |
| Slot seed computed like its updates | unchecked | — | — |
| Shared facts answered from the program store | partial | std-engine store; per-body tables not audited | — |
| Ask a binding, never a name | unchecked | — | — |
| Body typed under its signature | unchecked | — | — |
| Copied template spans are origin offsets | partial | hygiene_spec, generated.av | — |
| A read wears the type of what is read | unchecked | — | — |
| `unify` binds, `accepts` records (one door `agreed`) | partial | one seat voice "this is ${left}, and ${right} is wanted here" | features/type_expr |
| Every pointer carries a header | kept | runtime C shared; std-native rides.av | — |
| A cell wears its binding's declared type | unchecked | — | — |
| Closure capturing its owner is a cycle (disarmed) | unchecked | — | — |
| Stream ends because peer is gone / loop bounded by what it asked | unchecked | library laws (std-ui/std-crud), not compiler | — |
| One derivation alive at a time | unchecked | std-engine | — |
| A value its hooks capture is an identity; copy forks (F2106) | partial | seat-alias voice "`${name}` is ${met} while a call writes it"; F2106 copy warning absent | features/mutation · .2 |
| Parameter is borrowed | partial | std-native/memory.av mentions borrow; witness features/fns/tests/borrowed_params not ported | .8 |
| Fn type carries its seats' contract (SeatMark) | kept | "a fn that writes through a seat fills no seat that promised not to write"; `settled` in avra.av | — |
| Type-migration lifetime promise | unchecked | — | — |
| Settled aggregate is static data | kept | immortal/static in lowers.av, rides.av | — |
| `avra` shim / AVRA_CWD | unchecked | CLI | — |
| A pointer seat names its box (RtSig.boxes, F2084) | missing | no row-box check found | features/fns · .2 |
| `extern fn` with body defines symbol; host-fn laws | partial | "is answered here and in" kept; unasked/unhosted/shadows/answers missing | features/fns · .2 |
| A row's answer is the row's | partial | verb-row voice only ("calls the runtime row … which its mark does not name") | .2 |
| Runtime row borrows its arguments | unchecked | C | — |
| Name opaque at a seat, transparent at a read (`type`/`alias`) | kept | `("type" \| aliased:"alias")` in rule type_ | — |
| Continuing operator trails; closer never continues | kept | avra.av header: "A line ends a statement where the line law lets it" | — |
| Value rides a pointer is its declaration's answer | unchecked | — | — |
| Encoding spends the empty value; `T??` second absence (`Gone`) | unchecked | no `Gone` in avra3 | — |
| Flat concatenation boundary / hash forgets payload (fp_run_spliced, fp_tag_once) | partial | code_hash.av replaces fingerprints; rules absent | .6 |
| Identity assigned late re-keys (contained/rooted) | missing | no `contained` in avra3 | .5 |
| Guard at every crossing (NUL) | unchecked | library | — |
| Runtime is a library | kept | shared runtime | — |
| Frame never skips a guard (probe-stack) | kept | std-native/src/c/llvm_wrapper.c | — |
| `@std/*` is the toolchain's; prelude is the floor (F4018) | partial | prelude used by std-avra; F4018 manifest law missing | .3 |
| Test reads its module's private names (`resolve.private_apart`, `kept_apart`) | missing | — | features/modules · .2 |
| Sealed type built where declared | missing | std-avra 0 hits for `sealed` | features/structs · .2 |
| Every diagnostic a registered kind + help/fix + golden | missing | AvraVoice has no kind; no Suggestion | .1 |
| Renderer never drops a label | unchecked | AvraVoice has labels | .1 |
| Remedy names a form that parses (`avra voices`) | missing | remedies.av only in std-avrac | .1 |
| Lint counts what doctrine counts | unchecked | — | — |
| Map order is insertion order; map walks paired | kept | "a map walks as key and value — `for k, v in m` binds both" | — |
| Every comma list takes a trailing comma | kept | `% ","?` throughout avra.av | — |
| Run of templates has no expression position (F2085) | partial | "a `\${…}` hole standing as `${seat}` takes no `${t}`" | features/quote |
| `==` compares by value, derived | kept | "`==` compares by value — a value whose every part does" | — |
| Lowering verb vocabulary; mint law | kept | `lower { verb }` registry: "no verb `${v}` is registered"; "a register was minted while …" | — |
| defer frame is its statement list | kept | `deferred`, errdefer in lowers.av | — |

## 3. Idiom rules and keepers

| rule | source | avra3 | evidence | home |
|---|---|---|---|---|
| `compiler.refusal_assembled` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.helpless_refusal` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.helpless_warning` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.foreign_declaration_named` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.cell_get_copy` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.bool_of_defaulted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.text_of_defaulted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.int_of_defaulted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.bits_of_defaulted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.elems_of_defaulted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.entries_of_defaulted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.read_emptied` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.uncounted_refusal` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.diagnostics_uncounted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.diagnostics_length_uncounted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.voices_uncounted` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.if_start_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.loop_start_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.arm_end_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.region_end_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.loop_cond_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.loop_end_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.scope_enter_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.scope_exit_raw` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.interned_int` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.interned_str` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.interned_opt` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.interned_list` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.interned_map` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.interned_res` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.hand_sized_index` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.filled_by_arena_count` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.stmt_index_walk` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.raw_body_scan` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.bracket_ritual` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.duplicated_message` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.duplicated_literal` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.repeated_projection` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.direct_test_workspace` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.fixed_tmp_path` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.marker_spliced` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.fn_field_pinned` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.setting_read_by_hand` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.engine_context_set` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.concat_regrown` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.bucket_regrown` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `compiler.distinct_by_position` | std-avrac `rule` in packages/std-avrac/src/compiler/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/compiler/idioms.av |
| `closures.pronoun_lambda` | std-avrac `rule` in packages/std-avrac/src/features/closures/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/closures/idioms.av |
| `enums.bool_variant_match` | std-avrac `rule` in packages/std-avrac/src/features/enums/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/enums/idioms.av |
| `enums.bool_variant_match_negated` | std-avrac `rule` in packages/std-avrac/src/features/enums/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/enums/idioms.av |
| `grammar_lit.comma_list_open` | std-avrac `rule` in packages/std-avrac/src/features/grammar_lit/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/grammar_lit/idioms.av |
| `if_expr.when_ladder` | std-avrac `rule` in packages/std-avrac/src/features/if_expr/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/if_expr/idioms.av |
| `lists.last_index` | std-avrac `rule` in packages/std-avrac/src/features/lists/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/lists/idioms.av |
| `lists.bool_comprehension_list` | std-avrac `rule` in packages/std-avrac/src/features/lists/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/lists/idioms.av |
| `lists.bool_comprehension_range` | std-avrac `rule` in packages/std-avrac/src/features/lists/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/lists/idioms.av |
| `lists.removed_at_front` | std-avrac `rule` in packages/std-avrac/src/features/lists/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/lists/idioms.av |
| `loops.push_loop` | std-avrac `rule` in packages/std-avrac/src/features/loops/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/loops/idioms.av |
| `loops.branched_push_loop` | std-avrac `rule` in packages/std-avrac/src/features/loops/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/loops/idioms.av |
| `loops.index_walk` | std-avrac `rule` in packages/std-avrac/src/features/loops/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/loops/idioms.av |
| `loops.flag_loop` | std-avrac `rule` in packages/std-avrac/src/features/loops/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/loops/idioms.av |
| `nullable.let_else_guard` | std-avrac `rule` in packages/std-avrac/src/features/nullable/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/nullable/idioms.av |
| `nullable.nullable_flag_local` | std-avrac `rule` in packages/std-avrac/src/features/nullable/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/nullable/idioms.av |
| `specs.refusal_uncounted_contains` | std-avrac `rule` in packages/std-avrac/src/features/specs/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/specs/idioms.av |
| `structs.index_compared` | std-avrac `rule` in packages/std-avrac/src/features/structs/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/structs/idioms.av |
| `structs.id_indexed` | std-avrac `rule` in packages/std-avrac/src/features/structs/idioms.av | missing | avra3 grammar has no `rule` decl (`rule decl` alternatives: fn_ type_ enum_ trait_ impl_ const_ ctx_ asset_ component_ collect_ grammar_d) | features/structs/idioms.av |
| `style.accumulator_declaration` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.arm_duplicates_sibling_answer` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.bool_comprehension` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.dead_parameter` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.dedupe_union_fold` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.derive_file_not_alone` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.disjunctive_refusal_test` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.doc_run_stolen` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.duplicated_literal` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.early_answer_mint` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.encoding_empty_field_dropped` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.evaluated_payload_chain` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.fold_as_flag` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.free_state_verb` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.hand_rolled_scan` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.head_plus_tail_build` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.mark_by_construction` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.mutable_slot_not_cell` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.name_generalization` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.named_type_representation_check` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.pack_unpack_one_table` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.per_decl_walk_asks_stmt` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.positional_boundary_unspelled` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.refusal_uncounted_contains` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.registry_catchall` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.repeated_unwrap` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.restrlen_loop` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.same_scope_borrow` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.seen_shape_vs_seat_shape` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.span_anchor_incomplete` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.statement_value_ritual` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.unmutated_mut` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.unwritable_spelling_key` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.value_if_ladder` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.whole_table_scan` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |
| `style.wrong_payload_count_pattern` | DOGFOODING/CLAUDE.md registry | missing | no implementation in tree (tools/idioms.py removed; grep of packages/ and tools/ finds the name only in prose) | the owning feature's idioms.av |

| keeper | avra3 | evidence | task |
|---|---|---|---|
| `make vocab` (tools/vocab.sh) | missing | reads `packages/std-avrac` only; no Makefile in tree (`ls Makefile`: no such file) | .7 |
| `make fingerprints` (tools/fingerprints.py) | missing | reads `packages/std-avrac`, `std-relation`; Python (owner: no Python) | .7 |
| `make externs` (wisp externs.av) | missing | reads `packages/std-avrac` | .7 |
| `make voices` / `avra voices` (compiler/dev/remedies.av, witnesses.av) | missing | lives in std-avrac only | .1 |
| `make idioms` / `tools/idioms.baseline` (397 lines) | missing | baseline names std-avrac/cli sites; avra3 has no `check --baseline` | .6 |
| `avra rules` / rule table | missing | no `rule` decl in avra3 | .6 |
| wisp keepers.av `.Make` rows (fingerprints, vocab, layers, externs, voices, witnesses, …) | missing | every `.Make` row needs a Makefile the tree no longer has | .7 |
| `item-parse` keeper (`.Wisp("item_parse")`) | partial | wisp command exists; target compiler not audited | .7 |

## 4. Mechanisms

| mechanism | avra3 | evidence | home / task |
|---|---|---|---|
| LanguageFeature component + collection (features/mod.av, compose.av) | partial | declarative rule rows in one `syntax` (avra.av) with `types:`/`lowers:` constraints; not per-feature dirs | avra-ajhn |
| Coherence check of composed grammar (coherence.av) | partial | std-syntax conflicts.av / coverage.av | — |
| Value protocol `@derive(ValueProtocol)` (core/protocol.av) | missing | avra3 reads syntax views, no protocol | n/a or avra-ajhn |
| Lowering verb vocabulary (emit.av, core/lowering.av) | kept | `lower { … }` verb registry | — |
| IR curated vocabulary + exhaustive consumers | kept | std-ir ins.av, ir_roles.av | .7 for keeper |
| Memory pass: borrowed seats, standing regs | partial | std-native/memory.av; witnesses not ported | .8 |
| Exhaustiveness (match coverage) | kept | coverage.av "`${holder}` misses `${witness}`" | — |
| Registry-hole F2040 | missing | — | .2 |
| Declaration table (decls.av, decl_rows.av) | kept | facts.av `Declared` rows | — |
| Namespace weak prelude binding (namespace.av) | partial | names.av/imports.av; weak binding unchecked | — |
| Places / path copy law (places.av) | partial | place voices; path_copy_law unchecked | — |
| Sealed law (sealed.av) | missing | — | .2 |
| Static fold (statics.av) | kept | immortal statics | — |
| Task law (task_law.av) | kept | task_law_spec, "a task cannot outlive the block that spawned it" | — |
| Unification / mono worklist (unify.av, worklist.av) | partial | reached.av, generic_layout_spec | — |
| Crossing / meta boundary rows (crossing.av) | partial | meta_literal.av | .4 |
| Fix / Rewrite (fix.av), rule component (rule.av), fact_rule.av | missing | — | .6 |
| Read set of `state` (read_set.av), repeated-row law (repeated.av) | unchecked | — | .4 |
| Projections derive (projections.av) | unchecked | — | — |
| Node grammar / node print / scaffold (node_*.av) | partial | std-syntax lossless tree + printing (fmt) | — |
| Pipeline-as-value (pipeline.av) | unchecked | — | — |
| Values representation (values.av) | kept | layouts.av | — |
| Variants construction (variants.av, variant_builder.av) | kept | `lower { variant` | — |
| Contexts lowered (core/contexts_lowered.av) | kept | `context_read`/`context_set` | — |
| Endings: answer_exit/fail_exit/unwound_exit (core/endings.av) | kept | unwind_spec, `leave` | — |
| Equality derive (core/equality.av) | kept | equality_spec | — |
| Fingerprints (core/fp.av, fingerprint.av) | partial | code_hash.av | — |
| Hygiene (core/hygiene.av) | kept | hygiene_spec, std-syntax scoping.av | — |
| Remarks (core/remarks.av) | unchecked | — | — |
| Seeds / settled_alone / once (core) | partial | once_spec | — |
| Dyn boxes (core/dyn_boxes.av) | kept | dyn voices, dyn_spec | — |
| Format scan (core/format_scan.av) | missing | — | .5 |
| Quote match / quote_pat (core) | missing | — | .5 |
| Bypass audit (features/bypass.av) | unchecked | — | — |
| Diagnostics renderer/goldens (diagnostics/) | missing | — | .1 |

## 5. Tests

Totals: std-avrac 464 spec/test files, 577 `spec`, 10333 `then`, 769 program tests (`.expected`/`.refuses`/`.verdict`).
avra3: std-avra 536 spec / 1406 then (77 files), std-syntax 137/431, std-engine 74/304, std-native 7/36, std-ir 4/6,
std-prelude 0; program tests 18 (std-avra 2, std-engine 10, std-prelude 6). Task avra-9nv2.8.

| old dir | spec files | `then` | program tests | avra3 counterpart |
|---|---|---|---|---|
| annotations | 7 | 190 | 27 | generated_spec, decls_quote_spec |
| asset | 0 | 0 | 1 | — |
| block | 3 | 29 | 2 | avra_spec / lowers_spec (no dedicated spec) |
| bool_lit | 2 | 9 | 0 | avra_spec / lowers_spec (no dedicated spec) |
| bytes | 3 | 146 | 8 | lowers_spec (part) |
| cells | 1 | 24 | 11 | lowers_spec (part) |
| closures | 11 | 478 | 18 | method_values_adversarial_spec (part) |
| collects | 1 | 105 | 46 | collects_spec |
| components | 23 | 499 | 22 | instances_spec, companion_spec |
| consts | 4 | 109 | 17 | consts_spec, unwritten_consts_spec |
| ctxs | 1 | 6 | 6 | contexts_spec |
| defers | 3 | 106 | 9 | defer_reads (program) |
| enums | 9 | 482 | 37 | coverage_spec, equality_spec (part) |
| expr_spine | 13 | 754 | 20 | lowers_spec (part), types_spec (part) |
| expr_stmt | 2 | 14 | 3 | avra_spec / lowers_spec (no dedicated spec) |
| floats | 0 | 0 | 2 | lowers_spec (part) |
| fns | 15 | 850 | 52 | calls_spec, seats_spec, returns_spec, once_spec |
| formats | 3 | 203 | 6 | — |
| grammar_lit | 4 | 35 | 2 | — |
| if_expr | 4 | 26 | 5 | avra_spec / lowers_spec (no dedicated spec) |
| impls | 14 | 720 | 39 | dyn_spec |
| ints | 0 | 0 | 1 | lowers_spec (part) |
| let_stmt | 3 | 111 | 5 | avra_spec / lowers_spec (no dedicated spec) |
| lists | 17 | 429 | 40 | listed_spec |
| loops | 3 | 81 | 9 | lowers_spec (part) |
| maps | 4 | 142 | 43 | lowers_spec (part) |
| modules | 1 | 86 | 0 | imports_spec, names_spec, hygiene_spec |
| mutation | 4 | 90 | 15 | places_spec, seats_spec |
| narrows | 1 | 14 | 5 | dyn_spec (part) |
| nullable | 7 | 427 | 29 | widen_spec (part) |
| quote | 8 | 149 | 22 | decls_quote_spec, holes_adversarial_spec |
| ranges | 1 | 14 | 2 | lowers_spec (part) |
| results | 4 | 85 | 10 | lowers_spec (part) |
| select_expr | 1 | 77 | 12 | — |
| specs | 3 | 98 | 1 | specs_spec, tested_spec |
| stmt_spine | 5 | 39 | 1 | avra_spec / lowers_spec (no dedicated spec) |
| str_lit | 2 | 58 | 17 | avra_spec / lowers_spec (no dedicated spec) |
| structs | 20 | 535 | 28 | layouts_spec, identity_spec (part) |
| sublang | 3 | 73 | 1 | worded_speed_spec |
| tables | 3 | 98 | 2 | tabled_spec |
| tasks | 5 | 68 | 43 | tasks_spec, task_law_spec, within_spec, parks_spec, unwind_spec |
| type_expr | 2 | 48 | 1 | types_spec, types_adversarial_spec |
| when_expr | 2 | 27 | 3 | avra_spec / lowers_spec (no dedicated spec) |
| features/tests (shared) |       20 | 321 |       40 | — |
| core/ | 40 | 377 | 3 | std-syntax/std-engine/std-ir/std-native specs (different shape) |
| grammar/ | 9 | 165 | 1 | std-syntax/std-engine/std-ir/std-native specs (different shape) |
| compiler/ | 169 | 1869 | 101 | std-syntax/std-engine/std-ir/std-native specs (different shape) |
| diagnostics/ | 3 | 46 | 1 | std-syntax/std-engine/std-ir/std-native specs (different shape) |
| language/ | 0 | 0 | 0 | std-syntax/std-engine/std-ir/std-native specs (different shape) |
| testing/ | 1 | 21 | 0 | std-syntax/std-engine/std-ir/std-native specs (different shape) |
