#!/bin/sh
# THE TOOLCHAIN'S STD ANSWERS SERVE A PROGRAM'S FIRST CHECK, AND NEVER WRONGLY. A toolchain is laid
# out as `make install` lays one (bin/avra, lib/avra/std, lib/avra/answers), shipping the answers its
# compiler keeps over @std/text, and a program over @std/text is checked against it:
#   (1) on a fresh machine, the shipped packs are laid in, and the check says what a check with no
#       machine store says, its own store holding less than half of what that one's does;
#   (2) two first checks at once on one fresh machine both say it, and leave every pack whole and
#       no draft behind;
#   (3) a compiler of other bytes and the same queries lays the shipped answers in and says the same;
#   (4) a machine store that can't stand, or a disk too small for the packs (where this machine can
#       mount one), costs one line on stderr and nothing else: the check says what it says without;
#   (5) the install's verdict stands only for the std it judged: an installed std file edited to a
#       type error is judged again, and the program's check refuses it.
#   (6) answers whose key is unmoved but a file of which is gone are made again, whole;
#   (7) a set laid beside the answers (a census) and taken back takes back what it laid and nothing
#       of theirs, and a check after it stands by the vouch.
#   sh tools/std_answers_attack.sh [compiler]     (default build/avra-try)
. "$(dirname "$0")/lib/scratch.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
avra=$(cd "$(dirname "${1:-$root/build/avra-try}")" && pwd)/$(basename "${1:-$root/build/avra-try}")
scratch_dir w
mounted=""
scratch_also '[ -n "$mounted" ] && umount "$mounted" 2>/dev/null; find "$w" -delete 2>/dev/null || :'
export AVRA_PROGRAM_NET=0
unset AVRA_MACHINE_STORE AVRA_MACHINE_STORE_DIR
fail() { echo "std_answers_attack: $*"; exit 1; }
held() { echo "std_answers_attack: $*"; }

tc="$w/tc"
mkdir -p "$tc/bin" "$tc/lib/avra"
cp "$avra" "$tc/bin/avra"
# the toolchain's std: the tree's, its @std/text a copy of its own, which (5) edits
mkdir -p "$tc/lib/avra/std"
for d in "$root"/packages/std-*; do ln -s "$d" "$tc/lib/avra/std/$(basename "$d")"; done
text_std="$tc/lib/avra/std/std-text"
find "$text_std" -maxdepth 0 -type l -delete
cp -R "$root/packages/std-text" "$text_std"
find "$text_std" -name .avra-cache -prune -exec find {} -delete \;
sh "$root/tools/std_answers.sh" "$tc/bin/avra" "$tc/lib/avra/std" "$tc/lib/avra/answers" std-text std-prelude std-meta >/dev/null ||
    fail "the toolchain's answers were not made"
shipped=$(ls "$tc/lib/avra/answers" | grep -c '^pack-')
[ "$shipped" -gt 0 ] || fail "the toolchain ships no pack"

mkdir -p "$w/p/src"
printf '[package]\nname = "texted"\nversion = "0.0.1"\n' > "$w/p/avra.toml"
printf 'use @std.text.{parse_int}\n\nfn n() -> int { parse_int("41") ?? 0 }\nn()\n' > "$w/p/src/main.av"
# `checked <compiler> <cache> <said> [env…]`: the program (`$at`, else `$w/p`) checked cold in its
# own store, under the machine cache `<cache>`; stdout to `<said>`, stderr to `<said>.err`, the exit
# after stdout, its path said as `<p>`
checked() {
    c=$1; cache=$2; said=$3; shift 3
    dir=${at:-$w/p}
    find "$dir" -name .avra-cache -prune -exec find {} -delete \;
    env AVRA_CACHE_DIR="$cache" "$@" "$c" check "$dir" > "$said.raw" 2> "$said.err"
    code=$?
    sed "s#$dir#<p>#g" "$said.raw" > "$said"
    echo "exit $code" >> "$said"
}

checked "$tc/bin/avra" "$w/none" "$w/cold" AVRA_MACHINE_STORE=0
# what a fresh machine store gains when the toolchain ships nothing
mkdir -p "$w/bare/bin" "$w/bare/lib/avra"
cp "$avra" "$w/bare/bin/avra"
ln -s "$root/packages" "$w/bare/lib/avra/std"
checked "$w/bare/bin/avra" "$w/m0" "$w/unshipped"
cmp -s "$w/cold" "$w/unshipped" || fail "a check with nothing shipped says otherwise: $(cat "$w/unshipped")"
unshipped_kb=$(du -sk "$w/m0/tapes" | cut -f1)

# (1)
checked "$tc/bin/avra" "$w/m1" "$w/laid"
cmp -s "$w/cold" "$w/laid" || fail "(1) the check over the laid-in answers says otherwise: $(cat "$w/laid" "$w/laid.err")"
[ ! -s "$w/laid.err" ] || fail "(1) a first check said: $(cat "$w/laid.err")"
shipped_kb=$(du -sk "$tc/lib/avra/answers" | cut -f1)
gained_kb=$(($(du -sk "$w/m1/tapes" | cut -f1) - shipped_kb))
[ $((gained_kb * 2)) -lt "$unshipped_kb" ] ||
    fail "(1) the machine store gained ${gained_kb} KB past the ${shipped_kb} KB laid in, against ${unshipped_kb} KB with nothing shipped: the shipped answers didn't serve"
held "(1) laid in on a fresh machine: the same words, ${gained_kb} KB worked out past the ${shipped_kb} KB laid in, against ${unshipped_kb} KB with nothing shipped"

# (2)
for k in 1 2; do cp -R "$w/p" "$w/p$k"; done
for k in 1 2; do (at="$w/p$k" checked "$tc/bin/avra" "$w/m2" "$w/race$k") & done
wait
for k in 1 2; do cmp -s "$w/cold" "$w/race$k" || fail "(2) racer $k says otherwise: $(cat "$w/race$k" "$w/race$k.err")"; done
ls "$w/m2/tapes" | grep -q 'draft$' && fail "(2) a draft is left: $(ls "$w/m2/tapes")"
for n in $(ls "$tc/lib/avra/answers"); do cmp -s "$tc/lib/avra/answers/$n" "$w/m2/tapes/$n" || [ ! -e "$w/m2/tapes/$n" ] || fail "(2) pack $n lies torn"; done
held "(2) two first checks at once: the same words, no draft, every pack whole"

# (3)
cp "$avra" "$w/other-avra"
printf 'another print' >> "$w/other-avra"
mkdir -p "$w/tc2/bin" "$w/tc2/lib/avra"
cp "$w/other-avra" "$w/tc2/bin/avra"
ln -s "$root/packages" "$w/tc2/lib/avra/std"
ln -s "$tc/lib/avra/answers" "$w/tc2/lib/avra/answers"
checked "$w/tc2/bin/avra" "$w/m3" "$w/other"
cmp -s "$w/cold" "$w/other" || fail "(3) the other compiler says otherwise: $(cat "$w/other" "$w/other.err")"
laid3=0
for n in $(ls "$tc/lib/avra/answers"); do [ ! -e "$w/m3/tapes/$n" ] || laid3=$((laid3 + 1)); done
[ "$laid3" -gt 0 ] || fail "(3) a compiler of other bytes and the same queries laid nothing in"
held "(3) a compiler of other bytes and the same queries: the same words, $laid3 pack(s) laid in"

# (4)
touch "$w/a-file"
checked "$tc/bin/avra" "$w/m4" "$w/unstood" AVRA_MACHINE_STORE_DIR="$w/a-file/tapes"
cmp -s "$w/cold" "$w/unstood" || fail "(4) a check whose machine store can't stand says otherwise: $(cat "$w/unstood")"
[ "$(wc -l < "$w/unstood.err")" -eq 1 ] && grep -q "can't stand" "$w/unstood.err" ||
    fail "(4) a machine store that can't stand is said otherwise: $(cat "$w/unstood.err")"
held "(4) a machine store that can't stand: one line, the same words"
mkdir -p "$w/tiny"
if mount -t tmpfs -o size=64k tmpfs "$w/tiny" 2>/dev/null; then
    mounted="$w/tiny"
    checked "$tc/bin/avra" "$w/m5" "$w/full" AVRA_MACHINE_STORE_DIR="$w/tiny/tapes"
    cmp -s "$w/cold" "$w/full" || fail "(4) a check on a full disk says otherwise: $(cat "$w/full")"
    [ "$(grep -c "couldn't be laid" "$w/full.err")" -eq 1 ] || fail "(4) a full disk is said otherwise: $(cat "$w/full.err")"
    held "(4) a disk too small for the packs: one line, the same words"
else
    held "(4) a full disk: not attacked, this machine mounts no small disk"
fi
# (6)
ans="$tc/lib/avra/answers"
remade() { sh "$root/tools/std_answers.sh" "$tc/bin/avra" "$tc/lib/avra/std" "$ans" std-text std-prelude std-meta 2>&1; }
case "$(remade)" in *unchanged*) ;; *) fail "(6) answers standing whole were not taken as they stood" ;; esac
vouch=$(ls "$ans" | grep '^vouch-')
[ -n "$vouch" ] || fail "(6) the toolchain ships no vouch"
rm -f "$ans/$vouch"
case "$(remade)" in *unchanged*) fail "(6) answers missing their vouch stood as unchanged" ;; esac
[ -f "$ans/$vouch" ] || fail "(6) the vouch was not made again"
held "(6) the answers' vouch gone under an unmoved key: made again"
# (7)
whole=$(ls "$ans")
cp -R "$ans" "$w/twin"
sh "$root/tools/std_answers.sh" --lay "$w/twin" "$ans" "$w/laid-in"
[ ! -s "$w/laid-in" ] || fail "(7) a set of the same names laid over the answers: $(cat "$w/laid-in")"
sh "$root/tools/std_answers.sh" --unlay "$w/laid-in" "$ans"
[ "$(ls "$ans")" = "$whole" ] || fail "(7) a set of the same names taken back took the answers' own"
mkdir -p "$w/beside"
ln "$ans/$vouch" "$w/beside/vouch-laid-beside"
sh "$root/tools/std_answers.sh" --lay "$w/beside" "$ans" "$w/laid-in"
[ -f "$ans/vouch-laid-beside" ] || fail "(7) a set of other names was not laid beside the answers"
sh "$root/tools/std_answers.sh" --unlay "$w/laid-in" "$ans"
[ "$(ls "$ans")" = "$whole" ] || fail "(7) a set of other names taken back left the answers otherwise: $(ls "$ans")"
find "$w/p" -name .avra-cache -prune -exec find {} -delete \;
stood=$(AVRA_CACHE_DIR="$w/m7" "$tc/bin/avra" check --counts "$w/p" 2>&1 | sed -n 's/^vouch: \([0-9]*\) records stood by the vouch.*/\1/p')
[ "${stood:-0}" -gt 0 ] || fail "(7) after a set was laid beside the answers and taken back, no record stood by the vouch"
held "(7) a set laid beside the answers and taken back: theirs alone, and $stood records stand by the vouch after"
# (5)
src=$(ls "$tc/lib/avra/std/std-text/src"/*.av | head -1)
printf '\nexport fn broken_by_the_attack() -> int { "text" }\n' >> "$src"
checked "$tc/bin/avra" "$w/m1" "$w/edited"
grep -q '^exit 1$' "$w/edited" && grep -q 'type.mismatch' "$w/edited" ||
    fail "(5) an edited std file standing on the install's verdict: $(cat "$w/edited" "$w/edited.err")"
held "(5) an installed std file edited to a type error: judged again, the check refuses it"
echo "std_answers_attack: held"
