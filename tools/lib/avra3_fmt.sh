#!/bin/sh
# THE FORMATTER THE TREE IS HELD TO: `avra3 fmt`, asked one way by the commit hook and by whatever writes the tree anew. Run at
# the tree's root:
#
#   sh tools/lib/avra3_fmt.sh <file>…          the sources named, as they stand
#   sh tools/lib/avra3_fmt.sh --base <sha>     every source changed since that commit, as it stands
#   sh tools/lib/avra3_fmt.sh --staged         every staged source, by its staged text
#   sh tools/lib/avra3_fmt.sh --write <file>…  each of the sources named written as its canonical text
#
# Status 0 where each is its canonical text, 1 where one is not or does not read, 2 where no avra3 that formats was found.
# LEFT AS IT IS, neither held nor written:
#   - a case of the laws or of the refusals (`formattable`, cases.sh), which may read in no grammar;
#   - a source of a package whose expected text quotes its lines, `refuses.expected` or `warns.expected` beside a manifest above
#     it: laid anew, its words would be quoted from lines that are not there;
#   - a package that goes with the old compiler.
set -eu
lib=$(cd "$(dirname "$0")" && pwd)
. "$lib/scratch.sh"
. "$lib/cases.sh"
. "$lib/avra3.sh"
old='^packages/(avra2|cli|std-avrac|std-build|std-program)/'
top=$PWD
root=$top
mode=--check
since=HEAD
case "${1:-}" in
    --staged) files=$(git diff --cached --name-only --diff-filter=ACMR -- '*.av') ;;
    --base) since=${2:?avra3_fmt: --base wants a commit}; files=$(git diff --name-only --diff-filter=d "$since" -- '*.av') ;;
    --write) mode=--write; shift; files="$*" ;;
    *) files="$*" ;;
esac
scratch_dir scratch
files=$(printf '%s\n' $files | formattable | grep -vE "$old" || :)

# No path here holds a space, so a list of them is its words.
# above: each directory a file of $files lies in or under, once.
above() { printf '%s\n' $files | awk '{ while (sub("/[^/]*$", "") && $0 != "") if (!met[$0]++) print }'; }
# marks: each manifest and quoting text that stands above them: in the index where their staged text is held, else on disk.
marks() {
    if [ "${1:-}" = --staged ]; then git ls-files -- '*avra.toml' '*refuses.expected' '*warns.expected'
    else above | while read -r d; do for n in avra.toml refuses.expected warns.expected; do [ ! -e "$d/$n" ] || echo "$d/$n"; done; done; fi
}
marks "${1:-}" > "$scratch/marks"
held=$(printf '%s\n' $files | awk -v marks="$scratch/marks" '
    BEGIN { while ((getline p < marks) > 0) { d = p; sub("/[^/]*$", "", d); n = substr(p, length(d) + 2); if (n == "avra.toml") home[d] = 1; else quoted[d] = 1 } }
    { d = $0; left = 0; while (sub("/[^/]*$", "", d) && d != "") if ((d in home) && (d in quoted)) left = 1; if (!left) print }')
[ -n "$held" ] || { echo "avra3_fmt: no source to hold"; exit 0; }

# asked <avra3> <root> <mode> <file>…: what `fmt` says of the files, their std packages the tree's own, over the machine's
# one store.
asked() (
    by=$1; cd "$2"; shift 2
    AVRA_CWD=$PWD AVRA_STD="$PWD/packages" AVRA_MACHINE_STORE_DIR="${AVRA_MACHINE_STORE_DIR:-$HOME/.avra/shared-store}" "$by" fmt "$@"
)

# answers <binary>: whether it is an avra3 whose `fmt` tells a canonical source from one that is not. One from before the
# command, or one that does not start here, does not.
answers() {
    [ -x "$1" ] || return 1
    laid=$(asked "$1" "$top" --check "$scratch/laid.av" 2>/dev/null) || return 1
    ragged=$(asked "$1" "$top" --check "$scratch/ragged.av" 2>/dev/null) || :
    [ -z "$laid" ] && case $ragged in *ragged.av) true ;; *) false ;; esac
}

printf 'fn probe() -> int { 1 }\n' > "$scratch/laid.av"
printf 'fn  probe( )->int { 1 }\n' > "$scratch/ragged.av"

# The one AVRA3 names, else the one that stands.
avra3=${AVRA3:-$(standing_avra3)} || avra3=
if [ -z "$avra3" ] || ! answers "$avra3"; then
    echo "avra3_fmt: ${avra3:+$avra3 does not answer \`fmt --check\`: }nothing was held — build one (packages/avra3), or name one with AVRA3" >&2
    exit 2
fi

if [ "$mode" = --write ]; then asked "$avra3" "$root" --write $held; exit; fi

# sources_of <tree-ish or nothing> <dir>: each source and manifest of that tree, of the index where none is named, under <dir>.
sources_of() (
    if [ -n "$1" ]; then export GIT_INDEX_FILE="$scratch/index"; git read-tree "$1"; fi
    git ls-files -z -- '*.av' '*avra.toml' | git checkout-index -z --stdin --prefix="$2/"
)
# A staged file whose working copy differs is read among the index's own sources: a file is read with the words it imports.
if [ "${1:-}" = --staged ] && ! git diff --quiet -- $files; then root=$scratch/staged; sources_of "" "$root"; fi

said=0
differs=$(asked "$avra3" "$root" --check $held 2> "$scratch/told") || said=$?
cat "$scratch/told" >&2
[ "$said" != 0 ] || exit 0
[ "$said" = 1 ] || { echo "avra3_fmt: $avra3 did not answer" >&2; exit 2; }
if [ -n "$differs" ]; then
    echo "$differs"
    echo "avra3_fmt: not canonical — run: $avra3 fmt --write" $differs >&2
fi

# unread <root> <file>: whether avra3 does not read it there; what it told, in $scratch/one.
unread() { [ -e "$1/$2" ] && ! asked "$avra3" "$1" --check "$2" > "$scratch/out" 2> "$scratch/one" && [ ! -s "$scratch/out" ]; }
# stops: the source line the first row of $scratch/one stands on, up to the end of what the row marks.
stops() {
    awk 'NR == 1 && match($0, /:[0-9]+:[0-9]+: /) { split(substr($0, RSTART + 1), at, ":") }
         at[2] && !line && $1 == at[1] && $2 == "|" { line = $0; next }
         line && match($0, /\^+/) { print substr(line, 1, RSTART + RLENGTH - 1); exit }' "$scratch/one" | sed 's/^ *[0-9]* | *//'
}
rest=$(printf '%s\n' $held | grep -vxF -e "${differs:-/}" || :)
if [ -n "$rest" ] && ! asked "$avra3" "$root" --check $rest > /dev/null 2>&1; then
    for f in $rest; do
        unread "$root" "$f" || continue
        syntax=$(stops)
        # read again as it stood before the change: what did not read then is no edit's doing
        [ -e "$scratch/before" ] || sources_of "$since" "$scratch/before" 2>/dev/null || mkdir -p "$scratch/before"
        if unread "$scratch/before" "$f"; then
            echo "avra3_fmt: $f: avra3 does not read \`$syntax\`. NOT YOUR EDIT: it did not read as it stood at $since either. It is written in syntax avra3 has not, and is held until avra3 reads it or it goes" >&2
        else
            echo "avra3_fmt: $f: avra3 does not read \`$syntax\`. At $since it read, or was not there: mend it where it is told above" >&2
        fi
    done
fi
exit 1
