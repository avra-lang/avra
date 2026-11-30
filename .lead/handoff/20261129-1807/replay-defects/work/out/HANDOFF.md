# Handoff — replay-defects lane (2026-11-29 18:07)

## Goal
Lead's orders, in order:
1. Convert the `compiler.flattened_walk` baseline sites (55 at the start) to core's
   `gathered_under`, in slices off program. Each slice shrinks `tools/idioms.baseline`.
2. Then .202 (P0): fix std-net `unwound`'s connect-half race and strike its told-flake pin in
   `tools/gate/std-net.unproved` in the same change.

## Tickets
- .202: std-net `unwound`, connect-half descriptor leak. Owner: replay-defects. Told flake in
  `tools/gate/std-net.unproved`.
- .257: closed (join note); evaluator parity for it is a separate ticket and never a ladder.
- .252: memory ceiling; it ends both slice suites on GitHub. Not ours.

## Branches (origin = avra-lang/avra; tip shas)
| branch | tip | state |
|---|---|---|
| lane/replay-defects/walk-under | 3884d89a (+ empty Cost commit a8553928 below it) | queued, NOT landed. Holds `gathered_under`, the rule, 7 sites, 55 baseline lines |
| lane/replay-defects/walks-store | 816527da | stacked on walk-under. 14 store-node walks; baseline −14; `make idioms` clean |
| lane/replay-defects/walks-types | 450ea992 | stacked on walks-store. 11 type walks; baseline −11; 30 sites remain; `make idioms` clean (50 pkgs) |
| lane/replay-defects/connect-race | 4896976d | off program c4a87ce8. .202 INSTRUMENT only (not a fix): `unwound` lists every held fd when the table stays high |
| joined-wants 66855cf4, grown-key 2cfc9dc0, census-minted 8afd021f, kept-apart-seats cde14d59, handle-leaks 8c9b4ace, join-note b49c6ba1 | | queued/reported earlier |
| collected-turns 9024ffed | | held out of train71 |
| handoff/20261129-1807/replay-defects | this push | the walks stack rebased onto gh/program, plus this file |

## Done
- walks-store: the two `make idioms` violations are fixed: `post_order` lost its dead `Dispatch`
  param (6 callers, plan.av import), and the structural walks share `structural_walk`. Built with
  `make avra`.
- Suites on GitHub: walks-store run 46248086494 has 44 failures, all also failing on base.
  walks-types run 46257678660 has 38, a subset of those 44. Both runs end at the .252 memory
  ceiling.
- .202 investigation:
  - The native `unwound` was run 126 times locally, all green: quiet runs, 8 and 12 copies at
    once on 4 cores (12 alongside 4 CPU hogs), and a variant with 200 connect cuts.
  - IR audit of `raced`: every exit runs the deferred `abandoned`; select claims are exclusive
    (a cut or an arm). The lookup handles are fine.
  - A runtime hazard found (not this flake): `g_fds[fd].armed` stays set when an fd closes
    without `avra_fiber_fd_closing`. A reused number then skips `EPOLL_CTL_ADD`
    (runtime/avra_fiber.c `fd_arm`). Worth its own ticket.
- std-net suite: its 6 failing cases also fail on base c4a87ce8 here (container has no IPv6).

## Half-done
- Nothing uncommitted. The pin for .202 stays until a gate hit's `held …` list names the cause.

## Next
1. When walk-under lands on program:
   `git rebase --onto origin/program 3884d89a lane/replay-defects/walks-store`, then rebase
   walks-types onto it (`--onto walks-store 816527da`), push both, and report READY with empty
   `Cost:` trailer commits.
2. The next slice of the remaining 30 sites: sugars, templates, node_grammar, memory, item_keys,
   item_names, enums/lowers, shape `hole_indices_in`, store `pattern_binds`, crossing
   `field_slots`, then std-ui/std-sql/std-grammar/cli/std-config.
   `grep compiler.flattened_walk tools/idioms.baseline` lists them.
3. .202: land connect-race. On the next fall, read the `held` list: `fd:local` means a pending
   dial; `fd:local>port` is a connected dial; `fd:-` means not a socket. Then fix and strike the
   pin line in `tools/gate/std-net.unproved`.

## Open questions
- Whether to file the stale-`armed` epoll hazard as its own ticket (recommended).

## Runs in flight
- None.

## Base
- program c4a87ce8 for connect-race. The walks stack sits on walk-under (not landed).
  `gh/program` at handoff: c8506bb5.
