c, build, avra: every C file and every tool a build reads is an input, and a fn's hash folds the C that answers it

The archiver, `nm`, an image's and a link's files were read outside any input, so an edit to one moved no kept answer. Each is
asked through one now. A tool is one value, `CTool`, found one way, its stamp part of what it answers. An input that could not
read what it was asked says so, and what it answered then is never kept.

A fn's code hash folded the C of its own package and not of the one that declares the extern fn it calls: an edit to a
library's C left its callers' hashes standing. It folds, for each package whose C may answer what it calls, every C file and
the manifest's `include` and `defines`. A generator's tool is asked again by the same print.

What a generator made is kept by the compiler that built its tool (par/04's half): `generators_by` says which, avra3 by
the code hash of the fn that builds, avra2 by its own binary. One store served one compiler's tools' answers to every other.

`wisp inputs` refuses a read of the disk or the environment outside an input in the packages a build is made of.

Tests: fmt/02's cases of what a tool reads (generators_reach_spec); one store, two compilers (generated_spec). clang_spec's
first case compiled a file twice on a machine that had never run it: its clang was a script written under two seconds before,
which no stamp tells, so nothing made by it was kept. The script is given to a case once its stamp stands; witnessed
red without and green with.

NOT GREEN, AND NOT RED: std-build's build_spec. avra2 spends its time on what each body reads of a context, before any test runs: with this
patch it passed 600 s, and once ended by signal 11 after 854 s with no cause found; the trunk without it passed 700 s. Ticket avra-3hn4.
avra3 is not built with this yet: front/8ac-d-inputs.sh builds it twice and over an empty store, and compares.

Takes in fmt/02 and par/04, which land with it and not again.
prior: PRIOR_ART's rows on pinned toolchain files are of their cost, not of reads outside an input; docs/2026_10_16_DB_04E_LEDGER.md
counts the old compiler's 31 such reads (toolchain discovery 10), each replaced by an input there.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
