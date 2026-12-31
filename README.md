# Avra

A clean-room compiler for the Avra language, built slowly, one
reviewed file at a time. The language is assembled from
`LanguageFeature` components — each feature declares its syntax in a
grammar fragment and owns its semantics in every pass; the compiler
derives the rest. The spec's Part 0 principles frame every decision;
above all P6: when a trade-off feels forced, the model is wrong, not
the requirements.

## Getting started

```
./conjure
```

One command, from a clone to a working compiler (`build/avra3`): the committed seed is compiled, and it
compiles the tree. It wants one LLVM, its clang with it, and nothing else. Run again, it compiles what moved. A
program's C — its packages' and the runtime's — is compiled by the compiler itself as a program calls it.
A wasm build also wants `wasm-opt` (binaryen):
`--release` shrinks its module with it, and a page that runs tasks gets
its asyncified fallback from it.

## Today

A program parses through the feature-merged grammar, resolves,
type-checks, lowers to a scoped IR, and takes its memory plan from a
per-scope strategy pass. From there, ONE meaning runs on two
engines: the IR interpreter (`avra run`) and the LLVM backend
(`avra build`) consume the identical instruction stream, so the
native binary answers byte-for-byte what the interpreter says —
divergence has nowhere to live:

```
fn fib(n: int) -> int { if n < 2 { n } else { fib(n - 1) + fib(n - 2) } }
fib(10)
```

The language so far: `let` and `mut` with assignment, `fn` with
calls and recursion, `if c { a } else { b }` as an expression,
subjectless `when`, `while`, range `for` and `for x in xs`, blocks
that answer, ints, bools, strings with `${}` interpolation, lists,
records (`type P = { x: int }`, literals and `with`), enums with a
total `match` and pattern binds, nullability (`T?`, `null`, `??`,
`!`, `?.`, `if let`, let-else) where every other type is a
guarantee, the full error spine (`Result<T, E>`, `fail`, auto-Ok,
`?` propagation, `catch` at four granularities), generics with
monomorphization (`fn id<T>`, `type Box<T>`, `List<T>` for real),
methods and traits with static dispatch (`impl P`, `trait Show`,
`impl Show for P`, bounds `fn f<T: Show>`), `dyn Show` when
heterogeneity is worth its visible cost, ownership (every box
reclaims; strings ride struct fields, enum payloads, list
elements, and `Result<T, string>` — the self-host shape),
closures (`(x: int) -> x + n` capturing by value, fn-typed fields
making capability records first-class), maps (`Map<string, T>`,
insertion-ordered, `.get`/`.set`), typed table literals
(`table<Row> { … }`), components and record field defaults
(`type P = { y: int = 2 }` — a default is a declaration every
literal that omits the field calls), index-paired `for i, x in xs`,
the pipe (`x |> f(a)` is `f(x, a)` — application, written left to
right; a line may begin with `|>`), and modules (`use a.b.{f}`, `export`, an `avra.toml` marking the
package root, and `avra check <dir>` checking every file under it)
— every construct golden-tested from its parse tree to its
diagnostics to its native output, on both engines.

## Debugging ownership

`AVRA_RC_GUARD=1 <program>` turns the runtime's reference counting
into a tracer: a box that reaches zero is POISONED and kept, the
second release of it aborts, and the report prints that box's whole
retain/release history with each caller's address. Symbolize those
with `lldb -b -o "image lookup -a <addr>" <binary>`. It found half
the self-hosting bugs; off, it costs one branch per operation. The
log is bounded (8M events, 256 MB) and says so when it truncates —
guard small programs, not the compiler over a package.

## The compiler, in pipeline order

```
source(s)
  │  workspace     a package root's files; every stage below is a
  │                memoized query family over the red-green kernel
  │                (`@std/relation`'s engine), so a body edit re-runs only what read it
  │  lex + parse   the grammar engine, executing the merged
  │                feature grammar; holes survive bad input
  │  resolve       names -> bindings (a param or a definition)
  │  type-check    expressions -> types, fns -> signatures
  │  lower         a scoped IR: regions as brackets, born SSA —
  │                lowering IS the one semantics
  │  memory        the strategy pass: retains and releases,
  │                decided per scope by its LEVEL
  ├─ interp        the IR interpreter — `avra run`
  └─ llvm + cc     one LLVM fn per body, verifier-gated, linked
                   against our runtime — `avra build`
```

The compiler answers to its own name:

```sh
./avra run packages/std-avrac/corpus/fns.av     # the interpreter says BIG!
./avra build packages/std-avrac/corpus/fns.av   # a native binary that agrees
build/avra3 emit packages/std-avra --ir told_row  # one fn's instructions, before LLVM
./avra test packages/std-avrac                  # its cases and its corpus, both engines
./avra grammar                # the assembled language
build/avra3 docs Session.issued  # what a name is: a package's too (`@std/http`), a module's, or a refusal's (`member.absent`)
```

Every layer is inspectable (P7) — the grammar, the IR, the LLVM
module (`emit`), the diagnostics registry.

## The gates

A package's `corpus/` is its proof by example: each program is a few
lines, states what it proves, and is held to its expected output
through both the evaluator and the compiled binary, forever. A corpus
program is a test with a second engine, so its suite runs it.

## Growing the language

```sh
avra new feature <name>   # scaffolds the feature directory
```

A feature is a directory: its grammar fragment, its builders, and
one rule per pass. Wiring it into the language is three one-line
edits (the scaffolder prints them); proving it is a corpus pair.
The ROADMAP's growth ledger holds the doctrine — and the falsifiable
claim that this stays true.

## Layout

```
packages/std-avrac/src/
  core/        shared vocabulary: spans, nodes, types, the IR
  grammar/     the grammar engine (language-agnostic)
  features/    the language, one directory per feature; the contract
  compiler/    the driver: assembly, the derivation every command asks, the
               workspace's query families, and a module a subsystem — resolve,
               typing, lower, memory, backend, store, host (the map is the
               header of compiler/mod.av)
  diagnostics/ structured errors and their rendering
  testing/     what every spec asks of a program: shown, refused_with
packages/std-relation/src/engine/  the memo kernel: red-green cells, families,
               revisions — the compiler's and a running program's alike
packages/*/corpus/  a package's proof by example, both engines
packages/cli/  the avra command; each subcommand one file
runtime/       avra_runtime.c — the native half of the semantics
backend/       llvm_wrapper.c — the compiler's LLVM binding
tools/         the gate's scripts: the idiom ratchet, bench, fuzz
```

Layering is one-way: core → grammar → features → language, over
`@std/relation`. Its engine and `diagnostics/` are infrastructure —
language-agnostic, imported by everything above them.

## Toolchain

The compiler builds itself: `./conjure` makes `build/avra3` from the committed seed
(bootstrap/README.md) and the tree's own source.

The layout is convention the compiler reads: a package is a
directory with an `avra.toml`, its modules are the `.av` files and
directories under `src/`, and `use @scope.name.…` reaches a path
dependency's modules. `packages/std-cli/` is `@std/cli`, the
command-line library the compiler's own front end parses through. Build
byproducts (`*.av.ll`, a binary beside its source, `build/`) are
kept under `build/`.
