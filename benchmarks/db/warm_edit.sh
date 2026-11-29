#!/bin/sh
# THE ONE-EDIT CHECK, MEASURED. Run from a tree's root, over its own
# build/avra (or AVRA_BIN):
#   sh benchmarks/db/warm_edit.sh [rounds] [<package> <label> <file> <literal>]
# With no scenario named: packages/cli, edited in the cli, in std-avrac's
# diagnostics, and in the formatter's receipt. For the package: every store
# removed, one cold `check`, two no-op checks, then per scenario `rounds` warm
# checks, each after ONE string literal in ONE body moved to text no earlier
# round wrote (a repeated text is a store hit and measures nothing).
# The file is restored after its scenario. Each timed line: label, wall ms,
# exit status, the compiler's own `--time` line.
set -u
# a store is copied, counted or emptied here between builds, so each build saves its own before it answers
export AVRA_STORE_KEPT_HERE=1
A=${AVRA_BIN:-build/avra}
R=${1:-3}
here=$(cd "$(dirname "$0")" && pwd)
export AVRA_MEM_CEILING_MB=${AVRA_MEM_CEILING_MB:-5000}
out=${TMPDIR:-/tmp}/dbm_warm.$$
now() { date +%s%N; }
checked() {
    s=$(now)
    "$A" check --time "$pkg" > "$out" 2>&1
    st=$?
    e=$(now)
    echo "$1	wall_ms=$(((e - s) / 1000000))	status=$st	$(grep '^time:' "$out" | tail -n 1)"
}
# edited <file> <literal> <word>: the original with its first `<literal>` followed by ` <word><now>`,
# the literal read as plain text (through the environment, so no escape in it is read).
edited() {
    LIT=$2 ADD=" $3$(now)" awk '!done && (i = index($0, ENVIRON["LIT"])) {
        n = length(ENVIRON["LIT"])
        $0 = substr($0, 1, i - 1 + n) ENVIRON["ADD"] substr($0, i + n)
        done = 1
    } { print }' "$out.orig" > "$1"
}
scenario() {
    label=$1
    f=$2
    lit=$3
    grep -qF "$lit" "$f" 2>/dev/null || { echo "$label	absent: $f lacks \`$lit\`"; return; }
    cp "$f" "$out.orig"
    i=1
    while [ "$i" -le "$R" ]; do
        edited "$f" "$lit" "$label$i"
        checked "$label.edit$i"
        i=$((i + 1))
    done
    cp "$out.orig" "$f"
    rm -f "$out.orig"
    checked "$label.restored"
}
opened() {
    pkg=$1
    echo "tree	$(pwd)	package=$pkg	files=$(find packages -name '*.av' | wc -l | tr -d ' ')	binary=$A"
    find . -name .avra-cache -type d -prune -exec rm -rf {} +
    checked cold
    checked noop1
    checked noop2
}

if [ "$#" -ge 5 ]; then
    opened "$2"
    scenario "$3" "$4" "$5"
else
    opened packages/cli
    scenario cli packages/cli/src/commands/shared.av '· memo'
    scenario avrac packages/std-avrac/src/diagnostics/render.av '<source>'
    scenario receipt packages/std-avrac/src/compiler/format/receipt.av 'a token moved at position'
fi
rm -f "$out"
