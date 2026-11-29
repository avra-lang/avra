#!/bin/sh
# THE FORMATTER'S REAL RECEIPT: `fmt(x) == x` for an already-canonical
# file — BYTE EQUALITY, never idempotence (`fmt(fmt(x)) == fmt(x)` stays
# green while a comment is being deleted, because the second pass has
# nothing left to lose — CLAUDE.md, "A CHECK CAN PASS BECAUSE OF THE
# BUG"). `tools/fmt_roundtrip.sh` counts comment CLASSES lost; this
# counts FILES that do not come back at all, whatever the cause —
# comment loss, a reordered annotation, a dropped `export`, layout.
#
# EVERY TRACKED `.av`, NAMED: the files are git's list, never a walk of
# one directory, so a nested package, a case under tools/ and a
# benchmark are each judged, and the summary says how many were
# examined. A file that is its case's evidence — its case's expected
# words read the source as written (cli/commands/fmt.av,
# `fixture_as_written`) — is skipped by `fmt` itself, each one said;
# there is no list here. ONE PROCESS for the whole tree; `avra fmt
# --check`'s own exit status IS this script's — 1 when anything
# differs or is refused, 0 otherwise.
set -u
avra=${AVRA:-build/avra}
root=${1:-.}
# `shift` with NOTHING left to shift is fatal under dash, so it is guarded
[ "$#" -gt 0 ] && shift
if [ "$#" -gt 0 ]; then
    "$avra" fmt --check "$@"
    exit
fi
case $avra in /*) ;; *) avra=$(pwd)/$avra ;; esac
files=$(git -C "$root" ls-files -- '*.av') || { echo "fmt-lossless: $root is no git tree, so no tracked file is known" >&2; exit 1; }
[ -n "$files" ] || { echo "fmt-lossless: git tracks no .av under $root" >&2; exit 1; }
# each path is handed over as one word, so a tracked path holding a space is refused by name
spaced=$(printf '%s\n' "$files" | grep '[[:space:]]' || :)
[ -z "$spaced" ] || { echo "fmt-lossless: a tracked path holds a space, which this list cannot hand over: $spaced" >&2; exit 1; }
cd "$root" && "$avra" fmt --check $files
