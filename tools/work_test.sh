#!/bin/sh
# FIXTURES FOR tools/work: which compiler a tree is given. A scratch repository with its own origin, and `curl` a stub.
#
# `sh tools/work_test.sh` prints a summary; a non-zero exit is a failure.
. "$(dirname "$0")/lib/scratch.sh"
set -u

here="$(cd "$(dirname "$0")" && pwd)"
scratch_dir scratch
scratch=$(cd "$scratch" && pwd -P)
scratch_signals

. "$here/lib/checks.sh"

git init -q --bare "$scratch/origin.git"
git init -q -b main "$scratch/avra"
git -C "$scratch/avra" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
git -C "$scratch/avra" push -q "$scratch/origin.git" main

# ══ A NEW LANE'S LOCAL COMPILER: the one built from its tree, the nearest behind, or none
sl=$scratch/seedlab
git clone -q "$scratch/origin.git" "$sl/main" 2>/dev/null
mkdir -p "$sl/main/tools"
cp "$here/work" "$here/compiler_paths.sh" "$sl/main/tools/"
# tools/work sources the scratch helper beside it, so the copy stands beside one too
mkdir -p "$sl/main/tools/lib" && cp "$here/lib/scratch.sh" "$sl/main/tools/lib"/
slc() { git -C "$sl/main" -c user.name=t -c user.email=t@t "$@"; }
echo one > "$sl/main/Makefile"; slc add -A; slc commit -q -m one
old_at=$(slc rev-parse HEAD)
echo two > "$sl/main/Makefile"; slc commit -q -am two
slc update-ref refs/remotes/origin/main HEAD
slw="$sl/main/tools/work"
lane() { rm -rf "$sl/$1"; slc worktree prune; slc worktree add -q --detach "$sl/$1" "${2:-HEAD}"; }
holds() { lane held "${2:-HEAD}"; mkdir -p "$sl/held/build"; echo bin > "$sl/held/build/avra"; chmod +x "$sl/held/build/avra"; [ -z "$1" ] || echo "$1" > "$sl/held/build/.avra-built-from"; }
seeds() { lane fresh; (cd "$sl/main" && "$@" sh "$slw" seed-local "$sl/fresh") > "$scratch/out" 2>&1; [ -x "$sl/fresh/build/avra" ] && echo copied || echo none; }
holds ""
check "$(seeds env) $(grep -c 'starts with none' "$scratch/out")" "none 1" "work seed-local: a compiler that does not say what it was built from is never copied" "$scratch/out"
holds "$(sh "$slw" compiler-hash "$sl/main") edited"
check "$(seeds env) $(grep -c 'it is this tree.s' "$scratch/out")" "copied 1" "work seed-local: the compiler built from this tree's compiler source is taken, and said" "$scratch/out"
holds "somethingelse edited"
check "$(seeds env)" "none" "work seed-local: a compiler built from a lane's own edits is never copied" "$scratch/out"
holds "olderhash $old_at" "$old_at"
check "$(seeds env) $(grep -c '1 compiler commit(s) behind' "$scratch/out")" "copied 1" "work seed-local: failing that, the nearest behind origin/main is a start, and says how far" "$scratch/out"
check "$(seeds env AVRA_SEED_BEHIND=0) $(grep -c 'not copied' "$scratch/out")" "none 1" "work seed-local: one past the bound is refused with the distance, never copied" "$scratch/out"

# THE DEPOT: a stamped compiler kept after its worktree is gone is a start too (a Mac has no published one).
dp=$scratch/depot
mkdir -p "$dp/h1"
echo bin > "$dp/h1/avra"; chmod +x "$dp/h1/avra"; echo "olderhash $old_at" > "$dp/h1/.avra-built-from"
holds ""
check "$(seeds env AVRA_COMPILER_DEPOT="$dp") $(grep -c '1 compiler commit(s) behind' "$scratch/out")" "copied 1" "work seed-local: a stamped compiler in the depot is a start when no worktree holds one" "$scratch/out"
holds "somethingelse edited"
dp2=$scratch/depot2
check "$(seeds env AVRA_COMPILER_DEPOT="$dp2")" "none" "work seed-local: an empty depot and an edited worktree compiler start none" "$scratch/out"
# deposit keeps a clean tree's stamped compiler, never an edited one, and only the newest AVRA_DEPOT_KEEP
holds "hashA $old_at"
AVRA_COMPILER_DEPOT="$dp2" sh "$slw" deposit "$sl/held"
holds "hashB edited"
AVRA_COMPILER_DEPOT="$dp2" sh "$slw" deposit "$sl/held"
check "$(ls "$dp2" | tr '\n' ' ')" "hashA " "work deposit: a clean stamped compiler is kept, one built from edits is not" "$scratch/out"
sleep 1
holds "hashC $old_at"
AVRA_DEPOT_KEEP=1 AVRA_COMPILER_DEPOT="$dp2" sh "$slw" deposit "$sl/held"
check "$(ls "$dp2" | tr '\n' ' ')" "hashC " "work deposit: only the newest AVRA_DEPOT_KEEP entries stay" "$scratch/out"

# WISP'S KEY IS WHAT A BUILD READS: a clean package is keyed by git's index, so its key is the published one;
# an edit git does not hold, or a new file, moves the key and says so, so no binary of the older source is served.
tk=$scratch/tk
git init -q -b main "$tk"
mkdir -p "$tk/packages/wisp/src"
cp "$here/../wisp" "$tk/wisp"
# the shim sources the scratch helper beside it, so the copy stands beside one too
mkdir -p "$tk/tools/lib" && cp "$here/lib/scratch.sh" "$tk/tools/lib/"
echo '[package]' > "$tk/packages/wisp/avra.toml"; echo 'fn a() {}' > "$tk/packages/wisp/src/a.av"
git -C "$tk" add -A; git -C "$tk" -c user.name=t -c user.email=t@t commit -q -m wisp
tkey() { sh "$tk/wisp" --key 2> "$scratch/tk.err"; }
clean=$(tkey)
echo 'fn b() {}' >> "$tk/packages/wisp/src/a.av"
edited=$(tkey)
check "$([ "$edited" != "$clean" ] && echo moved) $(grep -c 'keyed by the bytes the tree holds' "$scratch/tk.err")" "moved 1" "wisp --key: an edit git's index does not hold moves the key, and says so" "$scratch/tk.err"
git -C "$tk" checkout -q -- packages/wisp/src/a.av
check "$(tkey)" "$clean" "wisp --key: the edit undone, the key is the clean one again"
echo 'fn c() {}' > "$tk/packages/wisp/src/c.av"
check "$([ "$(tkey)" != "$clean" ] && echo moved)" "moved" "wisp --key: a new file git does not track moves the key"
rm "$tk/packages/wisp/src/c.av"
mkdir -p "$tk/packages/wisp/src/tests"; echo 'fn t() {}' > "$tk/packages/wisp/src/tests/t.av"
check "$(tkey)" "$clean" "wisp --key: a file under tests/, which no build reads, moves nothing"

# A TREE OF PROGRAM'S is told from one of main's by what its merge-base with program holds.
pp=$scratch/pp
git init -q -b main "$pp"
ppg() { git -C "$pp" -c user.name=t -c user.email=t@t "$@"; }
ppg commit -q --allow-empty -m m
ppg update-ref refs/remotes/origin/main HEAD
ppg update-ref refs/remotes/origin/program HEAD
check "$(sh "$slw" program-base "$pp"; echo $?)" "1" "work program-base: a tree of main's answers nothing though origin/program stands on it"
ppg commit -q --allow-empty -m program
ppg update-ref refs/remotes/origin/program HEAD
ppg commit -q --allow-empty -m lane
check "$(sh "$slw" program-base "$pp")" "$(ppg rev-parse HEAD~1)" "work program-base: a lane off program answers its merge-base with program"
ppg update-ref -d refs/remotes/origin/program
check "$(sh "$slw" program-base "$pp"; echo $?)" "1" "work program-base: with no program ref the tree is main's"

# THE MAC'S PUBLISHED COMPILER is laid into the depot by `work compiler`, and a lane of its source takes it;
# a pack that does not download leaves the depot as it was. `curl` is a stub handing over a pack made here.
lane macme
mkdir -p "$scratch/macpack/build" "$scratch/maccurl"
printf 'mac compiler\n' > "$scratch/macpack/build/avra"; chmod +x "$scratch/macpack/build/avra"
echo "$(sh "$slw" compiler-hash "$sl/macme") $(git -C "$sl/macme" rev-parse HEAD) 2" > "$scratch/macpack/build/.avra-built-from"
tar -czf "$scratch/mac.tar.gz" -C "$scratch/macpack" build
printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = -o ] && { cp "$MAC_PACK" "$2"; exit 0; }; shift; done\nexit 22\n' > "$scratch/maccurl/curl"
chmod +x "$scratch/maccurl/curl"
(cd "$sl/macme" && MAC_PACK="$scratch/nothing" PATH="$scratch/maccurl:$PATH" AVRA_MAC_COMPILER=1 AVRA_COMPILER_DEPOT="$scratch/macdepot" sh "$slw" compiler) > "$scratch/out" 2>&1
check "$(grep -c 'did not download whole' "$scratch/out") $(ls "$scratch/macdepot" 2>/dev/null | wc -l | tr -d ' ')" "1 0" "work compiler: a Mac pack that does not download is said, and the depot is as it was" "$scratch/out"
(cd "$sl/macme" && MAC_PACK="$scratch/mac.tar.gz" PATH="$scratch/maccurl:$PATH" AVRA_MAC_COMPILER=1 AVRA_COMPILER_DEPOT="$scratch/macdepot" sh "$slw" compiler) > "$scratch/out" 2>&1
check "$(grep -c 'the depot holds the Mac' "$scratch/out") $(cat "$sl/macme/build/avra" 2>/dev/null) $(grep -c "it is this tree's" "$scratch/out")" "1 mac compiler 1" "work compiler: on a Mac the published compiler is laid into the depot, and a lane of its source takes it" "$scratch/out"
find "$sl/macme/build" -type f -delete

# `compiler --get`: a held compiler for this source needs no build; none held and none published builds.
lane getme
mkdir -p "$sl/getme/build"; echo bin > "$sl/getme/build/avra"; chmod +x "$sl/getme/build/avra"
echo "$(sh "$slw" compiler-hash "$sl/getme") $(git -C "$sl/getme" rev-parse HEAD)" > "$sl/getme/build/.avra-built-from"
(cd "$sl/getme" && AVRA_GET_BUILD="echo BUILT >> $scratch/get-built" sh "$slw" compiler --get) > "$scratch/out" 2>&1
check "$(grep -c "this tree's, from" "$scratch/out") $(grep -c BUILT "$scratch/get-built" 2>/dev/null || echo 0)" "1 0" "work compiler --get: a compiler held for this source is taken, nothing builds" "$scratch/out"
find "$sl/getme/build" -type f -delete
(cd "$sl/getme" && AVRA_COMPILER_DEPOT="$scratch/emptydepot" AVRA_GET_BUILD="echo BUILT >> $scratch/get-built" sh "$slw" compiler --get) > "$scratch/out" 2>&1
check "$(grep -c BUILT "$scratch/get-built" 2>/dev/null || echo 0)" "1" "work compiler --get: none held and none published builds with make compiler" "$scratch/out"

# MAIN'S COMPILER, ONCE PER SOURCE: the first run builds and deposits, the second finds the depot holding it.
mcd=$scratch/mc/depot
mcb='mkdir -p build && echo bin > build/avra && chmod +x build/avra && sh '"$slw"' built-from . > build/.avra-built-from && echo built >> '"$scratch"'/mc-builds'
mc() { (cd "$sl/main" && AVRA_COMPILER_DEPOT="$mcd" AVRA_MAIN_TREE="$scratch/mc/tree" AVRA_MAINC_BUILD="$mcb" sh "$slw" main-compiler) > "$scratch/out" 2>&1; }
mc; mc
check "$(ls "$mcd" | wc -l | tr -d ' ') $(grep -c built "$scratch/mc-builds" 2>/dev/null || echo 0) $(grep -c 'nothing to build' "$scratch/out")" "1 1 1" "work main-compiler: built and deposited once, the second run finds the depot holding it" "$scratch/out"
mkdir -p "$scratch/mc"; mkdir "$scratch/mc/main-compiler.lock"; echo 99999999 > "$scratch/mc/main-compiler.lock/pid"
mc
check "$(grep -c 'nothing to build' "$scratch/out")" "1" "work main-compiler: a lock whose pid is dead is taken over" "$scratch/out"

sh "$slw" frobnicate > "$scratch/out" 2>&1
check "$? $(grep -c 'no verb .frobnicate' "$scratch/out")" "64 1" "work: an unknown verb is named, with the usage and 64" "$scratch/out"

checks_done work_test
