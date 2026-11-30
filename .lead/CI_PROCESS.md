# CI process

## Part 1: today (measured 2026-11-28)

| # | Where | Step | Time | Repeated? |
|---|---|---|---|---|
| 1 | lane | Rebase onto program, resolve conflicts | 1–10 min | every landing |
| 2 | lane | Get a compiler: download the gate-builder, or `make avra` ×2 if compiler source changed | 1 min / 20–50 min | every landing; the gate builds it again |
| 3 | lane | Commit through the pre-commit hook (blocked until 2 is level) | s | — |
| 4 | lane | Targeted suites (std-avrac whole can't run: 12 GB+) | 5–40 min | the gate re-runs them |
| 5 | lane | `keepers-static` + `gate_changed` (fmt, idioms; 50 packages if compiler changed) | 1–30 min | the gate re-runs them |
| 6 | lane | `make cost`: census build, workloads, accept, commit | 45–90 min | **dropped at assembly; the train re-measures** |
| 7 | lane | Push, send READY | 1 min | — |
| 8 | lead | Wait for enough READYs | 0–2 h | — |
| 9 | lead | Assemble: cherry-pick, drop cost commits, pull conflicting branches | 2–5 min | per re-gate |
| 10 | lead | Pre-check the combined tree (keepers-static, fmt, idioms) | 2–5 min | was skipped |
| 11 | lead | Push the gate ref | 1 min | — |
| 12 | gate | Wait for runners | 0–5 min | — |
| 13 | gate | Seed: build or fetch the compiler, +5 min per rung | 8–12 min | **rebuilds what lanes built** |
| 14 | gate | Census compiler build | 3–4 min | every run |
| 15 | gate | ~90 slices in parallel | 2–8 min each | **all re-run on every re-gate** |
| 16 | gate | std answers, then cost slices (critical path) | 12–15 min | every run |
| 17 | gate | Verdict | 1.5 min | — |
| | | **Full run** | **~27 min** | |
| 18 | red | Lead reads logs, names the owner; lane fixes, pre-flights, pushes; lead puts the fix on the tip | 30–90 min | per red |
| 19 | red | Re-gate: the whole run again | 27 min | **everything re-runs for one fix** |
| 20 | accept | Agent downloads verdicts, writes the accept commit | 5–20 min | every train |
| 21 | accept | Reuse run (cost slices only) | 13 min | every train |
| 22 | land | Check sha, push program, update refs | 1 min | — |
| 23 | land | Download pack, store, answers; upload to release; delete refs; Mac build | 5 min | — |
| 24 | land | Delete branches; every lane rebases and repeats 1–7 | 2 min + every lane's A | **every lane, every landing** |

Clean train after the gate push: ~56 min. With one red: 2–2.5 h. Lane READY to landed: 2–7 h (11-28).

## Part 2: first principles

**What landing a change must establish, and nothing else:**
1. The combined tree's compiler builds itself (gen2 == gen3, only if compiler source changed).
2. Every check over the combined tree passes.
3. Every count is exact, or accepted with a named cause.

**The one rule: a result is keyed by its inputs, and is computed once.**
- Compiler binary key = hash of compiler source (exists: `tools/compiler_paths.sh`).
- Slice verdict key = (compiler key, hash of the slice's input closure: the packages and tools it reads).
- Census count key = (census compiler key, workload input hash).
- Any green result with the same key, from any lane run or any train run, IS the result. Never re-run it.

**Facts it rests on:** a cold compiler build is ~3.5 min; a warm one is seconds; slices run in parallel.

| # | Where | Step | Time | Why it's minimal |
|---|---|---|---|---|
| 1 | lane | Write code; commit (hook: fmt, seconds) | — | — |
| 2 | lane | Push the branch; CI runs the **affected slices only** on that branch, keyed | ~5–15 min | the same slices, the same keys as the train: its results carry over |
| 3 | lane | READY = that run is green (no local suites, no `make cost`) | 0 | the run is the pre-flight |
| 4 | CI | **Train bot** (no lead step): merge every READY branch onto program every N min, or when ≥ K are ready | s | — |
| 5 | CI | Compiler: reuse by key; else build once (3.5 min) and gen2 (3.5 min) only if compiler source changed | 0 / 7 min | one build per source, ever |
| 6 | CI | Slices: reuse every verdict whose key matches a lane's green run; run only slices whose combined input differs (true collisions) | 0–8 min | collisions are the only new work |
| 7 | CI | Census: reuse by key; else measure once; the verdict **writes the accept** (diff + moved rows) | 0–6 min | no separate accept run |
| 8 | CI | Causes: taken from the lanes' READY lines (expected moves); an unnamed move holds the train and asks | s | the agent names, CI commits |
| 9 | CI | Green → push program, publish the compiler, store and answers, delete refs | 1–2 min | no lead step |
| 10 | CI | Red → the bot drops only the red branch(es), re-trains the rest at once (all their verdicts reused), and tells each owner | ~2–5 min | one bad branch never holds the others |
| 11 | lane | After a landing: nothing, unless the branch conflicts. Its verdicts stay valid where its inputs are unchanged | 0 | no re-pre-flight |

**Targets:**
- No compiler change: train ≈ 5–10 min end to end.
- Compiler change: ≈ 15–20 min (7 min build + slices + census, all parallel after the build).
- A red never costs the other branches a run.
- Flakes: zero. A recurring flake is a P0 defect, never re-run.

## What it takes

| Piece | State | Owner |
|---|---|---|
| Compiler keyed by source | done; the seed's stamp is the key alone (landed 11-29), the key a plain listing of compiler source with tests/ out | — |
| Cost-only reuse | done (777 s) | gate-speed |
| Every slice keyed by its input closure, verdicts reused across runs and lanes | in progress. Landed: census counts keyed per workload (cost-keyed, `measure_key`/`kept_run`); refusal and needs witnesses on one machine store a run (shared-store). Gating in batch-2: a package's whole suite made once a gate, each share running its part, costs and peaks kept by spec file (compile-once). Gating in batch-3: the census quiet mark (instruments move no counts). Built, batch-4: ledger and reads folded into their counted twins (four slices gone, counts byte-identical); lever-1 — slices start on gen-1, gen-2/census/suites run beside them, gen2==gen1 checked at the verdict, cost-answers its own share after the census, keepers-alone ×3 and determinism ×2. Next: twin key (answers by compiler key + IR-shape print, so cost-answers comes from gen-1 after the seed; warm); one store laid by the seed for idioms, keepers-b and the matrix; a slice's verdict reused by (compiler key, input closure) | gate-speed, warm (twin key) |
| Lane branch runs = affected slices on CI, results kept by key | new (`work run` today runs ad hoc) | gate-speed |
| Verdict writes the accept | done: the verdict pushes `accept/<gate branch>` where only cost moved and a `Cost:` cause names it (landed with six-jobs, 11-30) | gate-speed |
| Train bot: assemble, gate, drop the red branch, land, publish | new (the lead does it by hand) | wisp |
| Flakes .211, .112.22 | open | gate-speed |
