#!/bin/sh
# THE PRE-COMMIT HOOK'S CONTRACT, pinned: staged Avra formats with a TRUSTED compiler, a compiler
# whose stamp names this tree's compiler source or a clean ancestor of pipeline-rebuild. Every door
# is tried before refusing: this worktree's build/avra, the main checkout's, the avra on PATH
# (identity stamped and answering `fmt --check --staged`), then what `tools/work compiler` places.
# A lane-built compiler of this tree's own edits is trusted, so the fix cannot deadlock; an old
# clean ancestor passes; a non-executable build/avra is never used.
#
#   sh tools/hooks_pre_commit_check.sh
. "$(dirname "$0")/lib/scratch.sh"
set -u
here=$(cd "$(dirname "$0")" && pwd)
hook=$here/hooks/pre-commit
fail() { echo "hooks_pre_commit_check: $1"; exit 1; }
scratch_dir scratch

# run_hook <repo> [PATH-prefix]: hook's status in $status, its stderr in $err.
run_hook() {
    if [ -n "${2:-}" ]; then
        err=$(cd "$1" && PATH="$2:/usr/bin:/bin:/usr/sbin:/sbin" sh "$hook" 2>&1 >/dev/null)
    else
        err=$(cd "$1" && sh "$hook" 2>&1 >/dev/null)
    fi
    status=$?
}

# fixture <top-hash> [<work-script>]: a fresh pipeline-rebuild repo with the twins in place, a
# Makefile commit `first`, a compiler-source Makefile commit `second`, and a.av staged.
fixture() {
    d=$(scratch_under "$scratch")
    (
        cd "$d" || exit 1
        git init -q -b pipeline-rebuild
        git config user.name t
        git config user.email t@t
        mkdir -p tools build packages/std-avrac/src/c packages/std-native/src/c
        cp "$here/twins.sh" tools/twins.sh
        printf '#!/bin/sh\necho Makefile\n' > tools/compiler_paths.sh
        chmod 755 tools/compiler_paths.sh
        printf 'x\n' > packages/std-avrac/src/c/llvm_wrapper.c
        printf 'x\n' > packages/std-native/src/c/llvm_wrapper.c
        printf 'y\n' > packages/std-avrac/src/c/llvm_wrapper.h
        printf 'y\n' > packages/std-native/src/c/llvm_wrapper.h
        echo one > Makefile
        git add -A
        git commit -q -m one
        git rev-parse HEAD > .first
        echo two > Makefile
        git add Makefile
        git commit -q -m two
        git rev-parse HEAD > .second
        printf '#!/bin/sh\ncase "$1" in compiler-hash) echo %s;; esac\n' "$1" > tools/work
        chmod 755 tools/work
        if [ -n "${2:-}" ]; then printf '%s' "$2" > tools/work; chmod 755 tools/work; fi
        printf 'let x = 1\n' > a.av
        git add a.av
    )
    echo "$d"
}

# compiler_at <repo> <stamp-text>: an executable fake compiler and its stamp.
compiler_at() {
    mkdir -p "$1/build"
    printf '#!/bin/sh\nprintf "fmt --check: 1 examined, 0 differing, 0 refused\\n"\n' > "$1/build/avra"
    chmod 755 "$1/build/avra"
    printf '%s\n' "$2" > "$1/build/.avra-built-from"
}

# 1. no staged .av: passes with no compiler.
d=$(fixture hash000)
printf 'x\n' > "$d/notes.txt"
(cd "$d" && git add notes.txt && git reset -q -- a.av)
run_hook "$d"
[ "$status" = 0 ] || fail "no .av staged must pass with no compiler, gave $status: $err"

# 2. staged .av, no compiler at any door: refused, clear, naming the fix.
d=$(fixture hash000)
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q refused && printf '%s' "$err" | grep -q tools/work; } ||
    fail "staged .av with no compiler gave $status: $err"

# 3. DEADLOCK: a lane-built compiler of THIS tree's edits is trusted. top-hash matches its stamp.
d=$(fixture hash000)
compiler_at "$d" 'hash000 edited 2'
run_hook "$d"
[ "$status" = 0 ] || fail "a compiler of this tree's own compiler source ('edited') must be trusted, gave $status: $err"

# 4. a clean commit whose source hash is this tree's compiler source is trusted.
d=$(fixture hash000)
second=$(cat "$d/.second")
compiler_at "$d" "hash000 $second 1"
run_hook "$d"
[ "$status" = 0 ] || fail "a compiler of this tree's compiler source at a clean commit gave $status: $err"

# 5. an old clean ancestor of the trunk passes, whatever its compiler source hash.
d=$(fixture hash111)
first=$(cat "$d/.first")
compiler_at "$d" "hash000 $first 1"
run_hook "$d"
[ "$status" = 0 ] || fail "an old clean ancestor of the trunk must pass, gave $status: $err"

# 6. EVERY DOOR TRIED: an untrusted worktree compiler does not stop a trusted PATH avra.
d=$(fixture hash222)
compiler_at "$d" 'hash000 edited 2'
bin=$(scratch_under "$scratch")
printf '#!/bin/sh\nprintf "fmt --check: 1 examined, 0 differing, 0 refused\\n"\n' > "$bin/avra"
chmod 755 "$bin/avra"
printf 'hash222 edited 2\n' > "$bin/.avra-built-from"
run_hook "$d" "$bin"
[ "$status" = 0 ] || fail "an untrusted worktree compiler must not stop a trusted PATH avra, gave $status: $err"

# 7. PATH avra needs an identity stamp: answering the verb is not enough.
d=$(fixture hash222)
bin=$(scratch_under "$scratch")
printf '#!/bin/sh\nprintf "fmt --check: 1 examined, 0 differing, 0 refused\\n"\n' > "$bin/avra"
chmod 755 "$bin/avra"
run_hook "$d" "$bin"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q "avra on PATH"; } ||
    fail "an unstamped PATH avra must be refused, gave $status: $err"

# 8. PATH avra that does not answer `fmt --check --staged` is refused even when stamped trusted.
d=$(fixture hash222)
bin=$(scratch_under "$scratch")
printf '#!/bin/sh\necho "unknown flag --staged" >&2\nexit 2\n' > "$bin/avra"
chmod 755 "$bin/avra"
printf 'hash222 edited 2\n' > "$bin/.avra-built-from"
run_hook "$d" "$bin"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q "does not answer"; } ||
    fail "a PATH avra that cannot answer fmt --check --staged must be refused, gave $status: $err"

# 9. USE -x: a non-executable build/avra is not a compiler, even with a trusted stamp.
d=$(fixture hash000)
mkdir -p "$d/build"
printf '#!/bin/sh\nexit 0\n' > "$d/build/avra"
chmod 644 "$d/build/avra"
printf 'hash000 edited 2\n' > "$d/build/.avra-built-from"
run_hook "$d"
[ "$status" = 1 ] || fail "a non-executable build/avra must not be used, gave $status: $err"

# 10. THE FIX REPLACES IT: tools/work compiler places a trusted compiler, the hook accepts it.
d=$(fixture hash222 '#!/bin/sh
case "$1" in
    compiler)
        mkdir -p build
        printf "#!/bin/sh\nprintf \\"fmt --check: 1 examined, 0 differing, 0 refused\\\\n\\"\n" > build/avra
        chmod 755 build/avra
        printf "hash222 edited 2\n" > build/.avra-built-from
        ;;
    compiler-hash) echo hash222 ;;
esac
')
compiler_at "$d" 'hash000 edited 2'
run_hook "$d"
[ "$status" = 0 ] || fail "tools/work placing a trusted compiler must let the commit pass, gave $status: $err"

# 11. THE MAIN CHECKOUT'S COMPILER: a linked worktree with no compiler of its own uses main's.
main=$(fixture hash000)
lane="$main-lane"
(cd "$main" && git worktree add -q -b lane "$lane" HEAD)
main_second=$(cat "$main/.second")
compiler_at "$main" "hash000 $main_second 1"
printf 'let x = 1\n' > "$lane/a.av"
(cd "$lane" && git add a.av)
run_hook "$lane"
[ "$status" = 0 ] || fail "a linked worktree must use the main checkout's trusted compiler, gave $status: $err"

# 12. AN avra3-JUDGED PACKAGE (manifest `[test] by = "avra3"`) is skipped by the old fmt, with a note;
#     no compiler is needed where nothing remains for the old fmt.
d=$(fixture hash000)
mkdir -p "$d/packages/std-net/src"
printf '[test]\nby = "avra3"\n' > "$d/packages/std-net/avra.toml"
printf 'inline fn probe() -> int { 1 }\n' > "$d/packages/std-net/src/inline_probe.av"
(cd "$d" && git add packages/std-net/avra.toml packages/std-net/src/inline_probe.av && git reset -q -- a.av)
run_hook "$d"
{ [ "$status" = 0 ] && printf '%s' "$err" | grep -q 'packages/std-net/src/inline_probe.av: judged by avra3, not checked by the old fmt until avra-35ol.30'; } ||
    fail "an avra3-judged staged .av must skip the old fmt with its note, gave $status: $err"

# 13. A MIXED COMMIT: the avra3-judged file is not handed to the old fmt, while the old-package file is
#     checked (and refused) through its hidden staging seat.
d=$(fixture hash000)
mkdir -p "$d/packages/std-net/src"
printf '[test]\nby = "avra3"\n' > "$d/packages/std-net/avra.toml"
printf 'inline fn probe() -> int { 1 }\n' > "$d/packages/std-net/src/inline_probe.av"
(cd "$d" && git add packages/std-net/avra.toml packages/std-net/src/inline_probe.av)
mkdir -p "$d/build"
cat > "$d/build/avra" <<'EOF'
#!/bin/sh
found=
for a in "$@"; do
    case "$a" in *inline_probe*) echo "old fmt saw the skipped file $a" >&2; exit 2 ;; esac
    case "$a" in *a.av) found=1 ;; esac
done
[ -n "$found" ] || { echo "old fmt did not see a.av: $*" >&2; exit 2; }
echo 'fmt --check: 1 examined, 1 differing, 0 refused'
echo 'a.av: not canonical' >&2
exit 1
EOF
chmod 755 "$d/build/avra"
judge=$d/build/avra
printf 'hash000 edited 2\n' > "$d/build/.avra-built-from"
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q 'packages/std-net/src/inline_probe.av: judged by avra3, not checked by the old fmt until avra-35ol.30'; } ||
    fail "a mixed commit must skip the avra3 file and refuse the old-package file, gave $status: $err"

# 14. A CASE OF THE LAWS is broken on purpose: it is not formatted, and a.av beside it still is.
d=$(fixture hash000)
mkdir -p "$d/tools/laws/witnesses/x" "$d/build"
printf 'fn (\n' > "$d/tools/laws/witnesses/x/inline_probe.av"
(cd "$d" && git add tools/laws/witnesses/x/inline_probe.av)
cp "$judge" "$d/build/avra"
printf 'hash000 edited 2\n' > "$d/build/.avra-built-from"
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q 'inline_probe.av: a case of the laws, not formatted'; } ||
    fail "a case of the laws must not be formatted, and the file beside it must, gave $status: $err"

echo "hooks_pre_commit_check: contract pinned — 14 fixtures"
