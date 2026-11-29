set -u
fail=""
mark() { [ "$1" = 0 ] || fail="$fail $2"; }
echo "== compiler: $(build/avra --version 2>&1 | head -1)"
make -s -o avra rt-header > build/rh.out 2>&1; r=$?; echo "== rt-header rc=$r"; mark $r rt-header; tail -6 build/rh.out
make -s -o avra trap-marks > build/tm.out 2>&1; r=$?; echo "== trap-marks rc=$r"; mark $r trap-marks; tail -6 build/tm.out
./avra test packages/wisp > build/tw.out 2>&1; r=$?; echo "== test-wisp rc=$r"; mark $r test-wisp; grep 'tests passed' build/tw.out; grep -B2 -A8 '✗' build/tw.out | head -20
./avra check packages/std-avrac --baseline tools/idioms.baseline > build/cs.out 2>&1; r=$?; echo "== check-std-avrac rc=$r"; mark $r check-std-avrac; tail -6 build/cs.out
./wisp --compiler build/avra ci_invariants 2>&1 | tail -2
echo "== verdict:${fail:- all held}"
[ -z "$fail" ]
