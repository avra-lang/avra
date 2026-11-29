#!/bin/sh
# A RED IS THE DEBT ONLY FOR ITS REASON. An owed keeper (tools/gate/keepers.owed) that fails is the
# owner's debt only when its recipe exits 1 — make's own `Error 1` line, since make answers 2 for any
# failing recipe — and its log prints the words its line names as says `<words>`. A harness that broke,
# a bound, a kill or other words examined nothing, and is a defect.
#
#   . tools/gate/owed.sh; owed_defect <log> <line>    empty where the red is the debt, else why not
#   sh tools/gate/owed.sh --self-test                  each verdict witnessed
owed_defect() {
    says=$(printf '%s\n' "$2" | sed -n 's/.*says `\([^`]*\)`.*/\1/p')
    status=$(sed -n 's/.*\*\*\* \[.*\] Error \([0-9][0-9]*\)$/\1/p' "$1" | tail -1)
    if [ -z "$says" ]; then
        echo "owed, and its line names no words its red says — write says \`<words>\`"
    elif [ "$status" != 1 ]; then
        echo "owed, but its red is not the debt: status ${status:-none}, where the debt is status 1"
    elif ! grep -qF -- "$says" "$1"; then
        echo "owed, but its red is not the debt: \`$says\` is unsaid"
    fi
}

if [ "${1:-}" = --self-test ]; then
    . "$(dirname "$0")/../lib/scratch.sh"
    scratch_dir t
    line='warm says `the step reached`: why'
    ok=0
    case_of() {
        printf '%s\n' "$2" >"$t/log"
        got=$(owed_defect "$t/log" "$3")
        case $got in
            "$4"*) ;;
            *) echo "owed self-test: $1 — said \`$got\`, wanted \`$4…\`"; ok=1 ;;
        esac
    }
    case_of "a red for its reason is the debt" "FAILS: a warm check worked out other than what the step reached
make: *** [Makefile:860: work-moved] Error 1" "$line" ""
    case_of "a harness that broke is a defect" "the harness failed: a warm check worked out other than what the step reached
make: *** [Makefile:860: work-moved] Error 2" "$line" "owed, but its red is not the debt: status 2"
    case_of "a bound with no recipe status is a defect" "the step reached
bounded: past 2400 s" "$line" "owed, but its red is not the debt: status none"
    case_of "other words are a defect" "something else
make: *** [Makefile:860: work-moved] Error 1" "$line" "owed, but its red is not the debt: \`the step reached\` is unsaid"
    case_of "a line naming no words is a defect" "make: *** [Makefile:860: work-moved] Error 1" "warm why" "owed, and its line names no words"
    [ "$ok" = 0 ] && echo "owed self-test: 5 verdicts hold"
    exit "$ok"
fi
