#!/bin/sh
# AN ITEM PARSED ALONE IS THE FILE PARSED WHOLE: every file of every package under packages/, read
# off its items' tapes under its file's words, is held statement for statement and refusal for
# refusal to one parse of its whole text under the same words (`avra tapes <package> --parsed`). A
# package with a file that differs names it and fails the keeper; each package's count and times are
# said.
#   sh tools/item_parse.sh [compiler] [package…]   (default build/avra; with no package, every one)
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
avra=build/avra
case "${1:-}" in packages/*|"") ;; *) avra=$1; shift ;; esac
[ -x "$avra" ] || { echo "item-parse: no compiler at $avra" >&2; exit 1; }
[ $# -gt 0 ] || set -- $(ls -d packages/*/ | sed 's#/$##')
failed=""
for p in "$@"; do
    [ -f "$p/avra.toml" ] || continue
    out=$("$avra" tapes "$p" --parsed 2>&1)
    status=$?
    said=$(printf '%s\n' "$out" | grep -E '^(parsed|differs): ')
    printf '%s: %s\n' "$p" "${said:-said nothing}"
    if [ "$status" -ne 0 ] || ! printf '%s\n' "$said" | grep -q '^parsed: .* 0 differing'; then
        [ -n "$said" ] || printf '%s\n' "$out" | tail -20
        failed="$failed $p"
    fi
done
if [ -n "$failed" ]; then
    echo "item-parse: items read alone differ from the whole parse in:$failed"
    exit 1
fi
echo "item-parse: every item read alone is its file parsed whole"
