# UI lead handoff — 2026-11-29

Resume UI here. The live state table is `.lead/WIP_PROJECTS.md` (UI rows). Update it in the same turn as every UI change.

## Role and standing orders
- UI lead: design partner, not yes-man. Order: web M1 (done) → iOS parity → sync first class.
- Owner style: ADHD, so lead with the answer, ≤5-item lists, and end with one next action. Reply "-" to routine lane traffic.
- Post AVRA CONTROLLER (SendMessage `uds:/tmp/cc-socks/16297.sock`) as each UI lane/proposal lands, is READY, or changes direction.
- Vocabulary: standard industry terms only, never "door", "seat", "mandate", "receipt" (owner 11-28). Design goals: declarative and derived with escape hatches, and zero new syntax where possible.
- Trainless (11-29): each READY branch is gated alone on program and lands or bounces. Program head: 32e40a10.
- Owner order (relayed by controller 11-29): everything runs in parallel across all cores, as processes bounded by memory slots, with deterministic output order. Passed to choice, storyboard and components.
- Constraints: Apple signing rules (memory `apple-creds-exist`), no `rm`, no builds under 3 GB free (Mac ~2.7 GB, so screenshots are made in the cloud), never commit on local `program` (stale at cb4fce09, dirty), never delete worktrees, never `gh run watch`.

## Cloud lanes (claude-web MCP, project avra, opus)
| Lane | Session | State | Next for the lead |
|---|---|---|---|
| storyboard | cse_01QBqJun4ndnNHKQuiu4HSQp | slice 11 (selection on every target) unblocked: terminal = ▸ + bold, reverse video = focus only | pull `build/shots/` PNGs + index.txt when posted, send to the owner (SendUserFile) |
| ios-reused-row | cse_01QBqJupYLtoH2Ce4iFPQNNg | d3b34df6, 4th in solo queue | on landing: tell frame-format, start windowed-`for` lane, phone build once both iOS pieces land |
| ui-frame-format | cse_01QBqJupWw4TnJniR67s61Hb | 8a39c4a7, waits for reused-row | rebase onto program, resolve patch.av vs reused-row, pre-flight, READY |
| components-pinned-reds | cse_01QBqJupAsozi9KpeinGHqqM | e6c993a6, rebase + pre-flight → solo gate | relay READY sha to controller |
| ui-choice | cse_01QBqJumzh58FtT5FBzGPqrN | R1–R6 ruled 11-29; STEP 2: root fixes D1 (View derive drops component type params) + D3 (field default `T.every()` answers []), then `choice`; D2 ticket to compiler | review the STEP 2 READY |
| typed-ids | cse_01QBqJupHuUwGxbGdhLQzc2G | v2 ruled; branch pushed 9a8eea2f by the lead (lane's git proxy 403s); files phantom-record defect ticket | bring the v2 summary to the owner if asked |
| sync v2 | cse_01QBqJunJ6qcfiTQPqWR8pdi | session COMPLETED 11-29 04:49; v2 doc likely done, not yet reviewed | read_session, review, rule, bring to owner |
| auth v2 | cse_01QBqJupTRUGdgpNdoLHuW5f | session COMPLETED 11-29 05:40; v2 doc likely done, not yet reviewed | read_session, review against the rulings below, bring to owner |

## Rulings made (11-29)
- **choice:** head is the name (`choice "Sort by" { selection: sort }`); native radio/fieldset, `<select>`, segmented = styled radios; one visual mark everywhere; aria-selected on list rows only; `.Automatic` = platform idiom (Radio web/terminal, Menu iOS); v1 enums only (+ optional `options:` subset); names `Cases`, `choices` (private), `label`; `style` instead of `look` if free on std-ui.
- **typed ids:** opaque at the process boundary by default (routes, JSON, URLs, headers) via NIST FF1/AES, key from @std/config, no new syntax; digits only via explicit escape hatch; `id<Card> 42` in-process; `@role` only on `id<Actor>`/`List<id<Actor>>` (`role.not_actor`); 19 replica / 44 counter bits, private; `index<T>` waits on the phantom-record compiler defect.
- **Terminal selection:** ▸ + bold; reverse video reserved for focus.
- I told the owner two of these I made alone (the opaque-by-default ids, and `index<T>` waiting on the compiler fix) and offered to reverse either.

## Auth design (owner ruled 11-28): carry into the auth v2 review
Actor principal; auth providers; Membership; CRUD + `@action` verbs; `policy` as a component instance (verb → roles, unknown key = error, unruled action = `policy.unruled`); role type inferred through `@in`; `@role(X)` derived roles; `.when {}` conditions; `assigns:`; fn escape hatch; Actor/Member/Token are `@model` relations (no free fns); `@owner`/`@in`/`@server` marks; pluggable IdentityProvider/SessionStore/MembershipSource; five safety gates; open gaps: account recovery, confused deputy, agents under prompt injection. Full proposal v1: scratchpad `2026_11_27_AUTH.md` (previous session; may be gone), branch avra-lane-auth-permissions-proposal.

## Owed
1. Storyboard screenshots → owner.
2. Auth v2, sync v2 reviews → owner with recommendations.
3. Layout-study decision for the owner (still open).
4. Compact MEMORY.md (over its size limit).
