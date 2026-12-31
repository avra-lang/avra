# The runtime's C tests as one spec in `@std/build`

Read 12-10, not built. 45 files in `runtime/tests`, each a `main` that ends 0 or says what failed. All 45 passed when run by hand today.
Two more of the kind have no runner: `std-hash/src/c/tests/door_test.c`, `std-process/src/c/tests/jobs_fork_test.c`.

## What it is
One verb of `@std/build`, `c_tests`: each C test of a package is compiled, linked with the runtime and that package's own C, run, and must end well; it
answers those that did not. Any package with C tests calls it from a spec of its own: `@std/hash` and `@std/process` for their one each, and
`packages/std-build/src/tests/runtime_spec.av` for the runtime's.
**A new test is a file in `runtime/tests`.** No list of them stands anywhere.

| Step | What does it, all of it standing today |
|---|---|
| compile | `CPackage { name: RUNTIME_C, directories: ["tests"] }.objects()`: kept by what each compile read, on every core |
| the runtime | the same package over `["", "host"]`, `.library(.Linked)`: the archive every program links |
| link and run | `cmd` of `@std/process`: 60 s a test, as many at once as the machine's memory allows |
| the answer | the tests that did not end well, each with its last lines; the spec passes where there is none |

## Where a test needs more
Where it stands says so: a directory beside the plain ones is one way, so no list names a file.

| Directory | Way | Today |
|---|---|---|
| `runtime/tests` | the runtime as every program links it | 43 |
| `runtime/tests/census` | the runtime compiled with `AVRA_CENSUS` | `census_quiet_test` |
| `runtime/tests/io` | `@std/io`'s C beside it | `io_fork_test` |

`pool_claim_test` and `cores_test` start many processes. They are watched first; if they disturb the others, a directory `alone` runs after.

## Not decided here
1. **Kept or run each time?** `avra3 test` keeps a spec's result by the code it reaches. These read C, which is not that code: the spec must ask for
   the objects, so an edit of C runs it again. To be shown by breaking one line of `avra_cores.c`.
2. **avra2 runs it until `avra3 test` does.** The whole is about 45 links and 45 runs. Time not measured.
3. The break-it-and-see pass (`mutations`) stays apart: the table says later, few.

## Done when
- one broken line of the runtime turns it red, naming the test and its words;
- a 46th file is run with nothing else touched;
- `wisp runtime-tests` has nothing left that this does not do.
