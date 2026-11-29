#!/bin/sh
# THE PROGRAM LAYER REFUSES WHAT THE OLD PATH REFUSED, IN ITS WORDS, AND BUILDS WHAT IT BUILT. The old
# path's last word on each case is frozen in the case: it was asked once, at cbc437f4, before its
# deletion, and every expectation below is what it said then (a case it never judged holds the
# program layer's, for the reason its `layer-only` file gives). Each case under
# tools/program-refusals/ is a package of its own, built on the program layer:
#   refuses.expected — the source must be refused: the build exits 1, and what it says, its warnings
#     aside, is exactly this text;
#   prints.expected — the source must not be refused: the program layer builds it, and what the
#     product prints is exactly this text;
#   target — a case for another target, its triple: it is BUILT for that target, the build's
#     refusal is its words, and a printing case's module runs under node (`tools/run_wasm.mjs`); on a
#     machine with no toolchain for the target, the build refuses in the toolchain's words, exit 2,
#     and the case is said untooled, neither held nor failed;
#   warns.expected — beside either: the build's warnings, their first lines in the order said, are
#     exactly this text; an empty one says no warning is said;
#   differs.why — the program layer is known to differ from the expectation, for the reason written
#     there: it is said and not failed while it differs, and FAILS once it holds, until the file is
#     taken away;
#   layer-only — the old path's words were no law of the language's, for the reason written there:
#     the expectation is the program layer's.
# Every case is copied to a directory of its own with no store, and the run's cases share ONE machine
# store, so what every case reaches (the std it stands on) is worked out once a run, not once a case.
# THE COLD LAW, KEPT AS A SAMPLE: one case in 16, chosen by HEAD's sha so the sample rotates every
# commit, is judged again cold — copied afresh, a machine store of its own, nothing shared — and must
# say byte for byte what it said over the shared store, its build's words, its exit and its product's
# print; one that says otherwise fails the run, named. So every judgement is cold on some gate, and the
# shared store is witnessed on every one. A path into a copy is said as `<case>`.
# EACH BUILD IS THE NEEDS WITNESS'S TOO: it writes the package's needs verdict (`build --needs-to`,
# what `tapes --needs` says over the same program), and a case whose items stand apart fails here —
# so a case is built once, and tools/witness_program_needs.sh judges the packages alone. Prints each
# failing case with what differs, then the counts; exits 1 on any failure. With PIN=1, a case holding neither
# expectation is first given the program layer's: its build's words where it refuses, else what its
# product prints.
#   sh tools/witness_program_refusal.sh [compiler] [case…]   (default build/avra-try, every case)
#   sh tools/witness_program_refusal.sh --known   (each case known to differ, and why; runs nothing)
#   sh tools/witness_program_refusal.sh --cases   (each case's name, one a line, as the gate deals them)
# A case is a directory holding its `avra.toml` (tools/lib/cases.sh); one that holds none is no case.
# Every case run, each such directory is named; one named on the command line is refused.
. "$(dirname "$0")/lib/scratch.sh"
set -u
# each build is one case and its words are compared, so it takes no compile slot and no share of the memory pool: a queue notice is no word of the case's
export AVRA_MAX_COMPILES=0 AVRA_MEM_POOL_MB=0
# a store is copied, counted or emptied here between builds, so each build saves its own before it answers
export AVRA_STORE_KEPT_HERE=1
root=$(cd "$(dirname "$0")/.." && pwd)
cases_dir="$root/tools/program-refusals"
# the node a wasm case's module runs under: NODE, else /opt/node24's, else the PATH's
node=${NODE:-$( [ -x /opt/node24/bin/node ] && echo /opt/node24/bin/node || echo node )}

. "$root/tools/lib/cases.sh"
# every case, by name
cases() { cases_in "$cases_dir"; }

if [ "${1:-}" = --cases ]; then
    cases
    exit 0
fi

if [ "${1:-}" = --known ]; then
    n=0
    for name in $(cases); do
        [ -e "$cases_dir/$name/differs.why" ] || continue
        echo "$name: $(head -1 "$cases_dir/$name/differs.why")"
        n=$((n + 1))
    done
    echo "witness_program_refusal: $n of $(cases | wc -l | tr -d ' ') cases known to differ"
    exit 0
fi
avra=${1:-build/avra-try}
case $avra in /*) ;; *) avra="$root/$avra" ;; esac
[ -x "$avra" ] || { echo "witness_program_refusal: no compiler at $avra" >&2; exit 1; }
[ $# -gt 0 ] && shift
scratch_dir tmp

# what one run of the case `$1` said, its warnings aside, its copy's path said as `<case>`: a blank
# line is said only before what is kept, so a warning goes with the line that parts it from the rest
said() {
    sed "s#$tmp/$1#<case>#g" "$tmp/$1.$2" |
        awk '/^warning\[/ { warned = 1; next }
            warned { if ($0 == "") warned = 0; next }
            $0 == "" { gap = gap + 1; next }
            { while (gap > 0) { print ""; gap = gap - 1 } print }'
}

# whether the case `$1` holds on the program layer: 3 where it does, 1 with what differs said on
# stderr where it doesn't, and 2 where its `target` has no toolchain on this machine (the build
# refuses in the toolchain's words, exit 2). A case for a target is built through the same door,
# `build --target`, and its module runs under node (`tools/run_wasm.mjs`). With PIN=1 a case holding
# neither expectation is first given the program layer's.
judged_alone() {
    name=$1
    from="$cases_dir/$name"
    (cd "$tmp/$name" && AVRA_PROGRAM=1 AVRA_PROGRAM_NET=0 "$avra" build ${target:+--target "$target"} --needs-to "$tmp/$name.needs" . >"$tmp/$name.new" 2>&1)
    new=$?
    said "$name" new >"$tmp/$name.new.said"
    if [ -n "$target" ] && [ "$new" = 2 ]; then
        # an untooled build stops before it judges, so the case's needs verdict is asked alone
        (cd "$tmp/$name" && AVRA_PROGRAM_NET=0 "$avra" tapes --needs . 2>/dev/null | grep -E '^(apart|needs):' >"$tmp/$name.needs")
        needs_held "$name" || return 1
        return 2
    fi
    needs_held "$name" || return 1
    if [ "${PIN:-}" = 1 ] && [ ! -e "$from/refuses.expected" ] && [ ! -e "$from/prints.expected" ]; then
        if [ "$new" = 1 ]; then
            cp "$tmp/$name.new.said" "$from/refuses.expected"
        elif [ -n "$target" ]; then
            (cd "$tmp/$name" && "$node" --no-warnings "$root/tools/run_wasm.mjs" src/main.wasm >"$from/prints.expected" 2>/dev/null)
        else
            "$tmp/$name/src/main" >"$from/prints.expected" 2>/dev/null
        fi
    fi
    if [ -e "$from/warns.expected" ]; then
        grep '^warning\[' "$tmp/$name.new" | cmp -s - "$from/warns.expected" || {
            echo "$name: the program layer's warnings differ from warns.expected" >&2
            grep '^warning\[' "$tmp/$name.new" | diff "$from/warns.expected" - >&2
            return 1
        }
    fi
    if [ -e "$from/refuses.expected" ]; then
        [ "$new" = 1 ] || { echo "$name: the program layer's build exited $new, not 1" >&2; cat "$tmp/$name.new.said" >&2; return 1; }
        cmp -s "$tmp/$name.new.said" "$from/refuses.expected" || {
            echo "$name: the program layer's words differ from refuses.expected" >&2
            diff "$from/refuses.expected" "$tmp/$name.new.said" >&2
            return 1
        }
        return 3
    fi
    [ "$new" = 0 ] || { echo "$name: the program layer refused it ($new)" >&2; cat "$tmp/$name.new.said" >&2; return 1; }
    if [ -n "$target" ]; then
        (cd "$tmp/$name" && "$node" --no-warnings "$root/tools/run_wasm.mjs" src/main.wasm) >"$tmp/$name.ran" 2>&1 || { echo "$name: its module failed" >&2; cat "$tmp/$name.ran" >&2; return 1; }
    else
        "$tmp/$name/src/main" >"$tmp/$name.ran" 2>&1 || { echo "$name: its product failed" >&2; cat "$tmp/$name.ran" >&2; return 1; }
    fi
    cmp -s "$tmp/$name.ran" "$from/prints.expected" || {
        echo "$name: its product printed otherwise" >&2
        diff "$from/prints.expected" "$tmp/$name.ran" >&2
        return 1
    }
    return 3
}

# whether the needs verdict the build of the case `$1` wrote holds: no law skipped by the kinds it
# needs finds anything in any of its items; what stands apart, or a verdict unwritten, said on stderr
# in the needs witness's words
needs_held() {
    verdict="$tmp/$1.needs"
    said_needs=$(grep '^needs:' "$verdict" 2>/dev/null | tail -1)
    if [ -z "$said_needs" ]; then
        echo "$1: no needs verdict written" >&2
        return 1
    fi
    grep -q '^apart:' "$verdict" || return 0
    echo "$1: ${said_needs#needs: }" >&2
    grep '^apart:' "$verdict" >&2
    return 1
}

# whether the case `$1` holds on the program layer, against the expectation it holds: 3 where it
# does, 2 where its `target` has no toolchain here, else 1 with what differs said on stderr
judged() {
    name=$1
    from="$cases_dir/$name"
    cp -R "$from" "$tmp/$name"
    find "$tmp/$name" -name .avra-cache -prune -exec find {} -delete \;
    export AVRA_CACHE_DIR="$tmp/machine"
    target=$(cat "$from/target" 2>/dev/null || true)
    judged_alone "$name"
    warm=$?
    sampled "$name" || return $warm
    cold_agrees "$name" "$warm" || return 4
    return $warm
}

# whether the case `$1` is in this run's cold sample: one case in 16, chosen by HEAD's sha, so the
# sample rotates every commit and every case is judged cold on some gate
sampled() {
    [ $(( $(printf '%s %s' "$head" "$1" | cksum | cut -d' ' -f1) % 16 )) = 0 ]
}

# what the run `$2` (`new`, the build; `ran`, the product) of the case `$1` under `$3` said, its copy's
# path said as `<case>`
plain() { [ ! -e "$3/$1.$2" ] || sed "s#$3/$1#<case>#g" "$3/$1.$2"; }

# whether the case `$1`, judged again cold — copied afresh, a machine store of its own, nothing
# shared — said byte for byte what its warm judgement `$2` said; what differs is said on stderr
cold_agrees() {
    warm_tmp=$tmp
    tmp="$warm_tmp/cold"
    mkdir -p "$tmp/$1.machine"
    cp -R "$cases_dir/$1" "$tmp/$1"
    find "$tmp/$1" -name .avra-cache -prune -exec find {} -delete \;
    AVRA_CACHE_DIR="$tmp/$1.machine" PIN= judged_alone "$1" 2>/dev/null
    cold=$?
    tmp=$warm_tmp
    agreed=1
    [ "$cold" = "$2" ] || agreed=0
    for f in new ran; do
        plain "$1" "$f" "$tmp" > "$tmp/$1.$f.warm"
        plain "$1" "$f" "$tmp/cold" > "$tmp/$1.$f.cold"
        cmp -s "$tmp/$1.$f.warm" "$tmp/$1.$f.cold" || agreed=0
    done
    if [ "$agreed" = 1 ]; then cold_held=$((cold_held + 1)); return 0; fi
    echo "$1: judged cold, it said otherwise than over the shared store (warm $2, cold $cold)" >&2
    for f in new ran; do diff "$tmp/$1.$f.warm" "$tmp/$1.$f.cold" >&2; done
    return 1
}

held=0
cold_held=0
head=$(git -C "$root" rev-parse HEAD 2>/dev/null)
mkdir -p "$tmp/machine"
failed=0
if [ $# -gt 0 ]; then
    names=""
    for name in "$@"; do
        if [ -f "$cases_dir/$name/avra.toml" ]; then
            names="$names $name"
        else
            echo "$name: no case — tools/program-refusals/$name holds no avra.toml"
            failed=$((failed + 1))
        fi
    done
else
    names=$(cases)
    leftovers_in "$cases_dir" | sed 's/^/witness_program_refusal: leftover /'
fi
known=0
untooled=0
for name in $names; do
    why="$cases_dir/$name/differs.why"
    judged "$name" 2>"$tmp/$name.why"
    judgement=$?
    if [ "$judgement" = 4 ]; then
        cat "$tmp/$name.why"
        failed=$((failed + 1))
    elif [ "$judgement" = 3 ]; then
        if [ -e "$why" ]; then
            echo "$name: holds now, yet differs.why says it differs — take the file away"
            failed=$((failed + 1))
        else
            held=$((held + 1))
        fi
    elif [ "$judgement" = 2 ]; then
        echo "$name: untooled — no toolchain here for $(cat "$cases_dir/$name/target"); the build refuses in the toolchain's words"
        untooled=$((untooled + 1))
    elif [ -e "$why" ]; then
        echo "$name: known to differ — $(head -1 "$why")"
        known=$((known + 1))
    else
        cat "$tmp/$name.why"
        failed=$((failed + 1))
    fi
done
echo "witness_program_refusal: $held of $((held + failed + known)) cases hold, $known known to differ, $failed failing$([ "$untooled" = 0 ] || echo ", $untooled untooled"); $cold_held judged cold too, each agreeing with the shared store"
[ "$failed" = 0 ]
