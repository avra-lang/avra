# THE EDIT FIXTURE, sourced by the witnesses that build a program warm and cold: `fixture_written`
# writes it under `$fx`. Every cold build of it takes seconds, where the cli's takes minutes.
# THE FIXTURE every numbered edit, the rename and the modes are made in: a program `app` over a
# library `lib`, each file carrying the shape one edit guards — a literal in a body of the program,
# a literal in a library file a derive generates beside, a call added in each package to a body whose
# calls reach a cancel point (so each holds and keeps one task test more), an enum given a variant
# and a record a defaulted field, a method given a seat its caller in another file leaves out or
# fills, a seat with a default trait impls in other files leave out, a line of the program's
# manifest, a call added to a body the program reaches, a body's only call of another dropped, and
# two bodies calling each other called anew. Every cold reference is a build of seconds.
fixture_written() {
    mkdir -p "$fx/lib/src" "$fx/app/src"
    printf '[package]\nname = "@w/lib"\nversion = "0.0.1"\n' >"$fx/lib/avra.toml"
    cat >"$fx/lib/src/time.av" <<'EOF'
use @std.time.{ms, sleep}

export fn parked(n: int) -> int { n + 1 }

export fn pause(n: int) -> int {
    sleep(ms(0))
    parked(n)
}
EOF
    cat >"$fx/lib/src/count.av" <<'EOF'
use @std.meta.{Type, Directive}

export trait Count {
    static fn derive(t: Type) -> List<Directive> {
        [Directive { twin: "", name: t.name, at: t.at, source: quote { impl ${t} { static fn count() -> int { ${t.fields.length} } } } }]
    }
}
EOF
    cat >"$fx/lib/src/queries.av" <<'EOF'
use @std.meta.{derive}
use count.{Count}

@derive(Count)
export type Asked = { a: int, b: int }

export fn runs_nothing() -> string { "a file that runs no statement" }
EOF
    cat >"$fx/app/avra.toml" <<'EOF'
[package]
name = "app"
version = "0.0.1"
description = "The edit witness's program"

[dependencies]
"@w/lib" = { path = "../lib" }
EOF
    cat >"$fx/app/src/cache.av" <<'EOF'
use @w.lib.time.{pause}

type Pack = { print: string, octets: int }

fn packs_listed(dir: string) -> List<Pack> {
    let _ = pause(0)
    [Pack { print: dir, octets: 3 }, Pack { print: "b", octets: 4 }]
}

fn cache_dir() -> string { "kept" }

fn octets_of(packs: List<Pack>) -> int { packs.fold(0, (sum, p) -> sum + p.octets) }

export fn cache_log() -> string {
    println("avra cache log: no pack")
    "logged"
}

export fn cache_clean(dir: string) -> string {
    let before = packs_listed(dir)
    let after = [p for p in before if p.octets > 3]
    "packs ${before.length} → ${after.length} · bytes ${octets_of(before)} → ${octets_of(after)} · kept"
}

export fn cache_shared() -> int {
    let shared = cache_dir()
    shared.length
}
EOF
    cat >"$fx/app/src/fmt.av" <<'EOF'
enum Walk { Check, Write }

type Tally = { examined: int, differing: int, refused: int, diffs: List<string> }

export fn walked(check: bool) -> string {
    let w = if check { Walk.Check } else { Walk.Write }
    let t = Tally { examined: 1, differing: 0, refused: 0, diffs: [] }
    "${w == Walk.Check} ${t.examined}"
}
EOF
    cat >"$fx/app/src/baseline.av" <<'EOF'
export type Finding = { file: string, line: int }

export type Baseline = { sites: List<string> }

impl Baseline {
    fn news(findings: List<Finding>) -> List<Finding> {
        [f for f in findings if !self.sites.contains(f.file)]
    }
}

export fn loaded_baseline(path: string) -> Baseline { Baseline { sites: [path] } }
EOF
    cat >"$fx/app/src/check.av" <<'EOF'
use baseline.{Finding, loaded_baseline}

export fn checked(baseline: string) -> int {
    let sites = [Finding { file: "a", line: 1 }, Finding { file: "b", line: 2 }]
    let bad = loaded_baseline(baseline).news([s for s in sites])
    bad.length
}
EOF
    cat >"$fx/app/src/checking.av" <<'EOF'
export type Cx = { names: Cell<List<string>> }

impl Cx {
    fn bind(
        name: string,
        narrowable: bool = false,
        binder: int? = null,
    ) {
        self.names.set(self.names.get().concat([name]))
    }
}
EOF
    cat >"$fx/app/src/meaning.av" <<'EOF'
use checking.{Cx}

export trait Meaning {
    fn typed(cx: Cx) -> int
}
EOF
    cat >"$fx/app/src/lit.av" <<'EOF'
use checking.{Cx}
use meaning.{Meaning}

export type Lit = { n: int }

impl Meaning for Lit {
    fn typed(cx: Cx) -> int {
        cx.bind("lit")
        self.n
    }
}
EOF
    cat >"$fx/app/src/name.av" <<'EOF'
use checking.{Cx}
use meaning.{Meaning}

export type Name = { s: string }

impl Meaning for Name {
    fn typed(cx: Cx) -> int {
        cx.bind(self.s, narrowable: true)
        self.s.length
    }
}
EOF
    cat >"$fx/app/src/main.av" <<'EOF'
use @w.lib.queries.{Asked, runs_nothing}
use cache.{cache_log, cache_clean, cache_shared}
use fmt.{walked}
use check.{checked}
use checking.{Cx}
use meaning.{Meaning}
use lit.{Lit}
use name.{Name}

let cx = Cx { names: Cell.new([]) }
let parts: List<dyn Meaning> = [Lit { n: 1 }, Name { s: "x" }]
let typed = [p.typed(cx) for p in parts].fold(0, (a, b) -> a + b)
println("${cache_log()} ${cache_clean("d")} ${cache_shared()} ${walked(true)} ${checked("a")} ${typed} ${cx.names.get().length} ${Asked.count()} ${runs_nothing()}")
EOF
}
