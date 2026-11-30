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
# EACH PACKAGE'S ANSWERS ARE KEYED BY WHAT DECIDES THEM, and kept apart under `out/packages/<name>`:
# this writer's bytes, where std and `out` stand, and every file of the package and of the std packages
# it reaches (its key), and the code each of its questions was asked by (`avra cache asked`, its check's
# questions among them). Where `out` already holds a package whose key is the same, every question of
# which this compiler asks by the same code (`avra cache defined`), and every std package it imports
# was taken so too, it is taken as it stands — named for this compiler's print, since what its answers
# are laid out as is its queries' code and the print is only their name — and nothing of it is worked
# out: what `out` held is compacted to what the taken packages' kept files name, which is their answers
# and nothing a package worked out again answered. So a compiler that moved no query a package's answers hold remakes nothing of it, and a gate
# that lays the release's answers first remakes only what the change can move.
# A PACKAGE ITS OWN COMPILER REFUSES fails an install; STD_ANSWERS_REFUSED=skip (a checkout, whose std
# may be mid-edit) keeps its answers, which are held to what they read, and leaves it no verdict, so a
# program judges its files.
# THE ANSWERS ARE THE SAME EVERY RUN, however the jobs are scheduled: a job that takes up an answer
# another job published keeps other records than one that works it out, so no job reads what another
# job of its wave writes. The packages are worked out in WAVES — each wave the packages whose std
# imports are all in earlier waves, the prelude the first — one job a core (STD_ANSWERS_JOBS), each in
# a scratch cache of its own over a private store linked from what the waves before it made (a pack
# is immutable, so a link is a copy); what a wave made is linked into `out` before the next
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
scratch_dir scratch
# what this compiler asks by: the question shape, the runtime, its queries print, each query's code
"$avra" cache defined > "$scratch/defined" || { echo "std_answers: $avra names no queries it asks by" >&2; exit 1; }
print=$(sed -n 's/^print //p' "$scratch/defined")
# what `out` held, kept aside to be taken from: a package the change can't move stands as it was
mkdir -p "$out" "$scratch/prior_packs"
if [ -d "$out/packages" ]; then mv "$out/packages" "$scratch/prior"; else mkdir -p "$scratch/prior"; fi
for f in "$out"/pack-*; do [ ! -f "$f" ] || mv "$f" "$scratch/prior_packs/"; done
find "$out" -mindepth 1 -delete
mkdir -p "$out/packages"
jobs=${STD_ANSWERS_JOBS:-$(nproc 2> /dev/null || echo 2)}
# the judged packages by name, listed once
judged_names=" $(for p in $(judged); do basename "$p"; done | tr '\n' ' ') "
# the judged std packages the package at `$1` imports, one a line, by its `use` lines alone — a name a
# comment spells imports nothing: the prelude is every package's
imports() {
    { [ "$(basename "$1")" = std-prelude ] || echo std-prelude
      grep -rhoE '^[[:space:]]*(export[[:space:]]+)?use[[:space:]]+@std\.[a-z_]+' "$1/src" --include='*.av' 2> /dev/null | sed 's/.*@std\./std-/'; } |
        LC_ALL=C sort -u | while read -r n; do
            [ "$n" != "$(basename "$1")" ] || continue
            case "$judged_names" in *" $n "*) echo "$n" ;; esac
        done
}
# each judged package's judged imports, worked out once: `<package> <import>…` a line
for p in $(judged); do echo "$(basename "$p") $(imports "$p" | tr '\n' ' ')"; done > "$scratch/imports"
# the judged std packages the package named `$1` reaches, itself first, each once
closure() {
    seen=$1; next=$1
    while [ -n "$next" ]; do
        new=""
        for at in $next; do
            for i in $(sed -n "s/^$at //p" "$scratch/imports"); do
                case " $seen $new " in *" $i "*) ;; *) new="$new $i" ;; esac
            done
        done
        seen="$seen$new"; next=$new
    done
    echo $seen
}
# the key of what the package named `$1`'s answers are made from: this writer's bytes, where `out` stands
# beside std, and every file of the package and of the std packages it reaches, by its path in std —
# never where the tree stands, so a tree copied to another path keeps its answers
keyed() {
    {
        sha256sum < "$0"
        echo "$(basename "$std") $(beside_std "$out")"
        (cd "$std" && for n in $(closure "$1"); do find "$n/" -name .avra-cache -prune -o -type f -print; done | LC_ALL=C sort | xargs sha256sum)
    } | sha256sum | cut -c1-64
}
# whether what `out` held of the package named `$1` still stands: its key the same, and every question of
# it asked by code this compiler asks by, under its shape and runtime
stands() {
    was="$scratch/prior/$1"
    [ -f "$was/key" ] && [ "$(cat "$was/key")" = "$(keyed "$1")" ] || return 1
    [ -z "$(grep -vxF -f "$scratch/defined" "$was/asked")" ]
}
# the packages of the wave `$1` taken: each that stands and whose imports are taken, or in the wave and
# taken with it — an import cycle's members stand or fall together
taken_of() {
    in=""
    for n in $1; do stands "$n" && in="$in $n"; done
    while :; do
        kept=""
        for n in $in; do
            ok=1
            for i in $(sed -n "s/^$n //p" "$scratch/imports"); do case " $took_names $in " in *" $i "*) ;; *) ok=0 ;; esac; done
            [ "$ok" = 0 ] || kept="$kept $n"
        done
        [ "$kept" != "$in" ] || break
        in=$kept
    done
    echo $in
}
# `$1`, a pack or kept file's name, as this compiler's print names it
named_now() { case $1 in pack-*.pack | kept-*.keep) echo "${1%%-*}-$print.${1#*.}" ;; *) echo "$1" ;; esac; }
# the package named `$1` as `taken` found it: its kept files named for this compiler's print, beside
# its verdict, what its questions were asked by, and its key, and its kept files laid into the base
took() {
    mkdir -p "$out/packages/$1" "$scratch/base"
    for f in "$scratch/prior/$1"/*; do
        n=$(named_now "${f##*/}")
        ln "$f" "$out/packages/$1/$n" 2>/dev/null || cp "$f" "$out/packages/$1/$n" || return 1
        case $n in kept-*) ln "$f" "$scratch/base/$n" 2>/dev/null || cp "$f" "$scratch/base/$n" || return 1 ;; esac
    done
}
# what the package named `$1`'s job made, kept apart: the kept files its store holds that `out` didn't
# when it began, its verdict, what its questions were asked by, and its key; its new packs and kept
# files linked into `out` for the waves after it
kept_apart() {
    to="$out/packages/$1"; made_here="$scratch/new/$1"
    mkdir -p "$to" "$made_here"
    for f in "$scratch/stores/$1"/pack-* "$scratch/stores/$1"/kept-*; do
        [ -f "$f" ] && [ ! -e "$scratch/seeded/$1/${f##*/}" ] || continue
        ln "$f" "$made_here/${f##*/}" 2>/dev/null || cp "$f" "$made_here/${f##*/}" || return 1
        case ${f##*/} in kept-*) ln "$f" "$to/${f##*/}" 2>/dev/null || cp "$f" "$to/${f##*/}" || return 1 ;; esac
    done
    cat "$scratch/$1"/verdict/verdict-* > "$to/verdict" 2>/dev/null || : > "$to/verdict"
    { grep -v '^query ' "$scratch/defined" | grep -v '^print '
      "$avra" cache asked "$made_here" && "$avra" cache asked "$scratch/$1/judged"; } | LC_ALL=C sort -u > "$to/asked" || return 1
    keyed "$1" > "$to/key"
    linked "$made_here" "$out"
}
# the packs a store at `$1` holds, compacted to what its kept files name, every other file of it let go
compacted() { (cd "$scratch" && AVRA_CACHE_DIR="$scratch/fold" AVRA_MACHINE_STORE_DIR="$1" "$avra" cache clean >/dev/null 2>&1); }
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
# THE PACKAGES TAKEN, decided first and in the order their imports allow: what `out` held is compacted to
# what their kept files name, so nothing a package worked out again answered stands beside what it
# answers now, and what they read is theirs, every import of a package taken being taken too
left=$(judged | LC_ALL=C sort | tr '\n' ' ')
made=""
took_names=""
while [ -n "$(printf '%s' "$left" | tr -d ' ')" ]; do
    now=$(wave)
    [ -n "$now" ] || now=$left
    took_names=$(echo $took_names $(taken_of "$(for p in $now; do basename "$p"; done | tr '\n' ' ')"))
    for p in $now; do made="$made $(basename "$p")"; done
    left=$(for p in $left; do case " $now " in (*" $p "*) ;; (*) printf '%s ' "$p" ;; esac; done)
done
# the rest, worked out in waves over what was taken
left=$(for p in $(judged | LC_ALL=C sort); do case " $took_names " in *" $(basename "$p") "*) ;; *) printf '%s ' "$p" ;; esac; done)
if [ -n "$took_names" ]; then
    for n in $took_names; do took "$n" || exit 1; done
    for f in "$scratch/prior_packs"/pack-*; do [ ! -f "$f" ] || ln "$f" "$scratch/base/$(named_now "${f##*/}")" || exit 1; done
    # all of it taken, what `out` held is the whole and stands as it was compacted; else it is compacted
    # to what was taken
    { [ -z "$left" ] || compacted "$scratch/base"; } && linked "$scratch/base" "$out" ||
        { echo "std_answers: the answers taken were not laid" >&2; exit 1; }
fi
made=$took_names
left_at_start=$left
while [ -n "$(printf '%s' "$left" | tr -d ' ')" ]; do
    now=$(wave)
    [ -n "$now" ] || now=$left
    for p in $now; do
        n=$(basename "$p")
        mkdir -p "$scratch/stores/$n" "$scratch/seeded/$n" && linked "$out" "$scratch/stores/$n" && linked "$out" "$scratch/seeded/$n" || exit 1
    done
    # shellcheck disable=SC2086
    order=$(heaviest_first $now)
    printf '%s\n' "$order" | head -n 1 > "$scratch/heaviest"
    printf '%s\n' "$order" | xargs -r -P "$jobs" -I{} sh -c 'sh "$0" --one "$1" "$2" "$3/stores/$(basename "$2")" "$3"' "$0" "$avra" {} "$scratch" || exit 1
    for p in $now; do
        kept_apart "$(basename "$p")" || { echo "std_answers: what $(basename "$p")'s job made was not kept" >&2; exit 1; }
    done
    for p in $now; do made="$made $(basename "$p")"; done
    rest=$(for p in $left; do case " $now " in (*" $p "*) ;; (*) printf '%s ' "$p" ;; esac; done)
    [ "$rest" != "$left" ] || { echo "std_answers: a wave made nothing of $left" >&2; exit 1; }
    left=$rest
done
# one pack: what was taken and what was made, folded with nothing a kept file names dropped
[ -z "$left_at_start" ] || compacted "$out" || { echo "std_answers: the answers were not compacted" >&2; exit 1; }
n=$(judged | wc -l | tr -d ' ')
# the verdict: each package's own lines, in the order the packages are judged
for p in $(judged); do cat "$out/packages/$(basename "$p")/verdict"; done > "$out/verdict-$print"
[ -s "$out/verdict-$print" ] || rm -f "$out/verdict-$print"
# the vouch: the key of every (question, answer) pair those packs hold, made over these std bytes
"$avra" cache vouch "$out" >/dev/null || { echo "std_answers: the vouch was not written" >&2; exit 1; }
# the packs and the kept files naming every question in them (so a store's compaction keeps them),
# each package's own beside them, the verdict, the vouch
find "$out" -mindepth 1 -maxdepth 1 ! -name 'pack-*' ! -name 'kept-*' ! -name 'verdict-*' ! -name 'vouch-*' ! -name packages -exec rm -rf {} +
# what the whole was made from: the print and every package's key, so a reader of it can tell it moved
{ echo "$print"; for p in $(judged); do echo "$(basename "$p") $(cat "$out/packages/$(basename "$p")/key")"; done; } | sha256sum | cut -c1-64 > "$out/inputs"
remade=$(for p in $(judged); do case " $took_names " in *" $(basename "$p") "*) ;; *) printf '%s ' "$(basename "$p")" ;; esac; done)
echo "std answers: $n packages ($(echo $took_names | wc -w | tr -d ' ') taken as they stood), $(ls "$out" | grep -c '^pack-') packs, $(du -sk "$out" | cut -f1) KB in $out${remade:+ — remade: $remade}"
