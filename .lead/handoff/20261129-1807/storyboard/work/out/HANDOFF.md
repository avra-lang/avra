# Handoff — storyboard lane (2026-11-29)

## Goal
The storyboard (std-ui_gallery + tools/storyboard): every std-ui view, every case, held to claims on
every target. Current slice: **11 — selection drawn on every target** (UI lead's ruling below).

## Branches (all pushed to origin)
| branch | tip | state |
|---|---|---|
| `lane/storyboard/selected-heard` | 38861d23 | slice 11, web half: committed, NOT yet READY (base program 1e78eacc) |
| `lane/storyboard/a11y-dials` | e07f3022 | slice 10 (readers' passes + empty.owed) — in train70, not landed yet |
| `lane/storyboard/terminal-motion` | acbdca9f | landed (train68) |
| `lane/storyboard/train67-own-lines` | c1f7ff66 | landed (train67) |
| `handoff/20261129-1807/storyboard` | f431ff4c | selected-heard's commit + this file, rebased onto program c8506bb5 (rebased commit c5e1a0b9) |

## Done (slice 11, web half — 38861d23)
- `packages/std-ui/src/realize/html/css.av`: `CssRule.media` (rule under a media query),
  `own_rules`/`state_rules`/`selected_rules`: a selected node names class `selected` →
  `.selected{border-inline-start:3px solid currentColor;font-weight:700}` and
  `@media(forced-colors:active){.selected{border-inline-start-color:Highlight}}`; only pages with a
  selection carry them; both in the vocabulary (`appearance_vocabulary`).
- `realize/html/tests/html_test.av`: given "a selected item" (5 cases). 114/114.
- `std-ui_gallery/.../storyboard_snapshots.expected`: only `item/selected` digest moved.
- std-ui suite 1153/1153; gallery 72/72 + the golden. `Cost:` trailer on the commit (message-only
  amend; future causes go on an EMPTY commit, by gate-speed's rule).

## Half-done / next
1. WAIT for train70 (carries a11y-dials) to land, then `git rebase origin/program` on selected-heard.
2. In `tools/storyboard/claims.mjs` (slice 10's code): `marked` must compare a state against the
   SAME element in the view's `base` case frame under the same dial (an item stands alone in its
   frame, so it has no stateless sibling twin). Then `item/selected` gives it a subject: strike
   `marked`'s line in `tools/storyboard/empty.owed` in the same branch (it goes STALE otherwise).
   Verify against a static page: scratch program printing `html.page(Page{title}, tree_of(storyboard
   shelves(views, stories) {}))`, then `node tools/storyboard/claims.mjs file://<page> --no-mutants`.
3. Pre-flight: html_test, std-ui + std-ui_gallery suites, `make keepers-static`,
   `sh tools/gate_changed.sh --no-keepers`; then READY with expected cost line.
- Not built yet: `list { selection: chosen }` (row selection) and `choice` (waits on the primitive).

## UI lead's ruling (slice 11)
(a) `list` owns row selection (`list { selection: chosen }`), `choice` picks one value; both lower
to the node fact `selected`. (b) web: aria-selected + 3px inline-start border in currentColor + bold,
Highlight under forced colours, no ▸; terminal: "keep ▸ plus bold"; iOS: system style.

## Open questions
- Terminal: today it is ▸ + REVERSE video (Q1 ruling). Does bold replace reverse video, or join it?
  Asked of the lead, unanswered.
- UI lead to look at: the selected bar sits flush against the text (no padding ruled); button
  `loading` looks identical to `base` on the web.

## Environment notes
- This container cannot build wasm (wasi-libc 2023 lacks setjmp.h); storyboard_browser.sh cannot run
  here; static-page + local Firefox/Chromium was used instead.
- `make avra` here: run with the machine store ON (train68's fix landed); peak ~7.5 GB; cap 11000.
- Shots for the owner: `build/shots/` (index.txt) — not in git.

## Runs in flight
None (no lane-run.yml runs, no local background jobs).

## Base
lane/storyboard/selected-heard sits on program 1e78eacc; the pushed handoff branch is rebased onto program c8506bb5 (clean rebase, not re-tested on c8506bb5).
