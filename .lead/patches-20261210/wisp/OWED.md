# `wisp2 owed`: what must run for this change? A page, no code

Read 12-11 from the code and the older designs; nothing here was run or measured. Asked first: `.lead/prior.sh owed affected`, none;
`tests a change reaches` names `affected.av` and the branch `wisp/closure`, both read.

**The answer in one line:** ask for everything, and let what is kept by content say what moved. wisp then works out no graph of its own.

## What answers it today: five things, five ways of knowing

| Who | How it knows what moved | What is wrong with it |
|---|---|---|
| `wisp2 affected` (351 lines) | `git diff`, then who imports whom, from the text of `use` lines | a second reader of imports (MEANING 139 b); one changed file of a library owes every suite above it |
| `tools/affected_packages.sh` | the same again, in shell | a copy, with another rule for what is "the compiler" |
| `tools/gate_changed.sh` | both of the above; fmt on changed files; each package's `check` | asks for `make`, which is gone, and the old compiler |
| `wisp suites`, `preflight`, `keepers` | a walk for tests; a table of 40-odd `make` targets | the same |
| the lanes, by hand | a person picks specs for `leadspecs.sh` | what is really used, and it misses: 12-06, one spec picked, five others broken |

## What it would be: one table, the third beside `measure` and `prove`

A row is a check and what it hangs on. `wisp2 owed` says the list and what each row hangs on; `wisp2 owed run` runs it, cheapest first, and stops at the
first that fails, as `prove` does.

| Row | Who runs it | Hangs on | Who knows it moved |
|---|---|---|---|
| `fmt` | `avra3 fmt --check` (today `build/avra`) | the files | it reads them all, in seconds |
| `specs` | `avra3 test` on every package | each test's program | avra3: a test whose program is the same file is read back, never run |
| `measure` | its rows | the compiler | the compiler this tree makes is another file than the builder |
| `prove` | its rows | the compiler | the same |
| `worlds` | the engine's random worlds, by a number | `@std/engine`'s spec's program | avra3, as for any test |
| `landing` | `prove large`, `prove compiler` | the compiler, and the word `landing` | the same, and only when asked by that word |

So there are two kinds of knowing, and neither is wisp's: avra3's for a program, and one comparison of two files for the compiler.

**The compiler moved** is: build avra3 from the tree with the builder; the same octets as the builder is "not moved", and `measure` and `prove` owe nothing.
A comment edited in the compiler owes nothing by this, where `affected` today owes every suite.
It errs one way only: a builder older than the trunk makes every change look like a moved compiler, and too much runs, never too little.

## What it takes, and from where

| From | Taken | Left behind |
|---|---|---|
| `affected.av` | the known-red list and its three refusals (newly red, moved, gone green); the run of many at once | the import graph, the old compiler's packages, the trunk's merge-base, `budget` and `allocs` by name |
| `affected_packages.sh`, `suites`, `preflight`, `gate_changed.sh` | nothing but the laws below | all of it |
| `keepers`, its sets and legs | each row already has its one answer in the old names' table | the registry |
| `wisp/closure` (844 lines, old front end) | its law: a test that read nothing known is told, never called unmoved | the code: it walks the old store's records |
| the pre-commit hook | "no compiler, no commit" | its own working out of the compiler's age; it asks `wisp2 owed fmt` |

Laws kept from them: a run that examined nothing fails; the last line says how many tests were read back and how many ran; a known-red line only goes away.

## What must stand first

1. **`avra3 test`** (lane TEST). Until then the `specs` row cannot be this: avra2 runs a spec by its package and keeps by its own rule. I would not
   write `owed` over avra2 and then again; `affected` stays as it is till then.
2. **A test that reads a file while it runs.** `avra3 test` keeps a result by the program alone, as its message says: the file changes, the test does not
   run. 31 of 184 spec files name a verb that reads or starts something (searched by name, not traced); most write what they read, and these at least
   read what stands in the tree: std-native's emitter, std-c's library and object, std-avra's lowers, wisp2's workload, and the runtime's 45 C tests of patch 04.
   Two ways: the test says its inputs where it is declared, or avra3 notes what a test opened, as the store already does for a build's files.
   I would take the second: nobody can forget it. It is lane TEST's to say; `2026_11_29_CASE_KEYING` held the runtime, the manifest and the whole `tests/`.
3. **The known-red list's place.** Today one file, 12 packages, counted by package. Better the test's own name, one line each, so one that goes green is
   struck without counting the others.

## To decide

1. Does the known-red list stay a file of `owed`, by test? I would say yes: a mark in the test itself would let a red test be written green.
2. `owed run` as one word, against `owed --run` today. I would take the word, as `prove large`.
3. The wasm, the browser and the HTTP/2 suites (`ui-browser`, `storyboard`, `h2spec`) are nobody's row here. They are waiting projects; I would leave
   them out until UI wakes, and say so in the last line of `owed`.

Order of work: after `measure`; after `avra3 test` lands; then this, with `affected`, `suites`, `preflight`, `gate_changed.sh` and `affected_packages.sh` going in the same patch.
