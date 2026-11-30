# Handoff — services Inputs lane, 2026-11-29

Project file: `docs/2026_11_17_SERVICES.md` (initiative table) and `docs/2026_11_27_INPUTS.md` (the Inputs design).
Epic: avra-8sb5.98. Tasks: `TASKS_DB=/Users/tristan/projects/tristanMatthias/avra/.tasks/avra.db tasks …` (CLI only).
Controller: "AVRA CONTROLLER" (uds:/tmp/cc-socks/16297.sock). Send it READY with pre-flight counts.

## Branches

| Branch | Worktree | Tip | State |
|---|---|---|---|
| `svc/captures` | `../avra-svc-cur` | c62fd437b0 (on program 1e78eacc) | READY; queued for the controller's solo gate. Adds the prelude trait `Holes`: a format record answers `hole(name)`. |
| `svc/impl-trait-params` | `../avra-svc-itp` | ede024c3d4 (on program 9ddae04c) | READY, sent to the controller. Ticket avra-8sb5.98.27. |
| `svc/doc-inputs` | — | 815bd58650 | Pushed: the `@body` decision. |

### svc/impl-trait-params, what it does
- An impl may name a type parameter that only its trait's arguments bind: `impl Taken<R> for Shown`.
  - `ItemImpl.unapplied` records the bare trait arguments (`compiler/item_context.av`).
  - `ImplAt.free` holds the free parameters, and `ImplAt.over()` returns the target's parameters followed by the free ones (`compiler/item_methods.av`, `impl_at`/`impl_free`).
  - The impl index resolves a free name against WRITTEN types only (`resolved_written`). A full resolve cycles: package_impls -> resolved -> generated_names.
- Lowering: `static_unit` (`features/impls/lowers.av`) now instantiates whenever the callee has type parameters.
- Four laws in `compiler/item_free_params.av`:
  - `impl_free_unseated` (error; help names a type one edit away, for names of 3 or more letters);
  - `impl_free_near_type` (warning);
  - `impl_overlapping` (error; the sweep over all 50 packages found 0 overlaps);
  - `impl_free_generated` (error; its witness uses a same-package derive `@Row`).
- Tests:
  - `features/impls/tests/free_params_test.av` 7/7;
  - `features/impls/tests/trait_free_params/` eval == native == expected.
- Pre-flight on runners: generic_traits 13/13, impls_test 102/102, trait_bounds 15/15, bound_statics proved. `avra voices`: 1 baselined gap. `check --baseline` passes on all 50 packages. All 4 law witnesses speak (`avra tapes --law_witnesses <dir>`, then `check` each).

## Next: step 7, about 1 hour
Routes take `{ i: NewIdea -> … }` and `{ req -> … }` through one door. It needs both branches above, so it lands after both.
- In `std-http/src/route.av`, add a trait `Taken<R> { static fn taken(q: Request<R>, at: dyn Holes) -> Result<Self, Response> }`.
  - `impl Taken<R> for Request<R>` is the identity.
  - The `@Input` derive (`std-http/src/inputs.av`) adds `impl Taken<R> for ${t}`, which calls `read(at, q.unrouted())`.
- `declared<R: Holes, A: Taken<R>, T: Respond>(…, serve: fn(A) -> T)`. In `responded`, call `A.taken(request, found)`; an Err answers the 422 response.
- Probe that passed (scratch `p7`): a generic trait plus `A.taken(q)` through a type parameter. Caveat: `{ r -> … }` brace lambdas don't parse as an argument; the route components take the trailing block.

## Open tickets
- **avra-8sb5.98.29 (P1):** 4 impls specs about `Self` and trait defaults are red on program's OWN compiler (run 46254141066): impls_adversarial:344, statics:66 and :93, trait_seat_defaults:48.
- **98.25 follow-up:** once the text-hole-pattern fix 560d217491 lands, switch `holes_impl` back to `text_hole`, about 10 minutes, in svc/captures' `item_formats.av`.
- **Later:** 98.21, 98.23, 98.24 (field reads instead of `hole()`), 98.26 (format names leave the prelude); std-openapi reads the input record; drop the explicit `DecodeLimits {}`.
- **Closed:** 98.28, as a duplicate of avra-8sb5.258.

## Gotchas
- **`bare` is a reserved word.**
- **Pre-commit needs a stamped compiler.** Copy the depot's (`~/.cache/avra/compilers/<hash>/`, with its `.avra-built-from`), or run `make avra` locally once; one generation is enough for the hook.
- **Disk is tight.** Two ENOSPC hits today. I cleared `~/.avra/cache/tapes`, `~/.avra/cache/prints` and the Spotify cache, all logged in `~/avra-archive/deleted-2026-11-18.log`.
- **`work run` snapshots the tree at its start** ("run/<lane> at <sha>"). Editing after that line is safe.
