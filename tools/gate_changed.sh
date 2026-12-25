#!/bin/sh
# THE GATE'S CHECKS, in ONE definition, so a lane (`--files … --packages …`) and a PR's own gate can never
# be two instruments.
#
#   sh tools/gate_changed.sh [--no-keepers]                  what this tree changed since its trunk
#   sh tools/gate_changed.sh --refs <base> <head> [--no-keepers]
#   sh tools/gate_changed.sh --files <f…> --packages <p…> [--no-keepers]
#
# A TREE IS DIFFED AGAINST ITS OWN TRUNK: with no refs or files named, the base is the tree's merge-base
# with program where that merge-base holds a commit main lacks (a lane branched off program), else its
# merge-base with main, and the working tree is what is examined, uncommitted and untracked `.av`
# included. Every run says how many `.av` it examined against what. A run that examines no `.av` on a
# tree that changed some since its trunk FAILS: a base that answers nothing is not a clean tree.
#
# With the tree's OWN compiler (${AVRA:-build/avra}), it runs, cheapest first, so a
# bounded run answers the quick checks before the long ones:
#   - `avra3 fmt --check` on the changed `.av`, by the rule the pre-commit hook asks (tools/lib/avra3_fmt.sh)
#   - `check <pkg> --baseline tools/idioms.baseline` on each affected package
#   - the keepers (`make keepers`, the keeper registry — the wasm target's
#     proof among them)
#   - the suites the change owes (`wisp2 affected <base>`), each on runners by the tree's own avra3
#     (`wisp2 remote test`). What the compiler costs and whether it settles is the landing's to judge.
# `--no-keepers` is for a caller that already ran them (the gate's own
# keepers jobs).
set -eu
. "$(dirname "$0")/lib/cases.sh"
avra=${AVRA:-build/avra}
files=""
packages=""
base=""
head=""
keepers=1
# a run that names a base, its files or its packages — even none — asks of those alone
named=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --refs)
            named=1
            [ "$#" -ge 3 ] || { echo "gate_changed: --refs needs <base> <head>" >&2; exit 2; }
            base=$2
            head=$3
            shift 3
            ;;
        --files)
            named=1
            shift
            while [ "$#" -gt 0 ] && [ "${1#--}" = "$1" ]; do files="$files $1"; shift; done
            ;;
        --packages)
            named=1
            shift
            while [ "$#" -gt 0 ] && [ "${1#--}" = "$1" ]; do packages="$packages $1"; shift; done
            ;;
        --no-keepers) keepers=0; shift ;;
        *) echo "gate_changed: unknown argument $1" >&2; exit 2 ;;
    esac
done
[ -x "$avra" ] || { echo "gate_changed: no compiler at $avra" >&2; exit 2; }
sh tools/twins.sh || { echo "gate_changed: a file that stands in two packages differs between them" >&2; exit 1; }
# the tree's trunk and its merge-base with it, as `<trunk> <sha>`: program's where that merge-base holds a
# commit main lacks, else main's; nothing where neither trunk is known here
trunk() {
    if git rev-parse -q --verify origin/program > /dev/null; then
        on=$(git merge-base HEAD origin/program 2> /dev/null) || on=
        if [ -n "$on" ] && ! { git rev-parse -q --verify origin/main > /dev/null && git merge-base --is-ancestor "$on" origin/main; }; then
            echo "program $on"
            return 0
        fi
    fi
    git rev-parse -q --verify origin/main > /dev/null && on=$(git merge-base HEAD origin/main 2> /dev/null) && [ -n "$on" ] && echo "main $on"
}
# the `.av` the working tree changed since `$1`, uncommitted and untracked ones too, one a line
worked() {
    { git diff --name-only --diff-filter=d "$1" -- '*.av'; git ls-files --others --exclude-standard -- '*.av'; } | sort -u | formattable
}
# A LANE'S TREE COMMITS THROUGH THE HOOK: run over the tree's own trunk, this is a lane's own worktree,
# and a worktree whose commits skip `tools/hooks/pre-commit` let unchecked `.av` in — refused, saying
# how to install it (`tools/work new` and `bind` do)
if [ "$named" = 0 ] && [ "$(git config --get core.hooksPath 2> /dev/null)" != tools/hooks ]; then
    echo "gate_changed: this worktree's commits run no pre-commit hook (core.hooksPath is not tools/hooks) — refused; \`git config core.hooksPath tools/hooks\` installs it" >&2
    exit 1
fi
if [ "$named" = 0 ]; then
    read -r line on <<EOF
$(trunk)
EOF
    [ -n "${on:-}" ] || { echo "gate_changed: this tree's trunk is not known here (no origin/program or origin/main) — name --refs <base> <head>" >&2; exit 2; }
    files=$(worked "$on")
    packages=$({ sh tools/affected_packages.sh "$on" HEAD "$PWD" 2>/dev/null; printf '%s\n' $files | sed -n 's|^packages/\([^/]*\)/.*|\1|p'; } | sort -u)
    against="$line $(printf '%.8s' "$on")"
elif [ -n "$base" ]; then
    files=$(git diff --name-only --diff-filter=d "$base" "$head" -- '*.av')
    packages=$(sh tools/affected_packages.sh "$base" "$head" "$PWD" 2>/dev/null)
    against="$(printf '%.8s' "$(git rev-parse -q --verify "$base" || echo "$base")")..$(printf '%.8s' "$(git rev-parse -q --verify "$head" || echo "$head")")"
else
    against="the files named"
fi
files=$(printf '%s\n' $files | formattable)
echo "gate_changed: $(printf '%s\n' $files | grep -c .) .av changed vs $against, $(printf '%s\n' $packages | grep -c .) package(s):" $packages
if [ -z "$files" ]; then
    read -r tline ton <<EOF
$(trunk)
EOF
    if [ -n "${ton:-}" ] && [ -n "$(worked "$ton")" ]; then
        echo "gate_changed: examined no .av, yet $(worked "$ton" | wc -l | tr -d ' ') .av changed since this tree's trunk ($tline $(printf '%.8s' "$ton")) — refused; run it with no refs, or name that base" >&2
        exit 1
    fi
fi
if [ -z "$files" ] && [ -z "$packages" ]; then
    echo "gate_changed: nothing changed — no .av, no affected package"
    exit 0
fi
[ -z "$files" ] || sh "$(dirname "$0")/lib/avra3_fmt.sh" $files || { echo "gate_changed: a changed .av is not as avra3 fmt prints it" >&2; exit 1; }
for p in $packages; do
    [ -d "packages/$p/src" ] || continue
    "$avra" check "packages/$p" --baseline tools/idioms.baseline \
        || { echo "gate_changed: idioms refused packages/$p" >&2; exit 1; }
done
if [ "$keepers" = 1 ]; then
    make -s -o avra keepers || { echo "gate_changed: a keeper refused" >&2; exit 1; }
fi
# THE SUITES THE CHANGE OWES, each run: its packages and every package reaching them, or every suite where it reached the
# new compiler. A run naming only files has no base to derive them from, and says so.
since=${on:-$base}
if [ -n "$since" ]; then
    suites=$(./wisp2 affected "$since") || { echo "gate_changed: the suites the change owes could not be derived" >&2; exit 1; }
    task=$(git log -1 --format=%s | grep -oE 'avra-[a-z0-9][a-z0-9.]*[a-z0-9]' | head -1)
    [ -n "$task" ] || { echo "gate_changed: the last commit names no task, and a run names the one it serves" >&2; exit 1; }
    for p in $(printf '%s\n' "$suites" | sed -n 's|^    \([a-z0-9_-]*\)$|\1|p'); do
        ./wisp2 remote test "$task" "$p" --runners 4 || { echo "gate_changed: the suite of $p refused" >&2; exit 1; }
    done
    owed=", and the suites the change owes"
else
    echo "gate_changed: no base names the change, so no suite was derived — wisp2 affected not run"
    owed=" (no suite derived)"
fi
echo "gate_changed: clean — changed .av and affected idioms$owed hold"
