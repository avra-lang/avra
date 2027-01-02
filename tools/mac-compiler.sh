#!/bin/sh
# THE COMPILER THIS MAC RUNS IS THE LAST LANDING'S: a runner makes it, the Mac links it, and it is laid beside the one that stands.
#
#   sh tools/mac-compiler.sh made <main checkout>  # from a tree of the landed commit: that compiler and its client made ready, where the
#                                                  # one that stands is of other sources; laid too once two were laid by hand
#   sh tools/mac-compiler.sh lay <main checkout>   # what was made ready, laid
#   sh tools/mac-compiler.sh back <main checkout>  # the one before laid again; what stood is not laid a second time
#
# A STEP THAT FAILS LAYS NOTHING and says why. The client comes before the compiler, and each lane at work is given its own under the key it
# is to have, so no lane is left without one by a compiler that moved.
#
# `avra3.made-by` says what stands: a line for each that was laid or taken back, its commit, its sources and its octets.
set -u
word=${1:-} main=${2:-}
case $word in made|lay|back) ;; *) sed -n '4,7s/^# \{0,1\}//p' "$0" >&2; exit 2 ;; esac
said() { printf 'the Mac'\''s compiler: %s\n' "$*"; }
stop() { said "NOTHING LAID: $*"; exit 1; }
[ "$(uname -s)" = Darwin ] || exit 0
main=$(cd "$main" 2>/dev/null && pwd -P) || stop "there is no main checkout at ${2:-nowhere}"
here=$(cd "${0%/*}/.." && pwd -P)
. "$here/tools/lib/store.sh"
. "$here/tools/lib/turn.sh"
store=${AVRA_MACHINE_STORE_DIR:-}
[ -d "$store" ] || stop "no store stands here"
stands=$main/packages/avra3/build/avra3 kept=$main/packages/avra3/build/avra3.made-by next=$main/packages/avra3/build/avra3.next
clients=$store/wisp2-build
# How much disk is left free, in MB, and how many are laid by hand before one lays itself.
FREE_MB=1536 BY_HAND=2 LANES_AT_WORK_H=12
# How many seconds a program is asked of the runners again while none has room, and how many lie between two askings. Nobody waits for it.
ASKS_S=${WISP2_ASKS_S:-1800} BETWEEN_S=${WISP2_BETWEEN_S:-20}
scratch=$(mktemp -d) && trap 'rm -rf "$scratch"' EXIT

roomy() {
    free=$(df -Pm "$main" | awk 'NR == 2 { print $4 }')
    [ "${free:-0}" -ge "$FREE_MB" ] || stop "$free MB are free here, and it wants $FREE_MB"
}
sum_of() { shasum -a 256 <"$1" | cut -c1-64; }
# A copy that takes no room where the disk can share it.
copied() { cp -c -p "$1" "$2" 2>/dev/null || cp -p "$1" "$2"; }

# The key a tree's shim works out for its sources and the compiler at the path given, by that shim's own functions.
key_by() ( # <tree> <compiler>
    cd "$1" || exit 1
    own=$PWD by=$2
    { grep '^if stat -Lc' wisp2
      for f in source_paths is_source stamps git_source_key disk_source_key digest_of compiler_digest sources_digest source_key; do
          sed -n -e "/^$f() {.*}\$/{p;d;}" -e "/^$f() {/,/^}/p" wisp2
      done; } >"$scratch/shim"
    . "$scratch/shim"
    source_key
)
# The client that stands under a key.
client_of() { [ ${#1} = 40 ] && [ -x "$clients/$1/wisp2" ]; }
# A client folder put under the key given by one rename.
client_put() { # <folder> <key>
    draft=$clients/.tmp.mac.$$
    mkdir "$draft" && copied "$1/wisp2" "$draft/wisp2" && cp "$1/made-by" "$draft/" && printf 'used\n' >"$draft/used" && mv "$draft" "$clients/$2"
}

# What it builds here before it is laid: programs that hold text and maps, that cut a call short, and that fail by a value.
tried() { # <compiler>
    mkdir -p "$scratch/p"
    printf '[package]\nname = "tried"\nversion = "0.1.0"\n\n[bin]\npath = "main.av"\n' >"$scratch/p/avra.toml"
    while IFS='|' read -r want text; do
        printf '%b\n' "$text" >"$scratch/p/main.av"
        got=$(cd "$scratch/p" && AVRA_STD=$here/packages AVRA_MACHINE_STORE_DIR=$scratch/store AVRA_MEM_CEILING_MB=3000 "$1" run . 2>"$scratch/err")
        [ "$got" = "$want" ] || { said "a program it built says '$got' and not '$want': $(tail -n 1 "$scratch/err" | cut -c1-200)"; return 1; }
    done <<'PROGRAMS'
3 b=2|let m = {"a": 1, "b": 2}\nlet s = [v for _k, v in m].fold(0, (a, b) -> a + b)\nprintln("${s} b=${m.get("b") ?? 0}")
cut|use @std.time.{ms, sleep}\n\nfn long() -> string {\n    sleep(ms(60000))\n    "ended"\n}\n\nlet t = spawn long()\nsleep(ms(20))\nt.cancel()\nlet gone = t.await catch _c -> "cut"\nprintln(gone)
not a number: x|fn read(s: string) -> Result<int, string> { if s == "1" { 1 } else { fail "not a number: ${s}" } }\n\nmatch read("x") {\n    .Ok(n) -> println("${n}"),\n    .Err(why) -> println(why),\n}
PROGRAMS
}

# The compiler's sources in the tree given, as one word.
sources_in() (
    cd "$1" && listed=$(git ls-files -s | sh tools/compiler-sources.sh filter-git .) && [ -n "$listed" ] || exit 1
    printf '%s\n' "$listed" | git hash-object --stdin
)

# `tools/wisp2-client.sh` by the words given, begun again while no runner takes it up, or the one that did has not the compiler yet, and no
# later landing has another compiler made.
asked() {
    till=$(($(date +%s) + ASKS_S))
    while :; do
        # a landing after this one that left the compiler as it is has it on the runners under its own commit
        same=
        [ "$(sources_in "$main")" != "$sources" ] || same=$(git -C "$main" rev-parse HEAD)
        WISP2_SAME_AS=$same sh tools/wisp2-client.sh "$@"
        ended=$?
        [ "$ended" = 69 ] && [ "$(date +%s)" -lt "$till" ] || return "$ended"
        [ "$(sources_in "$main")" = "$sources" ] || { said "a later landing has its own made"; return "$ended"; }
        sleep "$BETWEEN_S"
    done
}

made() {
    commit=$(git rev-parse HEAD) || stop "this is no tree of a commit"
    sources=$(sources_in .) || stop "its sources cannot be read"
    if grep -q " $sources " "$kept" 2>/dev/null; then said "it is of these sources already, or was taken back"; exit 0; fi
    if [ "$(cut -d' ' -f2 "$next/made-by" 2>/dev/null)" != "$sources" ]; then
        roomy
        at=$scratch/made; mkdir "$at"
        asked compiler "$store" "$at" "$commit" $(sh tools/compiler-sources.sh roots .) packages/std-link/start tools/compiler-sources.sh || exit 1
        tried "$at/avra3" || stop "it does not build here what it is to"
        printf '%s %s %s %s\n' "$commit" "$sources" "$(sum_of "$at/avra3")" "$(cat "$at/made-by")" >"$at/line" && mv "$at/line" "$at/made-by"
        rm -rf "$next" && mkdir -p "${next%/*}" && copied "$at/avra3" "$scratch/avra3" && mkdir "$next" && mv "$scratch/avra3" "$next/avra3" && mv "$at/made-by" "$next/made-by" || stop "it could not be put beside the one that stands"
    fi
    clients_ready
    [ -e "$kept" ] && [ "$(tail -n 1 "$kept" | cut -d' ' -f1)" = laid ] && [ "$(grep -c '^laid ' "$kept")" -ge "$BY_HAND" ] && lay && return
    said "that of $commit stands ready, its client with it. Lay it by: sh $main/tools/mac-compiler.sh lay $main"
}

# The main checkout's client by what is to be laid, and every lane's at work that takes the main checkout's compiler and has one now.
clients_ready() {
    key=$(key_by "$main" "$next/avra3") && [ ${#key} = 40 ] || stop "the main checkout's shim names no client for it"
    if ! client_of "$key"; then
        mkdir -p "$clients" "$scratch/client"
        (cd "$main" && by=$next/avra3 && . "$scratch/shim" && asked laid "$store" "$scratch/client" $(source_paths)) && client_put "$scratch/client" "$key" || stop "its client was not made"
    fi
    git -C "$main" worktree list --porcelain | sed -n 's/^worktree //p' | while IFS= read -r t; do
        [ -f "$t/wisp2" ] && [ ! -x "$t/packages/avra3/build/avra3" ] || continue
        [ -n "$(find "$t/build/remote" -maxdepth 0 -mmin -$((LANES_AT_WORK_H * 60)) 2>/dev/null)" ] || continue
        was=$(key_by "$t" "$stands" 2>/dev/null) && client_of "$was" || continue
        to=$(key_by "$t" "$next/avra3" 2>/dev/null) && [ ${#to} = 40 ] && [ ! -e "$clients/$to" ] || continue
        mkdir -p "$scratch/lane" && rm -f "$scratch/lane/wisp2" && copied "$clients/$was/wisp2" "$scratch/lane/wisp2" &&
            { cat "$clients/$was/made-by" 2>/dev/null; echo "carried from $was"; } >"$scratch/lane/made-by" && client_put "$scratch/lane" "$to" || said "$t is left without its client"
    done
}

# Those kept beside the one that stands, the last laid first: each is named by when it was set aside.
befores() { ls -r "$stands".before-* 2>/dev/null; }

lay() {
    [ -x "$next/avra3" ] || stop "none stands ready"
    read -r commit sources sum _ <"$next/made-by"
    [ "$(sum_of "$next/avra3")" = "$sum" ] || stop "what stands ready is not what was made"
    trunk=$(git -C "$main" rev-parse HEAD) && git -C "$main" merge-base --is-ancestor "$commit" "$trunk" 2>/dev/null || stop "$commit is not on the trunk"
    roomy
    at_work=$(lsof -t +d "${stands%/*}" 2>/dev/null | sort -u | wc -l | tr -d ' ')
    [ "$at_work" = 0 ] || stop "$at_work at work by the compiler that stands, or on it: the next landing lays it"
    client_of "$(key_by "$main" "$next/avra3")" || stop "the main checkout's client by it does not stand"
    if [ -e "$stands" ]; then
        old=$stands.before-$(date +%Y%m%d-%H%M%S)-$$
        copied "$stands" "$old" && cmp -s "$stands" "$old" || stop "the one that stands could not be kept beside"
    fi
    mv -f "$next/avra3" "$stands" && printf 'laid %s\n' "$(cat "$next/made-by")" >>"$kept" || stop "it could not be moved to its place; what stands is as it was"
    rm -rf "$next"
    befores | tail -n +3 | while IFS= read -r f; do rm -f "$f"; done
    "$stands" --version >/dev/null 2>&1 || { said "THE ONE LAID DOES NOT START"; back; exit 1; }
    said "laid, that of $commit. To go back: sh $main/tools/mac-compiler.sh back $main"
}

back() {
    old=$(befores | head -n 1)
    [ -n "$old" ] || stop "none before it is kept"
    mv -f "$old" "$stands" && printf 'back %s\n' "$(tail -n 1 "$kept" | cut -d' ' -f2-)" >>"$kept" && said "the one before stands again"
}

turn_taken "$store/mac-compiler.lock" 900 || stop "another landing has been making it for 15 minutes"
trap 'rm -rf "$scratch"; turn_over "$store/mac-compiler.lock"' EXIT
"$word"
