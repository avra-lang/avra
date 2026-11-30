set -u
echo "== A: 6d minus cellmove"
git apply -R .bis/cellmove.patch || { echo "A: patch failed"; exit 1; }
make try > /tmp/tryA.log 2>&1 || { tail -20 /tmp/tryA.log; echo "A: make try failed"; exit 70; }
AVRA_SUITE_ALL=1 build/avra-try test packages/std-json > /tmp/jsonA.log 2>&1; echo "A std-json exit $?"; grep -E "tests passed|✗" /tmp/jsonA.log
git apply .bis/cellmove.patch || { echo "A: restore failed"; exit 1; }
echo "== B: 6d minus walk"
git apply -R .bis/walk.patch || { echo "B: patch failed"; exit 1; }
make try > /tmp/tryB.log 2>&1 || { tail -20 /tmp/tryB.log; echo "B: make try failed"; exit 70; }
cp build/avra-try build/avra
sh tools/gate.sh ui-browser > /tmp/uiB.log 2>&1; echo "B ui-browser exit $?"
grep -hE "FAILED|claim|no swap|GATE ui-browser" /tmp/uiB.log build/gate/ui-browser/ui-browser.log 2>/dev/null | tail -12
