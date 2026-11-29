# Case keying: a spec case's pass is kept by what it reads (#42)

A gate reruns every spec case of every suite it reaches, though most cases
read nothing the branch changed. This keys each case's pass by the digest of
its own inputs, so a gate takes an unchanged case's pass from the last
landing. It still counts that case, and says it was kept.

## What is kept today

- A PROGRAM TEST already keeps its agreement: `agreement` (cli
  commands/tapes.av) digests the compiler's identity, the program, its
  `.expected` and every file its entry reaches. An evaluator leg whose digest
  is kept is not run again. `suite_stands` keeps one digest for a whole suite.
- A SPEC CASE keeps nothing. `suite_ran` builds one suite binary from every
  file that `writes_specs` and runs all of them.
- Both kept digests live under the package's `.avra-cache/tapes-ran`, and
  every gate runner starts that directory empty. So nothing is reused across
  gates, not even for program tests.

## The key

The unit is a SPEC FILE: a file's cases share their reach, so a per-case key
would hash the same reads once per case. Its key is the digest of:

- `compiler_identity()`: the binary's own print and its emit modes. A branch
  that moves the compiler therefore reuses nothing, which is the sound answer
  (GATE_SPEED.md, "Why the answers' key cannot be narrower").
- The runtime library the suite binary links (`build/libavra_runtime.a`), by
  bytes. The compiler's print does not cover it.
- The spec file's text, and every file `entry_files` gives for it, each by
  path and text: the same reads `agreement` takes.
- Every file under the spec file's own `tests/` directory. That is where
  fixtures live, and a case reads them with `read_text`, not `use`.
- The package's manifest.

A pass is kept only when every case of the file passed in a run that ended
none. A failure, a pinned failure or a trap keeps nothing and reruns next
time.

## The run

- `program_tested` filters the spec files: those whose key is kept are said as
  `kept: <file> — <n> case(s)` and left out of the suite binary. When none
  remain, no binary is built.
- The tally still counts the kept cases, under their own word. A count is
  never deleted; a reuse is a line the reader can see (P7). `wisp test`'s
  judge reads a kept file as a pass. A kept file has no pins, since a file
  that any pin names is never kept (see Hazards).

## Across gates

- Each test slice uploads its packages' `.avra-cache/tapes-ran` beside its
  verdict. The landing publishes it with the `gate-builder` release, as it
  already does for the builder store and the cost answers.
- Every gate restores from that release only: from program, never from
  another gate's run. A red or unlanded branch can never plant a pass.
- The identity in the key decides the hit:
  - a plain branch, standing on program's compiler, reuses every file its
    change does not reach;
  - a branch that moves the compiler reuses nothing, as today;
  - a re-gate after a told flake reruns only what changed.

## Hazards

- A case that reads outside its reach and its `tests/` directory (an absolute
  path, the environment, the clock) would keep a pass its reads do not
  justify. Such a case is already a flake by our rules: it is told with a pin
  and a ticket. A file that any pin names is never kept, so it reruns until
  the ticket closes.
- A cache filled by a binary of another shape traps (CLAUDE.md). The identity
  in the key makes such a pass invisible, never stale.

## Order

- The case runner is the spec-harness lane's parallel-cases-4
  (gate/lane-parallel-cases-4-9eccb08c), in flight now. This builds on top of
  it after it lands, never beside it.
- Before landing, measure it: a plain branch's `pkgs` and `cli` slices, kept
  against cold, on one gate each.
