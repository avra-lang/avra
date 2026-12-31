wisp2: `prove` — files old enough to be trusted by their times, a second directory, and four more written programs

Two rows. `aged`: no file written in the last two seconds, which is when avra3 believes a file's times and does not read it again.
`places`: over what a build of the same program in another directory left.
Four programs under benchmarks/programs: a host fn, a shape, two types that hold each other, and fns that wait for each other.
Two more edits have places: a field added to each kind of type, and what a generator writes changed while its user is not.

By the compiler 41e0eab889b2 unless another is named; every one holds:

    check                                         seconds    peak MB
    aged, two sizes                                  33.6        110
    places, a generator                              25.4        667
    cores, two sizes / a generator            14.8 / 30.0  117 / 671
    stopped at 25 / 50 / 90 in a hundred  24.0/16.1/24.6  111/111/109
    large warm, two sizes, every edit               149.1        169
    large warm, a generator, every edit              95.7        677
    large warm, all three, field added     50.4/42.9/79.3  166/691/305
    large warm, fn added between: sizes, programs  50.1/58.2 167/302
    large warm, signature changed: sizes, generator 53.5/45.3 170/684
    large cores, large stopped (792822d7a70e)     41.3 at most    667
    warm, programs, body changed (792822d7a70e)      53.4        313

`large warm` over the written programs has not run with every edit in one go: five minutes ended it there, so it ran edit by edit.

Caught when a stand-in was broken on purpose (prove_spec): one that believes an old file unchanged fails `aged`; one that writes the
directory it built in fails `places`. NOT caught: PAR's fault with a circle of waiting fns (pa1.bin, c5b06ab40e84) passes `waits`, for
it needs two edits inside one living process, and each build here is a process. small_graphs_spec holds that one.

`prove compiler` had its first real run, by WORK over the trunk at d5f2797: both checks hold, 295.2 s at 4,161 MB and 174.2 s at
4,149 MB, 7,800 MB at most over the command; the third compiler is the second, 2e60ba2ecc05, as WORK's own proof by hand found.

Specs (avra2, this Mac): workload_spec and prove_spec pass.
prior (.lead/prior.sh prove aged stamp places path): none.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn
