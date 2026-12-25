#!/bin/sh
# THE PRE-COMMIT HOOK'S CONTRACT, pinned: staged Avra is held to its canonical text by an avra3 whose `fmt` answers — the
# one AVRA3 names, this worktree's, the main checkout's, the one on PATH — over the staged text, never the working copy's.
# None that answers refuses the commit. Left as they are: a package whose expected text quotes its lines, a case of the
# laws, and the packages that go with the old compiler.
#
#   sh tools/hooks_pre_commit_check.sh
. "$(dirname "$0")/lib/scratch.sh"
set -u
here=$(cd "$(dirname "$0")" && pwd)
hook=$here/hooks/pre-commit
fail() { echo "hooks_pre_commit_check: $1"; exit 1; }
scratch_dir scratch
unset AVRA3
built=packages/avra3/build

# run_hook <repo> [<PATH prefix>]: the hook's status in $status, all it says in $err.
run_hook() {
    err=$(cd "$1" && PATH="${2:+$2:}/usr/bin:/bin:/usr/sbin:/sbin" sh "$hook" 2>&1)
    status=$?
}

# avra3_at <path>: an avra3 that calls a source ragged where it holds two spaces together, and unread where it says BROKEN.
avra3_at() {
    mkdir -p "$(dirname "$1")"
    cat > "$1" <<'EOF'
#!/bin/sh
unread() { awk -v f="$1" '{ n = index($0, "BROKEN"); print f ":" NR ":" n ": expected end"; print "   |"; print " " NR " | " $0; printf "   | %*s^^^^^^\n", n - 1, "" }' "$1"; }
[ "$1 $2" = "fmt --check" ] || exit 2
shift 2
status=0
for f in "$@"; do
    if grep -q BROKEN "$f"; then unread "$f" >&2; status=1
    elif grep -q '  ' "$f"; then echo "$f"; status=1; fi
done
exit $status
EOF
    chmod 755 "$1"
}

# fixture: a repo with the twins in place, and a package's `src/a.av` staged.
fixture() {
    d=$(scratch_under "$scratch")
    (
        cd "$d" || exit 1
        git init -q -b pipeline-rebuild
        git config user.name t
        git config user.email t@t
        mkdir -p tools/lib packages/std-avrac/src/c packages/std-native/src/c packages/new/src
        cp "$here/twins.sh" tools/twins.sh
        for l in avra3 avra3_fmt cases scratch; do cp "$here/lib/$l.sh" tools/lib/; done
        for p in std-avrac std-native; do for x in c h; do echo "$x" > "packages/$p/src/c/llvm_wrapper.$x"; done; done
        printf '[package]\nname = "new"\n' > packages/new/avra.toml
        printf 'let x = 1\n' > packages/new/src/a.av
        git add -A
        git commit -q -m one
        printf 'let x = 2\n' > packages/new/src/a.av
        git add -A
    )
    echo "$d"
}

# staged <repo> <file> <text>: the file of that text, staged.
staged() { printf '%s\n' "$3" > "$1/$2"; (cd "$1" && git add "$2"); }

d=$(fixture)
(cd "$d" && git reset -q --hard && echo x > notes.txt && git add notes.txt)
run_hook "$d"
[ "$status" = 0 ] || fail "1. no .av staged must pass with no avra3, gave $status: $err"

d=$(fixture)
mkdir -p "$d/$built" && printf '#!/bin/sh\nexit 0\n' > "$d/$built/avra3" && chmod 755 "$d/$built/avra3"
run_hook "$d"
{ [ "$status" = 2 ] && printf '%s' "$err" | grep -q 'build/avra3 does not answer'; } ||
    fail "2. an avra3 that does not format must be refused by name, gave $status: $err"

d=$(fixture)
avra3_at "$d/$built/avra3"
run_hook "$d"
[ "$status" = 0 ] || fail "3. a canonical staged file must pass, gave $status: $err"

staged "$d" packages/new/src/a.av 'let  x = 1'
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q 'fmt --write packages/new/src/a.av'; } ||
    fail "4. a ragged staged file must be refused with its fix, gave $status: $err"

printf 'let x = 1\n' > "$d/packages/new/src/a.av"
run_hook "$d"
[ "$status" = 1 ] || fail "5. the staged text is held, not a mended working copy, gave $status: $err"

staged "$d" packages/new/src/a.av 'let x = 1'
printf 'let  x = 1\n' > "$d/packages/new/src/a.av"
run_hook "$d"
[ "$status" = 0 ] || fail "6. a ragged working copy of a canonical staged file must pass, gave $status: $err"

staged "$d" packages/new/src/a.av 'BROKEN'
run_hook "$d"
[ "$status" = 1 ] || fail "7. a file that does not read must be refused, gave $status: $err"

(cd "$d" && git reset -q --hard)
staged "$d" packages/new/src/a.av 'let x = 4'
echo moved >> "$d/packages/std-native/src/c/llvm_wrapper.c"
(cd "$d" && git add -A)
run_hook "$d"
[ "$status" = 1 ] || fail "8. a file apart from its twin must be refused, gave $status: $err"

staged "$d" packages/std-native/src/c/llvm_wrapper.c c
staged "$d" packages/new/src/a.av 'let y = BROKEN rest'
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q 'a.av: avra3 does not read `let y = BROKEN`. At HEAD it read'; } ||
    fail "9. a source an edit broke must be refused at the words it stops at, gave $status: $err"

(cd "$d" && git -c core.hooksPath=/dev/null commit -q -m unread)
staged "$d" packages/new/src/a.av 'let z = 1; let y = BROKEN rest'
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q 'does not read `let z = 1; let y = BROKEN`. NOT YOUR EDIT'; } ||
    fail "10. a source that did not read before the edit must be refused as such, gave $status: $err"

echo told > "$d/packages/new/refuses.expected"
run_hook "$d"
[ "$status" = 1 ] || fail "11. a package quotes its lines by what is staged, not by a file beside it, gave $status: $err"

mkdir -p "$d/packages/new/vendor/c/src" && printf '[package]\nname = "c"\n' > "$d/packages/new/vendor/c/avra.toml"
echo 'let  x = 1' > "$d/packages/new/vendor/c/src/c.av"
(cd "$d" && git add packages/new)
run_hook "$d"
[ "$status" = 0 ] || fail "12. a refused program is left as it is, and a package within it, gave $status: $err"

(cd "$d" && git mv -f packages/new/refuses.expected packages/new/warns.expected)
run_hook "$d"
[ "$status" = 0 ] || fail "13. a program whose warnings quote it is left as it is, gave $status: $err"

main=$(fixture)
avra3_at "$main/$built/avra3"
(cd "$main" && git commit -q -m two && git worktree add -q -b lane "$main-lane" HEAD)
staged "$main-lane" packages/new/src/a.av 'let x = 3'
run_hook "$main-lane"
[ "$status" = 0 ] || fail "14. a linked worktree must use the main checkout's avra3, gave $status: $err"

d=$(fixture)
bin=$(scratch_under "$scratch")
avra3_at "$bin/avra3"
run_hook "$d" "$bin"
[ "$status" = 0 ] || fail "15. the avra3 on PATH must be used where none is nearer, gave $status: $err"

d=$(fixture)
run_hook "$d"
{ [ "$status" = 2 ] && printf '%s' "$err" | grep -q 'nothing was held'; } ||
    fail "16. staged Avra with no avra3 must be refused, gave $status: $err"

avra3_at "$d/$built/avra3"
for left in tools/laws/witnesses/x tools/program-refusals/x packages/avra2/src packages/cli/src packages/std-avrac/src packages/std-build/src packages/std-program/src; do
    mkdir -p "$d/$left"
    staged "$d" "$left/b.av" 'BROKEN  BROKEN'
done
run_hook "$d"
[ "$status" = 0 ] || fail "17. a law's case and the old compiler's packages are left as they are, gave $status: $err"

staged "$d" packages/new/src/a.av 'let  x = 1'
run_hook "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q 'fmt --write packages/new/src/a.av$'; } ||
    fail "18. a ragged file beside those left must be refused, and it alone, gave $status: $err"

echo "hooks_pre_commit_check: contract pinned — 18 fixtures"
