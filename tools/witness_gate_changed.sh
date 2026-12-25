#!/bin/sh
# WITNESS — `tools/gate_changed.sh`, the ONE gate of a changed tree: keepers, the changed files' text by
# `avra3 fmt`, and the affected packages' idioms by the tree's own compiler. Hermetic —
# stubs for `avra`, `avra3`, `make` and `git` — so the proof is about the WIRING.
# Run: sh tools/witness_gate_changed.sh
. "$(dirname "$0")/lib/scratch.sh"
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
gate=$repo/tools/gate_changed.sh
scratch_dir tmp
mkdir -p "$tmp/bin" "$tmp/packages/pkg/bad/src" "$tmp/packages/pkg/good/src"
: > "$tmp/packages/pkg/bad/src/bad.av"
printf 'fn a() -> int {\n    1\n}\n' > "$tmp/a.av"
printf 'BROKEN\n' > "$tmp/broken.av"
avralog="$tmp/avra.log"
makelog="$tmp/make.log"
gitlog="$tmp/git.log"
: > "$avralog"
: > "$makelog"
: > "$gitlog"

mkdir -p "$tmp/tools"
printf '#!/bin/sh\nexit 0\n' > "$tmp/tools/twins.sh"
cat > "$tmp/bin/avra3" <<'SH'
#!/bin/sh
[ "$1 $2" = "fmt --check" ] || exit 2
shift 2
for f in "$@"; do if grep -q 'BROKEN\|  probe' "$f"; then echo "$f"; exit 1; fi; done
SH
cat > "$tmp/bin/avra" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >> "$AVRA_LOG"
cmd=$1
shift
case "$cmd" in
    check)
        for a in "$@"; do
            case "$a" in */bad) echo "idioms: refused $a"; exit 1 ;; esac
        done
        echo "check: ok"
        ;;
esac
exit 0
SH
cat > "$tmp/bin/make" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >> "$MAKE_LOG"
exit 0
SH
cat > "$tmp/bin/git" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >> "$GIT_LOG"
exit 99
SH
chmod +x "$tmp/bin/avra" "$tmp/bin/avra3" "$tmp/bin/make" "$tmp/bin/git"

run() {
    ( cd "$tmp" && PATH="$tmp/bin:$PATH" AVRA="$tmp/bin/avra" AVRA3="$tmp/bin/avra3" \
        AVRA_LOG="$avralog" MAKE_LOG="$makelog" GIT_LOG="$gitlog" sh "$gate" "$@" )
}

fail=0
say() { echo "witness_gate_changed: $1"; fail=1; }

# (a) a changed .av that is not as avra3 prints it: the gate fails before the keepers' long runs.
: > "$makelog"
run --files broken.av >/dev/null 2>&1 && say "(a) a refused changed .av answered success"
[ -s "$makelog" ] && say "(a) the keepers ran past a refused .av"

# (a2) a case of the laws is broken on purpose: it is not formatted, and a broken .av beside it still refuses.
mkdir -p "$tmp/tools/laws" "$tmp/tools/program-refusals"
cp "$tmp/broken.av" "$tmp/tools/laws/case.av"
cp "$tmp/broken.av" "$tmp/tools/program-refusals/case.av"
run --files tools/laws/case.av tools/program-refusals/case.av a.av --packages >/dev/null 2>&1 || say "(a2) a case of the laws was formatted"
run --files tools/laws/case.av broken.av --packages >/dev/null 2>&1 && say "(a2) a refused .av beside a case answered success"

# (b) an affected package whose idioms refuse: the gate fails.
run --files a.av --packages pkg/bad >/dev/null 2>&1 && say "(b) a refused package answered success"

# (c) a clean change: the gate passes and the keepers ran.
: > "$makelog"
run --files a.av --packages pkg/good >/dev/null 2>&1 || say "(c) a clean change answered failure"
[ -s "$makelog" ] || say "(c) the keepers never ran"

# (d) --no-keepers: the caller already ran them, so `make` is not called.
: > "$makelog"
run --files a.av --packages pkg/good --no-keepers >/dev/null 2>&1 || say "(d) a clean change answered failure"
[ -s "$makelog" ] && say "(d) --no-keepers still ran the keepers"

# (e) no git: the --files/--packages door names its inputs, never a ref.
[ -s "$gitlog" ] && say "(e) the gate called git"

# (f) nothing changed: no compiler, no keepers, success.
: > "$avralog"
run --files --packages >/dev/null 2>&1 || say "(f) an empty change answered failure"
[ -s "$avralog" ] && say "(f) the compiler ran with nothing changed"

# (g) a lane's own tree whose commits run no pre-commit hook: refused, naming how to install it.
out=$(run 2>&1) && say "(g) a lane's tree with no hook answered success"
printf '%s' "$out" | grep -q "core.hooksPath tools/hooks" || say "(g) the refusal does not say how to install the hook: $out"

# (h) one formatter: the tree's own compiler is asked for idioms alone.
: > "$avralog"
run --files a.av --packages pkg/good --no-keepers >/dev/null 2>&1 || say "(h) a clean change answered failure"
grep -q '^check' "$avralog" || say "(h) the idioms were not asked"
grep -q '^fmt' "$avralog" && say "(h) the old formatter was asked"

[ "$fail" -eq 0 ] && echo "witness_gate_changed: 9 proved — keepers, fmt and idioms, the laws' cases left out, one formatter, inputs named, no git, nothing changed, the hook installed"
exit "$fail"
