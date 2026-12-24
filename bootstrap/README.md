# The seed

`seed.tar.gz` makes avra3 where no compiler stands. Its one part, `avra3/`, holds three things, read off a
compiler that stands:

| | |
|---|---|
| `seed-<n>.ll` | the compiler's own code |
| `c.tar` | a copy of the C that code links |
| `recipe` | how each file of that C is compiled, a line a file |

They are put by together, so an edit of today's C never breaks a clone.

    ./conjure                    # from a clone to build/avra3
    AVRA_SEED=<kit> ./conjure    # by another seed; one with a part `cli/` makes the old compiler too
    wisp2 seed                   # the seed refreshed, by the compiler that stands

`./conjure` replays the recipes and knows nothing of C: the compiler that made the seed had already worked
out which C it calls, and the recipe is what it did, printed. The part is read off avra3 itself: `avra3 emit`
writes its whole program as LLVM text buckets and `avra3 c --json` its C.

The old compiler, which `packages/cli` is built by, comes from the last seed that carried it:
`git show e4ce36e941:bootstrap/seed.tar.gz > <kit>`, then `AVRA_SEED=<kit> ./conjure seed` lays it at `build/avra-seed`.

A refresh is owed when the standing seed can no longer compile the tree.

`linux/Dockerfile` is the smallest Linux a clone bootstraps on. `linux/start.sh <seed> [suites]` takes a bare
Ubuntu 24.04 from its packages to an avra3 that builds itself to the same file.

The whole story is docs/2026_12_02_BUILD.md (§24 for the seed).
