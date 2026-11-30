#!/bin/sh
# THE TOOLCHAIN'S STD ANSWERS: the compiler `avra` checks every std package under `std` with the
# machine's store placed at `out`, so `out` holds the packs that compiler keeps over that std — what a
# program's first build reads instead of working std out (cli's std_answers.av lays them in), and the
# verdict each package's clean check leaves: its files by digest, which a program's build and check
# then ask no law of (std_answers.av's `vouched_files`). The answers are what a program over each
# package reads of it (`avra cache dependents`), never what only the package's own check asks. Run by
# the INSTALLED compiler over the INSTALLED std, so the packs are made at the paths and the print a
# program is built with. Each package's own store is left behind nowhere: it is made under a scratch
# cache and emptied. The compiler's own packages ship no answers: std-avrac is the compiler, and the
# fuzz, soak and gallery packages are its harnesses, never a program's import — but in a checkout the
# compiler is a program's import (cli's), so STD_ANSWERS_COMPILER=1 judges std-avrac too. Prints one
# line: how many packages, how many packs, how many kilobytes.
# THE ANSWERS ARE KEYED BY WHAT MADE THEM: the compiler's queries (`avra cache print`, the print its own
# store keys answers by, so a twin built otherwise keeps them), this writer's bytes, where std and `out`
# stand, and every file of the packages judged. Where `out` holds answers of that key, they stand as they are and
# nothing is worked out; any of it moved, and every package is judged again, since a package's
# verdict reads the packages it uses.
# A PACKAGE ITS OWN COMPILER REFUSES fails an install; STD_ANSWERS_REFUSED=skip (a checkout, whose std
# may be mid-edit) keeps its answers, which are held to what they read, and leaves it no verdict, so a
# program judges its files.
# THE ANSWERS ARE THE SAME EVERY RUN, however the jobs are scheduled: a job that takes up an answer
# another job published keeps other records than one that works it out, so no job reads what another
# job of its wave writes. The packages are worked out in WAVES — each wave the packages whose std
# imports are all in earlier waves, the prelude the first — one job a core (STD_ANSWERS_JOBS), each in
# a scratch cache of its own over a private store linked from what the waves before it made (a pack
# is immutable, so a link is a copy); a wave's stores are folded in and compacted before the next
# begins. A build lowers its bodies in this process alone (AVRA_WORK_AHEAD_OFF): forked lowerers
# publish into the store as they finish. Each job's verdict is its own file until all are in. The
# packs are compacted into one at the end: the kept files name every question in them, so the
# compaction drops nothing, and a reader maps one pack.
#   sh tools/std_answers.sh <avra> <std> <out> [package…]   (default every std package but those)
. "$(dirname "$0")/lib/scratch.sh"
set -u
export AVRA_WORK_AHEAD_OFF=1
# one package's verdict and answers, a job of the run below: `--one <avra> <package> <out> <scratch>`
if [ "${1:-}" = --one ]; then
    avra=$2; p=$3; out=$4; job="$5/$(basename "$3")"
    mkdir -p "$job/verdict"
    took_from=$(date +%s)
    # THE WAVE'S HEAVIEST JOB WORKS AHEAD: it outlasts the rest, and works alone once they're done, so it
    # takes the cores its memory admits beside them, and works out its answers beside its verdict — the
    # check keeps what it shares in a machine store of its own, never in `out`, so what the answers lay
    # hangs on nothing the check does; every other job works on one core, a half at a time
    heaviest=0
    [ "$(cat "$5/heaviest" 2> /dev/null)" != "$p" ] || { heaviest=1; unset AVRA_WORK_AHEAD_OFF; }
    # the answers: what a program over the package reads of it
    answered() {
        AVRA_CACHE_DIR="$job" AVRA_MACHINE_STORE_DIR="$out" AVRA_PROGRAM_NET=0 "$avra" cache dependents "$p" >/dev/null 2>"$job/answered" ||
            { echo "std_answers: what a program reads of $(basename "$p") was not worked out:" >&2; cat "$job/answered" >&2; return 1; }
    }
    [ "$heaviest" = 0 ] || { answered & beside=$!; }
    # the verdict: the package's own check, its answers kept apart and let go
    if ! AVRA_CACHE_DIR="$job" AVRA_MACHINE_STORE_DIR="$job/judged" AVRA_VERDICT_DIR="$job/verdict" AVRA_PROGRAM_NET=0 "$avra" check "$p" >"$job/said" 2>&1; then
        { echo "std_answers: $(basename "$p") is refused by its own compiler:"; head -40 "$job/said"; } >&2
        [ "${STD_ANSWERS_REFUSED:-fail}" = skip ] || { [ "$heaviest" = 0 ] || kill "$beside" 2> /dev/null; exit 1; }
        echo "std_answers: $(basename "$p") ships its answers and no verdict: a program judges its files" >&2
        find "$job/verdict" -mindepth 1 -delete
    fi
    if [ "$heaviest" = 1 ]; then wait "$beside" || exit 1; else answered || exit 1; fi
    find "$p" -name .avra-cache -type d -prune -exec find {} -delete \;
    # a witness's moment: the store compacted after the packages STD_ANSWERS_COMPACT_AFTER names
    case " ${STD_ANSWERS_COMPACT_AFTER:-} " in
        *" $(basename "$p") "*) (cd "$job" && AVRA_CACHE_DIR="$job" AVRA_MACHINE_STORE_DIR="$out" "$avra" cache clean >/dev/null 2>&1) ;;
    esac
    echo "std_answers: $(basename "$p") took $(( $(date +%s) - took_from ))s" >&2
    exit 0
fi
[ $# -ge 3 ] || { sed -n 2,10p "$0"; exit 2; }
avra=$1; std=$2; out=$3
shift 3
named="$*"
# the compiler's own packages, never a program's import
COMPILERS=" std-avrac std-http-fuzz std-http-soak std-ui_gallery "
[ -x "$avra" ] || { echo "std_answers: no compiler at $avra" >&2; exit 1; }
[ -d "$std" ] || { echo "std_answers: no std at $std" >&2; exit 1; }
[ "${STD_ANSWERS_COMPILER:-0}" = 1 ] && COMPILERS=" std-http-fuzz std-http-soak std-ui_gallery "
# the packages judged, one a line
judged() {
    for p in "$std"/std-*; do
        [ -f "$p/avra.toml" ] || continue
        if [ -n "$named" ]; then
            case " $named " in *" $(basename "$p") "*) ;; *) continue ;; esac
        else
            case "$COMPILERS" in *" $(basename "$p") "*) continue ;; esac
        fi
        echo "$p"
    done
}
# `$1` as it stands beside std: under std's parent, its path from there (`build/answers` in a checkout, `answers` in an
# install); anywhere else, as written
beside_std() { case $1 in "$(dirname "$std")"/*) echo "${1#"$(dirname "$std")"/}" ;; *) echo "$1" ;; esac; }
# the key of what the answers are made from: the compiler's queries' print (its bytes, where it prints none), this
# writer's bytes, where `out` stands beside std, and
# every judged file by its path in std — never where the tree stands, so a tree copied to another path keeps its
# answers, as the reader holds each answer to what it read wherever it was kept
keyed() {
    {
        "$avra" cache print 2> /dev/null || sha256sum < "$avra"
        sha256sum < "$0"
        echo "$(basename "$std") $(beside_std "$out")"
        (cd "$std" && for p in $(judged); do find "$(basename "$p")/" -name .avra-cache -prune -o -type f -print; done | LC_ALL=C sort | xargs sha256sum)
    } | sha256sum | cut -c1-64
}
key=$(keyed)
if [ "$(cat "$out/inputs" 2> /dev/null)" = "$key" ]; then
    echo "std answers: unchanged, $(ls "$out" | grep -c '^pack-') packs, $(du -sk "$out" | cut -f1) KB in $out"
    exit 0
fi
scratch_dir scratch
mkdir -p "$out"
find "$out" -mindepth 1 -delete
jobs=${STD_ANSWERS_JOBS:-$(nproc 2> /dev/null || echo 2)}
# the judged packages by name, listed once
judged_names=" $(for p in $(judged); do basename "$p"; done | tr '\n' ' ') "
# the judged std packages the package at `$1` imports, one a line: the prelude is every package's
imports() {
    { [ "$(basename "$1")" = std-prelude ] || echo std-prelude
      grep -rhoE '@std\.[a-z_]+' "$1/src" --include='*.av' 2> /dev/null | sed 's/@std\./std-/'; } |
        LC_ALL=C sort -u | while read -r n; do
            [ "$n" != "$(basename "$1")" ] || continue
            case "$judged_names" in *" $n "*) echo "$n" ;; esac
        done
}
# each judged package's judged imports, worked out once: `<package> <import>…` a line
for p in $(judged); do echo "$(basename "$p") $(imports "$p" | tr '\n' ' ')"; done > "$scratch/imports"
# the next wave: every package left whose imports are all made, sorted, on one line; an import
# cycle's members, none of which can wait for another, are one wave
wave() {
    for p in $left; do
        ready=1
        for i in $(sed -n "s/^$(basename "$p") //p" "$scratch/imports"); do case " $made " in *" $i "*) ;; *) ready=0 ;; esac; done
        [ "$ready" = 0 ] || printf '%s ' "$p"
    done
}
# every file of the store `$1` not yet in the store `$2`, linked there, or copied where the two stand on
# different filesystems: a pack, a kept file and a frontier are each named by what they hold and never
# written again, so a link is a copy
linked() {
    for f in "$1"/*; do
        [ -f "$f" ] || continue
        [ -e "$2/${f##*/}" ] || ln "$f" "$2/${f##*/}" 2>/dev/null || cp "$f" "$2/${f##*/}" || return 1
    done
}
# the packages `$@`, one a line, the heaviest sources first: a wave's longest jobs start first, so it
# ends on short ones and no core waits out a long job started last
heaviest_first() { for p in "$@"; do echo "$(du -sk "$p/src" | cut -f1) $p"; done | sort -rn | cut -d' ' -f2-; }
# what a wave's jobs made, folded into `out` and compacted
folded() {
    for p in "$@"; do linked "$scratch/stores/$(basename "$p")" "$out" || return 1; done
    (cd "$scratch" && AVRA_CACHE_DIR="$scratch/fold" AVRA_MACHINE_STORE_DIR="$out" "$avra" cache clean >/dev/null 2>&1)
}
left=$(judged | LC_ALL=C sort | tr '\n' ' ')
made=""
while [ -n "$(printf '%s' "$left" | tr -d ' ')" ]; do
    now=$(wave)
    [ -n "$now" ] || now=$left
    for p in $now; do mkdir -p "$scratch/stores/$(basename "$p")" && linked "$out" "$scratch/stores/$(basename "$p")" || exit 1; done
    # shellcheck disable=SC2086
    order=$(heaviest_first $now)
    printf '%s\n' "$order" | head -n 1 > "$scratch/heaviest"
    printf '%s\n' "$order" | xargs -r -P "$jobs" -I{} sh -c 'sh "$0" --one "$1" "$2" "$3/stores/$(basename "$2")" "$3"' "$0" "$avra" {} "$scratch" || exit 1
    # shellcheck disable=SC2086
    folded $now || { echo "std_answers: a wave's answers were not folded" >&2; exit 1; }
    for p in $now; do made="$made $(basename "$p")"; done
    rest=$(for p in $left; do case " $now " in (*" $p "*) ;; (*) printf '%s ' "$p" ;; esac; done)
    [ "$rest" != "$left" ] || { echo "std_answers: a wave made nothing of $left" >&2; exit 1; }
    left=$rest
done
n=$(judged | wc -l | tr -d ' ')
for v in "$scratch"/*/verdict/verdict-*; do [ ! -f "$v" ] || cat "$v" >> "$out/$(basename "$v")"; done
# one pack: what every job published, folded with nothing dropped
(cd "$scratch" && AVRA_CACHE_DIR="$scratch/fold" AVRA_MACHINE_STORE_DIR="$out" "$avra" cache clean >/dev/null 2>&1) ||
    { echo "std_answers: the answers were not compacted" >&2; exit 1; }
# the vouch: the key of every (question, answer) pair those packs hold, made over these std bytes
"$avra" cache vouch "$out" >/dev/null || { echo "std_answers: the vouch was not written" >&2; exit 1; }
# the packs, the kept files naming every question in them (so a store's compaction keeps them), the
# verdict, the vouch
find "$out" -mindepth 1 ! -name 'pack-*' ! -name 'kept-*' ! -name 'verdict-*' ! -name 'vouch-*' -delete
echo "$key" > "$out/inputs"
echo "std answers: $n packages, $(ls "$out" | wc -l | tr -d ' ') packs, $(du -sk "$out" | cut -f1) KB in $out"
