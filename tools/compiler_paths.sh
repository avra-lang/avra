#!/bin/sh
# THE COMPILER'S SOURCE, as paths: packages/cli plus every std package its
# `use @std.x` graph reaches, the runtime, the backend, the seed and the
# Makefile. ONE definition — a lane's Sprite (`tools/work`) and the checks'
# compiler cache both ask it, so "did the compiler change" has one answer.
#
#   sh tools/compiler_paths.sh [<root>]          # one path per line
#   sh tools/compiler_paths.sh --key [<root>]    # a hash of the compiler source as it stands there; 3 where it
#                                                # holds none, 1 where its listing failed
#
# A package's tests/ are never the compiler's: a build never reads them, and
# the key leaves them out. So the walk reads no test source, and an edge is a
# `use` that begins a line: a program quoted in a string imports nothing. The key hashes each file
# git tracks as it stands, so a clean tree keys as its commit and an edit moves it.
set -eu
key=0
[ "${1:-}" != --key ] || { key=1; shift; }
cd "${1:-.}"
# NO PATHSPEC MAGIC: a worktree of a fresh clone answers `git ls-files` with no file at all under an
# exclude pathspec (git 2.43), so the walk read no `use` and the key named a part of the tree. Every
# listing here is plain, and tests/ are dropped from its output
untested() { grep -Ev '(^|/)tests/' || :; }
# the text of every `.av` source under `$1` the walk reads: git's tracked ones (`walk=git`, inside a git
# tree), so nothing a build or a run leaves there adds a package; the files on disk (`walk=disk`)
sources() {
    if [ "$walk" = git ]; then
        # one `cat` for the whole list: a file git tracks and the tree no longer holds says nothing
        git ls-files -- "$1/*.av" | untested | tr '\n' '\0' | xargs -0 cat 2>/dev/null || :
    else
        find "$1" -name '*.av' -type f ! -path '*/tests/*' -exec cat {} +
    fi
}
paths() {
    pending="cli"
    seen=""
    while [ -n "$pending" ]; do
        d=${pending%% *}
        case $pending in *' '*) pending=${pending#* } ;; *) pending= ;; esac
        case " $seen " in *" $d "*) continue ;; esac
        seen="$seen $d"
        [ -d "packages/$d/src" ] || continue
        for dep in $(sources "packages/$d/src" | grep -hoE '^[[:space:]]*use +@std\.[A-Za-z0-9_]+' | sed -E 's/^[[:space:]]*use +@std\.//' | sort -u); do
            pending="$pending std-$dep"
        done
    done
    {
        for d in $seen; do [ ! -d "packages/$d/src" ] || echo "packages/$d"; done
        printf '%s\n' Makefile backend runtime bootstrap packages/std-prelude
    } | sort -u
}
walk=disk
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && walk=git
if [ "$key" = 1 ]; then
    listed=$(paths)
    # THE WALK PROVES ITSELF: a package the files on disk reach and git tracks, missing from the walk
    # over git's listing, is a listing that lost files — refuse, never key a part of the tree
    missing=$(walk=disk paths | while read -r p; do
        printf '%s\n' "$listed" | grep -qx "$p" || [ -z "$(git ls-files -- "$p" | head -1)" ] || echo "$p"
    done)
    [ -z "$missing" ] || { echo "compiler_paths: git's listing walked past $(echo $missing) though git tracks them — no key from a part of the tree" >&2; exit 1; }
    # A listing that failed or came back empty names no tree: refuse, never
    # hash nothing into a key every tree would share.
    files=$(git ls-files -s -- $listed | awk -F'\t' '$2 !~ /(^|\/)tests\//')
    [ -n "$files" ] || { echo "compiler_paths: git lists no compiler source here" >&2; exit 3; }
    # EACH FILE AS IT STANDS: its blob hashed from the tree (one `hash-object` for all), written in the
    # index's own line, so a clean tree keys exactly as its commit does and an edit moves the key; a file
    # git tracks and the tree no longer holds is left out, as a build would find it
    lines=$(printf '%s\n' "$files" | while IFS= read -r l; do [ ! -f "${l#*	}" ] || printf '%s\n' "$l"; done)
    [ -n "$lines" ] || { echo "compiler_paths: no compiler source stands here" >&2; exit 3; }
    # one stream, no scratch: the index's lines, a line `--`, then each file's blob in the same order
    {
        printf '%s\n' "$lines"
        echo --
        printf '%s\n' "$lines" | cut -f2 | git hash-object --stdin-paths
    } | awk -F'\t' '
        !sep && $0 == "--" { sep = 1; next }
        !sep { split($1, m, " "); mode[++n] = m[1]; path[n] = $2; next }
        { i++; printf "%s %s 0\t%s\n", mode[i], $0, path[i] }' | git hash-object --stdin
else
    paths
fi
