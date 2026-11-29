# Handoff: ui-choice (the `choice` primitive)

## Goal
Build std-ui's `choice` primitive: one value among N, drawn as radio buttons, a segmented control or a menu, by style or by target (SwiftUI Picker model). The owner approved it on 2026-11-27 (docs/2026_11_16_UI.md). The UI lead ruled on 2026-11-28 that `list` owns row selection, `choice` owns one-of-N values, and both lower to one node fact, `selected`, which parity checks. The ruling also fixes how a selected item is marked on the web, the terminal and iOS.
- STEP 1: a proposal doc. DONE.
- STEP 2: the build. Only after the UI lead rules.

## Ticket ids
None were assigned. Lane/session name: `avra-lane-ui-choice`.

## Branches and tips
- `handoff/20261129-1807/ui-choice` (pushed): the proposal commit plus this file, rebased onto origin/program `c8506bb`.
- `avra-lane-ui-choice` (pushed earlier): `c7d4f6a`, the proposal alone on base `1e78eac`. It is superseded by the handoff branch, which has the same content on the newer base.
- Local `wip-handoff` is the same as the handoff branch.

## Done
- `docs/2026_11_28_CHOICE.md` covers:
  - the spelling, `choice "Sort by" { selection: sort }` over `choice<T: Cases>`;
  - the node: `Prim.Choice` with `item` kids carrying the existing `Attribute.Selected`, and `Said.Number(position)`;
  - the looks per target, keyboard and accessibility, the cost, prior art, probes P1 to P10 and rulings R1 to R6.
- Probes ran on the published Linux compiler: the gate-builder release, built from `0cc4db6`.

## Half-done
Nothing is in flight in files. The tree is clean apart from this handoff. The scratch probe packages live in `/tmp/claude-0/-home-user/f8e86169-45a0-5aaa-898f-182147d1acdf/scratchpad/{p1,a..m}`; they are not durable.

## Findings carried (see the doc)
- **D1:** a generic component with any `state` is refused (type.struct_fields "has no field `key`").
  - The cause is std-ui's `@derive(View)` kept-instance template (`packages/std-ui/src/tree/view.av:314`), which writes the type without its type parameters.
  - Candidate fix: `let stateful = t.fields.any(it.state && (it.default != null || it.prop))`. It was tested in scratch on P1 and P3 and reverted; it has not been run against the suites.
- **D2:** `xs.index_of(v)` over `List<T>` passes check, then traps at run ("a body not lowered yet").
- **D3:** a component field default `options: List<T> = T.every()` answers [] while the same call in the body answers 2.

## Next
1. Wait for the UI lead's rulings R1 to R6. R1 is the important one: `aria-selected` is invalid ARIA on a radio.
2. Then STEP 2:
   - `git fetch --depth=50 origin program && git rebase --onto origin/program <base> <branch>`.
   - Get the compiler: `curl -fsSL -o build/.gb.tar.gz https://github.com/avra-lang/avra/releases/download/gate-builder/compiler.tar.gz && tar -xzf build/.gb.tar.gz`.
   - Apply the D1 fix and run the std-ui suites (`./avra test packages/std-ui`, heavy, under the lock).
   - Fix D3.
   - Add `components/choice.av` (`Cases` trait plus `@derive(Cases)`, `Look`, private `choices` primitive), then `Prim.Choice` and `Attribute.Look` across about 13 consumer files (follow the `.Slider` sweep) and the page host's `change` handling.
   - In the board, replace `tab`/`scheme_tab`/`tab_style` with `choice`.
   - Census before and after.
   - Pre-flight: `make keepers-static`, `tools/gate_changed.sh`, `make try`.
   - Push and post READY with the sha.

## Open questions
R1 to R6 in the doc: the ARIA attribute per role, head-is-name vs head-is-place, `.Automatic` per target, enums-only v1, the D1/D3 fix plan, and names.

## Runs in flight
None.

## Base
origin/program `c8506bb`. The proposal was first written on `1e78eac`.
