#!/bin/bash
# avra-35ol.308.30.99.1: two tests of a small package on macOS, each on a library of its own and both on a shared one.
# Run at the clone's root, once build/avra3 stands. Ends 1 where the two ways say anything otherwise, or nothing was shared.
set -u
export LC_ALL=C AVRA_MACHINE_STORE_DIR="$PWD/build/conjure/store"
R=$PWD; W=$R/build/shared99; mkdir -p "$W"; bad=0
ms() { perl -MTime::HiRes=time -e 'printf "%d", time*1000'; }
mkdir -p "$W/tree"; cp -R packages runtime avra.toml "$W/tree/"
cd "$W/tree"
perl -0pi -e 's/(export fn tests_share\(\) -> bool \{) HostKind\.here\(\) == HostKind\.Elf \}/$1 true }/' packages/avra3/src/image.av
grep -q 'tests_share() -> bool { true }' packages/avra3/src/image.av || { echo "the line that says who shares was not found"; exit 1; }
LLVM_PREFIX=$(brew --prefix llvm)
LLVM_PREFIX="$LLVM_PREFIX" CC="$LLVM_PREFIX/bin/clang" AVRA_PROGRAM_MODE=release,llvm=shared AVRA_STD="$W/tree/packages" "$R/build/avra3" packages/avra3 link=whole > "$W/made" 2>&1 || { echo "the sharing compiler was not built"; tail -30 "$W/made"; exit 1; }
cp packages/avra3/build/avra3 "$W/avra3-shared"; cp "$R/build/avra3" "$W/avra3-own"
export AVRA_STD="$R/packages"
laid() {
  mkdir -p "$1/src/tests"; printf '[package]\nname = "p"\nversion = "0.0.1"\n' > "$1/avra.toml"
  cat > "$1/src/lib.av" <<'L'
use @std.meta.{Named}

extern fn p_answer(n: int) -> int

export fn answered(n: int) -> int { p_answer(n) + 1 }

export fn kept_here(_f: Named) {}

type Kept = { name: string }

@kept_here
fn always() {}

collect kept: List<Kept> = @kept_here in closure as Kept { name: it.name } by it.name

export fn told() -> string { kept.map(it.name).join(" ") }

export trait Said { fn said() -> string }

export fn twice<T: Said>(v: T) -> string { "${v.said()} ${v.said()}" }

export fn third(xs: List<int>, at: int) -> int { xs[at] }
L
  for t in "a 2 ann" "b 3 bob"; do set -- "$1" $t; cat > "$1/src/tests/$2_spec.av" <<L
use @std.cli.{argv}
use lib.{Said, answered, kept_here, third, told, twice}

extern fn p_answer(n: int) -> int { n * $3 }

@kept_here
fn $4() {}

type Own = { n: int }

impl Said for Own { fn said() -> string { "$4 \${self.n * $3}" } }

let _ = println("\${answered(10)}, \${told()}, \${twice(Own { n: 1 })}, \${third([1, 2, 3], argv().length)}")
L
  done
}
# each way in both orders, each order over a store of its own that began with the compiler's
for way in own shared; do for order in "a b" "b a"; do
  d="$W/$way-${order% *}"; mkdir -p "$d"; laid "$d/p"; cd "$d/p"
  for t in $order; do
    s=$(ms); "$W/avra3-$way" "src/tests/${t}_spec.av" > "$d/built-$t" 2>&1; e=$?
    echo "$way, order $order: $t built, status $e, $(( $(ms) - s )) ms"; [ $e = 0 ] || { tail -20 "$d/built-$t"; bad=1; }
  done
  for t in a b; do { "build/src.tests.${t}_spec"; "build/src.tests.${t}_spec" 1 2 3 4; } 2>&1 | grep -vE ' passed$| s$' > "$d/said-$t"; done
  n=$(ls build | grep -c '\.standing\.'); echo "$way, order $order: $n libraries"
  want=2; [ $way = shared ] && want=1; [ "$n" = $want ] || { echo "WRONG: $want libraries wanted"; bad=1; }
done; done
for t in a b; do echo "── $t says"; cat "$W/own-a/said-$t"; for d in own-b shared-a shared-b; do
  if cmp -s "$W/own-a/said-$t" "$W/$d/said-$t"; then echo "$d: the same"; else echo "WRONG: $d says otherwise"; diff "$W/own-a/said-$t" "$W/$d/said-$t"; bad=1; fi; done; done
grep -q "^21, always ann, ann 2 ann 2, 1$" "$W/own-a/said-a" && grep -q "^31, always bob, bob 3 bob 3, 1$" "$W/own-a/said-b" && grep -q "index 4 is out of bounds (length 3)" "$W/own-a/said-b" || { echo "WRONG: not what the tests say"; bad=1; }
# a test edited on the shared library, then an image that lost it
cd "$W/shared-a/p"; for k in 1 2 3; do printf 'let _ = println("edit %s")\n' $k >> src/tests/b_spec.av; s=$(ms); "$W/avra3-shared" src/tests/b_spec.av > "$W/e" 2>&1; echo "shared, b edited $k: status $?, $(( $(ms) - s )) ms, $(build/src.tests.b_spec 2>&1 | grep -c "edit $k") says it"; done
mkdir "$W/away"; mv build/*.standing.* "$W/away/"; echo "its library gone:"; build/src.tests.b_spec 2>&1 | head -5
exit $bad
