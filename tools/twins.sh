#!/bin/sh
# FILES THAT STAND IN TWO PACKAGES ARE ONE FILE: each pair below holds the same bytes, or this refuses
# naming the pair. `--staged` compares what a commit would record; with no argument, the working tree.
# Exit 0 every pair held, 1 one differs or is missing, 2 usage.
#
#   sh tools/twins.sh [--staged]
set -u
staged=0
case "${1:-}" in
    --staged) staged=1 ;;
    "") ;;
    *) echo "twins: unknown argument $1" >&2; exit 2 ;;
esac
# the pairs, one per line: the two paths that hold one file
pairs="packages/std-avrac/src/c/llvm_wrapper.c packages/std-native/src/c/llvm_wrapper.c
packages/std-avrac/src/c/llvm_wrapper.h packages/std-native/src/c/llvm_wrapper.h"
# the blob a path holds where it is read: the index's under --staged, the disk's otherwise; empty where none stands
blob() {
    if [ "$staged" = 1 ]; then git rev-parse -q --verify ":$1" 2>/dev/null; else [ -f "$1" ] && git hash-object "$1"; fi
}
compared=0
apart=0
while read -r a b; do
    [ -n "$a" ] || continue
    compared=$((compared + 1))
    ba=$(blob "$a")
    bb=$(blob "$b")
    if [ -z "$ba" ] || [ -z "$bb" ] || [ "$ba" != "$bb" ]; then
        apart=$((apart + 1))
        echo "twins: $a and $b are one file and differ — make one the other's copy" >&2
    fi
done <<EOF
$pairs
EOF
echo "twins: $compared pair(s) compared, $apart apart"
[ "$apart" = 0 ]
