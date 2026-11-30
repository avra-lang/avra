# The static grammar: the language's assembly settled when the compiler is compiled

## Where it stands

The settlement is undone: Avra's assembly is a `once fn` (`avra_assembly`) again, made once a
process, while `Assembly` and `language_of(features, assembly)` stay. Settling it walks every body
the assembly reaches, and the walk records each body's steps among the settlement's own reads:
20,069 questions on a cold check of the cli, past the reads cap of 3,000. The const comes back once
a settlement's reads scale with the files it reaches rather than its bodies. What follows is the
settled design, as it stood.

Every compiler process assembled Avra's grammar the first time it lexed a
file. It composed and merged the features' fragments, bound them to the node
model, readied them (numbered, indexed, first sets), ran the grammar's
self-checks, and printed the result to check it against the generated parser.

That cost ~40 ms of CPU per process, the same answer every time. A gate spawns
~2,400 compilers for the refusal and needs witnesses alone, so it paid ~100
cpu-s per gate to rebuild one constant.

## The split

The assembled `Language` holds behaviour: each `BuilderRow` carries a fn, and
the features carry theirs. A const can't hold a fn (`const.form`), so the
assembly splits along that seam:

- **`Assembly`**, the data. It holds the payload rows, the readied grammar
  (`Ready`, which carries the bound grammar inside it), the wordings, the
  keywords, the token roles, the diagnostic codes, the computed builds, every
  defect found, and the readied grammar's print. All of it is a value form,
  so Avra's own is a settled const:
  `const AVRA_ASSEMBLY: Assembly = settled_assembly(language_features())`.
  Under the settled-aggregate law it is laid out as the binary's own immortal
  data, and a process reads it by address.
- **`language_of(features, assembly)`**, the behaviour. It builds the builder
  map from the features and the assembly's rows and computed builds. This is
  cheap and runs at run time, once per process (`avra_assembled`, a
  `once fn`).

`assemble(features)` is still `language_of(features, assembly_of(features))`,
so a test that assembles a partial feature list gets the same answer as
before, worked out at run time.

## The self-checks move to compile time

`assembly_of` runs every check assembly runs: ready's defects, the node
binding's, templates, builders, computed builds, codes, wordings, soft words.
For Avra's own language they now run when the const settles.
`settled_assembly` refuses a defect there: the const traps with
`assembly_defective`'s words, so the compile that made the defect refuses
(`error[const.trap]`, witnessed with a forced defect). A process that runs
the compiler never asks.

The generated parser's staleness check reads `AVRA_ASSEMBLY.print`, which was
worked out when the const settled. The process no longer prints the grammar
to compare it.

## What it costs

- The const settles under std-avrac's `[lifted]` budget, raised to 256 MiB
  and 100M steps. The defaults were 10 MiB and 600k steps, and 64 MiB is
  too little.
- Settling adds to each compile of the compiler. That compile is kept by the
  store like any other, so it is paid once per compiler source.
- The binary grows ~9.5 MB of laid-out data and ~195k relative relocations.
  A bare `avra --version` measures 9.0 ms against 9.9 ms, so loading them costs
  nothing measurable.
- `make try` and `make avra` build it with no bridge: the building compiler's
  evaluator settles the new source's assembly, so the const is always the
  source's own.

## Measured

Each compiler ran against its own tree with laid answers, its print settled
past the stamp window. A one-line refusal case
(tools/program-refusals/alias_bare_generic) took 0.044 s before and ~0.035 s
after. A lone-file `check` took ~0.088 s before and ~0.055–0.076 s after. The
words were byte-identical. The assembly no longer appears in a per-process
profile.
