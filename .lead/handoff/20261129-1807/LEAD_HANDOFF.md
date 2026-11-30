# Lead handoff, 2026-11-29 18:07 UTC

## Resume first (first 10 minutes)
1. Read memory MEMORY.md (new today: no-rungs-in-trains, trainless-now, ci-8-minute-budget, parallel-by-default, no-larger-runners).
2. `gh run list -R avra-lang/avra --limit 20`: land green gates. The gate now writes its own cost accept and pushes `accept/<gate-branch>`; land that sha (merge-tree onto program if program moved by tools-only commits), publish gate-pack / gate-builder-store / gate-cost-answers to release `gate-builder`, delete the gate/ and accept/ refs, dispatch compiler-macos.
3. Talk to gate-speed (cse_01QBqJukUxe2gPU6jRuvLncD): it runs the queue manager (one compiler-moving gate in flight until it LANDS; plain items fill slots; ≤4 gates; ≤60 repo jobs).
4. Recreate the 20-min LEAD SWEEP cron (CronCreate).
5. Pull each lane's HANDOFF.md into this directory as they reply.

## Program
- Head: see `git ls-remote origin refs/heads/program` (last landed by me: c8506bb5 ledger-counters, then gate-speed/tools landings). Program-gh / origin/program refs updated with AVRA_MAIN_OVERRIDE=landing.
- Landed today: train69, edit-fixture, lane-keyed-pack, verdict-accept-2, counter-names, pss-guards, witness-cpu, memos (.252 #1), told-flake, runs-per-run, accept-uncounted, census-twice (.112.27 PID-digit drift), avrac-a split, alone-mutations (+revert of its plant), wall-critical, redeal-400, cost-when-moved, pack-readers, accept-no-source, sprites-gone, hook-same-source, flake-202, builder-store-any-job, flake-scoped, hook-scratch, anon-charge, measured-anon, dev-sigterm, child-kept-wait, dev-held, mutations-ceiling, compiler-over-struck, ledger-counters, docs.

## Rules in force (owner, today)
- No trains. Each branch gates alone on program, lands or bounces. No rungs: split into self-hosting landings.
- CI ≤ 8 min per branch, no check lost; dedupe, never delete counts. No larger runners — never ask again.
- Everything parallel in code (memory-slot bound, no hard caps).
- Tools-only branches proven by their owner and file-disjoint land directly; gate-definition and package/compiler changes gate.
- A flake is told (told-flake pin with ticket), never re-run. CLAUDE.md edits only on the owner's word.

## Queue (gate-speed holds the live order)
Compiler-moving, one at a time: cache-writes-4 (in flight, run 46291368255) → dev-cut-6 f33baf11a → dead-typing slice1 7a6a8b6b → c-imports-rows-5 → std-unpinned 2090f999 → store-save 0446aa427 (vouch: cold laid cli check −30%) → generators-reads 1720137ba → survey-settles-2 90280ce91 (build −20%+) → warm-patches-4 → needs-from-refusal-3 → whole-clock c4cda0ae → waves-go-on db39e5c80 → handle-kind 77a8b8c1 → identity-marks 01d72e93 → parallel-cases (spec-harness rebuilds after cache-writes) → others (laws-own, set-lang, fmt-export-let, parity-types, syntax-layer heads, walk-under, joined-wants, …).
Held: print-flake-2, handle-leaks-2 (behind own-store-unstamped's landing; own-store-unstamped back with first-paint: store-fuzz-laid + keeper-inputs reds).

## Lanes (see each docs/handoff/<lane>.md on handoff/20261129-1807/<lane>)
- gate-speed: queue manager, six-jobs (held until simulation beats today), case-level keying (#42), cost keyed per workload (#43), #41 sprites step 2.
- std-config: build-let-go (c), memo eviction (a) approved design, caches holding 1.3 GB.
- warm: store-save/vouch queued; next the wave-answers serial tail.
- first-paint: own-store-unstamped fix (reds), survey-settles queued, next: the ~40 s outside passes in a cold build.
- laws-fusion: std-unpinned + whole-clock queued; next cli @std rows, Set slice 2.
- syntax-layer: waves-go-on queued; allocation census done.
- parity-resolve-2: dead-typing slice 2 (LowerCx) pre-flighting; will list stale CLAUDE.md passages.
- lowering-quality: release hook L2 (evaluator done; L2b closer table, option (a) approved); repro of avra-8sb5.264 requested.
- alloc: compile-admission (measure fixes), identity pieces 2–5, .260 run --eval through the one door.
- spec-harness: parallel-cases 13ba16d0 waits for cache-writes; print-flake (#1404) queued.
- parity-values: dev-held landed; .211 still open (held-connection case); census overhead ≤1.2× (per-site records design approved).
- replay-defects: connect-race instrument (.202), baseline slices waiting on walk-under.
- replay-wrong-answers: cost-invariants, item_writes locals fix, .264 repro.
- c-imports: rows queued; narrow slice 2 after.
- parity-types: needs-from-refusal queued, witness-shards waiting `wisp slots`.
- UI lanes (frame-format waits on ios-reused-row; ui-choice; typed-ids; storyboard) — UI lead's.
- wisp (local agent): closure + traps READY/queued; parallel branch after memory_slots door.

## Open questions for the owner
- May a lane rewrite CLAUDE.md's Sprite section (lines ~1773–1853) and the emission-vocabulary / TypeCx/LowerCx passages that the dead-pipeline deletion makes stale? (asked, unanswered)

## Infra
- Bridge restart: `bun src/cli.ts stop` in ~/projects/tristanMatthias/claude_web_mcp, then any claude-web call.
- Release assets: gate-builder (compiler.tar.gz, builder-store.tar.gz, cost-answers.tar.gz). Disk ~4 GB free; stream artifacts one at a time (`gh api …/zip > a.zip; unzip -p`), `find -delete` after.
- Tasks db: TASKS_DB=.tasks/avra.db (new today: .256–.264).
- Pointers: .lead/CI_PROCESS.md, docs/2026_10_11_THE_PIPELINE.md, docs/2026_11_29_RELEASE.md (handle design).
