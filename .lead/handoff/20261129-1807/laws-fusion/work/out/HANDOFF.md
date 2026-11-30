# Handoff — laws-fusion lane (2026-11-29)

Base: the handoff branch `handoff/20261129-1807/laws-fusion` @ 1fc31707 sits on gh/program c8506bb5. Its commits:
ccabe013 (set-lang, rebased), de18bd02 (the set_valued fix), 601b8429 (the rule), 1fc31707 (the WIP
conversion). Everything was measured on program 32e40a10. The copy of this file inside the pushed
commit names the pre-rebase shas: 261de68a is de18bd02, and 55417f3a is 601b8429.

## Goal
Lead's priorities: (1) laid cold speed of the compiler, (2) Set slice 2: the bool-set sites
and the `maps.bool_set` rule landed together.

## Queued with the lead (pushed, waiting on a train)
- `lane/laws-fusion/whole-clock` @ c4cda0ae: the query family wall time and `answered_apart`'s
  deadline read the host clock. 125eadd8 was queued; c4cda0ae is one commit on top of it.
- `lane/laws-fusion/std-unpinned` @ 1a495e56: std-avrac's `@std/hash` row dropped
  (2090f999) plus a CLAUDE.md doctrine note that the trigger is paid (1a495e56). Laid
  cold check: CPU 54.9/52.8 s → 40.7/41.6 s, wall 26.2/25.0 → 25.3/23.4 s, findings equal (23).
  `make seed-check` was green. The cli's manifest already had no `@std` rows.
- `lane/laws-fusion/set-lang` @ 05d8d125 (Set slice 1; queued). **DEFECT FOUND in it, fix not pushed yet:**
  a `set(k, v)` on a `Set`/`Map<K, void>` checked clean, then segfaulted natively and trapped
  in the evaluator with no voice. The fix is commit 261de68a (local only, on top of 05d8d125):
  a `type.set_valued` law (compiler/item_members.av `set_valued_miss` + `set_writes_keys`,
  features/maps/methods.av `set_valued` voice, mod.av kind, witness + remedy rows,
  tools/program-refusals/set_valued). It is IN the handoff branch. NEXT: push it to set-lang:
  `git push origin 261de68a:refs/heads/lane/laws-fusion/set-lang` (fast-forward from 05d8d125)
  and tell the lead the tip moved.
- Other branches pushed earlier: laws-own 47b64e26 (feature queue), path-identity df19ebdc,
  kind-twice d8769e51.

## Half-done: Set slice 2 (handoff branch, the last two commits)
- `wip: maps.bool_set rule`: a fact_rule (features/maps/idioms.av, `Code.is_bool_set` in
  features/code.av, DOGFOODING entry). It fires on a `mut` local annotated `Map<K, bool>`
  seeded `{}`, where every use is `has`/`remove`/`keys`/`is_empty`/`length`/`set(k, true)`.
  Measured before conversion: 35 firings (std-avrac 25, std-program 3, cli 4, wisp 3). Every
  one is a set (true positive). That count was taken before the empty-seed guard was added,
  and the guard drops wisp defects.av:266 (`{text: true}`).
- `handoff: WIP` commit: 83 sites converted to `Set<string>` / `.add(k)`, plus the seats
  they cascade into. `make try` builds. NOT DONE:
  1. Writes away from the declaration were missed: `self.frozen.set(..., true)`,
     `self.ran_seen`, `self.awaited.set(sym, true)` (backend/interp.av, ~2737 and ~1626).
     They made the converted compiler SEGFAULT on any package check. The new law
     (261de68a) now names every such site: build with `make try`, and fix each
     `type.set_valued` as `.add(k)`, or `let _ = x.add(k)` where a void body ends in it.
  2. Swap `get(k) != null` / `get(k) == null` on converted sets for `has` (they work, but read badly).
  3. Fold the three list-to-set copies (`names_wanted` item_program.av, `keyed`
     cli/idiom_baseline.av, `name_set` core/lists.av) into `name_set` (the third-copy rule).
  4. Re-run the rule over std-avrac, std-program, cli and wisp. It must fire 0 times after
     conversion. Then `make idioms`, `make voices`, fmt, the maps tests, `make try` twice.
  5. Slice 2 lands only AFTER set-lang (with the fix) lands, because the compiler's own source
     uses `Set`. Rebase: `git rebase --onto origin/program <set-lang tip> <slice2 branch>`.
  Commit with a `Cost:` trailer (the compiler moves: `Map<_, bool>` becomes `Map<_, void>` at
  83+ sites, so the sets hold no value bytes).

## Open questions / findings for the lead
- Program 32e40a10 is red in this container on 7 tests, with the same failures with or without
  slice 1 and the fix: compiler/tests/subset (`fail` inside `catch`, list spread element type)
  and features/maps (5 cases: bare `{}` length, malformed literal, sum/contains over a map,
  spread of another value type). Unknown whether this container is the cause (suite built by a
  one-generation-old compiler) or program is red.

## Runs in flight
None.

## Local worktrees (not pushed, scratch)
/home/user/avra-sl (`lane/laws-fusion/set-slice2`, the same slice-2 work, uncommitted),
/home/user/avra-slfix (where the handoff branch was made), /home/user/avra-prog (program baseline).
Scan and data files: /tmp/claude-0/boolset/{scan.py,sites.json,fires.json}, /tmp/claude-0/s2conv/convert.py.
