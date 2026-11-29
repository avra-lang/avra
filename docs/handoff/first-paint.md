# Handoff — lane r2-first-paint (2026-11-29 18:07)

## Goal
The lead's queue for this lane, in order:
1. Fix own-store-unstamped's red gate rows. **In progress.**
2. Finish the cold-speed work: find the ~40 s outside the passes in a laid cold build of the cli.
3. Determinism and the survey work are done (below).

## Branches and tip shas (all on origin = avra-lang/avra)

| Branch | Tip | State |
|---|---|---|
| `handoff/20261129-1807/first-paint` | this push | own-store-unstamped rebased on program c8506bb56, plus the WIP commit (regress-3 re-planted) |
| `lane/r2-first-paint/own-store-unstamped` | d4f5548b1 (remote) | OLD head. The real head is the handoff branch above, minus the WIP commit: 15e784530, 2b90aec17, 0277dbafc on c8506bb56 |
| `lane/r2-first-paint/survey-settles-2` | 90280ce91 | READY, sent to gate-speed. Context survey settles at its fixed point, then one round sooner. `laws` 38.6 s → ~13 s in a cold laid cli build |
| `lane/r2-first-paint/determinism-legs` | 16c923e78 | READY, folded into gate-speed's six-jobs follow-up |
| `lane/r2-first-paint/stamp-window-2` | 8e73dc1a1 | DROP: its cost.sh workaround is superseded by own-store-unstamped, and its hook fix is already on program |
| `lane/r2-first-paint/witness-cpu` | bbc930db0 | READY (earlier) |
| `lane/r2-first-paint/edit-plants` | 037fd5876 | READY (earlier) |
| `lane/r2-first-paint/census-twice` | f3aa0d24d | READY (earlier; fixes .112.27) |

## Tickets
- avra-8sb5.262: on a laid tree, the first noop after a cold check re-stamps ~590 vouched std files (the lead updated the text).
- .112.27: census counts moved with the pid's digit count. Fixed on census-twice.
- own-store-unstamped is the product fix for the laid-noop stamp drift (gate run 46276216052 found the drift; 46288815848 is own-store-unstamped's red gate).

## own-store-unstamped: what's done, what's half-done
Its gate 46288815848 was red on two rows.
- **keeper-inputs: FIXED** in 0277dbafc. `worn`'s is_dir/stamp/list_dir reads in input_stamps.av carry `// LICENSED input.stamp`. `./wisp --compiler build/avra-try inputs` exits 0.
- **store-fuzz-laid: HALF-DONE.** The row refused because tools/store-fuzz/regress-3-listing-names-store.patch no longer laid on: STORE_DIR moved from source_facts.av to input_stamps.av. The 0277dbafc renewal lays on, but the fuzzer then MISSES it ("NOT FOUND over seeds 4-6"). The stamp now ignores the store's directory, so a listing that names the store is masked, never wrong.
  - The WIP commit re-plants it so the planted fault names the store in BOTH the listing (source_facts.av `names_in`) and the stamp (input_stamps.av `worn`). That is the pre-change world the fuzzer caught.
  - **Unverified.** Next: `sh tools/store_fuzz_regressions.sh 3` (~15 min; builds its compiler). It must report the regression FOUND.
  - If found: amend nothing. Make the WIP commit a proper commit message, run `sh tools/store_fuzz_regressions.sh --laid` (all 6 lay on), and push as a NEW branch name. Force-pushes are refused here, so e.g. `lane/r2-first-paint/own-store-unstamped-2`. Send the lead the head.
  - If still not found: the question for the lead is whether regress-3's fault has become unobservable by design. With directories held by names-less-store, a listing naming the store is harmless. If so, the regression should be retired or re-aimed with the lead's ruling.

## Cold speed (laid cold build of the cli, 4 cores)
- **Timeline** (stamped AVRA_QUERY_TIMES, 71 s wall):
  - 0–11.4 s: wave 1, work-ahead plus 4 cores.
  - 11.4–29.4 s: wave 2.
  - 29.4–50.2 s: wave 3 (~5,900 answers per core, every body).
  - 50.2–54.6 s: one straggler core.
  - 54.6–70.9 s: the main process alone (entry_framing ~11 s still in main).
- **Accounting:** main CPU is 25–28 s. Wave-3 cores run at ~99% CPU with NO child processes, yet their own query clocks account for little. Their printed split is contaminated by the parent's pre-fork clock (the probe in std-program worked_ahead.av `within_and_gone`, since reverted).
- **Next:** gdb stack samples of a busy core during wave 3 of a LAID cli build. Use `build-c` (moved to scratchpad/ab/compilers; to use it, move it back to the tree root as build-c, answers beside it) via `AVRA_BIN=build-c/avra ./avra build --passes packages/cli`, then aggregate the leaf avra frames. Samples taken during an unlaid compiler build showed law_findings `read_whole` (item_bound_calls, item_members), lexing and typing.
- **Cuts already re-priced laid:** summary 0.17 s and typing 0.03 s (dropped); lower 6.6 s (~8%); store-open 4.8 s.
- **Method shared** with std-config (session_01QBqJuk4UyPEosAmA1GXFi3).

## Runs in flight
None. The last run was regress-3 (finished: missed; re-planted since, unverified).

## Base
program c8506bb56 (handoff branch rebased onto gh/program at push time if program moved).

## Scratch (in the session's scratchpad, not pushed)
- ab/compilers/{build-c, build-w}: compilers with laid answers.
- icr.lean-b and context_survey_test.av.b: the priced-and-not-folded lean survey (b) and its witness test.

## Late input from std-config (session_01QBqJuk4UyPEosAmA1GXFi3), 17:36
- **TIME WAITS ON THE HOST'S CLOCK.** `now_ms()` (QueryTimes, `core_times`, the engine's `waits()`) is the tasks' clock, and in a worked-ahead process it stands still across a blocking wait: about 30× under (0.5 s read against 18.5 s on `@std/time.host_ms()`). Filed as avra-lang/avra#1405. My wave-3 reading ("cores ~99% CPU, little in their query clocks") must be re-read with `host_ms`.
- **On the check, the bodies wave had three cores waiting 5.4–6.1 s each on ONE `program_reads` claim.** It folds `file_reads` over every file, one process works it, and the rest block. Their fix is a "reads read" wave before the bodies (lane/std-config/reads-wave, queued): the check went from 22.0 s to 19.1 s. The build shares the `program_worked` waves, so check whether wave 3's start shows the same block before sampling further.
- Their per-unit timing diff (core, unit, host_ms from and to, from `within_and_gone`) is on offer; ask them for it rather than re-deriving it.
- **The probe diff is pushed** (std-config, 18:10): avra-lang/avra `handoff/20261129-1807/std-config`, file `docs/handoff/std-config-probe-host-ms.diff`, over program 2486ea6d. Use its PROBE lines only:
  - `within_and_gone`: one line per unit (core, unit, host_ms from/to);
  - `computed_answer`: one line per claim wait (query, holder, host ms);
  - `item_ahead`'s bodies ask: one line per unit (file, ms, chars).
  Ignore its experimental reads wave, which is now `lane/std-config/reads-wave` (69f836e9). This is the source of record; std-config is handing off too.
