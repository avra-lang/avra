# THE LAWS OF THE OLD COMPILER, AND WHAT AVRA3 DOES WITH EACH

12-11, by CHECK. 1,511 programs built by the shared builder (92219531344f): 1,230 of tools/program-refusals, 281 written for the
kinds of docs/DIAGNOSTICS.md. Again: `~/.avra/check-lane/laws/rest.sh`, then `laws.pl`.

| Verdict | Means |
|---|---|
| HAS | every case of it is refused. The words were not compared, so a case may be refused for another reason |
| PORT | a case of it passes a build, crashes, or could not be judged |
| DROP | nothing of it applies to avra3; why is in the row |

**A build judges what the program reaches.** A case that passes may hold its mistake in an item nothing reads, where a
build may rightly be silent. Those are judged again by `avra3 check` once the check stack is built; until then PORT says "not shown
held", not "wrongly accepted".

## Mend first

1, 2 and `@must_use` were each run by itself and are wrong whatever `check` will say (`~/.avra/probes/ops/run.sh`); the rest
rests on the cases of the sweep.

| | What | Ticket |
|---|---|---|
| 1 | Ordinary programs reach LLVM as bad code: `n < Count(9)` over a named int, `xs.fold(null, …)`, `"AB".char_code()`, a call of a value that is no fn | avra-8sb5.10.356 |
| 2 | A trailing block is not held to its seat: a `fn(int) -> int` answers text | avra-8sb5.10.357 |
| 3 | `@sealed` and `@must_use` mean nothing | avra-8sb5.10.358 |
| 4 | An extern is held to nothing: its C header, what can cross, a runtime row's shape | avra-8sb5.10.355 |
| 5 | A const that traps, runs past a budget or reads the world is not refused | avra-8sb5.10.360 |

Then: manifests .359 (28 kinds, none held), valid programs refused .364, declarations .361, collects and annotations .362, bodies .363.
Already held, against the old documents: a generic fn nobody calls is judged (`x.uncalled_generic`).

## Each law

DROP 10 HAS 77 PORT 232; false 134 of 296

| Law | Verdict | Cases | One that shows it, or why | What it says |
|---|---|---|---|---|
| `annotation.ambiguous` | HAS | 1 refused |  | a word an annotation wears names one thing: a fn or a trait, never both |
| `annotation.answer` | PORT | 2 passes | `w_annotation_answer` | an annotation answers an effect |
| `annotation.callee` | PORT | 3 not run | `net_off_a_value_is_not_an_annotation_fn` | an annotation names a fn or a trait |
| `annotation.derive` | PORT | 3 not run | `w_derive_no_derive` | `@derive` names a trait that declares `derive` |
| `annotation.derive_spelled` | PORT | 1 not run | `wit:annotation.derive_spelled` | `@derive(X)` is `@X`: a trait's word is its derive |
| `annotation.generated_taken` | PORT | 2 passes, 1 refused | `net_off_a_twin_naming_any_other_written_binding_is_refus` | an annotation generates a name the file already declares |
| `annotation.kind` | PORT | 1 not run, 1 passes | `w_annotation_kind` | an annotation's kind is a word — `[A-Za-z0-9_-]+`, like `E1` |
| `annotation.mark_twice` | PORT | 1 not run | `wit:annotation.mark_twice` | a member's mark binds one marker among those its declaration's traits read |
| `annotation.meta` | DROP | 1 not run, 1 passes | no crossing to check: a tool is a program built against the same `@std/meta` | the compiler crosses `@std/meta`'s own shapes |
| `annotation.reads_marker` | PORT | 1 passes | `wit:annotation.reads_marker` | a trait reads fns a member may wear |
| `annotation.receiver` | PORT | 6 passes, 2 refused | `net_off_a_same_named_user_record_cannot_counterfeit_the` | an annotation's first seat says what it takes |
| `annotation.said` | PORT | 1 not run, 4 passes | `net_off_cross_with_their_own_kinds_the_receiver_apart` | an annotation refused this declaration |
| `annotation.seats` | PORT | 7 passes, 7 refused | `annotation_argument_unfit_runs_nothing` | an annotation's arguments fill its seats |
| `annotation.unimported` | PORT | 1 not run | `wit:annotation.unimported` | a mark names a fn its file imports — the `use` shows where it comes from |
| `annotation.unplaceable` | PORT | 1 not run, 1 passes | `w_annotation_unplaceable` | a hole was filled with something no seat can hold |
| `annotation.unread_mark` | PORT | 7 passes | `mark_unread_own` | every mark is read by something that claims it |
| `annotation.unsettled` | DROP | 1 not run, 5 passes, 3 refused | a tool is a program; what it dies of is said by the build that ran it | an annotation could not run |
| `annotation.warning` | PORT | 1 passes | `wit:annotation.warning` | a declaration's warning, spoken at a use |
| `annotation.worn_on` | PORT | 1 passes | `wit:annotation.worn_on` | an annotation is worn where its fn says it may be |
| `annotation.wrap_bodiless` | PORT | 1 passes | `net_off_a_wrap_over_a_declaration_with_no_body_is_refuse` | a WRAP directive over a declaration with no body |
| `annotation.wrap_kind` | PORT | no case |  | a WRAP directive over a declaration that is neither a fn nor a method |
| `annotation.wrap_mismatch` | PORT | 1 crashes, 2 refused | `net_off_a_wrap_whose_wrapper_adds_mut_fn_to_a_reading_me` | a WRAP directive's wrapper signature does not match |
| `annotation.wrap_missing` | PORT | 1 passes | `net_off_a_wrap_whose_source_declares_no_fn_of_the_annota` | a WRAP directive's `source` names no matching fn |
| `block.parse` | HAS | 1 refused |  | a sublanguage block parses by its grammar |
| `build.command_failed` | PORT | 2 passes, 1 refused | `wasm_core` |  |
| `build.failed` | DROP | 3 refused | the old builders are gone: a rule's shape makes its node | a builder rejected its captures |
| `collect.dense` | HAS | 2 refused |  | a `dense` order is not unique and gap-free from 0 |
| `collect.fields` | PORT | 2 passes | `gather_fields` | a collect's projection does not fill its type's fields exactly once |
| `collect.kind` | PORT | 2 passes | `gather_kind` | a collect names a declaration kind it does not gather |
| `collect.not_a_list` | HAS | 2 refused |  | a collect's declared type is not a `List<T>` |
| `collect.not_a_record` | HAS | 2 refused |  | a collect's projected type has no fields |
| `collect.order` | PORT | 2 passes | `gather_order` | a collection declares its order — `by …` |
| `collect.order_key` | PORT | 2 passes | `gather_order_key` | a collect's `by` key names no field its kind answers |
| `collect.order_mixed` | PORT | 2 passes | `gather_order_mixed` | a collect's `by` column mixes int and string kinds |
| `collect.order_uncomparable` | PORT | 2 passes | `gather_order_uncomparable` | a collect's `by` key is not a value a comparison can read |
| `collect.path` | PORT | 2 passes | `gather_path` | a collect's `it` path is not in its kind's vocabulary |
| `collect.proj_type` | HAS | 2 refused |  | a collect's projection disagrees with its declared element |
| `collect.scope` | PORT | 2 passes | `gather_scope` | a collect names an unknown scope |
| `collect.self_read` | PORT | 2 passes | `decl_collect_self_read` | a member reads its own collection while compiling |
| `collect_enum.empty` | PORT | 4 passes, 1 refused | `collect_enum_names_no_trait` | a collected enum gathers at least one member |
| `collect_enum.member` | PORT | 2 passes | `gather_enum_member` | a gathered member's record cannot be a variant's payload |
| `collect_enum.scope` | PORT | 2 passes | `gather_enum_scope` | an enum gathers its own file or package, never a closure |
| `collect_enum.self` | PORT | 2 passes | `w_collect_enum_self` | a trait method taking `Self` answers `bool` to be delegated over members |
| `collect_enum.tie` | PORT | 2 passes | `gather_enum_tie` | two members of a collected enum share an order key |
| `collect_enum.trait` | PORT | 1 passes | `collect_enum_member_unimplemented` | every member of a `collect enum E: T` implements `T` |
| `collect_enum.variant` | PORT | 2 passes | `gather_enum_variant` | two collected members would name the same variant |
| `const.budget` | PORT | 4 passes, 1 refused | `const_over_budget` | a const ran past its budget |
| `const.cycle` | PORT | 1 crashes, 2 passes, 4 refused | `decl_const_cycle` | a const's value asks for its own type |
| `const.form` | PORT | 2 crashes, 3 passes, 1 refused | `const_fn_escapes` | a computed const has no compile-time value form |
| `const.param` | HAS | 3 refused |  | a const cannot read a run-time parameter |
| `const.reach` | PORT | 4 passes, 1 refused | `const_reach` | a const cannot read the world |
| `const.trap` | PORT | 7 passes, 3 refused | `const_loop_fn` | a const trapped while settling |
| `ctx.cached` | HAS | 1 refused |  | a cached fn reads only a context that compares by value |
| `ctx.kept` | PORT | 1 passes | `ctx_kept_untold` |  |
| `ctx.required` | PORT | 3 passes, 3 refused | `ctx_required_dyn` | a required context is set before the program reads it |
| `ctx.unknown` | HAS | 1 refused |  | `ctx.name` reads a context, and no `ctx name` is declared |
| `ctx.unread` | PORT | no case |  | a context's set is read by something it is in force over |
| `ctx.where` | HAS | 2 refused |  | a context is declared at a module's top level and set inside a body |
| `flow.arm` | HAS | 3 refused |  | an arm waits on a task, a list of tasks, a source or a timer |
| `flow.arm_binder` | HAS | 4 refused |  | an arm binds what its head hands over |
| `flow.broken` | PORT | 9 passes | `unbroken_await` | an `@unbroken` fn lets no other task run |
| `flow.callback_pointer` | PORT | no case |  | a callback under a cancel answers zero, and this one answers a pointer the C would follow |
| `flow.channel` | HAS | 2 refused |  | `channel` answers `@std/task.Channel` |
| `flow.end_arm` | PORT | 1 passes | `wit:flow.end_arm` | a source that can end says what happens when it does |
| `flow.fresh_deadline` | PORT | no case |  | a timer made inside a loop starts over each turn |
| `flow.guard_binder` | HAS | 2 refused |  | a guard is read before its arm's head |
| `flow.never_ends` | PORT | no case |  | a bare `channel` ends only at `close()` |
| `flow.no_fate` | HAS | 7 refused, 9 taken | `no_fate_other_file` | a handler that can fail must name a fate for its failure. Said by the TYPES (`component.default_unfit`): `worker` leaves `dead` to a letter that fits `E = never` alone. No law reads the name `dead`, and no mark says it (owner 12-23, 12-27). THREE CASES WERE RE-WORDED, NOT MENDED: `no_fate_other_file`, `no_fate_other_package` and `wit:flow.no_fate` wrote `dead: string? = null`, their author's own word that it may be left out; those texts stand as `builds_fate_optional_file`, `_package` and `_library`, taken, their print pinned. std's own `worker` is pinned by four `worker_fate_*` refused and two `builds_worker_fate_*` taken (avra-35ol.57.236) |
| `flow.produce` | HAS | 2 refused |  | `produce` answers `@std/task.Source` |
| `flow.quiet_never` | PORT | no case |  | a `Quiet` beside `else` is never taken |
| `flow.select` | PORT | 1 passes, 6 refused | `select_nothing_waits` | a `select` waits on its arms, top to bottom |
| `flow.spent_arm` | HAS | 2 refused |  | a list arm is taken once, so no loop holds it |
| `flow.unbounded_cleanup` | HAS | 4 refused |  | a waiting `defer` needs its own `within` |
| `flow.yield` | PORT | 2 passes | `yield_unenclosed` | `yield` sends into the producer it stands in |
| `language.defect` | DROP | no case | the old grammar engine's own fault; `@grammar` refuses such a rule where it is declared | the language definition itself is defective |
| `lex.error` | PORT | 1 passes, 2 refused | `net_off_a_doubled_says_both_true_things_the_bad_one_and` | a character or string the lexer cannot accept |
| `loop.jump` | PORT | 1 crashes, 2 passes, 3 refused | `jump_comprehension` | `break` and `continue` end a loop's turn, so a loop must enclose them |
| `loop.label` | HAS | 3 refused |  | a `break` or `continue` label is the name a `for` binds |
| `lower.code_hash_const` | PORT | no case |  | a const's value holds no code hash — at compile time the program is only what the const reaches |
| `lower.component_checked` | PORT | 6 passes, 2 refused | `check_calls_held` | a component's `check` judged this instance |
| `lower.entry_only` | PORT | 4 passes | `module_runs_statement` | run-time statements belong to the entry file |
| `lower.host_fn_answers` | PORT | 1 not run, 1 passes | `host_fn_answers` | a bodiless extern is answered by the package that names it, or by the program's own |
| `lower.host_fn_shadows` | PORT | 2 passes | `host_fn_shadows` | a host fn's name is no symbol the platform already defines |
| `lower.host_fn_twice` | PORT | 2 passes | `host_fn_twice` | a host fn's name is a symbol, and a symbol has one body in a program |
| `lower.host_fn_unasked` | PORT | 1 not run, 1 passes | `host_fn_unasked` | a dependency's host fn is a program's export only when the program's own sources import that dependency |
| `lower.host_fn_unhosted` | PORT | 1 not run, 1 passes | `host_fn_unhosted` | a dependency's host fn names the host that calls it, so a build exports it only beside that host |
| `lower.library_runs` | HAS | 1 refused |  | a package with no program runs no statements |
| `lower.no_projection` | PORT | 2 passes, 2 refused | `w_answer_named_nullable` | the program's answer has no text projection |
| `manifest.bad_budget` | PORT | 2 passes | `manifest_bad_budget` | a `[lifted]` row is a count of at least 1 — `steps` in instructions, `memory` in MiB |
| `manifest.bad_name` | PORT | 2 passes | `manifest_bad_name` | a package name is `@scope/name`, or one bare word for a program |
| `manifest.bad_opt_level` | PORT | 2 passes | `manifest_bad_opt_level` | `opt_level` is 0–3, s or z |
| `manifest.bad_path` | PORT | 1 passes | `wit:manifest.bad_path` | a path dependency points at a package directory |
| `manifest.bad_profile` | PORT | 2 passes | `manifest_bad_profile` | a profile name is `[a-z0-9_-]+` |
| `manifest.bad_tool_from` | PORT | 2 passes | `manifest_bad_tool_from` | a `[process.tools]` row comes from `path`, `env` or `abs` |
| `manifest.bad_version` | PORT | 2 passes | `manifest_bad_version` | a version is semver: `MAJOR.MINOR.PATCH` |
| `manifest.borrowed_raw` | PORT | 1 not run, 1 passes | `w_manifest_borrowed_raw` | `[link.raw]` is the program's own — a dependency names what it needs, never how to link it |
| `manifest.build_flag` | PORT | 1 passes | `wit:manifest.build_flag` | a `[build]` flag is `true` or `false` |
| `manifest.cycle` | PORT | 1 passes | `wit:manifest.cycle` | packages do not depend in a cycle |
| `manifest.duplicate_package` | PORT | 1 passes | `wit:manifest.duplicate_package` | one package name is one directory |
| `manifest.header_unread` | PORT | 1 passes | `wit:manifest.header_unread` | a header a manifest names is one clang reads |
| `manifest.header_word` | PORT | 2 passes | `manifest_header_word` | a `[link]` header is a path from the package root, or a system header `<name.h>` |
| `manifest.lib_name` | PORT | 2 passes | `manifest_lib_name` | a `[lib] name` is the stem its package's name derives |
| `manifest.link_flag` | PORT | 2 passes | `manifest_link_flag` | a `[link]` flag is `true` or `false` |
| `manifest.link_name` | PORT | 1 passes | `wit:manifest.link_name` | a `[link]` name row is one library's name, a word |
| `manifest.link_option` | HAS | 2 refused |  | a `[link]` row names an object, a directory or a library — the option letter is the compiler's to write |
| `manifest.name_mismatch` | PORT | 1 passes | `wit:manifest.name_mismatch` | a dependency calls itself what it was keyed as |
| `manifest.no_manifest` | PORT | no case |  | checking a directory needs it to be a package's root, the one its `avra.toml` stands in |
| `manifest.no_name` | HAS | 2 refused |  | `[package]` names the package |
| `manifest.no_package` | HAS | 2 refused |  | a manifest declares `[package]` |
| `manifest.no_source` | PORT | no case |  | checking a root needs a `src/` directory or a program file directly in it |
| `manifest.no_target` | PORT | no case |  | running a package needs a `[bin]` or `src/main.av` |
| `manifest.no_version` | PORT | 2 passes | `manifest_no_version` | `[package]` gives a version |
| `manifest.prelude_floor` | PORT | 1 passes | `wit:manifest.prelude_floor` | the prelude depends on nothing |
| `manifest.self_dependency` | PORT | 2 passes | `manifest_self_dependency` | a package does not depend on itself |
| `manifest.syntax` | PORT | 2 passes | `manifest_syntax` | the manifest is TOML the compiler reads |
| `manifest.tool_abs_at` | PORT | 2 passes | `manifest_tool_abs_at` | an `abs` tool names its `at` |
| `manifest.tool_env_var` | PORT | 2 passes | `manifest_tool_env_var` | an `env` tool names its `var` |
| `manifest.unknown_key` | PORT | 1 passes | `wit:manifest.unknown_key` | an unknown key is ignored with a warning |
| `manifest.unknown_process_key` | PORT | 2 passes | `manifest_unknown_process_key` | `[process]` takes only the keys it reads — a typo there is refused, never ignored |
| `manifest.unknown_section` | PORT | 1 passes | `wit:manifest.unknown_section` | an unknown section is ignored with a warning |
| `manifest.unscoped_dependency` | PORT | 2 passes | `manifest_unscoped_dependency` | a dependency is named `@scope/name` |
| `manifest.unset_link_variable` | HAS | 2 refused |  | a `[link]` word's variable is set wherever the hole is not the whole word |
| `manifest.unsupported_dependency` | PORT | 2 passes | `manifest_unsupported_dependency` | only path dependencies resolve; registry and git forms wait on their transports |
| `parse.blockless_collect` | HAS | 1 refused |  | `collect` gathers what a block's statements leave |
| `parse.expected` | HAS | 4 refused |  | the parse needed a token that is not there |
| `parse.leading_pipe` | HAS | 1 refused |  | a continuing operator ends the line it continues |
| `parse.select_catchall` | PORT | 1 passes | `wit:parse.select_catchall` | a `select` has no catch-all |
| `parse.select_mark` | HAS | 1 refused |  | a `select` reads one mark, `@fair` |
| `parse.spread` | HAS | 2 refused |  | a field spread is written `..R` |
| `resolve.block_word` | PORT | 1 not run, 3 passes | `w_block_word` | a block word is the file's alone — no type, fn or binding may wear it |
| `resolve.builtin_type` | PORT | 2 passes | `decl_resolve_builtin_type` | a built-in type name cannot be redeclared |
| `resolve.duplicate_case` | HAS | 2 refused |  | a group names each case once |
| `resolve.duplicate_fn` | PORT | 1 crashes, 3 refused | `import_private_duplicate` | two fns share one name |
| `resolve.duplicate_in_module` | HAS | 1 refused |  | an exported name declares once in its module |
| `resolve.duplicate_type` | HAS | 1 refused |  | two types share one name |
| `resolve.export_kind` | PORT | 1 passes, 2 refused | `w_export_impl` | `export` marks a declaration — a fn, type, enum or trait |
| `resolve.hole_bound` | PORT | no case |  | a binder named through a hole is read through one |
| `resolve.immutable` | PORT | 2 passes, 12 refused | `path_write_block_seat` | assignment needs a `mut` binding |
| `resolve.impl_member` | PORT | 2 passes | `decl_impl_member` | an `impl` block holds `fn` declarations only |
| `resolve.import_clash` | HAS | 3 refused |  | an imported name clashes with one already visible |
| `resolve.kept_apart` | HAS | 1 refused |  | a private name two files declare is each file's own |
| `resolve.module_ambiguous` | PORT | 2 passes | `w_use_module_ambiguous` | a module is a directory OR a file, never both |
| `resolve.nested_fn` | PORT | 3 passes | `decl_nested_fn` | fn declarations live at the top level |
| `resolve.nested_impl` | PORT | 2 passes | `decl_nested_impl` | impl and trait blocks live at the top level |
| `resolve.nested_spec` | HAS | 2 refused |  | a spec lives at the top level |
| `resolve.nested_type` | PORT | 3 passes | `decl_nested_record_in_lambda` | type declarations live at the top level |
| `resolve.nested_use` | PORT | 2 passes | `decl_nested_use` | use lines live at the top level |
| `resolve.no_module` | HAS | 2 refused |  | a `use` names a module the package does not have |
| `resolve.not_a_dependency` | PORT | 2 not run | `w_use_not_a_dependency` | a `use` names a package this package's manifest does not depend on |
| `resolve.not_exported` | HAS | 4 refused |  | a `use` names an item the module does not export |
| `resolve.package_form` | HAS | 2 refused |  | a package is `@scope.name` — two segments |
| `resolve.paired` | PORT | 3 passes | `decl_paired` | a pairing loop names its index and element apart |
| `resolve.place` | HAS | 2 refused |  | a mutation lands on a place — a name, a field, or an index |
| `resolve.private_apart` | PORT | 1 passes | `wit:resolve.private_apart` | a test reads a private name its module declares once |
| `resolve.receiver` | HAS | 3 refused |  | `self` names a method's receiver |
| `resolve.reexport_cycle` | PORT | 1 not run | `wit:resolve.reexport_cycle` | a re-export never closes a package cycle |
| `resolve.reexport_twice` | HAS | 2 refused |  | a module's surface names each name once |
| `resolve.reexport_unreached` | HAS | 2 refused |  | a re-export names a declaration |
| `resolve.reserved` | HAS | 10 refused |  | the name is a keyword — today's or a future one |
| `resolve.runtime_binding` | HAS | 6 refused |  | a fn body cannot read the top level's run-time bindings |
| `resolve.unpackaged` | DROP | 1 refused | only a package is built | a `use` line needs a package root (an `avra.toml` above the file) |
| `resolve.unresolved` | PORT | 1 not run, 11 refused | `annotation_unresolved` | a name is not defined |
| `resolve.use_before_def` | HAS | 2 refused |  | a name is used before its definition |
| `shape.identity_clash` | DROP | no case | the old hash's fault; here a value is named by its content | two variants of one type fold to one identity |
| `source.dangling` | PORT | 1 passes | `wit:source.dangling` | a source's link leads to a file |
| `source.missing` | PORT | 1 passes | `wit:source.missing` | a source the package lists stands there |
| `source.not_text` | PORT | 1 passes | `wit:source.not_text` | a source is UTF-8 text |
| `source.refused` | PORT | 1 passes | `wit:source.refused` | a source is one the host gives to read |
| `type.alias` | PORT | 3 passes | `decl_alias` | an alias names one type that is not itself |
| `type.alias_copy` | PORT | 1 passes | `wit:type.alias_copy` | a `mut` local copies a place — a write through it will not reach the place |
| `type.applied` | PORT | 9 passes, 8 refused | `alias_bare_generic` | a type applied to arguments it does not take |
| `type.binding` | PORT | 3 passes, 13 refused | `fn_seat_const_mut` | an annotated binding holds what it declares |
| `type.binds_twice` | PORT | 3 passes | `is_binds_twice` | a pattern binds each name once |
| `type.builtin_name` | PORT | 2 passes | `impl_renames_builtin` | an impl on a builtin type adds names, never changes one |
| `type.case` | HAS | 1 refused |  | a `then` answers a bool |
| `type.catch` | HAS | 3 refused |  | `catch` recovers a Result, arm by arm |
| `type.cell_list` | HAS | 2 refused |  | `push`, `set_at` and `taken_at` need a cell holding a list |
| `type.cell_map` | HAS | 2 refused |  | `put` needs a cell holding a map |
| `type.chain` | HAS | 3 refused |  | `?.` reaches into a nullable |
| `type.coalesce` | PORT | 2 passes, 2 refused | `pattern_coalesce` | `??` answers a nullable with a value of its type |
| `type.coalesce_never` | PORT | 1 passes | `wit:type.coalesce_never` | `??` on a value that is never absent |
| `type.code_hash_named` | HAS | 3 refused |  | `code_hash` hashes a declared fn, named where it is called |
| `type.component_body` | PORT | 2 passes, 1 refused | `w_type_component_body` | a component's body is what one trait says a body is |
| `type.component_check` | PORT | 2 passes | `w_component_check` | a component's `check` answers `List<Diagnostic>` |
| `type.component_default` | HAS | 1 refused |  | a member's default reads only its component's plain inputs |
| `type.component_event` | PORT | 2 passes, 2 refused | `slot_default_flat` | an instance hears the events its component declares |
| `type.component_expand` | PORT | no case |  | a component's `expand` answers the code an instance becomes |
| `type.component_format` | PORT | 2 passes | `w_component_format` | a `Format` head is `@std.meta`'s pattern type |
| `type.component_head` | PORT | no case |  | the brace after an instance's head opens the instance's block |
| `type.component_named_head` | PORT | 1 passes, 1 refused | `wit:type.component_named_head` | an instance writes its first head seat before its block |
| `type.component_row` | HAS | 3 refused |  | a repeated row that keeps state wears a key |
| `type.component_setting` | HAS | 2 refused |  |  |
| `type.component_twice` | PORT | no case |  | a template reads each of its instance's fields once |
| `type.const_pattern` | PORT | 1 passes | `wit:type.const_pattern` | a bare name in a pattern compares to a const of that name — and says so where it ends a match |
| `type.const_seat` | PORT | 4 passes | `const_seat_computed` | a `const` seat is filled by a value that settles at compile time |
| `type.contract_write` | PORT | 2 passes | `contract_written_plain` | a method writes only under a `mut fn` contract |
| `type.defer` | PORT | 5 passes | `default_field_defer` | `defer` drops its body's answer — a `Result` there would fail unheard |
| `type.defer_inert` | PORT | 2 passes | `defer_inert` | `defer` runs a call or a block — a bare value does nothing |
| `type.derive_contract` | PORT | 2 passes | `w_type_derive_contract` | a trait's `derive` takes one declaration and answers `List<Directive>` |
| `type.duplicate_field` | PORT | 1 passes, 3 refused | `decl_field_spread_twice` | a struct's fields have distinct names |
| `type.duplicate_param` | HAS | 3 refused |  | a fn's parameters have distinct names |
| `type.embed_file` | PORT | 3 passes, 1 refused | `embed_missing` | `embed` answers a file's text — the file stands there and is UTF-8 |
| `type.embed_literal` | PORT | 2 passes | `embed_computed` | `embed` reads a file named in the source — its path is a literal, written where it is called |
| `type.embed_place` | PORT | 4 passes | `embed_linked` | `embed` reads inside its own package, through no link |
| `type.enum_all` | HAS | 3 refused |  | `all` lists an enum whose variants carry nothing |
| `type.enum_decl` | PORT | 2 passes, 1 refused | `decl_enum_decl` | an enum declares at least one variant, each named once |
| `type.enum_payload` | PORT | 2 passes | `payload_void` | an enum payload holds a value |
| `type.errdefer` | PORT | 7 passes | `default_field_errdefer` | `errdefer` runs when the enclosing fn fails, so it needs one that can |
| `type.extern_header` | PORT | 1 passes | `wit:type.extern_header` | an extern its package's C headers declare wears the header's seats and answer — their count, widths, signs and pointers |
| `type.extern_unheaded` | PORT | 1 passes | `wit:type.extern_unheaded` | an extern of a package that names C headers is one they declare, or a runtime row |
| `type.extern_value` | HAS | 2 refused |  | an extern fn is a C symbol, not a value — wrap it to hand it around |
| `type.fail` | PORT | 1 passes, 5 refused | `fail_lambda` | `fail` raises on a Result fn's failure channel |
| `type.force` | PORT | 1 passes, 6 refused | `force_absent` | `!` insists on a nullable |
| `type.format` | HAS | 2 refused |  | a format pattern reads text — a `string` or a `Bytes` |
| `type.format_parse` | PORT | 4 passes | `format_hole_crosses_no_text` | a typed hole parses through a type that reads text |
| `type.format_repeat` | PORT | 2 passes | `w_type_format_repeat` | one name binds one span |
| `type.format_shape` | PORT | 2 passes | `w_type_format_shape` | two holes need a literal between them to be split |
| `type.fraction_pattern` | HAS | 2 refused |  | a number pattern matches an `int` |
| `type.guard_value` | PORT | no case |  | `guarded` is lowered where it is called — handed on uncalled it would run nothing |
| `type.handle_cycle` | PORT | 1 passes | `wit:type.handle_cycle` | a type that holds a handle cannot reach itself |
| `type.host_absence` | PORT | 2 passes | `extern_decl_row_absence` | a runtime row's seat takes no absence — core's C reads every pointer it is handed |
| `type.host_fn` | PORT | 2 passes | `extern_decl_host_fn_list` | a host fn defines the symbol its name spells — its seats and its answer are words and pointers a host hands over, plain |
| `type.host_seat` | PORT | 11 passes, 2 refused | `extern_decl_bare_int_mut` | a `mut` host seat wears a cell C may write, and is handed a local |
| `type.identity_field` | PORT | 1 passes | `identity_field_plain` | an identity's field is a Cell, or another identity |
| `type.impl` | PORT | 6 passes, 2 refused | `impl_no_target` | an impl block serves one declared type |
| `type.infer_result` | PORT | 1 passes, 2 refused | `wit:type.infer_result` | `Result<T, _>` infers its failure type from a `fail` or `?` its fn contains |
| `type.interp_hole` | PORT | 1 passes, 4 refused | `hole_prints_record` | an interpolation hole prints as a scalar or string |
| `type.is_bind` | PORT | 2 passes | `pattern_is_bound_outside` | a payload `is` binds only in an `if` condition |
| `type.isolated` | PORT | 5 passes | `isolated_called_capture` | an `isolated` seat takes a fn that shares nothing with its caller — a lambda capturing no identity, a declared fn, or an `isolated` parameter |
| `type.kept_arm` | PORT | 1 passes, 1 refused | `w_kept_arm_lists` | a kept arm answers one of what its collect holds |
| `type.lacks` | PORT | no case |  | only a record lacks a field — each once, and none it declares |
| `type.lambda` | PORT | 4 crashes, 3 passes, 4 refused | `w_generic_fn_as_a_value` | a lambda's parameters, body, and captures obey the closure laws |
| `type.let_else` | PORT | 2 passes, 2 refused | `w_let_else_absent` | `let v? =` asks a nullable; its `else` must leave |
| `type.let_pattern` | PORT | 2 passes, 1 refused | `w_type_let_pattern` | a destructuring `let` stands inside a block |
| `type.list` | HAS | 5 refused |  | a comprehension walks a list |
| `type.list_element` | PORT | 6 passes, 17 refused | `collect_wanted_list` | a list's elements share one type |
| `type.list_pattern` | PORT | 1 passes, 2 refused | `list_pattern_two_rests` | a list pattern matches a list |
| `type.list_scalar` | DROP | 6 passes, 2 refused | a "for now" of the old layouts; a part with no type is said where the type is missing | a list holds scalars for now |
| `type.map_entry` | DROP | 1 passes | the prelude always stands | a map's entries are the prelude's `Entry` |
| `type.map_key` | PORT | 2 passes, 5 refused | `key_filled_own_param` | a map's keys are one type of key |
| `type.map_value` | HAS | 6 refused |  | a map's values share one type |
| `type.marks_named` | PORT | 1 passes | `wit:type.marks_named` | `marks` asks after a declared fn, named where it is called |
| `type.match` | PORT | 12 passes, 34 refused | `cover_bool` | `match` chooses over an enum, every variant exactly once |
| `type.match_opt` | PORT | 2 passes, 3 refused | `w_match_opt_absent` | the `v?`/`null` arms ask a nullable |
| `type.member_pattern` | PORT | 2 passes | `pattern_member_written` | `.V as r` takes a gathered variant whole, as its member's record |
| `type.method` | PORT | 2 passes, 34 refused | `keyword_called` | a method call resolves through the receiver's impl |
| `type.method_value_writes` | HAS | 1 refused |  |  |
| `type.mismatch` | PORT | 2 crashes, 13 passes, 73 refused | `comp_map_unpaired` | an operand has the wrong type |
| `type.mixed_bitwise` | PORT | 2 passes | `mixed_bitwise` | a run of bitwise operators uses one operator |
| `type.mut_fn` | PORT | 2 passes | `decl_mut_fn` | `mut fn` marks a method — it lives in an impl or a trait |
| `type.mut_fn_unused` | PORT | 1 passes | `wit:type.mut_fn_unused` | `mut fn` on a method that never writes |
| `type.named` | PORT | 5 passes | `decl_named` | a named type stands over one written shape |
| `type.named_arg` | PORT | 2 passes, 7 refused | `call_spread_unwritten` | a named argument writes a seat its callee declares, once — only a declared fn's, method's or static's seats have names |
| `type.narrow` | HAS | 7 refused |  | a type pattern narrows a `dyn` to a type that implements its trait |
| `type.not_offered` | PORT | 1 passes, 2 refused | `not_offered_name` | a lambda takes a record seat's fields by name, and only the fields it offers |
| `type.once_fn` | PORT | 1 crashes, 5 passes | `decl_once_flat_record` | a `once` fn takes no arguments and answers a value the runtime owns |
| `type.or_binds` | PORT | 5 passes | `or_binds_nullable_record` | every alternative of an `or` arm binds the same names at the same types |
| `type.orphan` | PORT | 4 passes | `decl_orphan` | an impl lives in its type's package, or its trait's |
| `type.param_default` | PORT | 6 passes, 1 refused | `decl_param_default` | a default fills a plain seat whose type names no type parameter, after every seat without one, and its seat accepts it |
| `type.pattern` | PORT | 4 passes, 5 refused | `w_pattern_const_on_named` | a pattern fits the shape it tests: a variant of the enum, with exactly its payloads, or a literal of the type |
| `type.place` | HAS | 6 refused |  | a mutation needs a mut place |
| `type.plan_residual` | DROP | 2 passes | the old relations' census, a measure and no law | a filter over a whole relation hands its rows to a call with no index narrowing it |
| `type.plan_scan` | DROP | no case | the old relations' census, a measure and no law | a relation a census counts past the floor is scanned whole for a compare no index answers |
| `type.plans_mismatch` | PORT | no case |  | a planned lookup files by its field's own type |
| `type.propagate` | PORT | 2 passes, 2 refused | `gap_prop_tparam` | `?` passes absence to the caller |
| `type.provided_kind` | PORT | 1 passes | `wit:type.provided_kind` | `provided` names its kind — the file's octets do not choose it |
| `type.quote_hole` | PORT | 1 not run | `wit:type.quote_hole` | a hole takes what its seat takes |
| `type.quote_meta` | PORT | 1 not run, 1 refused | `wit:type.quote_meta` | a `quote` answers a `@std.meta` value, which this program does not load |
| `type.quote_pat_hole` | PORT | 1 not run, 1 refused | `wit:type.quote_pat_hole` | a `quote` pattern's hole names a fresh variable, not a written expression |
| `type.quote_pat_mixed` | PORT | 1 not run, 1 refused | `wit:type.quote_pat_mixed` | a `quote` pattern's binder is used at both a code seat and a name seat |
| `type.quote_pat_run` | PORT | 1 not run, 1 refused | `wit:type.quote_pat_run` | two run holes with nothing between them — no scan can split them |
| `type.quote_pat_seat` | HAS | 2 refused |  | a `quote` pattern's hole cannot bind at this seat — an embedded name/binder hole, or an arm hole |
| `type.quote_pat_shape` | PORT | 1 not run, 1 refused | `wit:type.quote_pat_shape` | a `quote` pattern matches one node — one statement, no arms |
| `type.quote_pat_subj` | PORT | 1 not run, 1 refused | `wit:type.quote_pat_subj` | a `quote` pattern reads code — a `Code`, not this subject's type |
| `type.quote_pat_type` | PORT | 1 not run, 1 refused | `wit:type.quote_pat_type` | a `quote` pattern takes no hole in type position yet |
| `type.receiver` | HAS | 1 refused |  | a writing method is called on a `mut` place |
| `type.record_pattern` | HAS | 3 refused |  | a record pattern names the subject's record and its fields |
| `type.registry_hole` | PORT | 1 passes | `wit:type.registry_hole` | a hole under two or more answering arms forgets the next variant — spell them, or write `rest` |
| `type.return` | PORT | 3 passes, 4 refused | `return_fnless_lambda` | `return` answers the enclosing fn |
| `type.row_shape` | PORT | 4 passes | `extern_decl_row_answer_currency` | an extern that names a runtime row wears the row's shape — its seat count, and the box each pointer seat reads |
| `type.sealed` | PORT | 7 passes | `sealed_fill` | a sealed type is built and rewritten in the module that declares it |
| `type.seat` | PORT | 5 passes, 11 refused | `fn_value_seat_valued` | a `mut` seat is handed a `mut` place, one root per seat |
| `type.seat_unused` | PORT | 1 passes | `wit:type.seat_unused` | a `mut` seat the fn never writes through |
| `type.seed_ring` | HAS | 1 refused |  | a seed at need never starts from a seed that starts from it |
| `type.shift_count` | PORT | 2 passes | `shift_count` | a shift count is between 0 and 63 |
| `type.slot_shadows` | PORT | no case |  | an instance's block names its component's slot before a component of that name |
| `type.spread` | PORT | 4 passes, 1 refused | `decl_spread_itself` | a spread places another record's fields |
| `type.spread_dead` | HAS | 1 refused |  | a field written before a spread that carries it is overwritten |
| `type.spread_field` | HAS | 5 refused |  | a spread carries only fields the literal's type declares, same types |
| `type.spread_generic` | HAS | 2 refused |  | a spread literal builds a record that takes no type parameters |
| `type.spread_list` | HAS | 2 refused |  | a list literal spreads lists |
| `type.spread_map` | HAS | 2 refused |  | a map literal spreads maps |
| `type.spread_missing` | HAS | 2 refused |  | a spread literal's entries cover every field without a default |
| `type.spread_nullable` | PORT | 1 passes, 3 refused | `call_spread_nullable` | a spread source is never null |
| `type.spread_seat` | PORT | 1 passes, 6 refused | `spread_seat_placed` | a `..` argument fills a seat that takes the rest of the arguments |
| `type.spread_value` | PORT | 1 passes, 3 refused | `call_spread_value` | a literal's spread is a record of the literal's own type or a subset |
| `type.state_seat` | PORT | 2 passes | `state_seat_on_method` | a `state` seat is a free fn's — a method has no caller's cell to reach |
| `type.static_fn` | PORT | 2 passes | `decl_static_fn` | `static fn` marks a method with no receiver — a plain fn needs no mark |
| `type.static_name` | PORT | 2 passes | `decl_static_name` | a `static fn` and a variant of the same type cannot share a name |
| `type.struct_fields` | PORT | 1 passes, 13 refused | `seat_param_field_default` | a literal provides each declared field exactly once |
| `type.struct_scalar` | PORT | 2 passes | `struct_void` | a struct field holds a value |
| `type.struct_targs` | PORT | 4 passes, 1 refused | `decl_struct_targs` | a literal's written type arguments pin the record's parameters |
| `type.syntax_action` | PORT | 5 passes | `grammar_action_miscounted` | a named grammar's action names a fn of its own module, with its arity |
| `type.task_escape` | PORT | 6 passes, 6 refused | `pw_task_escape_owner` | a task is joined by the block that spawned it |
| `type.to_int` | PORT | 1 passes | `wit:type.to_int` | a float's rounding answers the prelude's `ToInt` |
| `type.tparam` | PORT | 5 passes | `decl_tparam` | a declaration's type parameters are fresh, distinct names |
| `type.trait` | PORT | 1 crashes, 6 passes, 1 refused | `bound_names_no_trait` | an impl-for answers every trait method, exactly |
| `type.trait_member` | PORT | 3 passes | `decl_trait_member` | a trait names each member once |
| `type.type_value` | HAS | 5 refused |  | a type name is not a value |
| `type.unbranched` | PORT | 1 passes, 1 refused | `wit:type.unbranched` | a value of an @unbranched type is read, never chosen by |
| `type.unknown` | PORT | 4 passes, 8 refused | `hole_in_answer_ok_side` | a type annotation names no known type |
| `type.unknown_prop` | PORT | 1 not run, 2 passes, 18 refused | `derive_generated_miss` | a property name nothing answers to |
| `type.unreachable_arm` | PORT | 1 passes | `wit:type.unreachable_arm` | an arm after one that takes every value never runs |
| `type.variadic` | PORT | 2 passes, 1 refused | `decl_variadic` | a `..` seat is the last, a plain list, and takes the arguments a call leaves, by position |
| `type.variant_arity` | PORT | 1 passes, 7 refused | `cover_payload_nothing` | a variant carries exactly what it declares |
| `type.variant_lit` | PORT | 1 passes, 7 refused | `w_variant_lit_answer_no_variant` | a `.variant` literal builds the enum the site expects |
| `type.when_arms` | HAS | 3 refused |  | a `when` ends on its one `_` arm |
| `type.with_struct` | HAS | 4 refused |  | `with` copies a struct value |
| `type.within` | HAS | 2 refused |  | `within` answers its block or the deadline it ran past |

## What it refuses and should build

Six of these are not to be mended: `builds_let_path_write`, `seat_bag`, `seat_bag2`, `seat_t1`, `seat_t3`, `seat_t4` write through a `let`
root, and CLAUDE.md already names a mutating method on a binding that is no `mut` one as a law that speaks.

| Case | What avra3 says |
|---|---|
| `body_const_chain_builds` | body_const_chain_builds/src/main.av:7: `C` is read before any binding of it was lowered |
| `builds_annotation_crossing_whole` | builds_annotation_crossing_whole/src/main.av:31: `dump_Id` is read before any binding of it was lowered |
| `builds_annotation_fields_of_the_record` | builds_annotation_fields_of_the_record/src/main.av:7: `entity` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_annotation_rules_field` | builds_annotation_rules_field/src/main.av, as `@std.validate` makes it:5: expected "?" |
| `builds_annotation_rules_named_type` | builds_annotation_rules_named_type/src/main.av:11: a value of `'a` has no layout |
| `builds_answer_named_text` | builds_answer_named_text/src/main.av:2: a value of `'a` has no layout |
| `builds_arm_binders` | builds_arm_binders/src/main.av:7: `r` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_arm_waits_task` | builds_arm_waits_task/src/main.av:4: `sel_arm` has no lowering of its own, so it stands for one operand, and this one holds 2 |
| `builds_arm_waits_tasks` | builds_arm_waits_tasks/src/main.av:4: `sel_arm` has no lowering of its own, so it stands for one operand, and this one holds 2 |
| `builds_asset_hygiene` | hygiene/src/main.av:24: `logo` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_asset_provided` | provided/src/main.av:13: `logo` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_assign_state` | builds_assign_state/src/main.av:3: a write lands in a `mut` binding's cell, and this target names none |
| `builds_body_laws_lawful` | builds_body_laws_lawful/src/main.av:9: `k` is read before any binding of it was lowered |
| `builds_bounded_cache` | @w.builds_bounded_cache/src/main.av:8: `generic` has no lowering of its own, so it stands for one operand, and this one holds 2 |
| `builds_byte_string` | builds_byte_string/src/main.av:1: `b` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_code_hash_called` | builds_code_hash_called/src/main.av:3: `code_hash` hashes a declared fn, named where it is called |
| `builds_collect_spread` | builds_collect_spread/src/main.av:12: this value is laid out `box record`, and `box list` is wanted here — a value changes layout only where a lowering widens it |
| `builds_component_check_called` | @w.builds_component_check_called/src/main.av:6: the field `name` of a record over type parameters is given no value, and such a default is not lowered yet |
| `builds_component_row_keyed` | builds_component_row_keyed/src/main.av:6: a value of `List<'a>` has no layout |
| `builds_component_row_stateless` | builds_component_row_stateless/src/main.av:5: a value of `List<'a>` has no layout |
| `builds_composition_body` | builds_composition_body/src/main.av:14: a `dyn` seat holds a value beside its type's method table, and this value laid out `box text` reached it without one — the compiler's defect |
| `builds_ctx_placed_set` | builds_ctx_placed_set/src/main.av:19: `ctx tone = …` changes nothing: nothing it is in force over reads `ctx.tone` |
| `builds_ctx_set_unread` | builds_ctx_set_unread/src/main.av:4: `ctx depth = …` changes nothing: nothing it is in force over reads `ctx.depth` |
| `builds_db_model_index` | builds_db_model_index/src/main.av:13: `shape` is called on a value of `Card`, and this is `Card`'s name — only a `static fn` is called on it |
| `builds_db_model_key` | builds_db_model_key/src/main.av:9: `create_table` is called on a value of `Fact`, and this is `Fact`'s name — only a `static fn` is called on it |
| `builds_default_never_method` | builds_default_never_method/src/main.av:1: `never` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_derive_reads_own_module` | avra-tool/src/main.av:11: `g0` is read before any binding of it was lowered |
| `builds_derived_static_from_json` | builds_derived_static_from_json/src/main.av:7: `from_json` is called on a value of `ListItemFixture`, and this is `ListItemFixture`'s name — only a `static fn` is called on it |
| `builds_dyn_argument_dispatch` | builds_dyn_argument_dispatch/src/main.av:41: `draw` is a verb of `Html` and of `Html`, and this value — `Html` — says which of neither |
| `builds_dyn_boxed` | builds_dyn_boxed/src/main.av:12: a `dyn` seat holds a value beside its type's method table, and this value laid out `word` reached it without one — the compiler's defect |
| `builds_dyn_over_collect_enum` | builds_dyn_over_collect_enum/src/main.av:30: a value of `'a` has no layout |
| `builds_dyn_written_shim` | @w.builds_dyn_written_shim/src/main.av:30: `grow` writes its receiver, and a `dyn Grow` box hands its methods the value it holds — never a place to write it |
| `builds_entry_instance_where_written` | builds_entry_instance_where_written/src/main.av:18: `b` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_enum_all` | builds_enum_all/src/main.av:6: `all` is called on a value of `K`, and this is `K`'s name — only a `static fn` is called on it |
| `builds_enum_result_payload` | builds_enum_result_payload/src/main.av:7: a value of `'a` has no layout |
| `builds_fold_seed_takes_the_seat` | CRASH: Call parameter type does not match function signature! |
| `builds_format_hole_text_form` | builds_format_hole_text_form/src/main.av:21: a value of `'a` has no layout |
| `builds_format_named_text` | builds_format_named_text/src/main.av:4: `n` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_format_parts` | builds_format_parts/src/main.av:11: a value of `'a` has no layout |
| `builds_format_subsumes` | builds_format_subsumes/src/main.av:14: a value of `'a` has no layout |
| `builds_from_two_impls` | builds_from_two_impls/src/main.av:19: `from` is a verb of `Celsius` and of `Celsius`, and this value — `Celsius` — says which of neither |
| `builds_generator_shielded` | avra-tool/src/main.av:4: no module `builds_generator_shielded.made` in this package |
| `builds_generic_method_prefix` | builds_generic_method_prefix/src/main.av:16: expected `expr` |
| `builds_generic_methods` | builds_generic_methods/src/main.av:28: a value of `List<'a>` has no layout |
| `builds_generic_refs` | builds_generic_refs/src/main.av:55: `decode` is called on a value of `Message`, and this is `Message`'s name — only a `static fn` is called on it |
| `builds_generic_rest` | CRASH: Call parameter type does not match function signature! |
| `builds_generic_trait_default` | builds_generic_trait_default/src/main.av:7: a value of `T` has no layout |
| `builds_generic_trait_impls` | builds_generic_trait_impls/src/main.av:27: `draw` is a verb of `Html` and of `Html` and of `Html`, and this value — `Html` — says which of neither |
| `builds_hole_named_let` | builds_hole_named_let/src/main.av:12: a value of `'a` has no layout |
| `builds_instance_built_once` | builds_instance_built_once/src/main.av:4: `count` is a run-time binding of the top level — a fn body sees declarations, not the values around it |
| `builds_instance_holds_its_reader` | builds_instance_holds_its_reader/src/main.av:8: `b` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_jumps_lawful` | builds_jumps_lawful/src/main.av:6: a `break` or a `continue` ends the innermost loop's turn, and names no loop |
| `builds_kept_arm_block` | builds_kept_arm_block/src/main.av:7: this value is laid out `word`, and `box list` is wanted here — a value changes layout only where a lowering widens it |
| `builds_kept_list_statement` | builds_kept_list_statement/src/main.av:7: this value is laid out `word`, and `box list` is wanted here — a value changes layout only where a lowering widens it |
| `builds_lambda_mut_seat` | builds_lambda_mut_seat/src/main.av:4: expected "?" |
| `builds_lambda_named_fn_called` | builds_lambda_named_fn_called/src/main.av:3: this is a `fn` whose parts are not known yet, and `Words` is wanted here — the two cannot be one |
| `builds_let_path_write` | builds_let_path_write/src/main.av:10: `shelf` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `builds_literal_joins` | builds_literal_joins/src/main.av:5: a spread in a map literal is not lowered yet |
| `builds_manifest_whole_hole` | the manifest of `builds_manifest_whole_hole` names `${NOPE_VAR}` under `[link] search`, and nothing sets it |
| `builds_map_spread` | builds_map_spread/src/main.av:2: a spread in a map literal is not lowered yet |
| `builds_match_arms_block_and_is` | builds_match_arms_block_and_is/src/main.av:12: a generic method's default is lowered over no instance, so a call of `filter` passes every seat |
| `builds_module_instance_at_first_read` | builds_module_instance_at_first_read/src/svc/svc.av:16: `count` is a run-time binding of the top level — a fn body sees declarations, not the values around it |
| `builds_named_chain_in_list` | builds_named_chain_in_list/src/main.av:5: a value of `'a` has no layout |
| `builds_named_chain_record_of` | builds_named_chain_record_of/src/main.av:6: `Deep.hi` is read, and only a member that is one runtime row lowers yet |
| `builds_named_nullable_chain` | builds_named_nullable_chain/src/main.av:3: a value of `Maybe` has no layout |
| `builds_named_nullable_if_let` | builds_named_nullable_if_let/src/main.av:3: `let` is one of the language's own words, and cannot stand as a name |
| `builds_named_operands` | CRASH: Both operands to ICmp instruction are not of the same type! |
| `builds_named_record_member` | builds_named_record_member/src/main.av:5: `Spanned.lo` is read, and only a member that is one runtime row lowers yet |
| `builds_named_variant_propagate` | builds_named_variant_propagate/src/main.av:13: `=.Any` is read, and only a member that is one runtime row lowers yet |
| `builds_nullable_seat_pins` | builds_nullable_seat_pins/src/main.av:3: a value of `List<'a>` has no layout |
| `builds_octet_comprehension` | builds_octet_comprehension/src/main.av:2: a `for` walks a list or a range, and this is `Bytes` |
| `builds_operands` | CRASH: Both operands to ICmp instruction are not of the same type! |
| `builds_ordinary_widen` | timed out |
| `builds_pattern_of_subject_type` | builds_pattern_of_subject_type/src/main.av:6: this value is laid out `box text`, and `box bytes` is wanted here — a value changes layout only where a lowering widens it |
| `builds_phantom_param_defaulted` | builds_phantom_param_defaulted/src/main.av:8: the field `name` of a record over type parameters is given no value, and such a default is not lowered yet |
| `builds_prefix_type_args` | builds_prefix_type_args/src/main.av:12: the field `capacity` of a record over type parameters is given no value, and such a default is not lowered yet |
| `builds_prop_type_statics` | builds_prop_type_statics/src/main.av:10: `all` is called on a value of `E`, and this is `E`'s name — only a `static fn` is called on it |
| `builds_receiver_mut_entry` | builds_receiver_mut_entry/src/main.av:3: `put` writes `self`, and only a `mut fn` writes its receiver |
| `builds_reexport_facade` | builds_reexport_facade/src/main.av:2: `mk` is called, and nothing this program reads declares it |
| `builds_reexport_of_a_sibling_component` | builds_reexport_of_a_sibling_component/src/main.av:5: a value of `'a` has no layout |
| `builds_reexported_component_word` | builds_reexported_component_word/src/main.av:8: a value of `'a` has no layout |
| `builds_role_fills` | builds_role_fills/src/main.av:18: a value of `'a` has no layout |
| `builds_row_default_seat` | CRASH: Incorrect number of arguments passed to called function! |
| `builds_rule_quote_subject` | package_rule/src/main.av:9: a pattern stands only in a `match`'s arm |
| `builds_slot_named_block` | builds_slot_named_block/src/main.av:16: `right` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_slot_shadowed` | builds_slot_shadowed/src/main.av:8: `text` stands in no list of `item` — a child instance fills the list its type is the element of |
| `builds_slot_shadows` | builds_slot_shadows/src/main.av:9: a value of `'a` has no layout |
| `builds_spread_after_field` | builds_spread_after_field/src/main.av:3: a record literal's spread or handler is not lowered yet |
| `builds_spread_dead_warned` | builds_spread_dead_warned/src/main.av:3: a record literal's spread or handler is not lowered yet |
| `builds_spread_literal` | builds_spread_literal/src/main.av:5: a record literal's spread or handler is not lowered yet |
| `builds_state_local_shared` | builds_state_local_shared/src/main.av:11: a write lands in a `mut` binding's cell, and this target names none |
| `builds_state_local_whole_seat` | builds_state_local_whole_seat/src/main.av:7: `r` fills a seat that writes through it, and a seat that writes is filled by a `mut` place — a `mut` binding, a `mut` seat, or a path from one |
| `builds_state_local_written_receiver` | builds_state_local_written_receiver/src/main.av:9: `r` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `builds_state_member_seeded` | builds_state_member_seeded/src/main.av:11: `made` has no lowering of its own, so it stands for one operand, and this one holds 2 |
| `builds_state_seat_component` | builds_state_seat_component/src/main.av:9: `ident` has no lowering of its own, so it stands for one operand, and this one holds 0 |
| `builds_state_seat_field_path` | builds_state_seat_field_path/src/main.av:3: a write lands in a `mut` binding's cell, and this target names none |
| `builds_state_seat_module` | builds_state_seat_module/src/main.av:3: a write lands in a `mut` binding's cell, and this target names none |
| `builds_state_written_from_lambda` | builds_state_written_from_lambda/src/main.av:5: `r` is written, and `r` is a binding the lambda caught — a lambda writes no binding it caught |
| `builds_static_self_through_bound` | builds_static_self_through_bound/src/main.av:13: a value of `'a` has no layout |
| `builds_template_hygiene` | builds_template_hygiene/src/main.av:7: defect: a call of `tally` reaches a declared fn, and no definition declares its signature |
| `builds_trailing_generic_answer` | builds_trailing_generic_answer/src/main.av:1: `it` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_two_impl_derive` | avra-tool/src/main.av:11: `g0` is read before any binding of it was lowered |
| `builds_type_mark_named_field` | builds_type_mark_named_field/src/main.av:5: `lane` is not defined — nothing in scope declares it, and no `use` brings it |
| `builds_type_param_defaults` | builds_type_param_defaults/src/main.av:18: `never` names no type — no declaration this program reads declares it |
| `builds_union_argument` | builds_union_argument/src/main.av:1: expected ")" |
| `builds_union_binding` | builds_union_binding/src/main.av:1: expected end |
| `builds_union_members` | builds_union_members/src/main.av:10: expected end |
| `builds_union_payload` | builds_union_payload/src/main.av:4: `E` is read before any binding of it was lowered |
| `call_spread_fills` | call_spread_fills/src/main.av:3: this value is laid out `fields(word, word)`, and `word` is wanted here — a value changes layout only where a lowering widens it |
| `component_named_head_positional` | component_named_head_positional/src/main.av:7: `made` has no lowering of its own, so it stands for one operand, and this one holds 2 |
| `const_lambda_param_builds` | const_lambda_param_builds/src/main.av:3: `X` is read before any binding of it was lowered |
| `const_seat_builds` | const_seat_builds/src/main.av:3: `X` is read before any binding of it was lowered |
| `decl_spread_lawful` | decl_spread_lawful/src/main.av:3: `B` declares no field `a` |
| `embed_builds` | embed_builds/src/main.av:8: `generic` has no lowering of its own, so it stands for one operand, and this one holds 2 |
| `extern_out_seats` | extern_out_seats/src/main.av:26: this is `fn<string, mut<ptr>?, float>`, and a `fn` with `string`, `ptr?`, its other parts not known yet is wanted here — the two cannot be one |
| `format_arm_covered` | format_arm_covered/src/main.av:6: `id` is not defined — nothing in scope declares it, and no `use` brings it |
| `format_holes` | format_holes/src/main.av:5: a value of `'a` has no layout |
| `format_named_octets_builds` | format_named_octets_builds/src/main.av:3: `n` is not defined — nothing in scope declares it, and no `use` brings it |
| `gather_lawful` | gather_lawful/src/main.av:8: a collect orders its members by their names — `by it.name`; another key waits for text ordering at run time |
| `infer_fn_value` | @w.infer_fn_value/src/main.av:10: a generic fn is not a value — `base` has no single signature to wear |
| `infer_lambda` | @w.infer_lambda/src/main.av:18: a value of `'a` has no layout |
| `offer_nameless_builds` | offer_nameless_builds/src/main.av:5: a value of `handle` has no layout |
| `path_write_state` | path_write_state/src/main.av:6: `c.n` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `pattern_format_lawful` | pattern_format_lawful/src/main.av:3: `n` is not defined — nothing in scope declares it, and no `use` brings it |
| `receiver_unmarked_entry` | receiver_unmarked_entry/src/main.av:3: `put` writes `self`, and only a `mut fn` writes its receiver |
| `rest_value_builds` | rest_value_builds/src/main.av:5: this is a `List` whose parts are not known yet, and `int` is wanted here — the two cannot be one |
| `seat_bag` | bag/src/main.av:11: `c` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `seat_bag2` | bag2/src/main.av:13: `c` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `seat_t1` | t1/src/main.av:10: `c` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `seat_t3` | t3/src/main.av:11: `c` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `seat_t4` | t4/src/main.av:11: `c` is written, and the binding it starts at is no `mut` one — a write lands only where `mut` says it may |
| `spread_other_record_fills` | spread_other_record_fills/src/main.av:3: a record literal's spread or handler is not lowered yet |
| `template_lambdas` | template_lambdas/src/main.av:9: expected "{" |
| `type_literal_fn_type` | type_literal_fn_type/src/main.av:14: `ty` has no lowering of its own, so it stands for one operand, and this one holds 3 |
