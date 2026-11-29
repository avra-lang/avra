#!/bin/sh
set -u
make try >/dev/null 2>&1 || { echo "TRY failed"; exit 1; }
./avra-try test packages/std-avrac > /tmp/suite-branch.log 2>&1; echo "BRANCH suite rc=$?"
grep -nE "tests passed|trapped|STOPPED|✗|avra: trap|error\[" /tmp/suite-branch.log | tail -15
grep -n "STOPPED" -B12 /tmp/suite-branch.log | head -30
git checkout -q HEAD~1 -- packages/std-avrac/src/compiler/item_context.av packages/std-avrac/src/compiler/tests/item_names_test.av || { echo "BASE checkout failed"; exit 1; }
echo "base differs from HEAD~1 in: $(git diff --name-only HEAD~1 -- packages/std-avrac/src/compiler | wc -l) file(s)"
make try >/dev/null 2>&1 || { echo "BASE TRY failed"; exit 1; }
./avra-try test packages/std-avrac > /tmp/suite-base.log 2>&1; echo "BASE suite rc=$?"
grep -nE "tests passed|trapped|STOPPED|✗|avra: trap" /tmp/suite-base.log | tail -15
grep -n "STOPPED" -B12 /tmp/suite-base.log | head -30
