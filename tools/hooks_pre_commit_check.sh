#!/bin/sh
# THE PRE-COMMIT HOOK REFUSES WITHOUT A COMPILER: staged `.av` and no `build/avra` is exit 1
# naming how to get one; no staged `.av` passes with no compiler. A compiler's stamp: unstamped
# refuses, one older than the merge-base is replaced from a door that answers and refused (naming the
# way out) when none does, one at the merge-base or built from its own edits is accepted and reported.
#
#   sh tools/hooks_pre_commit_check.sh
. "$(dirname "$0")/lib/scratch.sh"
set -u
here=$(cd "$(dirname "$0")" && pwd)
hook=$here/hooks/pre-commit
fail() { echo "hooks_pre_commit_check: $1"; exit 1; }
# every fixture stands under one scratch directory, gone when the check ends
scratch_dir scratch

# hook_in <dir>: the hook's status in the repo, its stderr in $err.
hook_in() {
    err=$(cd "$1" && sh "$hook" 2>&1 >/dev/null)
    status=$?
}

staged() { # staged <name> <text>: a fresh repo with one file staged
    d=$(scratch_under "$scratch")
    (cd "$d" && git init -q && printf '%s' "$2" > "$1" && git add "$1")
    echo "$d"
}

d=$(staged a.av 'let x = 1
')
hook_in "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q refused && printf '%s' "$err" | grep -q tools/work; } ||
    fail "staged .av with no compiler gave $status: $err"
d=$(staged notes.txt 'x
')
hook_in "$d"
[ "$status" = 0 ] || fail "no .av staged must pass with no compiler, gave $status: $err"

stamped_repo() { # stamped_repo <stamp>: a repo with a compiler stamped as asked and a.av staged
    d=$(scratch_under "$scratch")
    git="git -c user.name=t -c user.email=t@t"
    (
        cd "$d" || exit 1
        $git init -q -b main
        mkdir tools build
        cp "$here/compiler_paths.sh" tools/compiler_paths.sh
        echo one > Makefile
        $git add -A
        $git commit -q -m one
        git rev-parse HEAD > "$scratch/first"
        echo two > Makefile
        $git commit -q -am two
        git rev-parse HEAD > "$scratch/second"
        $git update-ref refs/remotes/origin/main HEAD
        printf '#!/bin/sh\nexit 0\n' > build/avra
        chmod 755 build/avra
        case "$1" in
            none) ;;
            old) printf 'hash000 %s\n' "$(cat "$scratch/first")" > build/.avra-built-from ;;
            current) printf 'hash000 %s\n' "$(cat "$scratch/second")" > build/.avra-built-from ;;
            edited) printf 'hash000 edited\n' > build/.avra-built-from ;;
        esac
        printf 'let x = 1\n' > a.av
        $git add a.av
    )
    echo "$d"
}

hook_in "$(stamped_repo none)"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q "says nothing about what it was built from"; } ||
    fail "an unstamped compiler gave $status: $err"
hook_in "$(stamped_repo old)"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q "1 compiler commit(s) older" && printf '%s' "$err" | grep -q "tools/work compiler"; } ||
    fail "a compiler older than the merge-base gave $status: $err"
# A STALE COMPILER IS REPLACED, never refused when a door answers: `work compiler` stamping a current one,
# or, on Linux, the published compiler for the merge-base installed. Formatting still runs on the new one.
helped() { # helped <name> <script>: a stale repo whose tools/<name> is the stub
    d=$(stamped_repo old)
    printf '%s' "$2" > "$d/tools/$1"
    echo "$d"
}
d=$(helped work 'cd "$(dirname "$0")/.." && printf "hash111 %s\n" "$(git rev-parse origin/main)" > build/.avra-built-from
')
hook_in "$d"
{ [ "$status" = 0 ] && printf '%s' "$err" | grep -q "replaced it" && printf '%s' "$err" | grep -q "formatting with"; } ||
    fail "a stale compiler with a depot door gave $status: $err"
d=$(stamped_repo old)
printf '%s\n' '[ "$2" = install ] || echo key123' > "$d/wisp"
mkdir -p "$d/fakebin"
printf '#!/bin/sh\necho Linux\n' > "$d/fakebin/uname"
chmod 755 "$d/fakebin/uname"
err=$(cd "$d" && PATH="$d/fakebin:$PATH" sh "$hook" 2>&1 >/dev/null)
status=$?
{ [ "$status" = 0 ] && printf '%s' "$err" | grep -q "replaced it" && [ "$(cut -d' ' -f1 "$d/build/.avra-built-from")" = key123 ]; } ||
    fail "a stale compiler with a published door gave $status: $err"
# A BRANCH'S OWN COMPILER COMMIT PAST THE STAMP: built at the merge-base, the tree past it — refused, as an
# older one is, since the branch may have taught its hook a verb that compiler lacks
d=$(stamped_repo current)
(cd "$d" && echo three > Makefile && git -c user.name=t -c user.email=t@t commit -q -m three -- Makefile)
hook_in "$d"
{ [ "$status" = 1 ] && printf '%s' "$err" | grep -q "1 compiler commit(s) older than this tree"; } ||
    fail "a compiler built before the branch's own compiler commit gave $status: $err"
# A LANDING'S NEW COMMIT OF THE SAME SOURCE: commits past the stamp, and HEAD's compiler source the stamp's
d=$(stamped_repo old)
printf '%s\n' '[ "$1" = compiler-hash ] && echo hash000' > "$d/tools/work"
hook_in "$d"
{ [ "$status" = 0 ] && printf '%s' "$err" | grep -q "formatting with"; } ||
    fail "a compiler of HEAD's very source, commits behind it, gave $status: $err"
for kind in current edited; do
    hook_in "$(stamped_repo $kind)"
    { [ "$status" = 0 ] && printf '%s' "$err" | grep -q "formatting with"; } ||
        fail "a $kind compiler gave $status: $err"
done
echo "hooks_pre_commit_check: refusal and accept witnessed — 10 fixtures"
