# One-time work: each thing a gate does, done once

The owner's order (2026-11-29): every gate does the minimum work and skips no check. Each piece is
done ONCE per gate, or once per landing, and everything else reads it.

The ceiling is 11.5k cpu-s a gate (6 runners × 4 cores × 8 min). A compiler-moving gate spends
about 32k today (parallel-cases-4, run 46317326872). This is the list of what a gate repeats: its
cpu-s, who removes it, and where that stands. A row's numbers are updated as its branch lands.

All figures are cpu-s per compiler-moving gate:
- "Now" is the gate's own `gate: measured` lines, or its `fact` and `row` lines.
- "After" is measured on this landed compiler in a 4-core, 15 GB container (a runner's shape) where
  the row says MEASURED. Otherwise it is an estimate, and the row says so.

## The list

| # | Repeated work | Now | Done once as | After | Owner | State |
|---|---|---|---|---|---|---|
| 1 | refusal: each of 1,208 cases builds its std closure cold, in a machine store of its own | ≈1,770 | one machine store a run; 1 in 16 cases (by HEAD's sha) judged cold too and held to it byte for byte | ≈750, MEASURED (one part: 221 → 93) | gate-speed | lane/gate-speed/shared-store 24eb8bb8, READY |
| 2 | needs: each of 1,259 cases (the same 1,208 dirs, plus every package) works std cold | ≈1,190 | the same, three at a time over one store | ≈580, MEASURED (one part: 198 → 96) | gate-speed | the same branch |
| 3 | cost-warm: each of 7 parts runs the cli's counted cold check (126–221 s) and its settle (18–31 s) before its share of edits | ≈1,140 of 1,648 | one part checks cold and settles; the 7 edit parts lay its store | ≈190 once + the edits | gate-speed | next |
| 4 | seed-check: a third whole compiler build, from bootstrap/seed.ll (keepers-b, 180–250 s wall) | ≈200–250 | run only where the compiler key moved since the seed it checks; otherwise say `seed-check: key unmoved since <sha>` | 0 on a gate that moves no compiler source | gate-speed | next |
| 5 | cost families on a gate whose measuring key is unmoved | ≈5,000 on such gates | the landing's runs judged in their place (#43) | judge only | gate-speed | cost-keyed, gating (run 46322200457) |
| 6 | the std every slice reaches is worked out in each slice's own machine store, from empty | in every row above | ONE store a gate: the build job lays it from program's published builder-store, so it is warm across landings, and every slice reads it | removes each part's first cold std, on top of 1–2 | gate-speed | after 1–4 |
| 7 | avrac: each of 15 parts compiles std-avrac's whole suite before its share | ≈2,200 of ≈6,000 | one suite compile a gate, read by every part | ≈160 once, MEASURED (a share: 161 cold → 5 warm) | spec-harness | assigned |
| 8 | cli: each of 8 parts compiles the whole cli before its share (cli-3 runs one file: 73 s, 157 cpu-s) | ≥1,000, estimated | the same | estimated | spec-harness | assigned |
| 9 | keepers: each keeper builds its own fixtures over a cold store (bench-build 152 s, defects 116 s, wasm-check 89 s, ui-browser 67 s, …) | part of keepers-b's ≈1,600 | fixtures read through the gate's store (row 6); no keeper rebuilds what another built | to measure once row 6 lands | gate-speed with each keeper's owner | after 6 |

## What stays once a gate, and why

- **The compiler, built in the seed:**
  - generation 1, then generation 2 (`compiler-gen2`, 104–220 s), which is the generation law;
  - or neither, where the seed unpacks the landed pack of the same compiler key.
  Every slice then unpacks the seed's pack (gate-pack) and builds no compiler of its own.
- **The census compiler, in the census job (143–162 s):** a different binary, counted, so it is
  built apart. It is one build a gate, and every cost slice unpacks it.

## The sum

| Saving | cpu-s |
|---|---|
| Rows 1–4 and 7–8 (measured, or estimated where said) | ≈6,000 |
| Row 5, where the measuring key holds (22% of commits) | ≈5,000 |

Against 32k, rows 1–4 and 7–8 leave about 26k a compiler-moving gate, about 21k with row 5. That
is still above the 11.5k ceiling, so rows 6 and 9 are measured next. Each landing updates this
table with the gate's own measured lines.
