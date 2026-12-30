#!/bin/sh
# EVERY CASE OF THE LAWS, JUDGED BY ONE COMPILER: each case of tools/program-refusals, tools/laws/witnesses and tools/laws/open is
# copied out, checked, built, and run where it owes a print. One row a case goes to <out>/rows.tsv, what it said to
# <out>/said/<case>. A case with a file `target` is built for a page, and prints what node prints of its module.
# `sh tools/laws/count.sh <out>/rows.tsv` counts them, and `sh tools/laws/table.sh <out>/rows.tsv` makes the ledger's tables of them.
#   sh tools/laws/sweep.sh <out> [pattern]      AVRA3 names the compiler, JOBS how many cases at once (3),
#                                             LIMIT how many seconds a check or a build may take (60),
#                                             SHARE=<i>/<n> takes every n-th case from the i-th on, so n sweeps judge each once
# It ends well only where each case it took has its row.
# WHAT A CASE OWES is its own file's word, the old compiler's, unless tools/laws/ruled.tsv rules it: case, owes (prints, warns,
# traps, refuses, build, which a build refuses and no check can, or dropped, which is not judged), what (the print, `|` for a
# line's end, what a trap says, or the law a warning or a refusal wears), why, and where, for a refusal told at another place
# than the old compiler's: <file>:<line>, the case's own where none is written.
# A row's columns, a tab between:
#   1 case   2 owes: refuses, build, warns, traps, prints, or lacks (the case's own files are not whole)   3 the law owed
#   4 where, <file>:<line>
#   5 check's status   6 the laws check said   7 build's status   8 the laws build said
#   9 the print: same, other, died:<status>, or -   10 whether a law was said at the place owed: here or -
#   11 the first thing said against it   12 what the refusal of a mistake says: own, the law it owes;
#   astray, that law at another line; other, something else; - where none is said or none owed
# A refusal says a law where tools/laws/said.tsv lets its kind, or its words where it has no kind, stand for that law.
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
AVRA3=${AVRA3:-avra3}

# the column `$2` of the ruling on the case `$1`, nothing where none stands
ruled() { awk -F'\t' -v c="$1" -v n="$2" '$1 == c { print $n }' "$root/tools/laws/ruled.tsv"; }
twice=$(cut -f1 "$root/tools/laws/ruled.tsv" | sort | uniq -d | tr "\n" " ")
[ -z "$twice" ] || { echo "sweep: ruled twice in tools/laws/ruled.tsv, strike the ruling that no longer stands: $twice" >&2; exit 2; }

# how the refusals told in the files `$3` and `$4` say the law `$1`, owed at the place `$2` where that is not `-`
owned() {
    awk -F'\t' -v law="$1" -v place="${2#src/}" '
        FILENAME == ARGV[1] { if ($1 == law) says[$2] = 1; next }
        !match($0, /:[0-9]+:[0-9]+: /) { next }
        {
            at = substr($0, 1, RSTART + RLENGTH - 3); sub(/:[0-9]+$/, "", at); told = substr($0, RSTART + RLENGTH); kind = ""
            if (match(told, /^error\[[a-zA-Z_0-9.@\/:-]+\]: /)) kind = substr(told, 7, RLENGTH - 9)
            if (told ~ /^warning/) next
            here = place == "-" || substr(at, length(at) - length(place) + 1) == place
            for (w in says) if (kind == w || kind == "" && index(told, w)) { if (here) { own = 1; exit } astray = 1 }
        }
        END { print own ? "own" : astray ? "astray" : "other" }' "$root/tools/laws/said.tsv" "$3" "$4"
}

said_laws() { grep -oE '(error|warning)\[[a-zA-Z_0-9.@/:-]+\]' "$1" | sed 's/.*\[//; s/\]//' | sort -u | paste -sd, - ; }

# A witness was written on one machine: its standard packages are this tree's, and `@x/c` is the provider the annotation
# cases share.
placed() {
    find "$1" -name avra.toml | while read -r m; do
        sed -e "s#\"/[^\"]*/avra/packages/std-c\"#\"$root/tools/program-refusals/w_annotation_unplaceable/provider\"#" \
            -e "s#\"/[^\"]*/avra/packages/#\"$root/packages/#" "$m" > "$m.placed" && mv "$m.placed" "$m"
    done
}

# the first path dependency the case `$2` at `$1` names that does not stand, but for a law of the dependency's own row
lacking() {
    case $2 in *bad_path*|*w_use_not*|*not_a_dependency*|*unscoped_dependency*) return ;; esac
    sed -n 's/.*path = "\([^"]*\)".*/\1/p' "$1/avra.toml" | while read -r p; do
        case $p in src/*|*.av) continue ;; /*) d=$p ;; *) d=$1/$p ;; esac
        [ -d "$d" ] || { echo "$p"; break; }
    done
}

# the case `$1` into <out>: `wit:<law>` is a law's witness, `open:<task>.<word>` an open task's program, any other a
# case of tools/program-refusals
judge() {
    name=$1; out=$2
    case $name in wit:*) from=$root/tools/laws/witnesses/${name#wit:} ;; open:*) from=$root/tools/laws/open/${name#open:} ;; *) from=$root/tools/program-refusals/$name ;; esac
    at=$(mktemp -d "$work/XXXXXX"); app=$at/app; cp -R "$from" "$app"; said=$out/said/$name; placed "$app"
    ruling=$(ruled "$name" 2)
    lacks=$(lacking "$app" "$name")
    if [ -n "$lacks" ]; then printf '%s\tlacks\t%s\t-\t-\t\t-\t\t-\t-\t%s\n' "$name" "${name#*:}" "the case names a package that does not stand with it: $lacks" >> "$out/rows.tsv"; return; fi
    timeout "${LIMIT:-60}" "$AVRA3" check "$app" > "$at/check" 2>&1 < /dev/null; checked=$?
    page=; [ -f "$from/target" ] && page=--target=wasm
    timeout "${LIMIT:-60}" "$AVRA3" build "$app" $page > "$at/image" 2> "$at/build" < /dev/null; built=$?
    law=-; place=-; print=-; here=-
    if [ -f "$from/refuses.expected" ]; then
        first=$(grep -m1 -E '^(error|warning)\[' "$from/refuses.expected")
        case $first in warning*) owes=warns ;; *) owes=refuses ;; esac
        grep -q '^trap names' "$from/refuses.expected" && owes=traps
        law=$(printf '%s\n' "$first" | sed -n 's/^[a-z]*\[\([^]]*\)\].*/\1/p')
        place=$(sed -n 's/.*\[<case>\/\(.*:[0-9]*\):[0-9]*\].*/\1/p' "$from/refuses.expected" | head -1)
        [ -n "$place" ] && cat "$at/check" "$at/build" | grep -qF "${place#src/}:" && here=here
    else
        owes=prints
    fi
    owes=${ruling:-$owes}; [ "$ruling" = refuses ] && { law=$(ruled "$name" 3); where=$(ruled "$name" 5); place=${where:-$place}; }
    case $owes in prints|traps)
        if [ "$built" = 0 ]; then
            (cd "$app" && timeout 30 ${page:+node --no-warnings --experimental-wasm-jspi "$root/tools/wasm-node.mjs"} "$(head -1 "$at/image")" > "$at/ran" 2>&1 < /dev/null); ran=$?
            sed "s#$app#<case>#g" "$at/ran" > "$at/printed"
            if [ "$owes" = traps ]; then
                words=$(sed -n 's/^trap names \(.*\)/\1:/p' "$from/refuses.expected"); [ -n "$ruling" ] && words=$(ruled "$name" 3)
                grep -qF "$words" "$at/ran" && print=same || print=other
            elif [ "$ran" != 0 ]; then print=died:$ran
            elif [ -n "$ruling" ]; then [ "$(tr '\n' '|' < "$at/printed")" = "$(ruled "$name" 3)" ] && print=same || print=other
            elif cmp -s "$at/printed" "$from/prints.expected"; then print=same
            else print=other; fi
        fi ;;
    esac
    words=$(cat "$at/check" "$at/build" | grep -E -m1 'error\[|error:|LLVM|defect|trap|out of bounds|[Ss]egmentation|asked itself|function signature|same type|panic' | sed "s#$at/##g" | tr '\t' ' ' | cut -c1-260)
    [ -z "$words" ] && [ "$built" != 0 ] && words=$(grep -v '^$' "$at/build" | head -1 | sed "s#$at/##g" | tr '\t' ' ' | cut -c1-260)
    case $print in died:*|other) words=$(head -3 "$at/printed" | tr '\t\n' '  ' | cut -c1-260) ;; esac
    own=-; [ "$owes" = refuses ] && [ "$checked$built" != 00 ] && own=$(owned "$law" "$place" "$at/check" "$at/build")
    failed=-; grep -qF 'the compiler failed here' "$at/check" "$at/build" && failed=failed
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$owes" "${law:--}" "${place:--}" "$checked" \
        "$(said_laws "$at/check")" "$built" "$(said_laws "$at/build")" "$print" "$here" "$words" "$own" "$failed" >> "$out/rows.tsv"
    { echo "# check $checked"; cat "$at/check"; echo "# build $built"; cat "$at/build"; echo "# print $print"; cat "$at/ran" 2>/dev/null; } |
        sed "s#$at/##g" | head -c 3000 > "$said"
}

if [ "$1" = --one ]; then work=$4; judge "$2" "$3"; exit 0; fi

out=$1; pattern=${2:-.}; mkdir -p "$out/said"; out=$(cd "$out" && pwd); : > "$out/rows.tsv"
# A judged case stands until the sweep ends: a folder let go at once gives its file numbers to the next, and a store that
# knows a file by its number then answers the next with this one's verdict (avra-35ol.57.8).
work=$(mktemp -d); trap 'find "$work" -depth -delete' EXIT
. "$root/tools/lib/cases.sh"
{ cases_in "$root/tools/program-refusals"; ls "$root/tools/laws/witnesses" | sed 's/^/wit:/'; ls "$root/tools/laws/open" | sed 's/^/open:/'; } | grep -E -e "$pattern" |
    awk -F'\t' -v share="${SHARE:-1/1}" 'BEGIN { split(share, s, "/") } NR == FNR { if ($2 == "dropped") dropped[$1]; next } !($0 in dropped) && n++ % s[2] == s[1] - 1' "$root/tools/laws/ruled.tsv" - > "$work/cases"
xargs -P "${JOBS:-3}" -I{} sh "$0" --one {} "$out" "$work" < "$work/cases"
sort -o "$out/rows.tsv" "$out/rows.tsv"
echo "swept $(wc -l < "$out/rows.tsv") cases by $(readlink -f "$(command -v "$AVRA3")"), $(date -r "$(readlink -f "$(command -v "$AVRA3")")" '+%F %H:%M' 2>/dev/null)"
[ "$(cut -f1 "$out/rows.tsv" | sort -u | wc -l)" -eq "$(wc -l < "$work/cases")" ] || { echo "sweep: $(wc -l < "$work/cases") cases were taken, and not each has its row" >&2; exit 1; }
