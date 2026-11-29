# Handoff: c-imports lane (avra-8sb5.125)

## Goal
The compiler reads C headers and checks or derives `extern fn` declarations against them, in the
Zig @cImport / Swift clang-importer model. A hand-written extern that disagrees with its header is
an ordinary compiler error with a fix. Results are keyed by the header's bytes, so warm compiles pay
~0. This replaces tools/externs.py, the externs keeper and the hand-kept seat tables.
Design doc: docs/2026_11_26_C_IMPORTS.md.

## Tickets
- avra-8sb5.125: this lane.
- avra-8sb5.259: scope AVRA_FLOW_TRACE to the evaluated program. Today `run --eval` traces the
  compiler's own clang pipe waits. Needs a runtime row (landing 1), then the call plus removing
  flow_trace_engines.sh's untraced `check` warm-up (landing 2).
- avra-8sb5.260: `build` keeps answers in `.avra-cache/tapes-build`, `check`/`run --eval` in
  `.avra-cache/tapes`, so the first `run --eval` after `build` redoes every law.

## Branches (all on origin = github.com/avra-lang/avra)
- `lane/c-imports/rows-on-4776d22d` **f343b293**: what gates next, as c-imports-rows-2.
  Twelve commits on program 4776d22d:
  - target's 3: headers rows, the check and laws, one query per header and per file it reads, the
    target's data model;
  - rows' 8:
    - five packages name their C as headers, and clang skips bodies;
    - `[link] defines` and include holes, with @std/sqlite naming its headers;
    - runtime rows batch 1, avra_runtime.c (28);
    - runtime rows batch 2, avra_fiber.c (46);
    - runtime rows batch 3, avra_cores.c (19) plus avra_vtask_sleep_host;
    - @std/tls names its headers, with the Makefile reading the mbedTLS flags from the manifest;
    - the capture-cap refusal;
    - the LLVM-prefix answer, `backend/llvm_wrapper.h` and `filled_hole`;
  - the fix commit: the reach test names the world rows (count 173), a refused header word is
    not read, and flow-trace's warm-up.

  Local `lane/c-imports/rows` = this commit (its upstream is set to this remote branch).
- `lane/c-imports/target` 3c426e51, `lane/c-imports/rows` (remote, OLD) ef4620f4: superseded by
  rows-on-4776d22d.
- `lane/c-imports/adopt` **d481b863**: waits for rows to land. It holds the std-process/std-net
  header rows and std-avrac's headers row (llvm_wrapper.h, ffi.c, <math.h>, <stdlib.h>, <time.h>).
  No rungs from train 71 on: it must land AFTER rows.
  It still sits on the OLD rows (d481b863's parent stack is pre-4776d22d).
- `lane/c-imports/narrow` **8d2a30c5**: WIP slice 2, the narrower dump. Each package's extern
  names are probes (`__typeof__(n) __avra_c_n;`), and clang runs
  `-ast-dump -ast-dump-decl-types -ast-dump-filter=__avra_c_ -fno-spell-checking -ferror-limit=0`.
  c_decls reads the text type tree, and the JSON reader is gone. Measured: @std/tls 32 MB → 33 KB.
  Sits on OLD adopt. Pre-flight was green on its old base: c_decls 26/26, headers 3/3, planted
  faults caught.
- `handoff/20261129-1807/c-imports`: this handoff (rows-on-4776d22d plus this doc).

## Done
Slices 2–4 (headers rows, the check, per-header keys, data model), runtime rows for all 94 runtime
functions externs name, header rows for every C package in the compiler closure plus std-sqlite and
std-tls, LLVM prefix answered by the compiler, and the narrower dump (WIP, not gated).
Gate reds on c-imports-rows: the reach count, the header_word refusal and flow-trace are fixed in
f343b293. avrac-a's red was a 900 s timeout; gate-speed is splitting the slice. The container's
local failures (private_tests, packages_test, code_hash, dependency_bin, subset ×2) are program's
pinned .197 cases, not ours.

## Half-done
Nothing uncommitted. narrow and adopt need rebasing after rows lands.

## Next (exact)
1. After c-imports-rows-2 lands:
   `git fetch origin program && git rebase --onto origin/program <old rows tip ef4620f4 or f343b293> lane/c-imports/adopt`.
   Then pre-flight: build with program's compiler (`make try`), the product builds itself, check
   std-process, std-net and std-avrac (planted faults), `env -u LLVM_PREFIX build/avra-try check
   packages/std-avrac`, gate_changed. Send READY with an empty `Cost:` commit if needed (never
   amend: put cost causes on an EMPTY commit on top).
2. Then rebase narrow onto program after adopt lands, and re-run c_decls_test, headers_test,
   c_agree, the extern program tests and planted faults. READY.
3. Then externs.py's body checks into wisp (Avra), then delete tools/externs.py and its gate step
   (coordinate: the keepers lane owns the gate files). The traps.py port is owed to wisp too (the
   NO_PYTHON table). The spec cases are my three traps.py changes: stat, dup2, setsid, usleep and
   __atomic_fetch_add as SAFE; the `traps.ended` license; a one-line body's license placed inside.

## Open questions
- None blocking. The lead owns merging order.

## Runs in flight
- c-imports-rows-2 gate (gate-speed runs it from rows-on-4776d22d f343b293). No lane-run jobs of
  mine.

## Base
program 4776d22d (rows-on-4776d22d). The handoff branch is rebased onto the gh/program at handoff
time, if that applied cleanly; see that branch.
