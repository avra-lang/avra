# The seed

`seed.tar.gz` makes both compilers where none stands. It holds one part per compiler, `cli/` for the old
compiler while it is still judged and `avra3/` for the new one, and each part holds three things, read off a
compiler that stands:

| | |
|---|---|
| `seed.ll` (or `seed-<n>.ll`) | the compiler's own code |
| `c.tar` | a copy of the C that code links |
| `recipe` | how each file of that C is compiled, a line a file |

They are put by together, so an edit of today's C never breaks a clone.

    ./conjure                    # from a clone to build/avra and build/avra3
    AVRA_SEED=<kit> ./conjure    # by another seed; one without `cli/` makes avra3 alone
    wisp2 seed                   # the seed refreshed, by the compilers that stand

`./conjure` replays the recipes and knows nothing of C: the compiler that made the seed had already worked
out which C it calls, and the recipe is what it did, printed (`avra c --recipe packages/cli`,
`avra3 c --json packages/avra3`). avra3's part is read off avra3 itself: `avra3 emit` writes its whole
program as LLVM text buckets and `avra3 c --json` its C. The old part is read off `build/avra` while it
stands; where it does not, `wisp2 seed` carries it over from the standing seed until cutover, when the old
part leaves the kit.

A refresh is owed when the standing seed can no longer compile the tree.

`linux/Dockerfile` is the smallest Linux a clone bootstraps on. `linux/start.sh <seed> [suites]` takes a bare
Ubuntu 24.04 from its packages to an avra3 that builds itself to the same file.

The whole story is docs/2026_12_02_BUILD.md (§24 for the seed).
