# Lowering probe — answers to the four unknowns in `docs/2026_12_15_LOWERING.md`

Base: trunk `9d3b47d294`, read-only probe (no code changes). Scope: avra3 = `packages/std-avra/src` + `packages/std-syntax/src`; `packages/std-avrac` (old compiler) only as reference where no avra3 runner was available. `@lowering` count confirmed 88 (`grep -c '^@lowering$' packages/std-avra/src/lowers.av` minus the one `collect ... = @lowering in self` line); docs/2026_12_15_LOWERING.md's "88 at 390549163a" still holds on trunk.

Parser probe note: `./avra` (build/avra) is the reference/avra2 compiler; parse probes below are labelled as such. The avra3 grammar answer is read from `packages/std-avra/src/avra.av` directly.

## 1. Can avra3 guarantee inlining today, or does `inline fn` need adding, and where would it go?

**No inlining today; `inline fn` is new surface.**

Evidence:
- `packages/std-avra/src/avra.av:259-260`: `rule fn_` shape is `(writes:"mut" | statically:"static" | kept:"once" | "extern")? "fn" ...` — no `inline` modifier. `rule param` `avra.av:277-289` and `rule ty` `avra.av:448-465` have no inline/lazy marks.
- `grep -rn '"inline"\|"lazy"' packages/std-avra/src packages/std-syntax/src` → no hits (the word "inline" appears only in comments about inline layout in lowers.av:1598,4490,4518 and ir.av:18,21).
- Every Avra call lowers to an actual call: `fn called` emits `Ins.Call(r, name, xs)` at `packages/std-avra/src/lowers.av:1325-1342`; runtime rows go through `Ins.CallRt` (`lowers.av:1417-1423`); closure/dyn calls use `Ins.CallPtr` (`lowers.av:3904,8303`). `@std/ir`'s vocabulary has `Call`, `CallPtr`, `CallRt`, `FnAddr` (`packages/std-ir/src/ins.av:220-234,189-191`) and no inliner pass in `std-avra`/`std-ir`/`std-native` (`grep -rni inlin` finds only layout prose and the old compiler's LLVM runtime-leaf inliner).
- The only rewriting mechanism is source-level `sugar` (`avra.av:786-798`), which rewrites syntax shapes before meaning; it is not a general inline fn and cannot splice a lowered body.

Probe (reference compiler build/avra):
```
$ ./avra check /tmp/lowering_probe/inline_p.av     # inline fn twice(x: int) -> int { x + x }
error[parse.expected]: expected BREAK while parsing `stmt`
  ╭─[/tmp/lowering_probe/inline_p.av:1:8]
1 │ inline fn twice(x: int) -> int { x + x }
  ·        ┬
```
`inline` is read as an expression/name and the following `fn` is a parse error.

Where it would go:
- Grammar: `avra.av:259-260` (`rule fn_`) gains an `inlined:"inline"` mark (and `rule param` `avra.av:277-289` a `lazy` mark, see §2). Because keywords derive from identifier-shaped grammar literals, `inline` would become a claimed keyword; `rule soft` (`avra.av:733`) is the list of words allowed as names after a dot if it must stay soft.
- Typing/signatures: `items.av:257` (`AvraScheme`) and the type/layer code in `types.av` instantiate the meaning fn's generic signature per use; refusals are `@voice(ROW)` params there. No new pass is needed for the signature if it is an ordinary generic fn until lowering.
- Lowering: the inline expansion would live in `lowers.av` beside call lowering: `arguments` (`lowers.av:4990`) / `called` (`lowers.av:1325`) and unit filing (`unit` `lowers.av:3446`, `filed` `lowers.av:3674`). A meaning fn is lowered once to a skeleton (its `AvraUnit` shape already exists, `lowers.av:320`), then copied per use; `@std/ir` already exports `remapped(i, m)` for register-renaming a copied body (`packages/std-ir/src/ins.av:338`) and `Ins` has no new variant that inline needs. Alternatively lower the body per call site keyed by callee symbol, but that re-lowers per use (the doc's cost table wants the skeleton cached).
- There is no skeleton/copy-and-patch cache or AST substitution today; both the grammar mark and the lowering mechanism are new.

## 2. Has avra3 anything like a `lazy` parameter, or is it new?

**New surface; the closest existing constructs are closures and built-in short-circuit forms, not by-name parameters.**

Evidence:
- `avra.av:277-289`: `rule param { ... ("state" | "const")? writes:"mut"? "isolated"? bound:ident (":" ty)? ("=" expr)? | ".." ... }` — no `lazy`/`by-name`; `rule ty` `avra.av:448-465` has no lazy type form.
- Arguments are evaluated before a call: `arguments` (`lowers.av:4990-5056`) lowers the argument nodes (`all_lowered`/`seated_args`/`handed`) and passes registers; callee bodies receive registers/borrowed params. There is no thunk or by-name path in `Ins` or in call lowering.
- `guarded`/`contained` (`packages/std-meta/src/meta.av:657-700`) take `body: fn() -> T`, a closure value, not a by-name parameter.
- Built-in short-circuiting exists only as separate lowering rules for `&&`/`||` and `??` (`lowers.av:2502-2533`), not as a parameter mechanism.
- `lazy` exists in `packages/std-avra/src/package.av:1944` only as a local variable name (`let lazy = ...`), unrelated.

Probe (reference compiler build/avra):
```
$ ./avra check /tmp/lowering_probe/lazy_p2.av     # fn f(b: lazy int) -> int { b }
error[parse.expected]: expected `)` while parsing `stmt`
  ╭─[/tmp/lowering_probe/lazy_p2.av:1:14]
1 │ fn f(b: lazy int) -> int { b }
  ·              ┬
```
`lazy` is not a parameter modifier or type keyword; `lazy T` needs adding to grammar and to typing/lowering (`arguments` must splice/pipe the argument's code instead of minting a register before the call).

## 3. Classification of the 88 `@lowering` functions

Method: each fn was read from `packages/std-avra/src/lowers.av` (all 88; line refs are the `@lowering` mark line). Three classes:
- **F — fits-meaning-fn**: the rule's meaning can be written as an inline Avra meaning fn over other features + kernel constructs (it may call kernel verbs such as `match`, `lazy`, coercion, `call`); the hand-written lowering disappears.
- **K — needs-kernel-construct (named)**: the rule's meaning cannot be expressed as an ordinary inline Avra body without a named kernel/builder verb (it either IS a kernel construct's builder or needs primitive lowering machinery: const/operation/region/pattern/loop/walk/turn/scoped/cell/call/pack/list-build/map-build/binding/place/closure/task/trap/context/text-builder/quote/once/static/show/unwind). The named construct is the column.
- **D — declaring (keeps builder)**: declaration/binding forms (`let`, `fn`, `type`, `impl`, `const`, `ctx`, `component`, `collect`, `param` seat, named instance) cannot be a call; they keep a named builder fn per the doc's wart.

Counts: **F 9 · K 64 · D 15** (total 88).

Also measured: **49 of 88** lowering fns still contain at least one `cx.refuse(` call (`grep` per-fn count; 39 have none). The design says "Lowering never refuses: every refusal is said while typing" (`docs/2026_12_15_LOWERING.md:19`), so those refusal sites are typing work, not just lowering cleanup. `unnamed_init` (`lowers.av:6158`) and `map_spread` (`lowers.av:7609`) are pure refusal stubs today.

### Kernel constructs the 88 actually need

The doc's "about 10 to 15" is an underestimate if every distinct builder verb is counted separately; the 88 touch **~24 construct families**. Grouped with evidence:

| Kernel construct | Needed by (example fns) | Evidence in lowers.av / std-ir |
|---|---|---|
| `const` (Int/Bool/Float/Str/null) | const_int, const_bool, absence, const_float, const_str, const_raw | 2298-2339, 2414; `Ins.ConstInt/ConstBool/ConstFloat/ConstStr` ins.av:125-137 |
| `operation` (scalar unary/binary, equality) | bin, not, negate | 2481-2593; `Ins.Bin`/`Ins.Un` ins.av:135-141 |
| `region` (two/N-arm conditional) | branch (+ F coalesce/logic/caught_by/recovered use `chosen`) | 4802-4810, `chosen`/`void_when` helpers 4344-4375; IfStart/SwitchStart/ArmEnd/RegionEnd ins.av:208-218 |
| `match/pattern` (scrutinee arms, guards, binds, tags, or/list/const/null patterns, when) | matched, tested, armed, variant_taken, bound_taken, either_taken, const_taken, equal_taken, truth_taken, absence_taken, list_taken, chose | 6840-6974, 9039-9139; helpers `alternatives`/`arm_after`/`scoped` around 6977-7120 |
| `loop` | loop, jump | 4812-4875; LoopStart/Cond/End/Jump ins.av:253-269 |
| `walk` | walk, comp_walk | 4827-4860, `walked` 4290-4319 |
| `room/comprehension` (sized output room) | comp_walk, comp_if, listed (comprehension branch), mapped | 4845-4871, 2592-2616, 7448-7460 |
| `turn` (one pass; unwind lands) | bounded (within) | 4883-4920; WITHIN rows 3091-3092; landing 2795-2805; unwound 4211-4237 |
| `scoped` (frame, deferred endings, joins/restores, cleanup) | sequence, deferred, leave, tried, context_set, jump | 2802-3029; `Ins.ScopeEnter/ScopeExit/Cleanup` ins.202-206 |
| `exit` (return/early exit + cleanup) | leave, tried | 2535-2549, 7398-7423; `Ins.FnExit` ins.232-234 |
| `cell` (Alloca/Load/Store) | cell, state_box (declaring side), store; helpers for state/once/pattern | 3370-3448; `Ins.Alloca/Load/Store` ins.247-249 |
| `call` (fn/method/runtime row/closure) | arguments, method, asked_method, asked_applied, apply, property, asked_property, indexed, spawned (task row) | `called` 1325-1342, `row_called` 1415-1423, `method_on` 5325, `member_read` 5766, `method_valued` 8171, `closed` 4717 |
| `seat-fill/coerce` (widen/box/unbox/present/fill/adapt) | used by F coalesce/caught_by/recovered and K arguments, method, asked_*, bounded, tried, mapped, map_entry, recorded, updated, given | `filled` 815, `laid_as` 1035, `present_as` 1113, seat filling helpers 1750-1805 |
| `pack/unpack` (registers, records, variants, fields) | ranged, variant, recorded, updated; helpers `made_record` 1617, `made_variant` 4530, `variant_of` 4559 | `Ins.Pack`/`Extract` ins.143-146 |
| `binding` (name lookup / self / const / once / shared) | read, selfish | 3357-3375, 4591-4700, 6185 |
| `place/path-write` (field/index traversal, copy-on-write, writeback) | store, apply | 3403-3448, 4931-4986; `place_of` 8688, `wrote` 8839; rows cell_unique/slot_unique/box_thawed |
| `member/index read` | property, asked_property (part), indexed | 5685-5726, 6172-6183; `element_at` 1524 |
| `context-frame` | context_set, context_read | 3513-3555; rows avra_ctx_set/avra_ctx_read + RESTORE ending |
| `closure/lambda` (capture box, frame, pronoun) | closure, pronounced, spawned (task body uses closed) | 4703-4782, `closed` 4717; `Ins.FrameBox` 159-163, FnAddr/CallPtr |
| `task` (spawn, await, join_caught, cancel) | spawned, cancel_caught | 4777-4791, 3136-3171; rows avra_task_spawn/join/join_caught/settle |
| `trap/unwrap` | forced | 7359-7435; rows avra_insist_scalar/avra_unwrap (avra_trap also in helpers) |
| `text-builder` | splice, long_splice | 2394-2412; rows avra_text_begin/add/add_int/add_float/add_bool/add_str/end |
| `list-build` (sized box, push/extend/stride/get, static list data) | listed, pushed, spread_into, rowless_table; comp_walk/comp_if/list_taken use list rows | 2592-2800, 6163-6170, 9039; rows avra_array_*; `laid_down` 2633 (StaticAddr) |
| `map-build` (sized map, keys/stride, set/claim/cells) | mapped, map_entry | 7448-7520; rows avra_map_sized/set/claim/cells/stride |
| `once/static` | read/context_read (OnceRead/OnceCommit, kept_cell 3560-3620), constant/list static data (StaticAddr 2633, 4695, 8233) | `Ins.OnceRead/OnceCommit/StaticAddr` ins.160-188 |
| `quote/template` (source span, holes, meta Template) | templated | 2336-2392; reads source text/holes/Template |
| `entry/show` (program value spelling, stdout rows) | program_run | 3195-3285; rows avra_puts/avra_*_text, SHOWN/layout reflection |
| `unwind-test` (flag read + land/exit; cross-cutting, used by call rows) | unwind_test helper (`@rows` at 6284-6294), used after parking rows at 4152-4161, and by bounded/deferred/leave/tried | `Ins.FlagRead(RtFlag.Unwinding)` 185-189, 4163, 6280-6294; `unwound` 4211-4237 |

Many "declaring" forms also need `cell`/`scoped`/`call` kernel verbs, but their own rule keeps a builder fn (`let`/`fn`/`type`/`impl` etc.).

### Full table (88)

| # | line | fn | class | kernel construct / note |
|---:|---:|---|---|---|
| 1 | 2298 | `const_int` | K | const — parses token text, emits ConstInt |
| 2 | 2305 | `const_bool` | K | const — emits ConstBool |
| 3 | 2311 | `absence` | K | const — null as ConstInt 0 |
| 4 | 2319 | `const_float` | K | const — host `avra_float_bits` + ConstFloat |
| 5 | 2327 | `const_str` | K | const — escape decode + ConstStr |
| 6 | 2336 | `templated` | K | quote/template — reads source span, holes, builds `@std/meta.Template`; boxed list build |
| 7 | 2394 | `splice` | K | text-builder — `avra_text_begin/add/add_*_/end` scratch builder |
| 8 | 2404 | `long_splice` | K | text-builder — raw pieces, same text-builder rows |
| 9 | 2414 | `const_raw` | K | const — raw quote text as ConstStr |
| 10 | 2481 | `bin` | K | operation — Ins.Bin / `compared` / `null_compared` (string, bytes, shape rows) |
| 11 | 2502 | `coalesce` | F | match/lazy — right side lazy; nullable coerce; doc example |
| 12 | 2521 | `logic` | F | region/lazy — right side lazy; doc bool law |
| 13 | 2535 | `leave` | K | exit + scoped — FnExit, runs deferred endings, answered_back |
| 14 | 2566 | `not` | K | operation — Ins.Un(Not) |
| 15 | 2573 | `negate` | K | operation — Ins.Bin Sub / ConstFloat Mul by -1.0 |
| 16 | 2592 | `listed` | K | list-build — sized box, static data (`laid_down`), or comprehension room |
| 17 | 2774 | `pushed` | K | list-build — listing context + push rows |
| 18 | 2787 | `spread_into` | K | list-build — `avra_array_extend` row |
| 19 | 3025 | `caught_by` | F | match/pattern — Result unpack + arm/pattern dispatch as match |
| 20 | 3103 | `deferred` | K | scoped/defer — frame ending registration, errdefer failure test, unwind shield |
| 21 | 3112 | `recovered` | F | match/pattern — Result Ok/Err match with catch fallback/arms |
| 22 | 3136 | `cancel_caught` | K | task — await-caught join row, Cancelled payload, present branch |
| 23 | 3177 | `declared` | D | declaration — no code; declarations keep builder |
| 24 | 3181 | `sequence` | K | scoped/block — statement list in a frame (deferred endings) |
| 25 | 3195 | `program_run` | K | entry/show — program entry + value spelling (`avra_puts`, `avra_*_text`, SHOWN/layout reflection) |
| 26 | 3286 | `bind` | D | let binding — binds name to lowered value |
| 27 | 3297 | `instanced` | D | named instance — declares unit or binds a record local |
| 28 | 3335 | `bind_present` | D | let-present binding — nullable present binding + else block |
| 29 | 3357 | `read` | K | binding/name lookup — scope/bound/cell/shared/const/once/declared-unit resolution |
| 30 | 3370 | `state_box` | D | state binding — one-slot shared box |
| 31 | 3386 | `cell` | D | mut binding — cell allocated and stored |
| 32 | 3403 | `store` | K | place-write/cell-store — path mutation, copy-on-write rows, slot put/writeback |
| 33 | 3444 | `unit` | D | fn declaration/body — generic filing, defaults, unit body |
| 34 | 3482 | `constant` | D | const declaration — files const unit |
| 35 | 3487 | `contextual` | D | ctx declaration — files ctx default/trapping unit |
| 36 | 3513 | `context_set` | K | context-frame — `avra_ctx_set` row + scoped restore ending |
| 37 | 3528 | `context_read` | K | context-frame — `avra_ctx_read` row + process-kept default cell (Once) |
| 38 | 4703 | `closure` | K | closure/lambda — closure box, captures, context frame |
| 39 | 4708 | `pronounced` | K | closure/pronoun — `it` argument as closure or operand |
| 40 | 4777 | `spawned` | K | task-spawn — `closed(tasked)` + `avra_task_spawn` row |
| 41 | 4786 | `seat` | D | param seat binding — binds seat register, marks written seat |
| 42 | 4802 | `branch` | K | region/if — `chosen` region arms (IfStart/ArmEnd/RegionEnd) |
| 43 | 4812 | `loop` | K | loop — LoopStart/LoopCond/LoopEnd + scope/frame |
| 44 | 4827 | `walk` | K | walk — walk source (list/map/range/bytes), key/element binding |
| 45 | 4845 | `comp_walk` | K | walk + comprehension room — walk feeding a sized comprehension list |
| 46 | 4861 | `comp_if` | K | comprehension room — filter inside a comprehension room |
| 47 | 4870 | `jump` | K | loop-jump — LoopJump with cleanup endings and `within` landing depths |
| 48 | 4881 | `bounded` | K | turn — one-turn loop + `avra_fiber_within/_end` scope/landing + Ok/TimedOut |
| 49 | 4922 | `ranged` | K | pack — Ins.Pack two words |
| 50 | 4931 | `apply` | K | path/call-chain — subject+steps lowering, writing through path, writing_back |
| 51 | 4988 | `arguments` | K | call + seat-fill/coerce — callee kinds, host/code_hash/identity, own seats, frames, lent states |
| 52 | 5058 | `method` | K | call/method + member — dispatch (variant/static/method), receiver seat, writing receiver |
| 53 | 5418 | `asked_method` | K | optional-chain + method — `?.method` present branch, Option wrap, absent |
| 54 | 5685 | `property` | K | member/field read + method value — field read, variant, method value, collect binder projection |
| 55 | 5703 | `asked_property` | K | optional-chain + member/method — `?.field` or `?.method` present branch |
| 56 | 5728 | `asked_applied` | K | optional-chain + call — `?.(args)` through nullable callable |
| 57 | 5798 | `recorded` | K | pack/record — record literal from settings (`record_given`) |
| 58 | 5877 | `updated` | K | pack/record — `with` copies kept fields and packs new values |
| 59 | 5896 | `fields_defaulted` | D | type declaration — files record field defaults |
| 60 | 5910 | `component_body` | D | component declaration — declares component members/defaults |
| 61 | 5981 | `collected` | D | collect declaration — files collection unit |
| 62 | 6137 | `given` | F | pack/record — records field init; unknown-field refusal should be typing |
| 63 | 6158 | `unnamed_init` | F | typing refusal — spread in record init; should speak while typing |
| 64 | 6163 | `rowless_table` | K | list-build — empty list construction |
| 65 | 6172 | `indexed` | K | member/index read — `element_at` / path_read / stride & slot read |
| 66 | 6185 | `selfish` | K | self/receiver — receiver register read |
| 67 | 6191 | `methods` | D | impl declaration — lowers impl methods |
| 68 | 6201 | `statics` | D | trait/static declaration — lowers statics/trait defaults |
| 69 | 6210 | `passed` | F | identity — parenthesised/pass-through operand |
| 70 | 6828 | `variant` | K | pack/variant — enum variant construction (tagged/packed/boxed) |
| 71 | 6840 | `matched` | K | match/pattern — scrutinee + `arm_after` |
| 72 | 6848 | `tested` | K | pattern-test — `is` alternatives, answers bool |
| 73 | 6858 | `armed` | K | match-arm — pattern test, guard, bind, arm/fallthrough |
| 74 | 6878 | `variant_taken` | K | pattern/variant — tag compare + payload bind/pattern recursion |
| 75 | 6900 | `bound_taken` | K | pattern/bind/nullable — present/bound pattern test and binding |
| 76 | 6911 | `either_taken` | K | pattern/or — `or` patterns and bindings |
| 77 | 6921 | `const_taken` | K | pattern/const equality — compares scrutinee to const via `compared` |
| 78 | 6931 | `equal_taken` | K | pattern/literal equality — builds literal, compares equality |
| 79 | 6941 | `truth_taken` | K | pattern/bool — bool test / not |
| 80 | 6950 | `absence_taken` | K | pattern/null — null compare on nullable |
| 81 | 6958 | `any_taken` | F | pattern — wildcard always true |
| 82 | 7359 | `forced` | K | trap/unwrap — `!` insist_scalar / unwrap rows for nullable/Result/boxed/tagged |
| 83 | 7398 | `tried` | K | try/exit — `?` ok/fail early exit through scoped cleanup (FnExit) |
| 84 | 7448 | `mapped` | K | map-build — `avra_map_sized`, key layout/shaping, entries |
| 85 | 7464 | `map_entry` | K | map-build — key/value coercion + map_set/claim/cells/stride rows |
| 86 | 7609 | `map_spread` | F | typing refusal — spread in map literal; should speak while typing |
| 87 | 9039 | `list_taken` | K | pattern/list + list-build — list shape length/elements/rest slice copy |
| 88 | 9106 | `chose` | K | match/when — `when` arms lowering and exhaustiveness/void rule |

## 4. Can one `turn … unwound` construct cover `within`, `contained` and `defer`'s unwind handling?

**Partly: `turn … unwound` can replace `within` and can be the landing that `defer`'s unwind path runs cleanups before, but it cannot alone cover all three.** `within` = one-turn loop + deadline scope + landing; `defer`/`errdefer` = cleanup endings registered on a frame that run on normal, failure, jump and unwind exits (not only unwind); `contained` = a trap catch point in C (`setjmp`), not an unwind at all.

Evidence:
- **`within`** is already a one-turn loop with a landing: `bounded` (`lowers.av:4883-4920`) allocates answer/landed cells, opens `LoopStart/LoopCond(true)/ScopeEnter`, calls `WITHIN` = `avra_fiber_within` (`lowers.av:3091`), frames the body with an `AvraLanding { scope, landed, depth }` (`lowers.av:2795-2805`), jumps to the loop end on unwind, closes with `WITHIN_END` = `avra_fiber_within_end` (`lowers.av:3092`), then chooses `Err(TimedOut)` when `landed != 0` else `Ok(answer)` (`lowers.av:4200-4209` builds the TimedOut value). `unwound()` (`lowers.av:4211-4237`) finds the innermost `landing`, runs deferred endings from there (`ran_deferred(from, AvraFailure.Always)`), then emits `LoopJump` to leave the turn (`lowers.av:4220`), else `FnExit` outside any `within`. `within_spec.av:44-70` probes the row pair and that an unwind inside `within` leaves by `jump` whereas outside it leaves by `exit`; `avra_fiber_within/end` are implemented in `runtime/avra_fiber.c:3011,3025`.
- **`defer`/`errdefer`** are frame endings, not a catch block: `AvraEnding.Deferred` is registered by `deferred` (`lowers.av:3105-3109`) via `deferring` (`lowers.av:2892-2905`); `ran_deferred` (`lowers.av:2907-2938`) runs them `last_first` on every frame end (normal block exit, `return`, `?`, loop jump, unwind), `ran`/`ran_body` (`lowers.av:2961-3003`) applies the `failing` predicate for `errdefer`; `ran_deferred` also runs task joins and `WITHIN_END` (`lowers.av:2917-2936`). On unwind specifically, `unwound()` shields deferred bodies with `SHIELD_ENTER`/`SHIELD_LEAVE` (`lowers.av:3084-3085`, `4215-4220`), so a deferred wait is not cut by the cancel it is unwinding. Witnesses: `unwind_call` (`defer seen += 10`, prints `0 10`), `unwind_loop` (`-1 100`), `unwind_try` (`cancelled`), and `unwind_adversarial_spec.av:55-63` pins the unbounded-cleanup refusal. A `turn` catches an unwind landing; `defer` additionally needs exit-scoped cleanup on all exits and the failure predicate, which is the `scoped` kernel construct, not `turn`.
- **`contained`** is not a language construct or a `@lowering` fn: it is a library fn in `@std/meta` (`packages/std-meta/src/meta.av:688-700`) built on `guarded` (`meta.av:657-659`), which calls extern rows `avra_guard_run`/`avra_guard_words` (`meta.av:46-48`). The C body `avra_guard_run` (`runtime/avra_runtime.c:2164-2184`) is a `setjmp` catch point that restores the context frame and returns the trap's words; it is a trap channel (`avra_trap`), not the `RtFlag.Unwinding` flag (`unwound`/`unwind_test`), and the trap channel does not participate in frames/endings. `contained` appears in none of the 88 `@lowering` fns; the witness `packages/std-avra/witness/contained_runs/src/main.av` runs as an ordinary library call (`ok 4 | failed index 3 is out of bounds (length 1)`).
- `turn`/`unwound` syntax does not exist today (only `within_` at `avra.av:411`). Probe (reference compiler build/avra):
```
$ ./avra check /tmp/lowering_probe/turn_p.av     # let x = turn under 1 { 2 } unwound { 3 }
error[parse.expected]: expected BREAK while parsing `stmt`
  ╭─[/tmp/lowering_probe/turn_p.av:1:14]
1 │ let x = turn under 1 { 2 } unwound { 3 }
  ·              ┬
```

Answer: one `turn … unwound` can cover `within` (its landing/unwind branch replaces the loop/landing plumbing, with the deadline scope and Ok/TimedOut result kept as `within`'s meaning), and it can be the *unwind exit* path that runs `defer`'s cleanups before landing; but `defer` still needs a `scoped` cleanup construct (normal/failure/jump exits, errdefer predicate, task joins, shield), and `contained` needs a trap-catch construct (or stays `@std/meta`'s library fn over `avra_guard_run`). A single `turn … unwound` cannot be the one construct behind all three.

## Probe summary (what was run)

- `grep`/source reads over `packages/std-avra/src/lowers.av`, `avra.av`, `items.av`, `std-ir`, `std-meta`, `runtime` (line refs throughout).
- `awk`/`perl` count of `@lowering`: 88; per-fn `cx.refuse(` count: 49 of 88 non-zero.
- Parser probes via reference `./avra check` on three scratch files (`inline fn`, `lazy int`, `turn ... unwound`), each a parse error at the new token; scratch files live in `/tmp/lowering_probe`, outside the tree.
- No compiler build, no test suite, no code change, no commit.
