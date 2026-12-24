# LAYOUT audit — avra3 features (CODING_GUIDELINES §15) and voices (§16)

Base: local trunk `pipeline-rebuild` at `b318b523de` (2026-12-15), read-only audit. Scope: `packages/std-avra/src`
(20,103 lines) and `packages/std-syntax/src` only where avra3 diagnostics originate there. The FEATURES lane's
uncommitted S1b/S2 tree is in `~/.avra/features-lane/w`; it is a preview, not this base. The S1 placement law
(`placement.av`, landed `4a63934463`) is on this base; no `features/` directory is on this base.

## Summary

- **§15:** 0 of the 43 language features in `docs/2026_12_14_CARRY_OVER.md` §1 have all their pieces in
  `packages/std-avra/src/features/<name>/` — the directory does not exist on trunk. The 43 features are listed below
  with every stage file and line range that holds a piece of each. The target shape is the FEATURES lane's template
  (`features/<f>/{mod.av,lowers.av,members.av,voices.av,idioms.av,tests/}`; `mod.av` is one `language_feature`
  component). The FEATURES lane's batch order is the migration order; this table is the map for it.
- **Where avra3's feature pieces are today:** grammar, inline typing constraints and lowering selection are one
  `export syntax Avra` component instance (`avra.av:174-800`: 112 rules, 11 tokens, 11 sugars, plus shared shape/type
  constants at `avra.av:45-173`); lowering/verb/resolving/settling rules and their helpers are `lowers.av:1-9289`
  (88 `@lowering`, 18 `@resolving`, 8 `@settling`, 30 `@verb`, 144 marked rules total); declarations/surfaces are
  `items.av:534-1050`; type solver, declared-type layers and typing voices are `types.av:1-1608`; layouts are
  `layouts.av:1-370`; package/manifest/generic/refusal driver is `package.av:1-2898`; imports/declarations/names are
  `imports.av:1-180`, `declarations.av:1-240`, `names.av:1-218`; annotation/generator machinery is
  `generated.av:1-1117` + `meta_literal.av:1-283`; patterns/coverage are `const_patterns.av:1-69` +
  `coverage.av:1-229`; block-word expansion is `worded.av:1-102`; tables `tabled.av:1-74`; tests `tested.av:1-110`.
  The 78 spec files are flat in `src/tests/` (no feature owns its tests).
- **The landed S1 check is partial:** `placement.av:29-45` refuses a marked fn (`@lowering`, `@resolving`,
  `@settling`, `@verb`, because those four mark fns declare `@feature_rule`) outside `features/<name>/`, and refuses a
  cross-feature import. It cannot see the other §15 pieces: **112 grammar rules, 11 tokens, 11 sugars, 149 `AvraVoice`
  constructors, typing constraints, member/pattern rows and 78 spec files are outside its scope**; the 141-name
  `@unmoved` list (`avra.av:849-850`) is hand-kept and currently stale on trunk (see findings). S1 also scans the
  `surfaces` list directly, not store rows; §14's row query is designed in §3 below.
- **§16:** **no error avra3 can emit has a voices row, a kind, a witness, a golden, a checked fix or a remedy row**
  (`AvraVoice` is `{ said, help, labels, cause }`, `items.av:58`; there is no voice-row type or registry on trunk).
  149 `AvraVoice` constructor sites exist across 10 files; 103 carry `help`, **46 have no `help`**. In addition,
  parse errors from `std-syntax` (`failures.av:98-103`), the 3 `strays` strings in `avra.av:317,398,415-416`, and 3
  bare declaration messages (`declarations.av:201,203,232`) are emitted as plain strings through `said_at` /
  `refused`, with no kind, help, row, witness or golden at all. Appendix A lists all 149 constructors and their help
  status. The unlanded ERRORS S1 (`avra-9nv2.1`) adds rows/kinds/help for two nullable laws only; the uncommitted
  FEATURES S2 `feature.av` adds `AvraFeatureVoice { word, law, help, remedy }` for `within` only, with no witness or
  golden field yet.

## 1. §15 — feature → where its pieces live → what moves

File keys (all under `packages/std-avra/src/`): **A** `avra.av`; **L** `lowers.av`; **T** `types.av`; **Y**
`layouts.av`; **I** `items.av`; **P** `package.av`; **N** `names.av`; **M** `imports.av`; **D** `declarations.av`; **C**
`calls.av`; **G** `generated.av`; **Q** `meta_literal.av`; **W** `worded.av`; **B** `tabled.av`; **V** `tested.av`; **K**
`coverage.av`; **F** `const_patterns.av`; **R** `reached.av`; **S** `parks.av`; **O** `placement.av`; **H** `facts.av`;
**X** `code_hash.av`; **J** `walks.av`.

Every row's "Move" target is `features/<name>/` (same name as CARRY §1); unless marked otherwise, the whole row is
missing from `features/<name>/` at base `b318b523de`.

| Feature | Grammar and inline typing (`A`) | Lowering / members (`L`) | Other stage files | Refusals (constructors and lines) | Primary specs today | What moves |
|---|---|---|---|---|---|---|
| annotations | `annotation`, `mark_argument` `A:235-236`; `instance`/`settings` `216-227`; `decl` `240`; token `at_name` `185` | generated only; no own lowering verb | `I:954-1050` marks/generators/moved_aside; `G:1-1117`; `Q:1-283`; `P:2460-2488` generator_of | `G:1089 unmade -`, `1093 clashed H`; drop `?`/`!` mark parsing owner | `generated_spec`, `companion_spec`, `meta_literal_spec`, `meta_literal_fields_spec`, `hygiene_spec`, `asks_spec`, `decls_quote_spec`, `holes_adversarial_spec` | rules/tokens + `AvraMarkArg`/mark extraction (`I:954-1050`) + generator driver split (`G`/`Q`) + voices + annotation specs |
| asset | `asset_` `A:241` (in `decl` `240`) | none (no lowering/typing) | `I:573-594` `AvraItemKind.Asset` mapping | none | `avra_spec` (parse only) | grammar + item kind; implement/label the missing asset meaning (CARRY §1: partial) |
| block | `program`/`stmt`/`plain` `A:213-215`; `block` `448`; `SEQUENCE`/`DECLARED`/`EXITS` `156-165`; `sugar` blocks `787-799`; `block` typing `448` | `L:3183-3291` declared/sequence/program_run; `L:2541-2569` leave/unvalued; `L:2802-3030` frames/endings | `I:512-525` statements/read_tree; `I:307-340` surface; `P:1890-1905` definition/statements | `L:6345 uncaught -`, `6349 unlowered -`, `6365 not_one -`, `6476 unbound -`, `2565 unvalued H` | `avra_spec`, `lowers_spec`, `forms_spec`, `leaving_spec`, `returns_spec`, `cut_spec`, `items_spec`, `package_spec`, `program_adversarial_spec`, `warm_spec`, `pieces_adversarial_spec` | rules + shared `A:156-165` constants + `L:3183-3291`, `2802-3030`; frame/exit core helpers stay core |
| bool_lit | `LOGIC` `A:73-77`; `LOGICAL` `159-160`; `OPERATION` `170-171`; `primary` yes/no `565-603` (constraints `595-598`); `unary` `!` `479-487` | `L:2311-2315` const_bool; `2679-2689` bool_settled; `2527-2539` logic; `2572-2578` not; `6956-6964` truth_taken | `Y:191-207` bool layout; `T` literal typing through `A:595-598` | `L:6559 unscalar -`, `6566 null_operand H` | `lowers_spec`, `equality_spec`, `widen_spec`, `forms_spec`, `unwritten_consts_spec`, `types_spec` | yes/no grammar + constraints + bool/not/logic lowerings + voices + specs |
| bytes | no own rule; `ty`/`targs` `A:449-466`; `Bytes` is a `LANGUAGE_TYPES` head | `Y:191-207` layout `Bytes`; `L:2487-2506` bin (`avra_bytes_eq`); `7778-7799` `list_bytes`; no `Bytes` member verbs | `Y:191-207`; `T:601` overload comment; `I` declarations of `Bytes` in prelude | none dedicated (generic type/equality voices apply) | `lowers_spec`, `verbs_spec`, `types_spec`, `forms_spec`, `equality_spec` | type spelling/layout row + list_bytes verb + specs; CARRY §1 says bytes kept, so no missing-law blocker |
| cells | `let_` state/mut `A:349-371`; `cell` fold `478`; `assign` `417-426`; `primary`/`step` reads `491-538`, `565-603` | `L:3376-3408` state_box/cell; `7260-7325` Cell verbs; `1568-1581` cell_read; `4286-4289` cell_held | `I:793-805` state fields; `Y:191-207` `Cell` layout, `245` SHARED; `T` cell typing via `A` | `L:9206 unassignable H`, `9214 caught_written H`, `9222 deferred_written H`, `9230 unplaced_writing_seat H`, `9238 shared_writing_seat H`, `9249 maybe_gone H`, `9257 unmarked_receiver H`, `9265 no_field H`, `6772 seat_replaced H`, `6780 unwritable H` | `slots_spec`, `places_spec`, `identity_spec`, `once_spec`, `lowers_spec`, `forms_spec`, `warm_spec`, `warm_adversarial_spec` | state/mut/cell grammar + constraints + cell members table rows + mutation voices + specs |
| closures | `lambda` `A:675-687`, `arrow` `688-700`, `seat` `701-710`; roles `A:60-63`; `step` trails `491-538`; `trail` `539-551` | `L:4711-4782` closure/pronounced/closed/lambda_at; `L:4939-5062` apply/arguments; `L:3830-3905` caught/closure helpers | `I:667-691` fn_term; `T:1137-1230` typing voices; `C:1-107` call resolution | `L:6428 no_fn H`, `6551 writing_value H`, `6743 unfilled? (quote)`, `9206-9265` capture/mutation voices; `L:6672 unnamed_ref H` | `calls_spec`, `seats_spec`, `method_values_adversarial_spec`, `places_spec`, `slots_spec`, `lowers_spec`, `forms_spec`, `pieces_adversarial_spec` | lambda/arrow/seat grammar + constraints + closure region lowering (licensed imperative) + capture voices + specs |
| collects | `collect_` `A:245-256`; `cmember`/`component_` `257-258`; `settings`/`member` `227-228`; `soft` `734`; `primary` `565-603` | `L:5989-6142` collected/helpers; `6005-6010` collected_sites; `6225-6241` rows marks; `I:737-758` members_of/fns_of | `I:597-626` imports; `I:247-266` member_of; `T:572-615` verbs_of/filed; `P:1527-1600` marked fns/collect gathering | `L:6616 ungathered H`, `6624 unprojected H`, `6632 unordered H`, `6641 unadapted H`, `6649 unfit_member H`, `6657 unworn -`, `6664 unread_mark_arg H` | `collects_spec`, `instances_spec`, `companion_spec`, `forms_spec`, `lowers_spec`, `facts_spec` | collect grammar/typing rows + collected lowering + collect voices + `@mark`/`collect` laws; shared package gather stays core |
| components | `instance` `A:216-226`; `settings`/`member` `227-228`; `event`/`handler` `229-230`; `component_`/`cmember`/`headed` `257-259`; `worded`/`made` `563-564`; `record`/`init` `607-608` | `L:5917-5986` component_body/defaults/sites; `3303-3340` instanced; `5804-5901` recorded/updated | `I:806-818` component_members; `I:597-645` instance_of; `P:2460-2488` generator/reference; `P:2489-2555` generic growth | `L:6680 unplaced_child H`, `6688 updated_child H`, `6696 ungiven H`, `6657 unworn -`; `L:8325` dyn is impls | `instances_spec`, `companion_spec`, `collects_spec`, `forms_spec`, `lowers_spec`, `package_spec`, `types_spec` | component/instance/settings grammar + record-init constraints + component members/lowering + voices + specs; check event/handler expand laws are still absent (CARRY §1 partial) |
| consts | `const_` `A:325-334`; `primary` literal name `565-603`; `const_read` `783-784`; `const` in patterns via `F` | `L:3488-3491` constant; `5632-5639` constant_sites; `4685-4692` const_read; `2240-2248` consts_in; `L:2666-2711` const_*_settled; `L:2619-2790` binary static data | `I:954-1050` marks const reading; `F:1-69` const_patterns; `P:2895-2898` unwritten_const; `T:1253-1260` const_beside | `L:6451 untyped H`, `6460 unseen_type H`, `6535 unhashable H`, `6543 unidentified H`, `6574 unshown -`, `6761 uncrossed -`; `D` const law? | `consts_spec`, `unwritten_consts_spec`, `const_patterns_spec`, `equality_spec`, `forms_spec`, `lowers_spec` | const grammar + constraints + constant/const_read lowerings + settler rows + const pattern reading + voices + specs |
| ctxs | `ctx_` `A:335-340`; `ctx_set` `341-347`; `ctx_read` `348`; roles `51-56`; `primary` `567` | `L:3493-3555` contextual/context_set/context_read/helpers; `5640-5647` contextual_sites; `8374-8448` context voices | `S:1-79` parks/read-reach; `P:1642-1656` contexts_seen/imports_context; `I` context declarations | `L:8375 context_unknown H`, `8383 context_declared_inside H`, `8391 context_set_aloft H`, `8435 context_called -`, `8439 context_set_unread H`; trap string `8398 context_unset`; `L:9245 lent_reached` | `contexts_spec`, `lowers_spec`, `package_spec`, `forms_spec`, `pieces_adversarial_spec` | ctx grammar/constraints + context lowerings + context-only voices + `parks.av` reads/reach; specs |
| defers | `control` `defer`/`errdefer` `A:372-379`; `return_`/`fail_` `415-416`; `OWNED_EXIT` `128-129`; `sugar failed` `792` | `L:3109-3117` deferred; `L:2802-3030` frame/endings; `L:2541-2569` leave; `L:6480-6487` cleanup_unbounded; `L:9221 deferred_written` | `I:526-572` bodies_of/definitions; `P:2170-2180` definitions_of; `P:1890-1905` statements | `L:6481 cleanup_unbounded H`, `9222 deferred_written H`, `9249 maybe_gone H`; `L:9245 lent_reached` string | `defer_reads/`, `returns_spec`, `returns_across/`, `leaving_spec`, `unwind_spec`, `unwind_adversarial_spec`, `lowers_spec`, `forms_spec`, `places_spec` | control defer/fail grammar + `OWNED_EXIT` + `failed` sugar + frame/ending core classification + defer-specific voices + specs |
| enums | `enum_` `A:301-303`; `variant`/`payload` `302-303`; `PATTERN`/`PATTERN_TESTS` `93-118`; `match_`/`arms`/`arm`/`either`/`pattern` `766-784`; `when_`/`when_arm` `668-674`; `catch_`/`expr` `427-447` | `L:6844` variant; `6856` matched; `6863` tested; `6874` armed; `6894-6974` variant/bound/either/const/equal/truth/absence/any_taken; `9055-9118` list_taken; `9121-9139` chose | `K:1-229` coverage; `F:1-69` const_patterns; `Y:89-176` enum layout; `I:884-900` variants_of; `T` pattern constraints via `A` | `L:7121 unarmed -`, `7123 untagged -`, `9278 unexhausted_when H`; `K:211 misses H`, `219 unreached H`; `T:1200 unwalked H` | `coverage_spec`, `const_patterns_spec`, `types_spec`, `dyn_spec`, `lowers_spec`, `forms_spec`, `equality_spec` | enum/variant/payload + pattern/match/when grammar and constraints + pattern lowerings (licensed) + coverage/const-pattern reads + voices + specs |
| expr_spine | `LOOSE` `A:79-90`; `TIERS` `131-154`; `OPERATION`/`OPERAND` `168-171`; `binary`/`test`/`coalesced`/`unary`/`postfix` `467-488` | `L:2487-2539` bin/coalesce/logic; `L:2572-2593` not/negate | `A:73-77` LOGIC/BITS; `T:1137-1162` mismatch voices; `L:9044-9150` equality voices | `L:6368 not_int -`, `6371 no_operation -`, `6559 unscalar -`, `6566 null_operand H`, `9045 uncompared H`, `9143 incomparable H` | `equality_spec`, `widen_spec`, `forms_spec`, `lowers_spec`, `types_spec` | expression spine grammar/tier constants/constraints + bin/not/negate/logic/coalesce choices + equality voices + specs |
| expr_stmt | `plain` floor `A:215`; `assign` `417-426`; `expr` `427-432`; `primary`/`step` `491-538`, `565-603`; `map`/`record`/`list` heads handled by their features | `L:4939-5062` apply/arguments (floor); `L:3183-3186` declared; `L:3409-3448` store; `L:3363-3375` read; `L:6216-6218` passed | `I:534-594` item_of/declared_of; `P:1890-1905` program definitions | `L:6711 unrecorded -`, `6728 unlisted -`, `6788 unstepped -`, `7978 unmapped -`, `7980 unspread_map -`, `7988 unkeyed -` | `places_spec`, `lowers_spec`, `forms_spec`, `equality_spec` | `plain` floor, assign/expr grammar + constraints + floor/read lowering selection + literal container voices + specs |
| floats | `fraction`/`scaled` tokens `A:189-209`; `primary` constraints `A:565-603`; tiers `131-154` | `L:2325-2332` const_float; `2690-2700` float_settled; `2487-2506` bin; `2579-2593` negate; `7186-7259` machine float ops | `Y:191-207`, `349-357` widths; `L:7199-7259` ToInt bounds/int_refused; prelude `ToInt` | `L:6559 unscalar -`, `6574 unshown -`, `9045 uncompared H`, `9143 incomparable H`; `L:6368 not_int -` shared | `equality_spec`, `widen_spec`, `forms_spec`, `lowers_spec`, `types_spec` | fraction/scaled tokens + float constraints + const/float machine lowerings + float layout/width rows + voices + specs |
| fns | `fn_` `A:260-275`; `tparams`/`param` `276-290`; `self_` `313-324`; `trait_`/`impl_` `304-311`; `decl` `240`; `ty`/`targs`/`fn_seat` `449-466` | `L:3450-3487` unit; `5624-5631` unit_sites; `3183` declared; `6191-6218` selfish/methods/statics/passed; `509-527` call resolution helpers | `I:627-771` signatures/fn_term/seats; `T:1246-1363` typed_file/results; `P:1935-1974` definers/symbols_declared; `P:2560-2565` defined_twice; `P:2313-2335` hosted/misnamed/orphaned; `P:2837-2842` circled | `L:6420 refused_value -`, `6428 no_fn H`, `6436 unsigned -`, `6443 generic_left_off H`, `6451 untyped H`, `6460 unseen_type H`, `6466 unlaid -`, `6476 unbound -`, `6489 minted_late -`, `6520 uninstanced -`, `6527 generic_value H`, `6581 unanswerable H`, `6589 selfless H`, `7966 unlowered_verb -`, `8008 unstatic H`, `8016 off_value H`, `8024 field_and_method H`, `2565 unvalued H`; `P:2314 misnamed H`, `2321 orphaned H`, `2330 hosted_apart H`, `2550 expansive H`, `2561 defined_twice -`, `2838 circled H` | `returns_spec`, `leaving_spec`, `once_spec`, `seats_spec`, `calls_spec`, `places_spec`, `lowers_spec`, `package_spec`, `packages_spec`, `program_adversarial_spec`, `pieces_adversarial_spec`, `types_spec`, `forms_spec`, `dyn_spec` | fn/tparam/param/self grammar + constraints + unit/signature/call resolution + fn voices + specs; generic machinery core remains |
| formats | none (CARRY §1: missing; no `Format`/typed-hole pattern in avra3) | none | none | none | none | no pieces to move yet; create `features/formats/` only when the missing feature lands (task should record gap) |
| grammar_lit | token `body` `A:212`; `grammar_`/`grammar_d` `604-605`; `parsed_with`/`grammar_bodies`/`grammars_declared` `806-844` | none in `L` (expansion handled in `P`/`W`) | `W:1-102` worded/grammar_read/expansion; `P:180-187` AvraBlockGrammar; `P:484-600` imported_words/block_grammar/block_verbs/block_refs/worded; `P:1978-1990` grammars/hosts | none dedicated | `worded_speed_spec`, `avra_spec`, `forms_spec` | grammar_/grammar_d/body + grammar body reader + worded expansion + specs; CARRY §1 partial: grammar_lit lacks lowering/laws |
| if_expr | `if_` `A:380-396`; `narrows` `382`; `chooses` `383-386`; constraints `387-394` | `L:4809-4818` branch | `T:1137-1230` typing mismatch voices; `N:153 passed_by`; `L:9045` equality | `T:1178 vacancy H` (empty block/map seat); `L:9045 uncompared H`, `9143 incomparable H`; branch has no own voice | `lowers_spec`, `forms_spec`, `leaving_spec`, `widen_spec`, `equality_spec`, `types_spec` | if_ rule/constraints + branch lowering + if-specific typing voices + specs |
| impls | `trait_` `A:304`; `impl_` `305-311`; `named_type` `312`; `self_` `313-324`; `tparams`/`param` `276-290`; `step` calls `491-538` | `L:6191-6218` selfish/methods/statics/passed; `5648-5664` methods_sites/statics_sites; `5064-5485` method/asked_method; `8240-8364` dyn helpers; `5624-5631` unit_sites | `T:1364-1420` contracts/contracted; `T:1137-1230` typing voices; `I:752-792` fns_of/impl_params/implied/received_by/fills; `D:182-240` overlapping impl members; `P:2313-2335` orphaned/misnamed; `P:2838` circled | `L:8325 unboxable H`, `8333 unfilled_member H`, `8341 undeclared_method H`, `8349 untabled -`, `8356 written_through_dyn H`; `T:1143 unwritable_seat H`, `1150 disagree H`, `1157 untaken H`, `1164 lacks H`, `1171 undecided H`, `1185 unimplemented H`, `1193 misnamed H`, `1200 unwalked H`, `1217 walked_alone H`, `1224 unshown H`; `D:208 imported_twice H`, `215 imported_and_declared H`, `235 overlapping H` | `dyn_spec`, `verbs_spec`, `types_spec`, `declarations_spec`, `companion_spec`, `forms_spec`, `method_values_adversarial_spec`, `package_spec`, `packages_spec` | trait/impl/named_type/self grammar + constraints + method/static resolution + dyn lowering + impl voices + contracts/typed checks + specs; contracts core stays types |
| ints | `number` token `A:180-188`; `primary` constraints `565-603`; `TIERS` `131-154` | `L:2304-2309` const_int; `2666-2678` int_settled; `2487-2506` bin; `2579-2593` negate; `7186-7259` int wrapping/checked machine verbs | `Y:191-207`, `349-357`; `T:1137-1162` typing voices | `L:6368 not_int -`, `6371 no_operation -`, `6559 unscalar -`, `9045 uncompared H`, `9143 incomparable H` | `equality_spec`, `widen_spec`, `forms_spec`, `lowers_spec`, `types_spec` | number token + int constraints + int const/checked/wrapping lowerings + int voices + specs |
| let_stmt | `let_` `A:349-371`; `cell` `478`; `assign` `417-426`; `plain` `215` | `L:3292-3361` bind/bind_present; `L:3363-3408` read/state_box/cell; `L:3409-3448` store | `I:458-471` surface/read; `N:147-158` passed_of; `T` let constraints via `A` | `N:153 passed_by H`; `L:6476 unbound -`, `2565 unvalued H`, `9206-9276` assignment/mutation voices | `places_spec`, `slots_spec`, `lowers_spec`, `names_spec`, `leaving_spec`, `forms_spec`, `once_spec`, `identity_spec`, `consts_spec` | let_ rule/constraints + bind/bind_present/state/cell/read lowerings + let voices + specs |
| lists | `list` `A:637-642`; `element` `643-650`; `comp` `651-664`; `list_pattern` `746-755`; `PATTERN` `93-118` | `L:2598-2618` listed; `2741-2760` element/list settled; `2780-2801` pushed/spread_into; `4851-4875` comp_walk/comp_if; `7710-7849` List verbs; `9055-9118` list_taken | `Y:277-312` WALKABLE; `I` list patterns via `A`; `T` list constraints via `A` | `L:6611 unindexed -`, `6728 unlisted -`, `7973 unpopped -`, `6467 unwalked -`; `T:1200 unwalked H`, `1217 walked_alone H`; `L:9045/9143` equality | `listed_spec`, `stride_spec`, `slots_spec`, `const_patterns_spec`, `equality_spec`, `widen_spec`, `lowers_spec`, `forms_spec`, `types_spec`, `verbs_spec`, `verb_rows_spec` | list/element/comp/list_pattern grammar + constraints + listed/pushed/spread/comp/list/member lowerings + list voices + specs |
| loops | `for_` `A:397`; `jump` `398`; `while_` `400-411`; `LOOP_ROLE` `64-66`; `WALKED_BY_EXPR` `120-126` | `L:4820-4886` loop/walk/comp_walk/comp_if/jump; `L:4290-4319` walked/looped; `L:4344-4375` chosen/first_index helpers | `Y:277-312` WALKABLE/avra_walk; `T:1199-1228` walk voices; `N:139-145` conditioned | `L:6469 labelled_jump H`, `6467 unwalked -`; `T:1200 unwalked H`, `1217 walked_alone H`; `N:140 conditioned H` | `lowers_spec`, `forms_spec`, `leaving_spec`, `returns_spec`, `names_spec`, `types_spec`, `coverage_spec` | for/jump/while grammar + walk constraints + loop/walk/jump lowerings + loop voices + specs |
| maps | `map` `A:609-619`; `entry` `620-626`; `step` index `491-538`; `primary` map `567` | `L:7464-7628` mapped/map_entry/map_spread; `7629-7709` Map verbs; `4401-4421` walk_source; `4497-4535` map keys helpers | `Y:277-312` WALKABLE map/keys; `T:1137-1230` typing; `L:7988 unkeyed` | `L:7978 unmapped -`, `7980 unspread_map -`, `7983 unheld_value -`, `7988 unkeyed -`; `T:1200 unwalked H`, `1217 walked_alone H` | `listed_spec`, `lowers_spec`, `verbs_spec`, `verb_rows_spec`, `forms_spec`, `equality_spec`, `types_spec`, `packages_spec` | map/entry grammar + constraints + mapped/entry/spread/map/verb/member lowerings + map voices + specs |
| modules | `use_`/`path`/`use_item` `A:237-239`; `decl` `240`; `export use` `240`; `primary` path/generic `565-603` | `L` imports not lowered except `declared` (`3183`) and call resolution; `L:2240-2299` consts/fns/reads helpers | `M:1-179` imports_refused/modules; `D:1-239` declarations_of/laws; `N:1-218` scoping/undefined; `T:900-1104` name_passes/placed_in; `P:176-430` manifest/listing/sources; `P:484-760` words/modules/surface/homes; `P:944-1104` laws/foreign imports/names; `P:2255-2310` packages/defs; `P:2368-2560` asking/generics | `M:143 no_module H`, `154 declares_no H`, `161 keeps_private H`, `168 no_package H`, `175 unscoped H`; `D:208 imported_twice H`, `215 imported_and_declared H`; `P:2314 misnamed H`, `2321 orphaned H`, `2330 hosted_apart H`, `2838 circled H`; `N:161 undefined H`, `172 twice H`, `180 floored H` | `imports_spec`, `names_spec`, `declarations_spec`, `packages_spec`, `package_spec`, `package_files_spec`, `listed_spec`, `heads_adversarial_spec`, `symbols_adversarial_spec` | use/path grammar + import resolution + module/declaration laws + module voices + package driver split; package/listing/engine core stays core |
| mutation | `let_` mut/state `A:349-371`; `assign` `417-426`; `cell` `478`; `step` `491-538` | `L:3409-3448` store; `3392-3408` cell; `3376-3391` state_box; `3292-3361` bind; `1000-1040` names_written/read_in; `1041-1100` laid_as/laid_present; `1454-1520` slots/fields | `L:9206-9276` assignment/cells voices; `L:6772 seat_replaced H`, `6780 unwritable H`; `N` root rules | `L:9206 unassignable H`, `9214 caught_written H`, `9222 deferred_written H`, `9230 unplaced_writing_seat H`, `9238 shared_writing_seat H`, `9249 maybe_gone H`, `9257 unmarked_receiver H`, `9265 no_field H`, `6772 seat_replaced H`, `6780 unwritable H` | `places_spec`, `slots_spec`, `identity_spec`, `lowers_spec`, `forms_spec` | assign/mut grammar + store/cell/state lowerings + path-copy rules/voices + specs; path rules core stays core |
| narrows | `if_` `A:380-396` (`narrows`); `test` `is` `468-476`; `match_`/patterns `766-784` | `L:6863` tested; no separate narrows lowering found (CARRY §1 partial) | `T:1137-1230` dyn/mismatch voices; `Y:191-207` | no dedicated narrows voice; shared `L:9206...` mutation voices and `K:211,219` enum coverage | `types_spec`, `coverage_spec`, `forms_spec`, `lowers_spec` | if_/test/pattern narrow shapes + tested lowering + specs; record the missing type-test pattern lowering (CARRY §1 partial) |
| nullable | `ty` `?` `A:449-466`; `test` `468-476`; `coalesced` `477`; `try_` `490`; `step` forced/asked/tried `491-538`; `nil` `567`; `PATTERN` present `93-118` | `L:2317-2319` absence; `2507-2524` coalesce; `5426-5803` asked_method/property/applied; `7375-7435` forced/tried; `6965-6971` absence_taken | `Y:54-68` nullable_laid; `T:1343-1362` untried/uncaught/unpassing; `I:627-660` optional seat signatures | `L:6603 absent_member H`, `7404 unforced H`, `7437 untried H`, `6566 null_operand H`; `T:1343 untried_type H`, `1350 uncaught_type H`, `1357 unpassing H` | `lowers_spec`, `equality_spec`, `forms_spec`, `widen_spec`, `types_spec`, `seats_spec`, `slots_spec` | nullable type spelling/coalesce/forced/asked grammar + constraints + nullable lowerings + nullable voices + specs |
| quote | `quote_` `A:711-725`; `template_decl`/`template_decls` `726-730`; `hole`/`named_hole` `731-732`; `primary` `565-603`; `worded` `563` | `L:2342-2395` templated; `L:2447-2483` decoded/raw_cut/cut/literal; `L:2475` source marks | `I:1013-1049` lone_primary/moved_aside/unquoted; `Q:1-283` meta literal; `G` companion generation; `T:1137-1230` typing | `L:6732 homeless_quote H`, `6739 unwritten_quote -`, `6743 unfilled H`, `6751 seatless H`, `6672 unnamed_ref H`, `6574 unshown -` | `decls_quote_spec`, `holes_adversarial_spec`, `meta_literal_spec`, `meta_literal_fields_spec`, `generated_spec`, `forms_spec`, `companion_spec` | quote/template/hole/worded grammar + constraints + templated lowering + quote voices + specs; CARRY §1 partial: quote patterns still absent |
| ranges | `TIERS` `..` `A:131-154`; `for_` `397`; `primary` `565-603` | `L:4929-4936` ranged; `7859-7927` Range verbs; `Y:282-312` WALKABLE | `Y:282-312`; prelude `Range` type | none dedicated | `listed_spec`, `verbs_spec`, `verb_rows_spec`, `lowers_spec`, `forms_spec`, `types_spec` | `..` tier/range type constraints + ranged lowering + Range member rows + specs; Range members started by S1b patches |
| results | `expr`/`catch_` `A:427-447`; `return_`/`fail_` `415-416`; `try_` `490`; `step` tried `491-538`; `sugar failed` `792` | `L:3031-3057` caught_by; `3118-3141` recovered; `3142-3171` cancel_caught; `7375-7435` forced/tried | `T:1343-1362` result typing voices; `A:415-416` EXITS; `Y:69-76` result_layout | `L:6345 uncaught -`, `7404 unforced H`, `7437 untried H`; `T:1343 untried_type H`, `1350 uncaught_type H`, `1357 unpassing H` | `unwind_spec`, `unwind_adversarial_spec`, `returns_spec`, `returns_across/`, `forms_spec`, `lowers_spec`, `equality_spec`, `places_spec` | expr/catch/return/fail/try/failed grammar + constraints + caught/recovered/forced/tried lowerings + result voices + specs |
| select_expr | `select_` `A:666`; `sel_arm` `667`; `primary` `567` | none (CARRY §1: missing) | none | none | none | no pieces to move yet; grammar exists only; record missing semantics (task) |
| specs | `spec_`/`given_`/`then_` `A:231-233`; sugars `spec_block`/`given_block`/`then_block` `787-789`; `stmt`/`plain` `213-215` | none in `L` (words are prelude calls); `V:1-110` test discovery; `P:2859-2890` is_spec/lent | `V:1-110` tested; `P:442-452` specs_lent; `P:1889-1905` statements | none dedicated (names `N:161 undefined H` applies) | `specs_spec`, `tested_spec`, `voices_spec`, `package_spec` | spec/given/then grammar + sugars + specs lint/lent rules + tested listing + specs |
| stmt_spine | `program`/`stmt`/`plain` `A:213-215`; `decl` `240`; `block` `448`; `spec_/given_/then_` `231-233`; `use_` `237-239`; `SEQUENCE`/`DECLARED`/`EXITS` `156-165` | `L:3183-3291` declared/sequence/program_run; `L:493-529` unread_in/folded; `L:6349 unlowered -`, `2565 unvalued H`, `6365 not_one -` | `I:307-340`, `512-594` surface/items; `P:1890-1905` definitions/statements; `N:134-137` strays | `L:2565 unvalued H`, `6349 unlowered -`, `6365 not_one -`, `6374 kept_again` label; `N:135-137` 3 strays from `A:317,398,415-416` (plain string, no voice) | `avra_spec`, `voices_spec`, `forms_spec`, `lowers_spec`, `pieces_adversarial_spec`, `cut_spec`, `items_spec`, `program_adversarial_spec`, `package_spec` | program/stmt/plain/decl grammar + shared constants + sequence/program_run/declared lowerings + unread/kept-word voices + specs |
| str_lit | `text`/`long_text` tokens `A:210-211`; `str` `234`; `spliced` `627-631`; `long_spliced` `632-636`; `heart`/`band` in `567`; `primary` `565-603` | `L:2333-2339` const_str; `2400-2408` splice; `2410-2418` long_splice; `2420-2435` const_raw; `2447-2483` decoded helpers; `2701-2711` str_settled | `T:1224 unshown H`; `A:189-212` tokens; `A:234` str; `I` literal values | `L:6574 unshown -`; `T:1224 unshown H` (hole text only); `L:6566 null_operand H` shared | `lowers_spec`, `forms_spec`, `equality_spec`, `types_spec`, `unwritten_consts_spec`, `consts_spec` | text/long_text/spliced grammar + string constraints + const_str/splice/long_splice/const_raw/decoded lowerings + string voices + specs |
| structs | `type_` `A:291-298`; `record_type` `299`; `field` `300`; `record`/`init` `607-608`; `step with` `495`; `impl` `305-311` | `L:5804-5901` recorded/updated; `5902-5915` fields_defaulted; `6143-6168` given/unnamed_init; `3183-3186` declared; `L:1454-1520` fields/slots | `I:793-805` fields_of; `I:752-792` members/impl; `Y:77-176` declared record layout; `T:1137-1170` mismatch/member voices | `L:6696 ungiven H`, `6704 headless_default -`, `6711 unrecorded -`, `6714 spread_init -`, `6725 unslotted -`, `9265 no_field H`; `T:1143 unwritable_seat H`, `1150 disagree H`, `1157 untaken H`, `1164 lacks H` | `types_spec`, `declarations_spec`, `slots_spec`, `stride_spec`, `generic_layout_spec`, `forms_spec`, `companion_spec`, `lowers_spec`, `equality_spec`, `widen_spec` | type_/record_type/field/record/init/with grammar + constraints + recorded/updated/given/fields_defaulted lowerings + struct voices + layouts record part + specs; `@sealed`/spread laws still missing per CARRY |
| sublang | token `body` `A:212`; `worded` `563`; `made` `564`; `grammar_`/`grammar_d` `604-605`; `primary` `565-567` | none in `L` (expansion in `P`/`W`) | `W:1-102` worded_at/worded_rule/grammar_read/expanded_fill/worded_fill; `P:484-600` words/block_grammar/verbs/refs/worded; `P:180-187` block grammar type | none dedicated | `worded_speed_spec`, `forms_spec`, `avra_spec` | body token + worded/made/grammar_/grammar_d grammar + `worded.av` + block grammar reader + specs |
| tables | `table_` `A:737-743`; `row` `744`; `rule row` `744`; typing `List<of>` `741` | `L:6169-6177` rowless_table; `L:6178-6190` indexed; `B:1-74` tabled rows reader | `I:747-758` list_pattern? no; `T:??` table type through `A:741`; `B:18-74` | `L:6718 row_width H` | `tabled_spec`, `forms_spec`, `lowers_spec`, `types_spec` | table_/row grammar + `List<of>` constraint + table-to-record rewrite (`tabled.av`) + rowless/indexed lowering + row_width voice + specs |
| tasks | `within_` `A:412`; `spawn_` `414`; `role CLOSES_ROLE` `60-63`; `step` await/cancel `491-538`; `spawn` primary `567`; `Task`/`Tasks` prelude heads | `L:4783-4791` spawned; `L:3142-3171` cancel_caught; `L:7342-7346` task_await; `L:7347-7354` tasks_new; `L:3059-3083` tasks_held/bears_task/unowned/escapes | `S:1-79` parks/body_reaches/reads; `P:1642-1656` contexts; `L:1594-1600` awaited; `L:2802-3030` endings | `L:8108 unmeasured H`, `8116 deadline_unread H`, `8124 task_outlives H`, `8132 task_overwritten H`, `8140 task_unheld H`; `L:3142 cancel` uses result voices | `tasks_spec`, `task_law_spec`, `unwind_spec`, `unwind_adversarial_spec`, `parks_spec`, `forms_spec`, `lowers_spec` | within/spawn grammar + constraints + spawned/cancel/await/tasks lowerings + task/within voices + parks reach + specs |
| type_expr | `ty` `A:449-463`; `targs`/`targ`/`fn_seat` `464-466`; `fn_`/`param` `260-290`; `type_` `291-300`; `enum_` `301-303`; `trait_`/`impl_` `304-311`; `named_type` `312`; `self_` `313-324` | `L:1329-1498` symbols/signatures/called/hashes/identity; `L:4514-4535` map keys; `L:1472` etc; `L:4604-4692` generic/declared read | `Y:1-370` all layouts; `T:1-1608` all types/layers/schemes/contracts/typed read; `I:233-306`, `627-900` schemes/signatures/members/fields/variants; `A:174-800` all constraints | `T:1143 unwritable_seat H`, `1150 disagree H`, `1157 untaken H`, `1164 lacks H`, `1171 undecided H`, `1178 vacancy H`, `1185 unimplemented H`, `1193 misnamed H`, `1200 unwalked H`, `1217 walked_alone H`, `1224 unshown H`, `1343 untried_type H`, `1350 uncaught_type H`, `1357 unpassing H`; `L:6466 unlaid -`, `6761 uncrossed -`, `6765 relaid -` | `types_spec`, `types_adversarial_spec`, `layouts_spec`, `generic_layout_spec`, `widen_spec`, `equality_spec`, `seats_spec`, `forms_spec`, `symbols_adversarial_spec`, `heads_adversarial_spec` | type spelling/layout/fn-seat grammar + declared type/scheme code (`I`/`T`) + layout rules (`Y`) + type voices + specs; the solver/store is core, feature-owned type functions move as tables/rows |
| when_expr | `when_` `A:668-673`; `when_arm` `674`; `primary` `565-567` | `L:9121-9139` chose; `L:6977-7055` arms helpers | `T` typing constraints from `A:671,674`; `L:9278 unexhausted_when H` | `L:9278 unexhausted_when H` | `forms_spec`, `lowers_spec` | when_/when_arm grammar + constraints + chose lowering + unexhausted voice + specs |

### 1a. Stage-file pieces that have no feature owner yet

- **Core / shared** (not a feature): `L:1-490` lowering context and program assembly; `L:491-2299` package/definition
  helpers and unread/kept-word folding; `L:2802-3029` frames/endings; `L:3556-4708` register/box/seat/layout plumbing;
  `L:6219-6340` mark/row/unwind plumbing; `Y:1-370` layout rules (shared by type_expr, nullable, structs, enums,
  lists, maps); `T:1-1132` type solver/layers/schemes; `I:1-306`, `307-533`, `954-1149` item/surface/span/symbol
  machinery; `P:1-176`, `229-430`, `760-944`, `1075-1935`, `1974-2160`, `2195-2898` package/engine driver;
  `N:1-134`, `187-218`; `D:1-196`; `M:1-141`; `C:1-107`; `R:1-453`; `H:1-200`; `J:1-37`; `X:1-388`; `O:1-87`.
- **Grammar rules currently have no row of their own:** the 112 `rule` entries, 11 `token` entries and 11 `sugar`
  entries live as nested settings of the one `export syntax Avra` instance (`A:174-800`). `AvraFace` describes the
  instance (`instance` field) but does not surface its setting members as rows. The S2 `language_feature` component
  has the same shape (`features/<f>/mod.av` declares an instance whose `rules`/`voices` are settings), and S2's
  `avra.av` `rules: [within_feature].flat_map(...)` is a computed setting. Any §15 check must therefore produce its
  rows where a component instance's settings are read, not only from `AvraFace.marks`.
- **Missing feature pieces (CARRY §1):** `formats` and `select_expr` have no lowering/typing/members/voices/specs;
  `asset`, `annotations`, `components`, `grammar_lit`, `narrows`, `quote`, `structs` are partial (missing laws or
  semantics listed in CARRY §1). Their tasks record the gap; they cannot be moved as complete features yet.

## 2. §16 — every error avra3 can emit vs a voices row, witness, golden or help

On base `b318b523de` there is **no voices row, no kind, no remedy/fix, no witness, no golden, and no `avra voices`
check** for any avra3 error:

- `AvraVoice` is `{ said: string, help: string? = null, labels: List<AvraLabel> = [], cause: AvraCause }`
  (`items.av:54-85`). `rendered` (`items.av:83-86`) prints `said` plus optional `help`; there is no `kind`, no
  `remedy`, no `Suggestion`, no registry lookup, and no golden test.
- `voices_spec.av` has 5 cases, all ad-hoc string assertions on parse/keyword display; it has no registry test.
- `lowers_spec` and other specs assert many `voice.said` strings directly, but there is no per-error witness filed
  beside the error and no golden rendering (the only `.expected` files are `defer_reads.expected` and
  `returns_across.expected`, program outputs, not diagnostics).
- The landed S1 placement law adds 3 voices (`O:68-88`, all with `help`), still without kind/row/witness/golden.

### 2a. Constructor inventory by source file (exact, scanner over `packages/std-avra/src`)

| File | feature(s) owning its rules today | `AvraVoice` constructors | with help | without help | voices row | witness | golden | kind/fix |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| `lowers.av` | all lowering features (see feature table) | 106 | 65 | 41 | 0 | 0 | 0 | 0 |
| `types.av` | typing / impls / nullable / results / expressions | 14 | 14 | 0 | 0 | 0 | 0 | 0 |
| `package.av` | modules / fns / generics / package laws | 6 | 5 | 1 | 0 | 0 | 0 | 0 |
| `declarations.av` | declarations / modules / impls | 5 | 3 | 2 | 0 | 0 | 0 | 0 |
| `imports.av` | modules | 5 | 5 | 0 | 0 | 0 | 0 | 0 |
| `names.av` | modules / names / loops / let | 5 | 5 | 0 | 0 | 0 | 0 | 0 |
| `coverage.av` | enums / match | 2 | 2 | 0 | 0 | 0 | 0 | 0 |
| `generated.av` | annotations / quote | 2 | 1 | 1 | 0 | 0 | 0 | 0 |
| `placement.av` | compiler placement law | 3 | 3 | 0 | 0 | 0 | 0 | 0 |
| `items.av` | shared `said_at` wrapper | 1 | 0 | 1 | 0 | 0 | 0 | 0 |
| **total** | | **149** | **103** | **46** | **0** | **0** | **0** | **0** |

Appendix A lists every constructor (file:line name `H`/`-`) so each can become a row once its feature lands.

### 2b. Errors emitted with no constructor and/or no help at all

These paths do not even reach an `AvraVoice` with help; all lack row, kind, witness and golden too:

- **Parse errors (`std-syntax`):** `AVRA.said` (`std-syntax/src/failures.av:98-103`: `expected …`, kept-word
  wording, `too_deep`) is wrapped by `lowers.av:502-513` via `items.av:74 said_at`; every `SyntaxFailure` /
  `SyntaxMismatch` message has no kind/help/witness/golden. `std-syntax/src/failures.av:12`, `terms.av:326`,
  `conflicts.av:22-27`, `conflicts.av:109`, `scoping.av:326-345`, `views.av:256-272` produce these plain strings.
- **Scoping strays (3):** `avra.av:317` (`self`), `avra.av:398` (`break`/`continue`), `avra.av:415-416` +
  `OWNED_EXIT` `128-129` (`return`/`fail`), emitted by `names.av:134-137` through `said_at`; no voice constructor,
  no help.
- **Declaration bare messages (3):** `declarations.av:201 declared_twice`, `203 exported_twice`,
  `232 wrong_arity` through `refused(s, said)` (`197`), no help.
- **Generator words (`1 path`):** `generated.av:1089 unmade(said)` passes the generator's own words as `said`, no
  help/kind.
- **Labels:** `names.av:168 read_again` (label), `lowers.av:6374 kept_again` (label), no help.
- **No-help `AvraVoice` constructors (46 sites; 44 fixed messages + 2 wrappers):**
  - `declarations.av`: `197 refused` (wrapper), `228 misfilled`;
  - `generated.av`: `1089 unmade` (dynamic);
  - `items.av`: `74 said_at` (wrapper);
  - `lowers.av`: `6345 uncaught`, `6349 unlowered`, `6355 unknown_verb`, `6359 unresolved`, `6365 not_one`,
    `6368 not_int`, `6371 no_operation`, `6420 refused_value`, `6436 unsigned`, `6466 unlaid`, `6467 unwalked`,
    `6476 unbound`, `6489 minted_late`, `6498 unnamed_row`, `6507 untested_row`, `6515 unmarked_rule`,
    `6520 uninstanced`, `6559 unscalar`, `6574 unshown`, `6597 unread_member`, `6611 unindexed`, `6657 unworn`,
    `6704 headless_default`, `6711 unrecorded`, `6714 spread_init`, `6725 unslotted`, `6728 unlisted`,
    `6739 unwritten_quote`, `6761 uncrossed`, `6765 relaid`, `6788 unstepped`, `7121 unarmed`, `7123 untagged`,
    `7966 unlowered_verb`, `7973 unpopped`, `7978 unmapped`, `7980 unspread_map`, `7983 unheld_value`,
    `7988 unkeyed`, `8349 untabled`, `8435 context_called`;
  - `package.av`: `2561 defined_twice`.
- **Runtime trap wording (not `AvraVoice`):** `lowers.av:8398 context_unset`, `lowers.av:9245 lent_reached`; these
  are plain strings emitted on the trap channel and have no row/help/golden either (out of §16's compiler voices
  scope unless §16 covers run-time traps too).

### 2c. What each feature owes under §16

Each feature's `mod.av` voices table must hold one row per error it owns (the S2 template has
`AvraFeatureVoice { word, law, help, remedy }`; it is a start but incomplete for §16):
`kind = <feature>.<word>` derived, `law`/`said` in plain language (the rule, not the symptom), `help` non-empty,
`remedy` `Help` or `Fix` with a machine-applicable `Suggestion` where the law allows, a **witness** file under
`features/<f>/tests/voices/<kind>.av` that draws exactly that kind, and a **golden** rendering
`features/<f>/tests/voices/<kind>.golden` pinned from the structured diagnostic. `std-syntax` parse diagnostics need
their own rows (a `syntax`/parse feature or core voices table) because their wording is generated by `failures.av`
and `terms.av`; the 3 `strays` need rows from the grammar rules that declare them. Duplicate/overlapping messages
should be merged into one law row (e.g. `unwalked` appears as a lowering voice and a types/for voice; `misnamed`
appears in `types.av` and `package.av`; `uncompared`/`incomparable` and `unassignable` families are closely related).
The 46 no-help constructors and the bare-string paths above must be either given help or classified as `Defect`
(with a separate witness/golden policy) — no row may land with an empty help for a `Law`.

## 3. Design: the check refusing a feature's rule in a stage file, as a query over store rows (§14)

Today's `placement.av:29-45` is an imperative scan over `surfaces`: it rebuilds every face, every mark, every rule
name on each call, uses linear `listed.contains` and `rules.any` scans, only sees marks that are themselves marked
`@feature_rule` (the four fn marks), and cannot see nested component settings (grammar rules/tokens/sugars/voices).
The §14 replacement is one relation, filed once per item beside `Declared`/`Param`/`Field`/`Member`, and queried by
index.

### 3a. Rows

Add to `facts.av` (next to `Declared`, `Param`, `Field`, `Member`):

```avra
@Relation
export type FeaturePiece = {
    def: AvraDef,                  // package + file + declaring item
    @indexed feature: string?,     // "features/<name>/" -> name; null = stage/core file
    @indexed purpose: string,      // "rule" | "token" | "sugar" | "lowering" | "resolver" | "settler"
                                   // | "verb" | "member" | "pattern" | "law" | "voice" | "test" | "typing"
    @indexed name: string,         // rule/fn/voice/member/test name
    file: AvraSourceFile,          // by package + path, never a disk path
    item: int,                     // item index within the file (for the refusal's place)
}

@Relation
export type FeatureImport = {
    @indexed from: string?,        // feature of the importing file
    @indexed to: string?,          // feature named by a `use features.<to>...`; null for other imports
    file: AvraSourceFile,
    item: int,
}
```

- A thin `FeaturePiece` row is also filed for **unmoved baseline** entries (or the baseline stays the one
  `@unmoved` declaration read into a relation `Unmoved { @indexed name: string }`, filed by the same question that
  reads `@unmoved`); the one baseline mechanism shrinks as rules move, matching the lead's note to FEATURES lane.
- `feature` is derived at filing from `path` relative to the package's `src` root: `features/<name>/<rest>` gives
  `<name>`; everything else gives `null`. Keeping the file path in the row means the query never re-splits paths.
- Rows are filed from what is already read: `AvraFace` for marked fns (`@lowering`, `@resolving`, `@settling`,
  `@verb`) and any future `@law`/`@voice` marks; and **the component-instance member reader** for nested settings
  (`rule`, `token`, `sugar`, `language_feature.rules`, `language_feature.voices`, `voices` table rows, `members`
  table rows). That second producer is the missing piece S1 does not have; it adds O(setting members) over the
  already-parsed `syntax`/`language_feature` instance, not a new parse. Tests are filed from `tested.av`'s directory
  listing (`V:35-70`) as `purpose="test"` rows by file path, keyed by test name.
- One row per piece, no arrays in fields: `FeaturePiece.rows()` is flat and indexable; a `where_feature(null)` probe
  finds every stage-file piece; a `where_name(n)` probe finds whether a baseline name still stands outside.

### 3b. Queries (the check)

Run in the package's `judged`/`avra check` path after filing (same point `placement.av` runs today):

1. **Stage-file rule:** `FeaturePiece.where_feature(null).filter(purpose in rules/pieces and name !in Unmoved)`
   -> one refusal per row with `stray_rule` (voice gains kind/help/witness/golden per §16).
2. **Baseline only shrinks:** for each `Unmoved.where_name(name)` ask `FeaturePiece.where_name(name)` filtered
   `feature == null`; none -> `moved_rule` refusal.
3. **Feature reads another feature:** `FeatureImport.rows()` filtered `to != null && from != null && to != from` ->
   `crossed` refusal (or indexed `where_from` + probe `to`); same query covers an unlisted feature import.
4. **Feature directory must exist for every listed feature:** the composing list's names are a list asked through
   the same declaration rows (`FeatureDecl { @indexed name }`), and the check asks each has at least one
   `FeaturePiece.where_feature(name)` row; a listed but empty/unlisted feature is refused.
5. **Voices row completeness (when §16 tables land):** `VoiceRow { @indexed kind, @indexed feature, has_help,
   has_witness, has_golden, has_fix }`; queries for duplicate kind (`grouped_by(kind)` length > 1), missing
   help/witness/golden, and a `Law` with no voice row's kind matching its emitted voice (the refusal site names its
   row's kind; a voice without a row is refused at compile time). This extends the same placement query rather than
   adding a second walk.
6. **Typing/lowering/members outside their feature:** these are already `FeaturePiece` rows (`purpose` =
   `typing` / `members` / `patterns` / `laws`). A `typing` constraint or member table declared in a stage file has
   `feature == null` and is caught by query 1; a move that leaves a feature piece in `types.av`/`lowers.av` is one
   index probe away.

### 3c. Cost

- **Filing:** `filed_in`/`filed_item` already walks each item's `AvraFace` once per edit and writes
  `Declared/Param/Field/Member`. Adding `FeaturePiece` rows is O(1) per marked face plus O(1) per setting member of
  `syntax`/`language_feature` instances; it touches no new parse and no new query. On std-avra's current source:
  ~144 marked rules + ~134 grammar/token/sugar entries + ~149 voice rows + ~50 member/law rows/tests ≈ ~500-700
  rows, a few tens of KB of encoded rows in the pod/store (same order as the existing `Declared`/`Member` rows).
  Warm edits re-file only the changed item (item identity is content hash), so a leaf edit adds/updates at most a
  handful of rows.
- **Query:** `FeaturePiece.where_feature(null)` is an index probe, O(rows matching null) — all current strays/rows
  are in stage files, so O(R) with R≈700 in the worst case on std-avra; after migration R drops to baseline + zero,
  and the common case is O(baseline) (`Unmoved` index probes, 141 names) plus O(1) probes for cross-feature reads.
  No full surface walk, no linear name scans, no allocation of a `placed` list; memory is one index lookup per row.
  The `@unmoved` check stays O(|unmoved|) index probes. `serde`/encoding already required by `@Relation`; no new
  DSA, no caching layer.
- **Warm check:** same as today's `judged` question cost plus index probes; far below the property-check budget and
  well under milliseconds on the std-avra size. `space`: one relation index per indexed field (`feature`, `purpose`,
  `name`); the existing `Declared` relation already demonstrates this cost in `H:26-45`.

**As built:** a file's pieces are one question over its surface (`feature_pieces`, `placement.av`), and `facts.av` files
them as `FeaturePiece` rows beside `FeatureImport`'s. `check` refuses a piece outside of any feature's directory
(`declarations.piece_away`, at its name, the directory in its help), but those `placement_owed.av` names by stage file and
piece; a name there whose piece stands in its stage file no more is refused too (`declarations.piece_home`), so the list
only shrinks. One feature reading another is `declarations.piece_crossed`.

## 4. Findings and questions for the lead

1. **S1 placement is stale on trunk:** `avra.av:849-850` lists 141 names, but `lowers.av` currently has 144 marked
   rules — `long_splice`, `const_raw`, `program_run` are missing from `@unmoved`, so the tree as-is refuses them.
   FEATURES lane's S2 patch adds those three names; landing S2 or a one-line baseline update fixes the pre-existing
   red. (`@unmoved` has no baseline of its own yet; lead's earlier note to fold it into RULES' baseline remains.)
2. **S1 is blind to grammar/typing/voices:** it only inspects fn marks that themselves carry `@feature_rule`; the
   112 rules + 11 tokens + 11 sugars in `syntax Avra` (nested component settings), 149 `AvraVoice` constructors,
   typing constraints, member tables and 78 spec files are unchecked. A `features/` move that only renames/moves
   lowering fns leaves §15 mostly unmet; the row producer for component settings is required before the check can
   hold the rest.
3. **S1 is not a §14 query:** it scans surfaces linearly and does `contains`/`any`; the relation design above removes
   the scan and gives the same law over rows. Cost analysis in §3c: ~500-700 rows, index probes, no new parse.
4. **FEATURES S2 `feature.av` is not §16-complete:** `AvraFeatureVoice` has `word/law/help/remedy` but no witness
   field, no golden path, and no checked `Suggestion`; only `within`'s 2 voices exist. Need to add witness/golden
   fields (or derive paths from `kind`) before batches, and coordinate with ERRORS `avra-9nv2.1` (voice row shape,
   `AvraVoiceRow`/`Kind`/`Suggestion`) so there is ONE row type, not two.
5. **Error inventory is unwieldy until migration:** 149 constructors + parse/scope/bare strings; 46 constructors
   lack help; all 149 lack row/kind/witness/golden. Recommend the per-feature tasks carry the voice list from
   Appendix A for that feature, and that `std-syntax` parse errors get an owner (likely a core/parse voices table or
   the first feature that emits them) rather than staying unpinned.
6. **Two CARRY §1 features have no avra3 semantics to move** (`formats`, `select_expr`), and seven are partial
   (`asset`, `annotations`, `components`, `grammar_lit`, `narrows`, `quote`, `structs`). Their tasks should say
   "gap + move what exists", not pretend a full move; §15 completion for them depends on the missing law/semantics
   landing first.
7. **S2 `avra.av` setting computes `rules: [within_feature].flat_map(...)`:** its `@Avra` generator cannot read a
   top-level const or foreign fn call in a setting (S2 notes `FEATURES` const failed). The row producer for
   `FeaturePiece` must read the `language_feature` component instances (or a settled setting) without resolving that
   computed value in the generator; the S0b result says component instances settle, but the check must not depend on
   the generated syntax's flat rule list before it can file rows. Confirm the row producer reads the component
   instance directly from its `AvraFace`/settings tree, not the generated `syntax` output.

## Appendix A — every `AvraVoice` constructor (base `b318b523de`)

Generated by reading `packages/std-avra/src/*.av` for `AvraVoice {` occurrences not preceded by `-> `; `H` = has a
non-null `help`, `-` = no help. Line numbers are constructor line starts; names are the enclosing fn. `1` constructor
is `items.av:74 said_at` (wrapper), `declarations.av:197 refused` (wrapper), `generated.av:1089 unmade` (dynamic);
all others are fixed wording.

```
=== coverage.av (2)
211 misses H; 219 unreached H
=== declarations.av (5)
197 refused -; 208 imported_twice H; 215 imported_and_declared H; 228 misfilled -; 235 overlapping H
=== generated.av (2)
1089 unmade -; 1093 clashed H
=== imports.av (5)
143 no_module H; 154 declares_no H; 161 keeps_private H; 168 no_package H; 175 unscoped H
=== items.av (1)
74 said_at -
=== lowers.av (106)
2565 unvalued H; 6345 uncaught -; 6349 unlowered -; 6355 unknown_verb -; 6359 unresolved -; 6365 not_one -; 6368 not_int -; 6371 no_operation -; 6378 unnamed_seat H; 6386 unfilled_seat H; 6394 seated_twice H; 6402 nameless_seats H; 6411 unread_call H; 6420 refused_value -; 6428 no_fn H; 6436 unsigned -; 6443 generic_left_off H; 6451 untyped H; 6460 unseen_type H; 6466 unlaid -; 6467 unwalked -; 6469 labelled_jump H; 6476 unbound -; 6481 cleanup_unbounded H; 6489 minted_late -; 6498 unnamed_row -; 6507 untested_row -; 6515 unmarked_rule -; 6520 uninstanced -; 6527 generic_value H; 6535 unhashable H; 6543 unidentified H; 6551 writing_value H; 6559 unscalar -; 6566 null_operand H; 6574 unshown -; 6581 unanswerable H; 6589 selfless H; 6597 unread_member -; 6603 absent_member H; 6611 unindexed -; 6616 ungathered H; 6624 unprojected H; 6632 unordered H; 6641 unadapted H; 6649 unfit_member H; 6657 unworn -; 6664 unread_mark_arg H; 6672 unnamed_ref H; 6680 unplaced_child H; 6688 updated_child H; 6696 ungiven H; 6704 headless_default -; 6711 unrecorded -; 6714 spread_init -; 6718 row_width H; 6725 unslotted -; 6728 unlisted -; 6732 homeless_quote H; 6739 unwritten_quote -; 6743 unfilled H; 6751 seatless H; 6761 uncrossed -; 6765 relaid -; 6772 seat_replaced H; 6780 unwritable H; 6788 unstepped -; 7121 unarmed -; 7123 untagged -; 7404 unforced H; 7437 untried H; 7966 unlowered_verb -; 7973 unpopped -; 7978 unmapped -; 7980 unspread_map -; 7983 unheld_value -; 7988 unkeyed -; 8008 unstatic H; 8016 off_value H; 8024 field_and_method H; 8108 unmeasured H; 8116 deadline_unread H; 8124 task_outlives H; 8132 task_overwritten H; 8140 task_unheld H; 8325 unboxable H; 8333 unfilled_member H; 8341 undeclared_method H; 8349 untabled -; 8356 written_through_dyn H; 8375 context_unknown H; 8383 context_declared_inside H; 8391 context_set_aloft H; 8435 context_called -; 8439 context_set_unread H; 9045 uncompared H; 9143 incomparable H; 9206 unassignable H; 9214 caught_written H; 9222 deferred_written H; 9230 unplaced_writing_seat H; 9238 shared_writing_seat H; 9249 maybe_gone H; 9257 unmarked_receiver H; 9265 no_field H; 9278 unexhausted_when H
=== names.av (5)
140 conditioned H; 153 passed_by H; 161 undefined H; 172 twice H; 180 floored H
=== package.av (6)
2314 misnamed H; 2321 orphaned H; 2330 hosted_apart H; 2550 expansive H; 2561 defined_twice -; 2838 circled H
=== placement.av (3)
69 stray_rule H; 76 moved_rule H; 83 crossed H
=== types.av (14)
1143 unwritable_seat H; 1150 disagree H; 1157 untaken H; 1164 lacks H; 1171 undecided H; 1178 vacancy H; 1185 unimplemented H; 1193 misnamed H; 1200 unwalked H; 1217 walked_alone H; 1224 unshown H; 1343 untried_type H; 1350 uncaught_type H; 1357 unpassing H
```
