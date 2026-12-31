std-avra: what a generator made is kept by the compiler that built its tool

A generator's answer was kept by its ask, its own package and `@std.meta`, never by what built and ran its tool — a
child process, which records nothing here. So one store handed a tool's answer by one compiler to every other, a
miscompiled one's to the fixed one among them. `made` now reads `generators_by`, what builds this process's tools.

- avra3 names itself by `code_hash(ran)`: the fn that makes the runner and calls the build, so it reaches both. With
  no such hash, by a word no other run gives, so nothing is found again.
- avra2 names itself by its own binary's bytes.
- `nm` and the archiver are read by where they stand and their binary's stamp, as clang is.

Witness, one store, two runners (generated_spec's new case, run as a program built by avra3):
  without: 1 A | 0 A | 0 A | 0 A      with: 1 A | 1 B | 0 B | 0 A

Witness, three real avra3s over one store, one package with a generator, answers a tool wrote:
  g1 28 | g1 0 | one text only the runner reaches 28 | one text only `built` reaches 28 | g1 0
  The fourth build's tool ran, then the build hung and was ended at 600 s; run again it finished in 39 s and found its
  own answers (0 written). Why it hung is not known.

Not covered: an edit to the runtime's C, which a tool links. `image(entry)` as the read covers it.
A code hash says this only while recording is off; 05 changes both together.

COST, avra3 building itself over the store one compiler warmed, 4 cores, machine load 15-20: that compiler again 10 s,
0 answers by a tool; one that differs from it in one text only `built` reaches 744 s, 358 answers, peak 7883 MB. By the
files' times: 21 s to the tool program written, 243 s to build the tool, a few to run it, about 470 s for the rest. The same
changed compiler without this patch was not measured, so how much of the 470 s is this patch is unknown.

NOT YET RUN: generated_spec itself, and the suites of std-avra, std-engine and std-c.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
