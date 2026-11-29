# HANDOFF — lane warm (avra-lane-r2-warm), 2026-11-29 18:07

## Goal
Cold and warm compile speed: every core used, store reads that touch only what is asked. Owner order:
everything runs in parallel, bounded by memory slots, output in a fixed order, no hard core caps.

## Branches (all pushed to origin = avra-lang/avra), tip shas
| branch | tip | base | state |
|---|---|---|---|
| lane/warm/gate-rows | 85aedd59b | program 9ddae04c | READY, queued as a stack with changed-keepers (gate-speed releases it rebased onto 5109ac92) |
| lane/warm/changed-keepers | 3996b331a | on gate-rows | READY (item 3: gate_changed keepers and idioms through tools/lib/rows.sh; keeper registry `shares` column, `solo` set) |
| lane/warm/one-pass | 6afe15048 | program 9ddae04c | READY (a package's findings ride its idioms check; findings-a..d slices gone) |
| lane/warm/counter-names | 3df96c946 | program 9ddae04c | READY (wisp cost refuses a row it can't read; first-edit -> first_edit) |
| lane/warm/tapes-warm | 99e0cd881 | program 9ddae04c | READY (file_syntax_found query; noop tapes --findings 3.3 s -> 0.25 s) |
| lane/warm/findings-cores | 5adb36e5f | on tapes-warm | READY (FileWork.Found: cold tapes --findings across cores; empty Cost: commit on top) |
| lane/warm/store-save | 0446aa427 | program 9ddae04c | READY (huge pages on the slab range; THE VOUCH; census lays the vouch; .gitignore for the census aside). Lead: "queued high" |

Ticket ids: .201 .226 .235 .244 (landed or queued earlier); .246 (P1, open: warm frontier keeps records the cold one lacks);
.243 (open); store-save's items are the lead's P0 cold-speed ranking (no numbers given).

## Done (this stretch)
- Row runner: memory-slot-bounded, token pipe, peak-weighted slots (tools/gate/row.peaks, 60 keepers measured),
  solo rows last, `r_`/`m_` prefixed variables (the `p` clobber that turned findings-* red), a run stopped from
  outside stops its rows (ROWS_OF token; budgeted inner gate.sh signalled by GATE_IN_BUDGET token).
- THE VOUCH (store-save c13542af8 + Cost: fd6361cd3): vouch-<print> beside the shipped std answers, 128-bit BLAKE3
  of `<q hi>:<q lo> <a hi>:<a lo>`; AnswerStore.vouches defaults false; on only while vouched_files holds.
  Cold laid cli check 14.5 s -> 9.9-11.4 s; census boxes 37.1M -> 18.4M, list reads 825M -> 377M.
  Witnesses: std-program tests/vouch_test.av (4/4), tools/witness_program_vouch.sh (passes on a compiler whose
  answers `make avra` laid).
- Census of before/after the vouch reported; views filed by the lead as a lowering ticket.

## Half-done
Nothing uncommitted. Item 2 (the cold check's serial tail) is only measured, not changed:
the tail after the last wave = taking the wave's answers (SharedEntry.read_from -> wave_entries -> sorted_by_hash,
merge_word_runs 9.3M pushes) + the frontier write (fresh_closed / placed_reads / places_from); `keep` is 0.82 s
of a 10.2-11.7 s cold laid check. Plan sent to the lead: split the tail by --time phases, then cut the larger
(expected: take a wave's answers as merged sorted runs per worker, not one global sort).

## Next (exact)
On lane/warm/store-save, after `make avra` (so build/answers holds this compiler's answers AND its vouch):
  mv packages/cli/.avra-cache /tmp/x && AVRA_PROGRAM_NET=0 build/avra check --time --counts packages/cli
then add --time phases around wave_entries/took_shared vs frontier_written (packages/std-program/src/worked_ahead.av,
disk_store.av `wave_entries`, frontier.av `frontier_written`) and report the split before changing code.

## Open questions / notes
- std-program frontier_adversarial_test.av:855 ("a directory it can't write") fails on program's own tree in a
  root container: environment, not a regression.
- A rebuilt compiler has a new print: its vouch is on only after its answers are laid (`make avra` or
  tools/std_answers.sh). `make try` products measure with the vouch off.
- Delete moved-aside stores right after each measurement: the session disk allowance filled twice.
- Lever 3 (lazy question arguments) folded into the views lowering ticket.

## Runs in flight
None from this lane (no lane-run jobs; gate runs are gate-speed's: the stack and one-pass are queued).

## Base
program 9ddae04c (program head now d4bb51b13); the handoff branch is rebased onto gh/program.
