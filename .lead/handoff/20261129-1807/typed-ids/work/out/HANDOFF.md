# HANDOFF — typed-ids lane (avra-lane-typed-ids-proposal)

## Goal
A language-design PROPOSAL (doc only, nothing built) for typed ids:
- `id<T>`: a 64-bit primitive. Owner-approved: lowercase, replica bits plus a counter, mintable offline.
- `uuid`: a separate 128-bit foreign id.
- `index<T>`: a std library type first (owner ruling).

Audience: the owner and the compiler lead. Deliverable: `docs/2026_11_27_TYPED_IDS.md`, v2, about 224 lines, code first.

## Ticket ids
None assigned to this lane.

## Branches and tips (all in /work/out/handoff.bundle)
- `wip-handoff` = `avra-lane-typed-ids-proposal` content, tip **0924c1949f1a7077e40de5a788b1981b162ef1b5**.
  - Rebased onto program **c8506bb56**.
  - 3 docs-only commits: e45aba672 (v1), 8d2309c8a (index<T> follow-up), 0924c1949 (v2).
- `avra-lane-typed-ids-proposal`: tip 9a8eea2f6, the same 3 commits on the older base 1e78eaccd.
- The handoff commit was empty: the tree was clean, so there is no extra WIP commit.

**NOT PUSHED.** `git push origin wip-handoff:refs/heads/handoff/20261129-1807/typed-ids` gave "access denied by the git proxy: avra-lang/avra is not in this session's authorized repository set" (403). Attaching the repo with push access was denied by the permission classifier, so I could not add the `gh` remote. The bundle carries everything.

## Done
- v1: census of every hand-rolled id (DeclId, StmtId, ExprId, FileId, TypeId, Reg, InternId, Name, UI NodeId, relation ids), the design, width, migration ladder and prior art. It is in history, commit e45aba672.
- Width measurement: 64-bit costs nothing today, because every id is already an i64 in a word cell. 32-bit could save at most ≈265 MB of the compiler's 5.1 GB self-check peak, and only after narrow cells exist. Source: AVRA_MEM_STATS on the seed's own commit e90a17fff.
- v2 (current file):
  1. The worked example: Board, Card, Vote and Actor `@model`s with `@role(X)` on `id<Actor>` fields, offline minting, `list … by it.id`, `Map<id<Card>, int>`, and a route.
  2. The bounds-elision probe at 1e78eaccd: saves 0.15 ns per sequential read (32%) and 0.21 ns per gathered read (7%). Verdict: no win a primitive can claim soundly. The phantom-record defect is rechecked on the new seed: a generic `Ix<T>` is boxed, `==` on it is refused, and it is refused as a map key.
  3. The prior-art table.
  4. The security note: guessable ids, count leak, NotFound, a keyed-permutation public form, 128-bit capability tokens.
  5. Five rulings asked.

## Half-done
Nothing is half-written. Not done:
- `make census` (needs a source-built compiler at HEAD).
- Rechecking the phantom-record defect against a true HEAD compiler. The seed answers `twice`, so it is still a little behind HEAD.

## Next (exact)
1. Push: `git clone /work/out/handoff.bundle typed-ids && cd typed-ids && git checkout wip-handoff && git push <authorized-remote> wip-handoff:refs/heads/handoff/20261129-1807/typed-ids`. Also copy this file to `docs/handoff/typed-ids.md` if wanted.
2. Get the five rulings in doc §5 from the owner.
3. File the compiler-lead ticket: "a record whose type parameter is phantom is boxed, refused by `==`, and refused as a map key". Repro: `type Ix<T> = { slot: int }`, `fn bump(i: Ix<E>) -> Ix<E>` emits `define ptr` plus `avra_array_sized(i64 1)`.

## Open questions (doc §5)
1. The public opaque form: a keyed 64-bit permutation for `public` routes and JSON, and 128-bit tokens for capability links.
2. `@role(X)` only on `id<Actor>` or `List<id<Actor>>` fields.
3. The replica layout: 19 replica / 44 counter bits, granted at clone.
4. Text forms: digits, JSON as a string of digits.
5. The phantom-record defect as the prerequisite for `index<T>`.

## Runs in flight
None.

## Base
program c8506bb56. The probes ran on seed 0cc4db61c via `make recover` at base 1e78eaccd.

## Local artifacts (not in git)
- /home/user/probes/bounds.c: the bench harness.
- /home/user/avra-lane-typed-ids-proposal.{bundle,md}.
- Worktree /work/lead/seedtree at e90a17fff, used only for the memory measurement.
