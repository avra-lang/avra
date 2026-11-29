# WIP projects and lanes

The lead keeps this current. Update it whenever a lane or initiative starts, changes state or finishes. Program head: 777ae6b2 (train67, 2026-11-28).

## Initiatives

| Initiative | Goal | State | Owner lanes | Tickets |
|---|---|---|---|---|
| Compiler speed: warm | warm edit ≤ 300 ms | ~230 ms ✓; first edit after a cold build doubles (.201) | warm | .201, .200 (done) |
| Compiler speed: cold | cold cli check ≤ 5 s | 183 → ~32–37 s; multi-core plus pre-fork landed | first-paint | .114, .112.26 |
| Allocation (box) cuts | idiomatic code is the fast code | content-keys −21.6 M boxes; interpolation buffer −8.3 M (train64) | replay-defects, lowering-quality, parity-resolve-2 | .190, .191, .203 |
| Determinism and exact costs | every count a function of code alone | `cost/` is the ledger, counts exact; seed pin plus fixed-width names prove it (train64+) | gate-speed, wrong-answers, first-paint | .112.27, .112.26, .192 |
| Gate speed | 15 min non-compiler, 25 compiler | 48 / 17 min now; cuts plus gate-wall row plus rung cache in train64; `--census off` next | gate-speed | .112.28 |
| One door / correctness | every query read recorded; warm == cold; deterministic | query-door law building; warm==cold differential and determinism witness planned | wrong-answers, first-paint | .144, .202 |
| Program-layer parity (pinned reds) | 0 pins | 220 → 133 owned pins; ~30 more in train64 | parity-types, alloc, spec-harness, UI, warm, gate-speed | .194–.200 |
| Maps and sets | any hashable key, `Set<T>`, then the audit | phase 1 landed; word keys in train63; slice 2 (record keys plus the keyed-param law) building | laws-fusion | .99.1–.99.10 |
| No Python | 0 `.py` outside benchmarks | 24 left: 6 in flight, the rest tabled (docs/2026_11_26_NO_PYTHON.md); text-scanning keepers first | wisp | — |
| Rules engine | checks over source are rules, not scripts | group rules (slice 1) proving; cross-decl reads, in-rule witnesses, fix clause, cost queued | wisp | .10.221, .189 |
| **Identity, never words** (owner order) | every law matches by declaration identity; string matching for identity is refused by a rule | 5 known sites; one identity verb plus a rule refusing `.name == "literal"`, then a tree-wide sweep | alloc (AHEAD of its pins) | .189 |
| C imports | the extern check inside the compiler | header reader landed; slice 2 (runs clang) next | c-imports | .125 |
| std-config | world-class config; typed cli options | typed options plus field docs landed; ladder/reclaim as wisp verbs next | std-config | — |
| UI: storyboard | the target-parity storyboard, visible to the owner | slices 1–9 landed; slice 11 (selection drawn on every target) committing; screenshots for the owner next (made in the cloud, Mac disk 2.7 GB) | storyboard | — |
| UI: iOS parity | the board native on the owner's iPhone, measured vs UIKit | reused-row (boxes 16→4/row, 942→524 ns/row) 4th in the solo queue; frame-format (374→113 KB/1000 rows) rebases after reused-row lands (patch.av conflict); then the phone build | ios-reused-row, ui-frame-format | — |
| UI: components reds | 0 pins | 441/452, 31 pins struck; e6c993a6 rebasing onto 1e78eacc, then gated solo | components-pinned-reds | .195 |
| UI: `choice` primitive | one-of-N value (SwiftUI Picker); `list` owns row selection; one `selected` fact | ruled R1–R6 (11-29); STEP 2 building: fix D1+D3 at root, then choice; D2 ticketed to compiler | ui-choice | — |
| UI: windowed `for` in `list` | a plain `for` in a `list` windows itself (owner 11-27) | queued: starts when reused-row lands (stands on reused-row) | — | — |
| UI design: sync v2 (`share`) | live views over @std/relation; remote facts as objects; presence `in board.room` (owner 11-28) | v2 doc, code-first | avra-lane-ui-sync-proposal | — |
| UI design: auth and permissions | Actor; `policy` component (verb → roles; verbs = CRUD + `@action`s); `@role(X)` derived roles; members/actors/tokens are relations; pluggable identity (owner ruled 11-28) | v2 building on the ruled shape; language changes come back with probes | avra-lane-auth-permissions-proposal | — |
| Language: `id<T>` | typed 64-bit id primitive; `index<T>` library type first | v2 ruled 11-29: opaque FF1 ids across the process boundary (no new syntax), @role only on id<Actor>, 19/44 private layout; phantom-record defect ticketed first; UI lead pushing the branch from its bundle | avra-lane-typed-ids-proposal | — |
| Services | HTTP, queue, typed readers | typed readers in train64 | Services (peer) | avra-9247 (fixed) |
| Gate / CI plumbing | one wisp per run; no silent fallbacks | shards stack proving; shim fallbacks removed | wisp, gate-speed | — |

## Lanes

| Lane | Kind | Current item | Ticket | Branch / state |
|---|---|---|---|---|
| avra-lane-r2-gate-speed | cloud | gate wall cuts; `--census off`; derived keeper reads; cost slice 3 | .112.28 | stack ready for train64 |
| avra-lane-r2-first-paint | cloud | forked-frontier determinism, then the determinism witness | .112.26 | held-not-kept in train63 |
| avra-lane-r2-warm | cloud | first edit after a cold build | .201 | sets-rebased plus component-form in train64 |
| avra-lane-r2-laws-fusion | cloud | train63 cycle fix; maps slice 2 | .99.1 | train63 tip |
| avra-lane-r2-replay-defects | cloud | interpolation buffer; std-net fix | .190, .202 | both ready for train64 |
| avra-lane-r2-replay-wrong-answers | cloud | query-door law, then the WARM==COLD differential (plan approved), then .204 | .144, .204 | store-names plus store-fuzz READY for train64 |
| avra-lane-r2-parity-types | cloud | pins stack plus 9247; 68 pins next | .194 | ready for train64 |
| avra-lane-r2-parity-values | cloud | cheaper no-op (−25%) | — | ready for train64 |
| avra-lane-r2-spec-harness | cloud | ledger-reads; then 18 pins | .197 | train64 |
| avra-lane-r2-alloc | cloud | cycle-trap plus step1-rung (train63); 19 pins | .193, .196 | in train63 |
| avra-lane-r2-storyboard | cloud | slice 11 (selection), then owner screenshots | — | committing |
| avra-lane-ios-reused-row | cloud | rebase onto 1e78eacc, std-ui pre-flight | — | d3b34df6, 4th in solo queue |
| avra-lane-ui-frame-format | cloud | waits for reused-row to land, then rebase + patch.av resolution | — | 8a39c4a7 |
| avra-lane-components-pinned-reds | cloud | rebase onto 1e78eacc, pre-flight | .195 | e6c993a6 → solo gate |
| avra-lane-ui-choice | cloud | STEP 2: D1+D3 fixes, then choice | — | c7d4f6a (doc) |
| avra-lane-ui-sync-proposal | cloud | sync v2 doc | — | building |
| avra-lane-auth-permissions-proposal | cloud | auth v2 on the ruled shape | — | building |
| avra-lane-typed-ids-proposal | cloud | v2 ruled; files the phantom-record ticket | — | 9a8eea2f6 (bundle, push pending) |
| avra-lane-c-imports | cloud | slice 2: running clang | .125 | building |
| avra-lane-r2-std-config | cloud | ladder/reclaim as wisp verbs | — | building |
| avra-lane-r2-parity-resolve-2 | cloud | sibling-arms move (a value moved in every arm) | — | comp-presize (.191) plus span-elsewhere (.204) READY for train64 |
| avra-lane-r2-lowering-quality | cloud | `Prop` not made on the program layer (.205 plus borrow_across_quiet_call) | .205 | last-use (.203) READY for train64 |
| wisp | local agent | Python ports; rules engine; shards | — | stacks proving |
| AVRA UI | peer session | UI lead | .195 | own lanes |
| AVRA SERVICES | peer session | inputs v1 (typed readers plus one input record per handler) | — | svc/readers plus svc/inputs in train64 |

## Trains

| Train | Contents | State |
|---|---|---|
| 63 | maps word keys (+shrink, step1-rung), cycle-trap, product-no-source plus held-not-kept, draft-namer, storyboard slice 7, wisp/libs, seed-on-rungs, macos-ladder, the collect Gathered fix | **LANDED** program cb4fce09; its emitted seed is `lead/seed-63` (train64's first commit) |
| 64 | lead/seed-63, gate-speed stack (census-seed, wall-cuts, gate-wall, rung-cache, snapshot-tags, keeper and preflight reads), interp-buffer plus its NUL/keeper fix, net-unwound, fixed-seed accept, wall within target, paged wall read | **LANDED** program af8cf8d4 (run 46121505054); compiler wall 23.6 min < 25 |
| 65 | store-names, store-fuzz, wall-unread, ledger-reads, quiet-counted, component-form, concat-groups (+counts fix), noop-vouch fix, claude-md-fp, train-wide accept | **LANDED** program b6ec447a (run 46140149086); sets-rebased pulled (machine-store), build-cli re-told .112.27 |
| 66 | matrix-gen2, fmt-one (compiler fmt --check plus hook install), std-config stack (ladder, hygiene, signal traps, reclaim fixes), host_ms, Services readers and inputs, sets-rebased (fixed), .226 open-question fix, nullable-reds, prop-made, span-elsewhere, comp-presize (+pool keeper), field-fusion, concat-shares, every-expr, train-wide accept | **LANDED** program 0f419020 (run 46169499257) |
| 67 | parity-types chain, last-use-r4, query-door, map-keyed, storyboard 8+9, c-imports target+rows, first-paint forked-frontier, sibling-arms, .224 child-wait-events, .222, std-config scratch-law + reclaim-own-uid, generic-defaults, alloc identity | assembling |
