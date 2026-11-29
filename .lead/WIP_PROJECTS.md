# WIP projects and lanes

The lead keeps this current. Program head: **ae73a1c0** (dev-cut-8, 2026-11-29 13:58 PST). Account switched 11-29. Every lane's full state is on `handoff/20261129-1807/<lane>` (its `docs/handoff/<lane>.md`) and in `.lead/handoff/20261129-1807/<lane>/HANDOFF.md`. The lead doc: `.lead/handoff/20261129-1807/LEAD_HANDOFF.md`. The old account's cloud sessions are out of quota (weekly limit until Dec 2), so the new session recreates every lane from its handoff branch.

## Rules in force (owner, 11-29)
No trains, no rungs: every branch gates alone on program; one compiler-moving gate in flight until it LANDS. CI ≤ 8 min per branch; dedupe, never delete counts. Everything parallel in code. No larger runners (never ask). A flake is told (told-flake pin + ticket), never re-run. Tools-only branches proven by their owner and file-disjoint land directly; package, compiler or gate-definition changes gate. CLAUDE.md only on the owner's word.

## Initiatives

| Initiative | Goal | State | Lanes |
|---|---|---|---|
| CI ≤ 8 min | full branch CI ≤ 8 min on ~5–6 standard runners | plain ≈15 min, compiler ≈21–26 min critical path; cost skips when nothing counted moved; dev cut LANDED (UI/http/net/svc branches stop moving the compiler); six-jobs held (memory-bound); next: case keying #42, cost keyed per workload #43 | gate-speed |
| Cold compile speed | laid cold `check cli` ≈20 s → far less | queued: vouch (−30%), reads-wave (−15%), survey-settles (build −20%+), waves-go-on, std-unpinned (−25% CPU), generators-widest | warm, std-config, first-paint, syntax-layer, laws-fusion |
| Test speed | `avra test` on every core | parallel-cases-4 6576f9de queued next (warm cli 312 → 75 s) | spec-harness |
| Memory (.252) | slices fit 16 GB runners | memos + pack-readers landed; build-let-go (c) WIP; memo eviction (a) designed; caches hold 1.3 GB | std-config |
| Handles (release hook) | OS handles close at last reference (owner: `Handle<R>`, per-test delta, no cycles, kill+reap) | L1 handle-kind 77a8b8c1 queued; L2 evaluator half done, L2b closer table (option a) next | lowering-quality |
| Dead pipeline (.258) | delete the old TypeCx/LowerCx | slice 1 LANDED (−15.3k lines); slice 2 (LowerCx) pre-flight half done; slice 3 (dead type clusters) approved | parity-resolve-2 |
| Identity, never words | match by declaration identity | piece 1 identity-marks 01d72e93 queued; pieces 2–5 self-hosting | alloc |
| Determinism | every count a function of code | census-twice LANDED; stamp race own-store-unstamped d4f5548b back with reds (store-fuzz-laid, keeper-inputs); laid-noop drift tied to it | first-paint |
| Maps and sets | `Set<T>` | slice 1 set-lang HELD (`set(k,v)` segfault; fix de18bd02 on laws-fusion's handoff branch); slice 2 half done | laws-fusion |
| C imports | the extern check inside the compiler | target+rows queued (c-imports-rows-5 f343b293); adopt then narrow slice 2 after | c-imports |
| No Python | 0 `.py` | json-reader no-python-3 47f3937e queued | no-python |
| wisp ports | tools as wisp verbs | closure 70addd8a READY; traps 048b2e54 needs one tp.sh proof | wisp |
| UI: storyboard | the target-parity storyboard, visible to the owner | slices 1–9 landed; slice 11 (selection drawn on every target) committing; screenshots for the owner next (made in the cloud, Mac disk 2.7 GB) | storyboard |
| UI: iOS parity | the board native on the owner's iPhone, measured vs UIKit | reused-row (boxes 16→4/row, 942→524 ns/row) in the solo queue; frame-format (374→113 KB/1000 rows) rebases after reused-row lands (patch.av conflict); then the phone build | ios-reused-row, ui-frame-format |
| UI: components reds | 0 pins | 441/452, 31 pins struck; e6c993a6 rebasing, then gated solo | components-pinned-reds |
| UI: `choice` primitive | one-of-N value; `list` owns row selection; one `selected` fact | ruled R1–R6 (11-29); STEP 2 building: fix D1+D3 at root, then choice; D2 ticketed to compiler | ui-choice |
| UI: windowed `for` in `list` | a plain `for` in a `list` windows itself (owner 11-27) | queued: starts when reused-row lands | — |
| UI design: sync v2 (`share`) | live views over @std/relation | v2 doc, code-first | avra-lane-ui-sync-proposal |
| UI design: auth and permissions | Actor; `policy` component; derived roles | v2 building on the ruled shape | avra-lane-auth-permissions-proposal |
| Language: `id<T>` | typed 64-bit id primitive | v2 ruled 11-29: opaque FF1 ids across the process boundary, @role only on id<Actor>, 19/44 private layout; phantom-record defect ticketed first; branch pushed 9a8eea2f | avra-lane-typed-ids-proposal |
| Services | HTTP, queue, typed readers | svc/captures c62fd437 and svc/impl-trait-params ede024c3 READY | Services (peer) |

## Lanes (old session → handoff tip → next)

| Lane | Old session | Handoff tip | Next step |
|---|---|---|---|
| gate-speed | cse_01QBqJukUxe2gPU6jRuvLncD | b837a3a3 | release the queue by hand (below); #42 case keying, #43 cost keyed, #41 sprites step 2, six-jobs simulation |
| std-config | cse_01QBqJuk4UyPEosAmA1GXFi3 | 83d25297 | build-let-go (remove the probe lines first), memo eviction (a); store-pack-cache a60ca552 is in its bundle only |
| warm | cse_01QBqJuojGgRn56QAyEU6XE7 | 23b1fa19 | store-save queued; the wave-answers serial tail |
| first-paint | cse_01QBqJuohz3zZcD1EaBpAgwY | 0e75f101 | fix own-store-unstamped's reds; the ~40 s outside the passes in a cold build |
| laws-fusion | cse_01QBqJukZyGSYbgsDTdP2BmK | 1fc31707 | put de18bd02 onto set-lang; Set slice 2; the cli's @std rows |
| syntax-layer | cse_01QBqJunxmGJSH9sURLJoBWK | (out of quota before its handoff; lane branches avra-lane-syntax-layer-* are on origin) | waves-go-on queued; (b) unprinted tape parse after its keeper lands |
| parity-resolve-2 | cse_01QBqJukjTkumWoLxkGSNRzM | 42b335ac | dead-lowering slice 2 pre-flight; the .197 stack once 085b0fdc lands |
| lowering-quality | cse_01QBqJuoiUZecUgmtrQes9Jm | 16d15c66 | L2b closer table, program tests |
| alloc | cse_01QBqJuoHuTBtph9ProJUnqR | 4d5d9f27 | compile-admission `make avra` + witness; identity piece 2 (e747ecce) and .260 (4d73d011) are in its bundle only |
| spec-harness | cse_01QBqJuoNak6Q4iR1zWaGxbK | c70de532 (branch since at 6576f9de) | parallel-cases-4 queued; the spilled() hook; the .197 pins |
| parity-values | cse_01QBqJunKxTXuxiQUBpeJ2uW | (out of quota before its handoff) | census overhead ≤ 1.2× (per-site records, approved); .211 held case |
| replay-defects | cse_01QBqJunZcEyAdXLmQJftdiw | ed76deda | .202 connect race (instrument queued); baseline slices after walk-under |
| replay-wrong-answers | cse_01QBqJukFnsoKrBoVzo9visC | 671cea3a | .264 item_writes binding fix; cost-invariants queued |
| c-imports | cse_01QBqJuksaRbe6iZ4PSvB94a | 64ef192e | adopt, then narrow, after rows land |
| parity-types | cse_01QBqJukQLZpBXpgzGehCCXw | 9c1bd1c8 | witness-shards after `wisp slots`; chain, pins-5, needs-from-refusal queued |
| no-python | cse_01QBqJuka7Btmx4P9ZuwaUZL | (out of quota) | json-reader queued |
| storyboard | cse_01QBqJun4ndnNHKQuiu4HSQp | f431ff4c | UI lead's |
| ui-frame-format | cse_01QBqJupWw4TnJniR67s61Hb | 7ec7783e | rebase after ios-reused-row lands |
| ui-choice | cse_01QBqJumzh58FtT5FBzGPqrN | d61a38be | STEP 2 |
| typed-ids | cse_01QBqJupHuUwGxbGdhLQzc2G | avra-lane-typed-ids-proposal 9a8eea2f | phantom-record ticket |
| ios-reused-row | cse_01QBqJupYLtoH2Ce4iFPQNNg | branch avra-lane-ios-reused-row b90c0e98 | in the solo queue |
| components-pinned-reds | cse_01QBqJupAsozi9KpeinGHqqM | e6c993a6 | rebase, gate solo |
| wisp (local agent) | local | cd2cf014 | traps tp.sh proof; closure READY |
| AVRA UI (peer) | local | .lead/handoff/20261129-1807/ui-lead | its own lanes |
| AVRA SERVICES (peer) | local | .lead/handoff/20261129-1807/services | captures and impl-trait-params READY |

## Running now (new account, 11-29)

| Lane | Session |
|---|---|
| gate-speed | cse_01F8zAGbpNvpBEUK44NJkMKF (avra-lane-r3-gate-speed) |
| warm | cse_01F8zAGbwfE5X4Bhnysoo7f1 |
| std-config | cse_01F8zAGeJVQZ3rsbBUc66p5y |
| first-paint | cse_01F8zAGdfSxWbAQNKeNZtmPa |
| spec-harness | cse_01F8zAGdm7mvFFrrcXZ6htK7 |
| laws-fusion | cse_01F8zAGfiHfnwRZBXBMgF3ZL |
| lowering-quality | cse_01F8zAGeYYGEXEEfEXMUmvQK |
| alloc | cse_01F8zAGes6Dxxch2vZvwGgin |

## Parked lanes (resume each with one create_session)
Prompt for each: "You are the <lane> lane of the Avra compiler, resuming after an account switch. `git fetch origin <source> program`, read `docs/handoff/<lane>.md` (or the notes below), continue from its next step. Owner rules as in WIP_PROJECTS.md."

| Lane | Source to fetch | Next step when resumed |
|---|---|---|
| syntax-layer | avra-lane-syntax-layer-* branches (no handoff; ran out of quota) | waves-go-on queued; (b) unprinted tape parse; side-column mask + lexer fast paths only if a laid profile wants them |
| parity-resolve-2 | handoff/20261129-1807/parity-resolve-2 (42b335ac) | dead-lowering slice 2 pre-flight (fix idioms like slice 1); .197 stack after 085b0fdc; slice 3 dead type clusters; retire emission rules |
| replay-wrong-answers | handoff/20261129-1807/replay-wrong-answers (671cea3a) | .264 item_writes binding fix + witness; cost-invariants queued |
| replay-defects | handoff/20261129-1807/replay-defects (ed76deda) | .202 connect race (instrument 4896976d queued); baseline slices after walk-under |
| parity-types | handoff/20261129-1807/parity-types (9c1bd1c8) | witness-shards after `wisp slots`; queued chain 6db9659d, pins-5 7ac2461b |
| parity-values | lane/parity-values/* (no handoff; out of quota) | census overhead ≤1.2× via per-site records (approved); .211 held case under load |
| c-imports | handoff/20261129-1807/c-imports (64ef192e) | adopt then narrow after rows land |
| no-python | lane/no-python/json-reader (47f3937e) | queued; remaining ports per docs/2026_11_26_NO_PYTHON.md |
| wisp (local agent) | handoff/20261129-1807/wisp (cd2cf014) | traps: one tp.sh proof then READY; closure READY |
| UI lanes (storyboard, ui-frame-format, ui-choice, typed-ids, ios-reused-row, components-pinned-reds) | their handoff branches / lane branches above | AVRA UI (peer) owns them |

## Gate queue (compiler-moving, one at a time, each after the previous LANDS)
1. parallel-cases-4 6576f9de
2. store-save 0446aa427
3. std-unpinned 2090f999 (NOT 1a495e56: its CLAUDE.md commit waits for the owner)
4. generators-reads 1720137b · survey-settles-2 90280ce9 · waves-go-on db39e5c8 · whole-clock c4cda0ae · c-imports-rows-5 f343b293 · needs-from-refusal-3 45b883c9 · warm-patches-4 · handle-kind 77a8b8c1 · identity-marks 01d72e93 · laws-own · kind-twice d8769e51 · path-identity df19ebdc · joined-wants 66855cf4 · walk-under 3884d89a · keepers-parallel a2723f54 · no-python-3 47f3937e

Held: set-lang (until de18bd02), print-flake-2 + handle-leaks-2 (until own-store-unstamped lands). Feature tail: svc/captures, svc/impl-trait-params, pins-5 7ac2461b, parity-types chain 6db9659d, syntax-layer payloads/flags/sugar-door, wisp/closure 70addd8a, connect-race 4896976d, join-note b49c6ba1, cost-invariants 7459dfe0, fmt-export-let b475052d, ios-reused-row b90c0e98, mutations follow-ups none.

## Open owner questions
- CLAUDE.md: may lanes rewrite the Sprite section (~1773–1853) and the emission-vocabulary + TypeCx/LowerCx passages, and land laws-fusion's std-row trigger commit 1a495e56?
