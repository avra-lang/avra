#!/bin/sh
# THE VOUCH, WITNESSED (@std/program's vouch.av): a cold check of the cli, over a machine store that
# holds only the toolchain's laid std answers, stands records by the vouch; a fn added to a cli file
# then stands fewer by it than that cold check did, since the frontier the cold check kept holds what
# stood by the vouch; and after a cold check as the warm-edit matrix runs one, a std file edited and
# then put back each recheck no more with the vouch than where it was set aside from the cold check
# on, and the check finds the same. A TWIN of the compiler (`<twin>`: its queries' code laid out as
# this one's, built otherwise — the census compiler is one) stands records by the answers this one
# laid, and a compiler whose code, shapes or runtime moved (`<other>`) stands none by them. A std file
# broken after the cold check is read again by the warm check over the store it kept, which finds the
# break, and so is a std file ADDED after it, which the directory's listing must show: an input an
# answer that stood by the vouch read — a source text or a listing — is kept as an input, proved
# before anything stands on it. The
# answers are laid beside the compiler first where they aren't (std_answers.sh, keyed, so laid ones
# stand; its scratch beside them, since it links into them), and taken away after where none stood
# before.
#   sh tools/witness_program_vouch.sh [<avra> [<twin> [<other>]]]
. "$(dirname "$0")/lib/scratch.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
avra=${1:-build/avra}
twin=${2:-}
other=${3:-}
for c in "$avra" $twin $other; do [ -x "$c" ] || { echo "witness_program_vouch: no compiler at $c"; exit 1; }; done
laid_before=$([ -e build/answers ] && echo yes || echo no)
unlay() { [ "$laid_before" = yes ] || rm -rf build/answers; }
scratch_also unlay
TMPDIR="$root/build" STD_ANSWERS_COMPILER=1 STD_ANSWERS_REFUSED=skip sh tools/std_answers.sh "$root/$avra" "$root/packages" "$root/build/answers" > /dev/null ||
    { echo "witness_program_vouch: the std answers were not laid beside $avra"; exit 1; }
edited=packages/std-text/src/text.av
added=packages/cli/src/commands/cache.av
scratch_dir work
cp "$edited" "$work/kept.av"
cp "$added" "$work/kept_added.av"
fresh=packages/std-text/src/vouch_witness_fresh.av
put_back() { cp "$work/kept.av" "$edited"; cp "$work/kept_added.av" "$added"; rm -f "$fresh"; }
scratch_also put_back
# a check of the cli from an empty package store over a machine store a first such check filled, so
# the main process stands what it reuses (a first check's work-ahead processes stand theirs, uncounted):
# its findings to `$1.out`, how many records stood by the vouch on stdout; by `$2`, else `$avra`
checked() {
    by=${2:-$avra}
    mkdir -p "$work/$1.machine"
    for pass in first counted; do
        [ ! -d packages/cli/.avra-cache ] || mv packages/cli/.avra-cache "$work/$1.$pass.store"
        AVRA_PROGRAM_NET=0 AVRA_MACHINE_STORE_DIR="$work/$1.machine" "$by" check --counts packages/cli > "$work/$1.out" 2> "$work/$1.err"
    done
    sed -n 's/^vouch: \([0-9][0-9]*\) records stood by the vouch.*/\1/p' "$work/$1.err" | tail -1
}
# the check of `$1` run again over the stores it left, a fn added to a cli file: how many records stood
# by the vouch
warm_added() {
    printf '\nfn vouch_witness_added() -> int { 3 }\n' >> "$added"
    AVRA_PROGRAM_NET=0 AVRA_MACHINE_STORE_DIR="$work/$1.machine" "$avra" check --counts packages/cli > /dev/null 2> "$work/$1.added.err"
    cp "$work/kept_added.av" "$added"
    sed -n 's/^vouch: \([0-9][0-9]*\) records stood by the vouch.*/\1/p' "$work/$1.added.err" | tail -1
}
fails=0
check() { # <got> <want> <claim>
    if [ "$1" = "$2" ]; then echo "witness_program_vouch: ok — $3"; else echo "witness_program_vouch: FAIL — $3 (got $1, want $2)"; fails=$((fails + 1)); fi
}
held=$(checked held)
check "$([ "${held:-0}" -gt 0 ] && echo stood || echo none)" stood "an unchanged tree stands records by the vouch (${held:-0}; none where build/answers holds another compiler's answers — \`make avra\` lays this one's)"
if [ -n "$twin" ]; then
    twinned=$(checked twin "$twin")
    check "$([ "${twinned:-0}" -gt 0 ] && echo stood || echo none)" stood "a twin of the compiler stands records by the answers it laid (${twinned:-0})"
fi
if [ -n "$other" ]; then
    moved=$(checked other "$other")
    check "${moved:-0}" 0 "a compiler whose code, shapes or runtime moved stands none by them"
fi
# a check of the cli as the warm-edit matrix runs one (tools/cost.sh's `cell`): one core, the machine
# store under `$1`'s cache, the package's store beside it; its rechecks, summed over its passes, on stdout
cell() { # <name> <findings>
    mkdir -p "$work/$1.cache/home"
    HOME="$work/$1.cache/home" AVRA_CACHE_DIR="$work/$1.cache" AVRA_MACHINE_STORE=1 AVRA_WORK_AHEAD_OFF=1 AVRA_PROGRAM_NET=0 AVRA_STORE_KEPT_HERE=1 \
        "$avra" check --passes --passes-rows packages/cli > "$2" 2> "$work/$1.cell.err"
    awk '/^pass-row/ { n += $6 } END { print n + 0 }' "$work/$1.cell.err"
}
# with the vouch or with it set aside (`$1`), the matrix's cold check, then a std file edited, then put
# back: the edit's and the back's rechecks as `<edit> <back>`, the edited check's findings to `$1.std.out`
std_and_back() {
    rm -rf packages/cli/.avra-cache "$work/$1.cache"
    cell "$1" /dev/null > /dev/null
    awk -v from="$std_line" '$0 == from { print "    let room = width - cells(s)"; print "    s + repeat(\" \", room)"; next } { print }' "$work/kept.av" > "$edited"
    edit=$(cell "$1" "$work/$1.std.out")
    put_back
    echo "$edit $(cell "$1" /dev/null)"
}
std_line='    s + repeat(" ", width - cells(s))'
grep -qxF "$std_line" "$edited" || { echo "witness_program_vouch: the std edit's line is gone from $edited"; exit 1; }
after=$(warm_added held)
check "$([ "${after:-${held:-0}}" -lt "${held:-0}" ] && echo fewer || echo more)" fewer "a fn added to a cli file stands fewer records by the vouch than the cold check did (${after:-?} against ${held:-0}): the frontier holds what stood by it"
# the check of `$1` run again over the stores it left, a std file broken: how many times it names the
# break (an input no process read, kept as any other answer, stands unproved and names it none)
warm_broken() {
    printf '\nfn vouch_witness_broken( {\n' >> "$edited"
    AVRA_PROGRAM_NET=0 AVRA_MACHINE_STORE_DIR="$work/$1.machine" "$avra" check packages/cli > "$work/$1.broken.out" 2>&1
    put_back
    grep -c 'vouch_witness_broken' "$work/$1.broken.out"
}
broken=$(warm_broken held)
check "$([ "${broken:-0}" -gt 0 ] && echo found || echo missed)" found "a std file broken after the cold check is found by the warm check over its store (${broken:-0} mention(s)): a vouched answer's inputs are proved"
# the check of `$1` run again over the stores it left, a broken std file added: how many times it names
# it (a listing kept as any other answer stands unproved and lists it never)
warm_fresh() {
    printf 'fn vouch_witness_fresh( {\n' > "$fresh"
    AVRA_PROGRAM_NET=0 AVRA_MACHINE_STORE_DIR="$work/$1.machine" "$avra" check packages/cli > "$work/$1.fresh.out" 2>&1
    put_back
    grep -c 'vouch_witness_fresh' "$work/$1.fresh.out"
}
fresh_found=$(warm_fresh held)
check "$([ "${fresh_found:-0}" -gt 0 ] && echo found || echo missed)" found "a broken std file added after the cold check is found by the warm check over its store (${fresh_found:-0} mention(s)): a vouched answer's listings are proved"
set -- $(std_and_back vouched)
vouched_std=${1:-?} vouched_back=${2:-?}
mkdir -p "$work/aside"
unhide() { for v in "$work"/aside/vouch-*; do [ ! -e "$v" ] || mv "$v" build/answers/; done; }
scratch_also unhide
for v in build/answers/vouch-*; do mv "$v" "$work/aside/"; done
set -- $(std_and_back bare)
unhide
bare_std=${1:-?} bare_back=${2:-?}
check "$([ "$vouched_std" -le "$bare_std" ] 2> /dev/null && echo no-more || echo more)" no-more "a std file edited rechecks no more with the vouch than without it ($vouched_std against $bare_std): the vouch goes for what read the edit, and only that"
check "$([ "$vouched_back" -le "$bare_back" ] 2> /dev/null && echo no-more || echo more)" no-more "the std file put back rechecks no more with the vouch than without it ($vouched_back against $bare_back)"
check "$(cmp -s "$work/vouched.std.out" "$work/bare.std.out" && echo same || echo apart)" same "the check finds the same either way"
[ "$fails" = 0 ] || exit 1
