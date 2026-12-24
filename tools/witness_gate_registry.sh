#!/bin/sh
# THE GATE'S REGISTRIES AND THE GATE AGREE: every slice in tools/gate/slices is listed, every keeper in
# `wisp keepers --sets` is run by a slice or named with why in tools/gate/keepers.skipped, every
# package's `[gate]` door or program marker names a slice, every `# gate-row:` and `# tool-witness: run
# by the gate's ...` names a slice, and a witness the gate runs by a row is never also run by the
# tool-witnesses keeper. A registry member the gate does not run is refused here, by name.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root" || exit 1
tmp=$(mktemp -d "${TMPDIR:-/tmp}/gate-registry.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' 0 1 2 3 15
: >"$tmp/failures"
fail() {
    echo "gate-registry: $*" >>"$tmp/failures"
}
wisp=${WISP:-./wisp}

registry=$tmp/registry
grep -v '^[[:space:]]*#' tools/gate/slices | grep -v '^[[:space:]]*$' >"$registry"
[ -s "$registry" ] || fail "tools/gate/slices holds no slice"
awk -F'|' 'NF != 5 { print $0 }' "$registry" | while IFS= read -r line; do fail "tools/gate/slices row does not hold five fields: $line"; done
while IFS='|' read -r name parts what keepers plant; do
    case "$name" in '' | *[!a-z0-9-]*) fail "slice name '$name' is not lower words with hyphens" ;; esac
    case "$parts" in
        '') ;;
        *[!0-9]*) fail "slice $name has a non-numeric part count '$parts'" ;;
        0) fail "slice $name has zero parts" ;;
    esac
done <"$registry"
cut -d'|' -f1 "$registry" | LC_ALL=C sort | uniq -d | while IFS= read -r name; do fail "tools/gate/slices names $name twice"; done
awk -F'|' '{ if ($2 == "") print $1; else for (n = 1; n <= $2; n++) print $1 "-" n }' "$registry" >"$tmp/expected"
cut -d'|' -f1 "$registry" >"$tmp/families"
LC_ALL=C sort -o "$tmp/expected" "$tmp/expected"
uniq -d "$tmp/expected" | while IFS= read -r name; do fail "tools/gate/slices expands to slice $name twice"; done

if sh tools/gate.sh list >"$tmp/list" 2>"$tmp/list.err"; then
    awk '{ print $1 }' "$tmp/list" | LC_ALL=C sort -u >"$tmp/listed"
    LC_ALL=C comm -23 "$tmp/expected" "$tmp/listed" | while IFS= read -r name; do
        case "$name" in cost-*) ;; *) fail "slice $name is in tools/gate/slices but not in gate.sh list" ;; esac
    done
    LC_ALL=C comm -13 "$tmp/expected" "$tmp/listed" | while IFS= read -r name; do
        fail "slice $name is listed by gate.sh list but not in tools/gate/slices"
    done
else
    fail "sh tools/gate.sh list failed: $(head -n 3 "$tmp/list.err" | tr '\n' ' ')"
fi

# ── the keeper registry ──
sets=$tmp/sets
if "$wisp" keepers --sets >"$sets" 2>"$tmp/sets.err"; then
    awk '$2 == "=" { print $1 }' "$sets" | LC_ALL=C sort -u >"$tmp/set.vars"
    awk '$2 == "=" && $1 == "KEEPERS" { for (i = 3; i <= NF; i++) print $i }' "$sets" | LC_ALL=C sort -u >"$tmp/keepers"
    [ -s "$tmp/keepers" ] || fail "wisp keepers --sets named no keeper"
    awk -F'|' '{ n = split($4, tokens, " "); for (i = 1; i <= n; i++) if (tokens[i] != "") print tokens[i] }' "$registry" >"$tmp/tokens"
    sed -n 's/^@//p' "$tmp/tokens" | LC_ALL=C sort -u >"$tmp/used.vars"
    grep -v '^@' "$tmp/tokens" | LC_ALL=C sort -u >"$tmp/used.keepers"
    LC_ALL=C comm -23 "$tmp/used.vars" "$tmp/set.vars" | while IFS= read -r var; do
        fail "tools/gate/slices names @$var, which wisp keepers --sets does not name"
    done
    LC_ALL=C comm -23 "$tmp/used.keepers" "$tmp/keepers" | while IFS= read -r keeper; do
        fail "tools/gate/slices names keeper $keeper, which wisp keepers --sets does not name"
    done
    awk 'NR == FNR { used[$1] = 1; next } $2 == "=" { name = $1; sub(/^@/, "", name); if (name in used) for (i = 3; i <= NF; i++) print $i }' "$tmp/used.vars" "$sets" |
        LC_ALL=C sort -u >"$tmp/covered.sets"
    grep -v '^[[:space:]]*#' tools/gate/keepers.skipped | grep -v '^[[:space:]]*$' >"$tmp/skipped.rows"
    awk 'NF < 2 { print $1 }' "$tmp/skipped.rows" | while IFS= read -r keeper; do
        fail "tools/gate/keepers.skipped names $keeper with no reason"
    done
    awk '{ print $1 }' "$tmp/skipped.rows" | LC_ALL=C sort -u >"$tmp/skipped"
    LC_ALL=C comm -23 "$tmp/covered.sets" "$tmp/used.keepers" | LC_ALL=C comm -23 - "$tmp/skipped" >"$tmp/covered.sets.left"
    cat "$tmp/covered.sets.left" "$tmp/used.keepers" | LC_ALL=C sort -u >"$tmp/covered"
    LC_ALL=C comm -23 "$tmp/skipped" "$tmp/keepers" | while IFS= read -r keeper; do
        fail "tools/gate/keepers.skipped names $keeper, which wisp keepers --sets does not name"
    done
    LC_ALL=C comm -12 "$tmp/skipped" "$tmp/used.keepers" | while IFS= read -r keeper; do
        fail "keeper $keeper is both skipped and named by a slice"
    done
    LC_ALL=C comm -23 "$tmp/keepers" "$tmp/covered" | LC_ALL=C comm -23 - "$tmp/skipped" | while IFS= read -r keeper; do
        fail "keeper $keeper is in the registry but no gate slice runs it: name it in tools/gate/slices or tools/gate/keepers.skipped"
    done
else
    fail "wisp keepers --sets failed: $(head -n 3 "$tmp/sets.err" | tr '\n' ' ')"
fi

# ── package manifests' [gate] markers ──
if sh tools/gate.sh gate-markers >"$tmp/markers" 2>"$tmp/markers.err"; then
    cut -d'|' -f1,2 "$tmp/markers" | LC_ALL=C sort | uniq -d | while IFS= read -r key; do
        fail "a package manifest marks [gate] $key twice"
    done
    while IFS='|' read -r package key value; do
        [ -n "$package" ] || continue
        case "$key" in
            doors)
                grep -qxF "doors-$value" "$tmp/families" || fail "package $package marks [gate] doors = \"$value\", but no slice doors-$value is in tools/gate/slices"
                ;;
            slice)
                grep -qxF "$value" "$tmp/families" || fail "package $package marks [gate] slice = \"$value\", but no slice $value is in tools/gate/slices"
                ;;
        esac
    done <"$tmp/markers"
    sed -n 's/^doors-//p' "$tmp/families" | while IFS= read -r group; do
        [ -n "$(sh tools/gate.sh gate-packages doors "$group")" ] ||
            fail "door slice doors-$group runs no package: no manifest marks [gate] doors = \"$group\""
    done
else
    fail "sh tools/gate.sh gate-markers failed: $(head -n 3 "$tmp/markers.err" | tr '\n' ' ')"
fi

# ── the tool-witness registry and the gate's rows ──
sh tools/tool_witnesses.sh list >"$tmp/witnesses" 2>/dev/null || fail "sh tools/tool_witnesses.sh list failed"
awk '$3 == "run" && $4 == "by" && $5 == "the" && $6 == "gate'\''s" { print $1 "|" $7 }' "$tmp/witnesses" >"$tmp/owners"
while IFS='|' read -r tool owner; do
    [ "$owner" = keeper ] && continue
    grep -qxF "$owner" "$tmp/families" || grep -qxF "$owner" "$tmp/expected" ||
        fail "tools/$tool declares run by the gate's $owner slice, but no slice $owner stands in tools/gate/slices"
done <"$tmp/owners"
awk -F'|' '!/^[[:space:]]*#/ && $1 != "" { print $1 }' tools/gate/rows | while IFS= read -r slice; do
    grep -qxF "$slice" "$tmp/families" || fail "tools/gate/rows names slice $slice, not in tools/gate/slices"
done
: >"$tmp/rowdecls"
for file in tools/*; do
    [ -f "$file" ] || continue
    base=${file#tools/}
    awk -v f="$base" '/^# gate-row: / { print f "|" $3 }' "$file" >>"$tmp/rowdecls"
done
while IFS='|' read -r tool slice; do
    [ -n "$tool" ] || continue
    grep -qxF "$slice" "$tmp/families" || fail "tools/$tool declares a gate row for slice $slice, not in tools/gate/slices"
    if awk -v n="$tool" '$1 == n && ($3 == "here" || $4 == "here") { found = 1 } END { exit !found }' "$tmp/witnesses"; then
        fail "tools/$tool declares a gate row but tool-witnesses still runs it here (also run twice)"
    fi
done <"$tmp/rowdecls"
if sh tools/gate.sh gate-rows witness-b >"$tmp/witness-b.rows" 2>/dev/null; then
    awk '$1 != "row" || NF < 3 { print $0 }' "$tmp/witness-b.rows" | while IFS= read -r line; do
        fail "tools/gate.sh gate-rows witness-b emitted a malformed row: $line"
    done
    awk '{ print $2 }' "$tmp/witness-b.rows" | LC_ALL=C sort | uniq -d | while IFS= read -r row; do
        fail "witness-b declares row $row twice"
    done
else
    fail "sh tools/gate.sh gate-rows witness-b failed"
fi

cat "$tmp/failures"
fails=$(wc -l <"$tmp/failures" | tr -d ' ')
if [ "$fails" -eq 0 ]; then
    echo "gate-registry: every slice, keeper, door, program row and witness is named by the gate registry"
    exit 0
fi
echo "gate-registry: $fails failure(s)"
exit 1
