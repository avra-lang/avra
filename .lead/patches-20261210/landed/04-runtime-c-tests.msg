std-native: the C tests of the runtime, @std/hash and @std/process run as a spec

Nothing has run them since the Makefile went. `c_tested` (std-c) compiles each file of a directory, links it with the C it names and
runs it, and answers how many ran and what each that failed said. A new test is a new file; a directory with none is refused.

Two tests are built another way and stand in a directory of their own: runtime/tests/census and runtime/tests/io. What the runtime is
made of moved out of std-build's plan into std-native's runtime.av, which the build and the spec both read.

A test is told nothing of this process's place in the machine's memory pool: told of one, a test of the pool waits for nothing and two
of them fail.

Shown to catch (MBP, one run): `f->heeds` taken out of avra_fiber.c, which flow_test names in nine checks; and a failing test file
added, which no list had to be told of.

MBP, avra2, Intel, over the trunk at 20584f66d5: 5 of 6 pass, 74 s, 1,499 MB; before, at bc73f71295, the same 5: 54 s once compiled, 142 s with the runtime compiled, 673 and 1,614 MB. One test is red there and is right to be:
fiber_adversarial_test's frame wider than its stack, since that Mac's clang is not Apple's and puts no stack probes in (avra-8sb5.10.346).
This Mac, avra2: all 6 cases pass, 34.8 s of which the tests 28.6 s, 2,064 MB. avra3 (41e0eab889b2) compiles the new files, by a small program.
avra2's run_spec, whose program holds plan.av: 2 of 2 pass on the MBP over bc73f71295, 1,044 s, nearly all of it compiling, 6,416 MB. build_spec has not run: it does
not end under avra2 there, with or without this. `avra2 check --syntax` is no proof of a moved name: with the import taken out it still passes.

Mended on the way: cli's tapes.av imported `entry_files` twice; and avra2's check_spec had not compiled since 3cf99d8304 (12-06), giving `same` a number and
bools where it takes text, which stopped every spec of avra2 with it. Compiled again, it held two things no longer so:
- a mistyped file is refused once and still reads, where the case counted it broken; one that does not read is counted out, a case that stood nowhere;
- its cold check was cold once only: the store is the machine's since 86e19d6591, so a second run found the first's answers. Each run's package has a
  name of its own now.
6 of 6 pass, twice in a row over one store (MBP, avra2; its cases 2 s, the rest compiling).

The design page says what `owed` is to be, as agreed 12-11; none of it is built.

prior (.lead/prior.sh runtime C tests spec): this patch's own draft alone.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
