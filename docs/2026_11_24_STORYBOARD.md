# The storyboard

The design proposal (§1–§9, phase 1) was approved with rulings; §10 is what is built, slice by slice.

Every view in std-ui, in every state its own members imply, drawn under every OS dial on every target:
a page for the owner, a gate for the machine, and later a parity check between targets.
It is a PROPOSAL. Nothing in std-ui or the gallery has changed. The probes are under
`scratch-probes/storyboard/`, and `viewed_and_story.patch` there is the one probe that ran on a scratch
copy of std-ui.

**The compiler that answered every probe** is the gate-builder release asset
(`build/.avra-built-from`: `e144e35b… ab37abcd… 2`). That is program head `ab37abc`, generation 2.

**Spelling.** This doc writes `@View`, the annotation the owner approved (the alloc lane is building it),
where the tree still writes `@derive(View)`. `@story` and `@case` are plain fn annotations, and the
change of spelling does not touch them.

---

## 1. In one table

| Question | Answer | Mechanism (exists today?) |
|---|---|---|
| Which components? | Every type the View derive made a view of: **29** (25 primitives + `form_inputs`, `shape_inputs`, `model_form`, `model_table`) | The derive writes a `@viewed` row beside each one, and `collect … = @viewed in package` gathers them. This is the `@seat` pattern std-ui already uses (`tree/seats.av`). **The collect exists; the row is ~25 lines in `view.av`.** |
| Where does a story stand? | In the component's own file, beside its declaration | A `@story` fn answering the component's type. **Works today** (probe P5). |
| Who writes the states? | The compiler. `@story` reads the component's members with `type_named` and writes one case per member varied | A declaring annotation. **Works today** (P3, P5) |
| How are stories gathered across files? | `collect stories = @case_of in package` | **Works today** (P3, P5) |
| No story? | Refused, naming the component | Today a gate test names the missing ones (P6). A refusal at build time is ask A2. |
| Dials and targets | A `table<Dial>` and a `table<Target>`: data, never code per story | Exists today (`table`, `Mode`, `Contrast`) |

## 2. The spelling on three real components

The author writes the base, and only where content is needed. Everything in the right-hand column is
derived.

```avra
// components/button.av — beside `@View @prim(.Button) export component button(…)`
/// Words to press.
@story
fn button_story() -> button { button "Save" }
```

```avra
// components/field.av
/// A name to type.
@story
fn field_story() -> field { field "Name" { placeholder: "Ada Lovelace" } }
```

```avra
// components/dialog.av
/// A question that stands over the page.
@story
fn dialog_story() -> dialog {
    dialog "Delete the task?" {
        text "It cannot be undone."
        button "Delete"
    }
}
```

A hand-written NAMED case answers the same type and is gathered beside the derived ones. Its owner is
its answer type:

```avra
/// Saving: pressed, and waiting on the server.
@case("busy")
fn button_busy() -> button { button_story() with { loading: true, disabled: true } }
```

| Component | Members (the compiler's dump, P4) | Derived cases |
|---|---|---|
| button | `label:string · disabled=:bool · loading=:bool · submits=:bool · on press` | base · label empty/long/rtl · disabled · loading · submits = **7** |
| field | `label · initial=:string · value!=:string · shown=:string? · placeholder=:string · invalid=:bool · masked=:bool · on input` | base(own) · label ×3 · given `{value:"Ada"}` · own-seeded `{initial:"Ada"}` · shown `{shown:"Ada"}` · invalid · masked = **9** |
| dialog | `label · initial=:bool · open!=:bool · shown=:bool? · items=:List<dyn View> · on dismiss` | base(own, shut) · label ×3 · given `{open:true}` · own-seeded `{initial:true}` · shown `{shown:true}` · empty `{items:[]}` = **8** |

## 3. Where the states come from: the derivation table

The product is bounded by changing **one member at a time from the base**. There is never a cross
product. The rule is a REGISTRY over the member's shape. A shape not listed derives nothing, and the
author adds a `@case` for it.

| Member shape (`Field` from `@std.meta`) | Cases | Example |
|---|---|---|
| (always) | `base` | `button "Save"` |
| required `string` (head or field) | `empty`, `long` (≈200 chars), `rtl` (Arabic script) | `label`, `content`, `message`, `legend`, `chord` |
| `bool`, not a place | its default flipped | `disabled`, `invalid`, `selected`, `decorative` |
| enum | each variant but the default | `alert.urgency` +1, `error_text.ink` +9 |
| a place (`state`) | `given` (the place handed in), `own` (seeded through `initial`) | `field.value`, `dialog.open`, `checkbox/switch.checked` |
| `@over` optional (`shown: T?`) | `shown` (bool → `true`, string → the head's words) | `field.shown`, `dialog.shown` |
| `List<dyn View>` children | `empty` | `card`, `column`, `dialog`, … |
| `int`, `Picture`, `Url`, `fn`, a generic `T` | none: the author writes a `@case` | `heading.rank`, `slider.amount`, `model_form<T>` |
| `on event` | no snapshot case; an **operability claim** (§5b) | `on press`, `on input` |

Every generated case carries its own spelling as a literal (for example `button_story() with { disabled:
true }`). The owner's page shows that as the case's source.

**Count: 116 derived cases over 29 components**, plus the named cases (~10 expected), so **≈126**.

| alert 5 | button 7 | card 5 | checkbox 7 | column 2 | dialog 8 | divider 1 | error_text 13 |
|---|---|---|---|---|---|---|---|
| **field 9** | **fieldset 5** | **form 2** | **form_inputs 1** | **heading 4** | **icon 1** | **image 2** | **item 3** |
| **key 4** | **link 4** | **list 2** | **model_form 1** | **model_table 2** | **progress 4** | **row 2** | **shape_inputs 1** |
| **slider 4** | **spinner 4** | **surface 2** | **switch 7** | **text 4** | | | |

## 4. Dials and targets are data

```avra
export type Dial = { name: string, mode: Mode, contrast: Contrast, text: int }

export const dials = table<Dial> {
    name    | mode   | contrast  | text
    "light" | .Light | .Standard | 100
    "dark"  | .Dark  | .Standard | 100
    "more"  | .Light | .More      | 100
    "large" | .Light | .Standard | 200
}

export const targets = table<Target> {
    name       | draws
    "web"      | .Html        // fragment + the theme's sheet; the browser draws it
    "terminal" | .Text(80)    // gallery_text's render
    "headless" | .Outline     // tree/outline
}
```

- A dial changes the SHEET, not the html, so a semantic snapshot is per case × target, plus one sheet
  snapshot per dial. In the browser, every case is drawn under every dial.
- A native target is one more row (`.Native`). Parity (§5c) compares rows, not stories.
- A setting the reader's ENGINE imposes on the whole page (forced colours, reduced motion, a text
  spacing sheet) is no dial: no frame can wear it beside another. It is a READER'S PASS — the page
  opened again under it, its light frames judged by the families the pass names (§10, slice 10).

## 5. Three uses of one set (all inside `@std/ui_gallery`)

Placement. `@story`, `@case` and the case type live in **std-ui** (`tree/story.av`), because a
component's file cannot import the gallery, which depends on std-ui. Everything that READS the set lives
in **`@std/ui_gallery`**: the page, the snapshots, `changed`, the dials and the claims. Decision for the
UI lead: the gallery's `Case` moves down to std-ui, so there is one definition and no parallel type.

**(a) The owner's page.** `avra dev tools/storyboard` is a `[bin]` of three lines:
`mount(storyboard(views, stories, dials))`.

| Part | Spelling |
|---|---|
| index | every row of `views`, with its count of cases; a component with none is shown red |
| filter | a `field` over component and case names, plus a bool and a place toggle |
| light/dark side by side | two frames of one page, each holding `Mode`; with `ctx theme` (A4) it becomes one page |
| source | each case's generated spelling; the base's own text needs A3 |

**(b) The gate.**

| Check | How | Asserts |
|---|---|---|
| semantic snapshots | a program test in `std-ui_gallery` prints `view/case/target digest`, ≈126×3 lines plus 4 sheets, against its `.expected`; `changed` names what moved | what each case SAYS (html, outline, terminal) |
| coverage | a `then` naming every view with no story (P6's output, as its failure) | every component has a story |
| ui-browser claims | ONE JS table keyed by what the node says (Prim/Attribute), never per story | below |

| The node says | The claim, under every dial |
|---|---|
| a label or words | the accessible name equals the words, and they are drawn (width > 0) |
| words on a surface | computed ink ≠ fill; ratio ≥ 4.5 (words), ≥ 3 (border, focus) |
| an event seat | Tab reaches it unless it is `disabled`; Enter/Space fires the seat once; a tap fires it (webkit-iphone) |
| `disabled` | not reachable; pressing it fires nothing |
| a place | typing or ticking moves what is shown; `given` shows the given value |
| `long` | no overflow past its box (`scrollWidth ≤ clientWidth`) |
| `rtl` | computed `direction` is `rtl`. **This fails today**: P7's html has no `dir` (§6) |

**(c) Parity, later.** Same case ids, a native target row, and a comparison of what each target says.

## 6. The probes and their output (gate compiler `ab37abc`)

| # | Probe (`scratch-probes/storyboard/`) | Output | Means |
|---|---|---|---|
| P1 | `p1`: `collect = @prim in closure` from a program importing `button` | `25: alert,button,card,checkbox,column,dialog,divider,error_text,field,fieldset,form,heading,icon,image,item,key,link,list,progress,row,slider,spinner,surface,switch,text` | The primitives are already the compiler's list |
| P2 | `p4`: a `component` collected with `kind: it` as `Type` | `avra: the program layer doesn't build this program yet — \`Ident\`, at the entry` (the same collect over a `type`: `Gadget 1 Widget 3`) | A collect cannot hand a COMPONENT over as its description → A1 |
| P3 | `p5`: a `@story` declaring annotation; `type_named(f.answer)`; one case per bool; `@case_of in package` | `button_base_cases: base = button "Save" ; disabled = button "Save" disabled ; loading = button "Save" loading ; submits = button "Save" submits` | States derived from members, gathered across files |
| P4 | `p6`: every member of all 25, read at compile time | `field: label:string \| initial=:string \| value!=:string \| shown=:string? \| placeholder=:string \| invalid=:bool \| masked=:bool \| on input=:fn(string) -> void?  spreads Box+Sighted` (and 24 more rows) · `alert: … urgency=:Urgency{Polite,Assertive}` · `error_text: … ink=:Ink{Text,Muted,Disabled,Danger,Success,Warning,Link,Border,Field,Focus}` | Bools, places (`!`), optionals, enum variants and events are all readable. An enum must be visible in the file, which a component's own file always is |
| P5 | `p9` on a scratch std-ui (`viewed_and_story.patch`): the View derive writes `@viewed`; `@story` stands IN `button.av` | `29 views: alert(message,urgency) button(label,disabled,loading,submits,press) … form_inputs(…) … model_form(…) model_table(…) … shape_inputs(…) …` · `button_story_cases: base = … ; disabled = … ; loading = … ; submits = …` | Every view, compositions included, from a program that imports nothing; a story in the component's own file. `check packages/std-ui` on the copy: the same one warning as the tree, nothing new |
| P6 | `p5`: views without a story | `25 components, 1 with a story; no story: alert, card, checkbox, …` | Coverage is a list the gate can print |
| P7 | `p7`: `with` over component values | `field "Name" value="Ada" placeholder=""` · `dialog "Confirm" open` · `alert "Saved" assertive` · `<label class="th-1"><span>نام</span><input type="text" aria-label="نام" value="" placeholder=""></label>` | `given`, `shown`, enum variants and RTL are all spellable. **The RTL html has no `dir`**, which is the storyboard's first real finding |
| P8 | `p8`: 120 cases through `snapshots` twice, `changed`, `gallery_text` | native `120 snapshots, 0 changed, terminal 4779 chars`: **0.048 s**; 1200 cases 0.50 s; evaluator (`avra run`) 0.54 s | Snapshots cost nothing; compiling dominates |

Friction: `alert "Saved" with {…}` reads `with` on the string, so it is written `(alert "Saved") with {…}`.
Generated code writes the parentheses.

## 7. Cost against the gate budget (each slice < ~12 min; `gate.sh` wall is 900 s)

| Item | Measured | Proposed |
|---|---|---|
| derived + named cases | — | ≈126 |
| drawn in the browser | — | 126 × 4 dials = 504 per engine (gate: Firefox; checks: + WebKit, iPhone) |
| semantic snapshots | 120 cases 0.05 s native, 0.54 s evaluator (P8) | ≈380 texts: < 1 s per engine; the suite's compile ≈ 15–20 s (cold probes ran 15 s) |
| ui-browser slice today | `GATE ui-browser 69ff97ef PASS rows=5 205s` (ui-board 40 s, ui-browser 101 s, board-dev 52 s), run 45495505856 | unchanged |
| storyboard row, estimated | — | page build ≈ 40 s (the board's build) + Firefox ≈ 25 s (one load, 4 dial passes, one `evaluate` each, ≈50 key sequences) ≈ **65–90 s** |
| as its own slice (recommended) | — | ≈ 2.5–3 min with unpack: runs in parallel and fails under its own name |
| folded into ui-browser instead | — | ≈ 205 + 90 ≈ **5 min**, still under 12 |

The browser numbers are estimates from the board's measured rows. The snapshot numbers are measured.

## 8. What it needs that the language lacks (stated generally)

| # | Ask | Today | Needed for |
|---|---|---|---|
| A1 | **A collect projects any declaration it gathers as its compile-time description**, a component as a record type is (`kind: it` → `Type`) | P2: refused for a component, accepted for a `type` | Optional: removes the `@viewed` row; the derive's row works without it |
| A2 | **A build-time law over a settled value**: a const or collection whose check refuses the BUILD, naming what it found (here: a gathered declaration of one kind with no partner of another) | the check is a test (P6), and stays one: a `rule` matches syntax, and this law reads a gathered value, so it waits on a compiler lane taking A2 | "one with no story is refused" as a compile error, not a red suite |
| A3 | **A declaration's own source text, at compile time** (`Fn.text`, or `Loc.file` as a readable path) | `f.at` gives `p5/src/button_story.av#801238622:8-53`: a module key, not a path | showing the base's own source; derived cases need nothing |
| A4 | **A value scoped to a subtree** (`ctx theme`, already planned in UI.md) | absent | light and dark side by side on ONE page; two frames until then |

Library work, which is not language: the `@viewed` row in `view.av` (~25 lines, P5), `tree/story.av`
(`@story`, `@case`, the derivation registry), and the gallery's page, dials, snapshot test and the claims
table.

## 9. Rulings asked of the UI lead

1. Is the list "every view the View derive made" (29, with compositions), or only `@View` primitives (25)?
2. `Case` moves down to std-ui (one type), and the gallery reads it?
3. Should the storyboard be its own gate slice (recommended), or a row in ui-browser?
4. RTL: does a node carry `dir` (or `dir="auto"`) from its words? P7 shows it carries none today.
5. `long` is ≈200 characters, and `rtl` is one Arabic phrase: are these fixed data in the dial table's file?

---

## 10. Built

### Slice 1 — the list, the stories, the page (on program `69ff97e`)

| Piece | Where | What it does |
|---|---|---|
| `@viewed` | `std-ui/src/tree/viewed.av`, the View derive (`tree/view.av`'s `view_row`) | a row beside every view the derive makes, primitive or composition; `views` is std-ui's, by `@viewed in package` |
| `@story`, `@case` | `std-ui/src/tree/story.av` | a fn answering a component; the derivation REGISTRY over the member's `Kind`; `stories` gathers this package's |
| fixed data | `std-ui/src/tree/story_text.av`, `std-ui/art/story.svg` | `long_text` (≈200 chars), `unbroken_text` (65 letters, no space, no hyphen), `sample_text`, `story_picture` |
| `Case` | moved to `tree/story.av`; the gallery reads it | one type |
| the page | `std-ui_gallery/src/storyboard.av`, `tools/storyboard` | an index with counts (danger ink for none), a filter, every case in light and dark side by side under `ctx theme`, each case's spelling |

Rulings applied: the list is every view, compositions included (29); a story's fn sits in its
component's file; required text derives `empty`, `long`, `unbroken`; script coverage is one named
`@case("scripts")` on `text` and one on `field`; RTL is not a case (the direction dial is slice 5).

**The registry** (`derived`, one arm per `Kind`, every kind spelled):

| Member | Cases |
|---|---|
| `string`, required | `<m> empty`, `<m> long`, `<m> unbroken` |
| `string` with a default | `<m> given` (the sample) |
| `bool` | flipped from the base (`<m>`, or `not <m>`) |
| a place (`Cell<bool>`, `Cell<string>`) | `<m> given` |
| `bool?`, `string?` | `<m>` (true, the sample) |
| `List<…>` | `<m> empty` |
| a plain enum | `<m> <Variant>`, each but the base's |
| an event, `int`, a record, a fn, … | none: the author names a `@case` |

`@story("chord")` keeps a member fixed (a key's chord is a grammar, not text). A case that draws
exactly what its base draws is set aside by NAME on the page (`drawn as the base: initial`): a
place's seed (`initial`) given after the base was built does not reseed it.

**Counts.** 32 stories (29 bases + `button busy`, `text scripts`, `field scripts`), 124 cases
before the page sets aside the ones drawn as the base. The page says `29 views · 119 cases · 0 with no
story` for std-ui's own stories.

**Refusals**, each spoken once, where the story stands, under the library's kind (fixture
`packages/cli/src/commands/tests/story_refused/`):

```
error[@std/ui:story-answer]: a story's fn answers the component it tells — `tells_a_number` answers `int`
error[@std/ui:story-view]: a story tells a view — `Plain` is no component that draws
error[@std/ui:story-fixed]: `nosuch` names no member of `button`, so there is nothing to keep fixed
error[@std/ui:story-seated]: a story's fn takes no arguments — its base is the one value it answers
error[@std/ui:story-unnamed]: a case is named — `@case` on `names_no_case` names none
```

**Zero cost (ruling a).** The board was built three ways on the same machine, from the tree at
`69ff97e` and from this one: the wasm module, the native server and the native page. Two are
byte-identical and the third is the same size. Nothing an app does not read is carried.

| | `69ff97e` | with 32 stories, 29 rows |
|---|---|---|
| board wasm module | 316,595 B | 316,595 B (identical bytes) |
| board server, `--release` | 3,095,944 B | 3,095,944 B (identical bytes) |
| board page drawer, `--release` | 2,430,784 B | 2,430,784 B |
| `tools/storyboard` wasm module | — | 326,693 B |

**The board's own views (ruling 1, measured before slice 1 lands).** `collect … = @viewed in
package` from a copy of `tools/ui-board` answers `package 12: about bar board board_page filters
footer header new_task tab task_row task_rows toggle`. Every plain composition with a body is
gathered. `in closure` answers 37: the board's 12 plus the 25 primitives its imports reach (the
forms module is not reached, so it is not counted).

**Findings.**
- `avra dev` serves no bundled asset: the page asks `/assets/<digest>.svg` and is answered 404, so
  `icon` and `image` draw no picture under `avra dev`. Their semantic cases are whole.
- A literal instance refuses a value for a place (`type.seat`: "takes a place, and this is a
  value"), while `with` on an instance sets it: the derived `given` cases draw the value given.
- `avra fmt` drops the parentheses in `(a ?? 0) == (b ?? -1)`. That is no parse change: `??` binds
  tighter than `==`, so `a ?? 0 == b ?? -1` reads back as the same expression, the same IR and the
  same answer (`a() ?? 0 == b() ?? -1` over `null` and `0` answers `true`). It is a legibility
  question, since a reader who assumes C#'s precedence would misread it. The refusal first blamed
  on it was the `.length` read through `x?.cases`, which is refused before formatting too.
- Two `std-ui_gallery` tests were red on `69ff97e` (theming added `th-1` to every html); they are
  updated here.

### Slice 1, the UI lead's page fixes

| Ask | Done |
|---|---|
| 1. every frame named and bounded | each frame carries its dial's name over it, and a 4 px band in the dial's `Neutral` tone around the dial's `Canvas`, both in the dial's own theme |
| 2. a narrow frame | the dial table has a `width` column: `Sizing.Fill` (grows to the room the page gives, never past it) and a `narrow` row at `Sizing.Fixed(320)` |
| 3. the page on a phone | an index entry is a button that shows its view alone, under the index; frames stand one a row by default. iPhone 13 (390 px): no sideways scroll once a view's labels fit; a label's unbroken word still widens the page to 558 px with every view shown (frames one a row), and that waits on ruling 2 |
| 4. dials choosable | a checkbox per row of the table, `light` and `dark` first |
| 5. set-aside cases | the index says `dialog 7 +1 aside`, and the tally says `29 views · 119 cases drawn · 5 set aside, drawing exactly what their base draws · 0 with no story` |

**What an alert with no words draws.** Its node is `alert polite` with no text, so its HTML is
`<div aria-live="polite" class="th-1"></div>`. The theme gives `alert` no look (`unstyled`), so it
draws no surface and is zero high. That is right for a live region with nothing to say. The dark
block in the first screenshots was the pane's own padding.

**What the phone needed of the library (the UI lead's rulings).**
- `overflow-wrap:anywhere` on the body was proposed and DROPPED: it lowers every Hug box's least width
  to one character, so a shrinking row could break "Save" mid-word. It returns as its own change,
  with the layout oracle's Firefox result and two claims: an unbroken 60-character token in a 320 px
  frame does not overflow, and a button's label in a too-narrow row never breaks inside a word.
- A field's input is held to its box now (`input:not([type=checkbox]){min-width:0;max-width:100%}`,
  realize/html/css.av). That is containment only; whether a field FILLS its box is the layout study's
  call. A box to tick keeps its size: the first form of the rule shrank a checkbox beside long words
  to 0–3 px, and the `tickable` claim now holds that.
- "A wrapping row whose items hold a least width" is on the layout study's list (ROADMAP, the
  storyboard's asks). "One frame a row" is the interim.
- The seed defect (finding 4) is P1 and routed to the warm lane. The five set-aside cases stay named.

**A place's seed via `with` (finding 4)**, as sent for the ruling, on `69ff97e`:

```avra
use @std.ui.components.{checkbox}
use @std.ui.tree.view.{tree_of}
use @std.ui.tree.outline.{outline}
fn base() -> checkbox { checkbox "Remember me" }
"with:    ${outline(tree_of(base() with { initial: true }))}\nwritten: ${outline(tree_of(checkbox "Remember me" { initial: true }))}\nfield:   ${(base() with { initial: true }).checked}"
```
```
with:    checkbox "Remember me"
written: checkbox "Remember me" checked
field:   false
```
The place is seeded when the VALUE is built: `checked`'s default `self.initial` is read at
construction, so the field already holds `false`, and `with` changes `initial` beside it. By the UI
lead's law (seeded when MOUNTED), this is a model defect (ruled P1).

### Slice 2 — semantic snapshots and coverage, in the gate

| Piece | Where |
|---|---|
| a `Snapshot` per case on three targets: `html` (web), `outline` (headless), `terminal` (80 columns) | `std-ui_gallery/src/gallery.av` (`terminal`, `terminal_width`; the digest folds all three, each text's length leading it) |
| the dial table, as data | `std-ui_gallery/src/storyboard.av`'s `dials`: light, dark, more, large (200 %), narrow (320 px) |
| a sheet snapshot per dial | `sheet_snapshots()`: `worn_by` of the theme under the dial |
| the golden | `src/tests/storyboard_snapshots/`: 124 lines (`view/case digest`, 119 cases + 5 sheets), and two runs give 0 `changed` |
| coverage | `storyboard_test.av`: `untold(shelves(views, stories))` is empty, so a view with no story is named |
| the gate | `tools/gate.sh`'s slice `storyboard`: `test std-ui_gallery`, cold |

Cost: `build/avra test packages/std-ui_gallery`, cold, takes **22 s** here: 47 cases, plus the golden's
program run in both engines (17.8 s of that). That is well under the slice budget. The browser row
(slice 3) joins this slice.

### Slice 3 — the claims, every case under every dial, with the mutant

`tools/storyboard/claims.mjs` (engine-agnostic over `../ui-board`'s page drivers: Firefox by BiDi,
WebKit and Chromium by Playwright) and `tools/storyboard_browser.sh` (the gate's row
`storyboard-browser`, with the same "a run that cannot judge fails" contract as the board's).

**Every event a story's base declares is heard.** `@story` wires each event member of the base to
`heard("<view>.<event>")` (an event whose seat names a type parameter is left as written), and the
page draws `heard: button.press 2 · …`. A gesture's claim reads that line before and after.

| Family | Holds, of every frame (585 = 117 cases × 5 dials) | Mutant that must fail it |
|---|---|---|
| named | every control is named (label, words, aria-label) | every button's words and label emptied |
| legible | words 4.5:1 against what they stand on, 3:1 if large; a disabled control owes nothing | every word grey on white |
| contained | nothing stands past the frame, as wide as its dial holds it | a 2000 px box in every frame |
| input-held | a field's input stands inside its frame | `min-width: 2000px` on inputs |
| tickable | a box to tick is ≥ 10 px wide | checkboxes at 0 px |
| reachable | an enabled control drawn takes the focus and is in the key order; a disabled one does not | `tabindex=-1` everywhere |
| scheme | each case's canvas AND the surface under it are darker under `dark` than under `light` (luminance) | every canvas white |
| operable | Enter, Space, a letter or → on the case's own control is heard exactly once (0 when disabled), and a ticked box or a typed letter reads back from what is drawn | every gesture stopped at the window |
| touched | (with a phone device) a tap is heard exactly once | — |

**Run here** (Chromium 1280×900; Firefox and WebKit are not on this machine): 585 frames, 62
failures, all pinned (`tools/storyboard/pinned.txt`, each with what it waits on), and every mutant
caught (95 to 1152 times each). 47 s for the claims, 50 s for the row with `avra dev`'s build.

**What the claims found**, pinned until ruled:
- A control with an empty label has no name at all (button, checkbox, field, link, slider, switch).
- `error_text` in the Disabled ink (3.45:1) and the Border ink (1.45:1) — the UI lead's text-ink ruling.
- A label's unbroken word widens its inline-flex box past a 320 px frame (checkbox, field, progress,
  slider, switch, fieldset's legend), and pushes a field's input out. This is ruling 2's ground.
- A `fieldset` stands 13 px past a 320 px frame whatever its legend: the engine's own least width
  for a fieldset. New.

**Touch** is wired but NOT in the gate yet. On a phone the page still overflows sideways (the
unbroken labels above), the engine zooms out, and a tap lands where the layout says it is not. With
the page held to one view that does not overflow (`--view button`), every tap is heard once. It joins
the checks' WebKit (iPhone) run once the page cannot overflow (ruling 2).

**Zero cost holds**: the board's wasm module and native server are unchanged by the stories and
their wiring (316,595 B and 3,095,944 B with the input rule left out). The input rule itself costs
the board +149 B of wasm and the page drawer +240 B.

### Landing slices 1–3, on program `b6dce5f2`

The nine commits were rebased onto `b6dce5f2` (the deletion). `tools/gate.sh` keeps HEAD's
`findings-a` line and comment, with the storyboard's line and `slice_storyboard()` beside them. The
gate's `storyboard` slice runs the claims in FIREFOX, which is how the Firefox path is verified: this
machine has only Chromium.

| Ruling | Done |
|---|---|
| (4) no least width from an engine's legacy default | `fieldset{min-width:0}` in the web realizer; `contained` holds for every fieldset case but the unbroken legend (ruling 2's) |
| Disabled exempt from legibility, as data | the claims table's `inactive` list: `:disabled`, `[aria-disabled=true]`, `.color-disabled` (words in the theme's disabled ink); the `ink Disabled` pin is gone |
| a baseline that only shrinks | `tools/storyboard/pinned.txt`: each line `<family> <view>/<case>/[dial] — why — waits on: <ruling>`, and `# at most 17`. The claims refuse a stale pin, a line with no reason or no ruling, and more lines than the ceiling |
| the page shows a pinned case as pinned | `tools/storyboard` embeds the baseline (`pins_of`); each pinned case says `pinned: <family> — <why> — waits on <ruling>` in the warning ink |
| the image cases stay pinned | a new family, `pictured`: every picture a frame draws has drawn. Its mutant puts a missing picture in every frame. The icon and image cases are pinned on lowering-quality's P1 (a bundled picture traps in wasm). On `b6dce5f2`, `avra dev` still answers the asset 404 |

**Terminal goldens did not move.** No `.expected` under `realize/tui` or the terminal program
tests changed: `scale`, `screen`, `contained_terminal`, `instance_terminal`, `terminal`,
`terminal_timer` and `terminal_window` all read `eval == native == expected`. The storyboard golden's
80-column drawings also held.

**Byte goldens that did move,** both from the web realizer's base rules (the input rule and the
fieldset rule together): wire 3539 → 3616 and mount 3721 → 3798 octets on the first frame.

**Run here** (Chromium; the gate's Firefox is the verdict): 585 frames, 76 failures, all under the
17 pins; every family's mutant caught (35–1110 times). std-ui 1058/1058 with all 87 program proofs;
std-ui_gallery 50/50 with the golden.

**A Mac compiler of this head** cannot be made here (a Linux container, with no macOS SDK or
toolchain). On a Mac, `make bootstrap` from the landed head builds it, or the pipeline's own build
once this lands.

### The first Firefox run, and what it changed

The gate's first Firefox run (train22) failed the storyboard row on two STALE pins. On d7cd84d9,
`avra dev` serves the bundled picture and Firefox draws it, so `pictured icon/` and `pictured image/`
fail no more, and the baseline falls to `# at most 15`. Every other failure was pinned. The summary
read `fail` for a family whose failures were all pinned, and that hid the real cause, so a family now
reads `ok`, `pinned` (n failures, each on its ruling) or `FAIL`. Firefox 158 here: 585 frames, 51
failures, all pinned, every mutant caught, exit 0 (86 s with the mutants).

### Ruling (1), a control always has a name (avra-8sb5.109.9)

| Part | Done |
|---|---|
| a computed empty name is a `ui:` dev warning | `tree/named.av`: `names_itself` (a registry over `Prim`: button, link, field, checkbox, switch, slider) and `nameless(tree)`; the app's paint says each once: "a `button` is drawn with no words, and a control's words are its name: give it a label that is not empty" (`tree/tests/named_test.av`) |
| the registry derives no `empty` case for a control's name | a text member's `empty` case is dropped where it would draw a control with no words, judged on the drawn node, not on the member's spelling: the six controls lose `label empty`, while dialog, card, alert and spinner keep theirs (124 → 118 cases; the golden loses exactly those six lines) |
| a LITERAL `""` refused where written | each control's `fn check()` reads `control_named` (`tree/named.av`): "a `button`'s label is its name, so it is never empty: write the words that say what it does", once at each instance (F2115). A judged instance's key is its literal's, which it walks under the `check` call: the store's `keyed(e)` reads both, for the repeated-rows law in typing and in the item queries (`features/components/tests/components_row_test.av`, `tree/tests/named_test.av`). And the `check` runs where the program is compiled, never at paint time, so what a frame reads walks a judged instance as its literal (`store.ran_with`, under `features/read_set.av`'s walks): a judged control stays placeable and the exact path answers its turns (`realize/dom/tests/exact_judged`) |
| the six `named` pins | gone; the baseline is `# at most 9` |

### Ruling (2), text takes an ink subset (avra-8sb5.109.13): how ink reaches words

| Seat | What it inks | Today |
|---|---|---|
| `Style.color: Ink?` (style/style.av) | the words of any primitive | all ten inks |
| `Wear.ink: Ink?` (style/look.av) | a theme's default words for a primitive | all ten |
| `error_text.ink: Ink = .Danger` (`@style(color)`, laid over `Style.color`) | its message | all ten, and the derivation draws each |
| `Wear.line: Ink?` (style/look.av) | a primitive's line: a field's edge (`.Field`), a border, the focus ring | all ten; this is where Border, Field and Focus belong |

So the subset is the inks WORDS wear: `Style.color`, `Wear.ink` and `error_text.ink` take it, and
`Wear.line` keeps the whole `Ink`. Proposed spelling for the warm lane: name the subset over the one
enum, so no variant is copied and a value stays an `Ink` (no conversion, one `color_word` table):
`alias Words = Ink.{Text, Muted, Disabled, Danger, Success, Warning, Link}`. A seat of `Words`
refuses a literal outside it; a computed `Ink` crosses by a match. The derivation's enum rule reads
the subset's variants once `type_named` answers them for such an alias, so `error_text`'s `ink
Border/Field/Focus` cases go and the last `legible` pin goes with them. Disabled is exempt from
legibility as data already (`inactive` in the claims table).

**A finding on the way:** after an edit to the story generator, `check` and `avra dev` trapped with
`index 19 is out of bounds (length 15)` until the packages' `.avra-cache` was emptied. A store entry
made under the old generator's shape was read under the new one.

### On program e02d71ab

- **A place is handed as a place.** The compiler now refuses a value in a `state` seat even
  through `with` (`type.seat`), so a story's `given` case hands one of two places the stories share
  (`handed_flag`, `handed_words` in `tree/story.av`), as a caller hands its own. A gesture on one
  given case moves the others, so `tools/storyboard` tells its stories once (`once fn told`) and
  draws the cases it was first told.
- **The seed defect is fixed upstream:** a place seeded through `with { initial: … }` now draws
  seeded, so `checkbox`, `switch` and `dialog`'s `initial` and `field`'s `initial given` are drawn,
  and one case is set aside (shape_inputs' `prefix given`), down from five. The golden's field lines
  moved with the field's new HTML: 122 snapshots.
- Firefox 158: 570 frames, 21 failures, all under the 9 pins; every mutant caught; the row 78 s.
- `avra fmt` loses `export` on an `export state` (it refuses, "a comment was lost"), so the shared
  places are private to `story.av`, which is where a template's static names resolve.

### Slice 5 — the direction dial (ruling 4: layout by context, words by their script)

| Part | Done |
|---|---|
| layout follows the context | `ctx writing: Direction` (`env.av`) lays a subtree out as `ctx theme` draws it: a node's `Stamp` carries both, each with its own frame entry, and the html writer says `dir` only where the layout direction moves from the element above. A stamp made because the direction alone moved names no theme scope (`rethemed`) |
| words follow their own script | an element that is a node's words — a text, a heading, a button's or link's words, a control's words span, a card's title, a fieldset's legend, a field's input — wears `dir="auto"`: mixed scripts read in their own direction, isolated from their neighbours (UIKit's `.natural`). A container never does, since `auto` there would set its children's layout |
| the escape hatch | `Style.writing: Direction?` states the words' direction where the first strong character misleads (`text/stated`: "iPhone ‏מחיר" read rtl) |
| physical edges | none: the sheet already spoke logical start/end; `render_test` pins that it names no `left` or `right` |
| the dial | `"rtl"` in `dials` (a `writing` column); its sheet is byte-identical to `light`'s, since a direction changes no sheet |
| the claims (Firefox) | `laid`: a frame is laid out in its dial's direction, a row's first item at its start; `worded`: a node's words read in their first strong character's direction, or the one they state — the Arabic `scripts` labels in every ltr frame, every Latin label under `rtl`; `contained` holds the END edge its dial lays words toward and leaves out a layer and what draws nothing. Mutants: dropping `dir="rtl"` fails `laid` 115 times, dropping `auto` fails `worded` 130 times |
| what it found | a card's title and a fieldset's legend read the layout's direction under `rtl` until they wore their words' `auto` |

Firefox 158: 690 frames (115 per dial, six dials), 22 failures, all under the 9 pins; every mutant
caught (11); 82 s. Snapshots: 124 (`text/stated` added), 33 stories, 119 cases.

**The cost.** `dir="auto"` is ~11 bytes per words element: `web/tests/mount`'s first frame grew
3802 → 3836 octets, a one-press frame 111 → 145. It lands on first paint, whose budget is owed.

**Not yet:** the native target carries no writing direction (web and iOS agree on the words, not yet
on the layout); `Layout.inset` reaches native facts and the html writer drops it.

### Slice 6 — the native direction, the safe area, and `dir` only where it is not known

| Part | Done |
|---|---|
| native writing direction | `Writing` (rtl/ltr) on the node where the layout direction moves (the stamp's `rewritten`, the root counted from the document's left to right); `WordsWriting` where `Style.writing` states the words' direction; unstated, a host lays words out in their natural direction (UIKit's `.natural`). The style and layout fact projections read their records whole, so a field left out is `type.record_pattern`'s refusal — slice 5's `Style.writing` had reached no native fact. A direction is spelled once, `Direction.word()` |
| `dir` only where it is not known | an element that is a node's words says the stated direction; `auto` where a reading says the words or the reader types them; `auto` where their first strong letter reads the other way from the layout; nothing otherwise. The mount test's first frame: 3802 octets before any `dir`, 3836 with `auto` everywhere, 3819 now (the field's typed input) |
| the safe area | `Layout.inset` keeps content clear of the device's edges: each stated edge pads by its step or by `env(safe-area-inset-…)`, the larger, an inline edge clear of both screen sides so it lays out alike in either direction; a page holding such a box says `viewport-fit=cover`. Natively the four inset facts are the host's to hold against its safe-area insets |

**Not yet:** a relative offset is no part of `Layout` (the spec's inset is the safe area); a site that
wants one asks in the sugar backlog.

### Slice 7 — parity: every target heard one way, held to the Node

| Part | Done |
|---|---|
| one projection | `Heard { role: Prim, name, value, states: List<State>, direction: Direction? }` (`@std/ui_gallery`'s `parity.av`): what an assistive reader hears of one element. Every reader answers into it, so a new target adds a reader and never a comparison |
| the role table | `heard_as(Prim) -> Prim?`: a row, column, surface or key is heard as no role; an icon is the image it draws |
| the laws every reader shares | a name's precedence (name, label, title, alt, then the element's own words); states in their declared order; text or an alert with no words announces nothing; a decorative element, or a dialog that is not open, is unheard with all it holds |
| the readers | the Node (the reference row), the HTML (`html_heard`: a label names the control it holds, a card is named by its title, a division only by the role it says), native facts (`native_heard`) and the outline, read back from its text (`outline_heard`) |
| the check | `parity(shelves, owed)`: every case on every target, the first line where a target parts from the Node, less what a line of `owed` names; an owed line whose case now agrees is `struck`. The test fails on either, so the list only shrinks |

The survey (118 cases, program `13c2fd4a`), each fixed or owed:

| Disagreement | Answer |
|---|---|
| a spinner is a `div` with an `aria-label` and no role, so a reader passes it by (4 cases) | fixed: it says `role="status"` |
| the outline drops a stated words direction (`text/stated`) | fixed: the line says `dir=rtl`/`dir=ltr` where `Style.writing` states one |
| native facts carry no stated words direction (`text/stated`) | fixed by slice 6: the native reader reads its `WordsWriting` fact, and `owed` is empty |
| the terminal draws no disabled, busy, invalid or selected state | paid by slice 8 |

**The cost.** The four readers over 118 cases run in ~1.6 s and 330 MB in the evaluator, beside the
snapshot pass. `role="status"` is 14 bytes per spinner.

### Slice 8 — the terminal's states, heard (the UI lead's ruling, the owner's confirmation)

| Part | Done |
|---|---|
| the law | no state by colour alone: each is a glyph or words in the text (`realize/tui/glyphs.av`), so it reads under `NO_COLOR`, on a monochrome terminal and to a screen reader; colour is laid over the marks on the live grid, never in their place |
| the marks | a tick ☑/☐, an invalid field's ✗, a busy button's `[ … Save ]` and a spinner's `… Loading`, a disabled control's `(unavailable)`, a selected item's `▸ ` before what it holds (other items plain: an item says only that it is selected, and one-of-N is `choice`'s, with ◉/○), and focus `❯`. A locale without UTF-8 (`utf8_named`: the first of `LC_ALL`, `LC_CTYPE`, `LANG`; none named keeps Unicode) draws `[x] [ ] x ... * >` |
| the looks | on the grid an unavailable control is dim (SGR 2), an invalid field red, a selected item reversed across its box, and the control that holds the keys reversed (SGR 7), its mark included |
| the keys | a disabled control is skipped by focus; a busy one holds the focus and hears nothing (witnessed failing without the guard) |
| the reader | `Target.Terminal` hears the text alone. A row may draw several controls, so the reader says only the states its marks draw, and is held to the Node as each state's count over the case (`Says`) |
| the mutants | a tick, a cross, the busy mark, the selected mark and the unavailable words, each taken out of the text: every one makes a case part |

Parity over 118 cases on five rows (the Node, HTML, native facts, the outline, the terminal):
nothing apart, nothing owed. Snapshots: 28 terminal digests moved, every one a case with a state.

**The cost.** A few cells per stateful control; nothing per frame. The terminal reader adds ~0.3 s to
the parity pass.

Its two owed rows are paid by slice 9.

### Slice 9 — the busy mark turns, and a refused field says why

| Part | Done |
|---|---|
| the frame | the busy mark on a live screen is drawn at the clock's frame (`turned`: ten braille frames, each 80 ms), so nothing keeps it |
| the chain | a paint that shows a busy mark asks one repaint a frame later (`later`, the app loop's one-shot turn), which paints and asks the next; the first paint that shows nothing busy asks none, so the chain stops itself. A screen painted before the app's loop stands asks again once it does (`started`) |
| reduced motion | a typed `@std/config` setting, one declaration (`terminal/settings.av`): the key `reduced_motion` of `ui.toml` and the flag `--reduced_motion=true`, read by an app that hands `mount(view, motion: moving())` — `mount` reads no settings itself, so an app that does not ask carries no decoder (native.budget holds it). A terminal states no platform preference, so unset, the mark moves; a setting that cannot be read is said on stderr. `render`, a non-TTY and reduced motion draw the still `…` |
| one field, one truth | `field`'s `invalid: bool` is gone: `error: string? = null` says it, and `Attribute.Error(words)` carries it. Present is invalid, and its words, even `""`, are what is said; no second seat can disagree |
| every target says the words | the terminal on the lines under the field, indented under its label; the HTML through `aria-describedby` to a span beside the label, so the words describe the control and are no part of its name; native facts `Invalid` and `ErrorWords`; the outline `invalid error="…"`. A form's typed field says its own issues; the rest still say them beside |
| parity | `Heard` gains `description`. The HTML reader reads the described element by its id and never hears it alone; the terminal's hears the indented lines under a cross. 119 cases, five rows, nothing apart |

The witnesses: `tests/terminal_turning` on the virtual clock, `eval == native == expected` (a busy
screen draws five frames in 400 ms, none once idle, the still mark where motion is reduced) and
witnessed failing without the chain; `field/error unsaid` (refused, no words); the mutant that
un-indents the words under a refused field parts a case.

**The cost.** One turn per 80 ms while a busy mark is on a live screen, none otherwise. A refused
field's words, once per target; an id per refused field with words.

### Slice 10 — the readers' passes: text spacing, forced colours, reduced motion

| Pass | The reader's setting | Families asked of every light frame |
|---|---|---|
| `spacing` | WCAG 1.4.12's sheet over the frames: line height 1.5, paragraphs 2, letters 0.12 and words 0.16 of the type | `contained@spacing`, `input-held@spacing`, `clipped`: no box that hides its overflow cuts words off |
| `forced` | Firefox's forced colours (`browser.display.document_color_use`) | `bounded`: every control keeps a border, an outline, a link's underline or the engine's own widget; `marked`: a selected, pressed, current or ticked state differs from its stateless twin in something the system's colours leave standing |
| `still` | Firefox's reduced motion (`ui.prefersReducedMotion`) | `still`: no animation runs in a frame |

Each family says what it examined, and one that examined nothing FAILS the run, unless a line of
`tools/storyboard/empty.owed` names it, why it has nothing to judge and its owner; a line whose
family examines something is stale and fails too, so the list only shrinks. On the static page:
`clipped` 125 worded elements, `bounded` 67 controls, `still` 312 elements, and `marked` none — it
counts a state only where a stateless twin stands to compare it with, and its owed line says why. Every pass family has its mutant (a box hiding a word's overflow, controls stripped of
border, outline and appearance, a selected twin differing in background only, an animation on every
button), each caught. The passes run in Firefox, whose prefs set them; another engine says so.

**What it found.** Nothing: std-ui's controls carry borders, a link its underline, and nothing it
draws animates. `marked` has no state to judge, since std-ui draws no selection in HTML beyond the
engine's own widgets; the first view that draws one makes its owed line stale.

**The cost.** Three more page loads of the light frames, plus four mutant loads: no runtime bytes.

