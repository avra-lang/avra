set -u
echo "== compiler: $(build/avra --version 2>&1 | head -1)"
./avra test packages/wisp > build/tw.out 2>&1; echo "== test-wisp rc=$?"
grep -B3 -A12 '✗' build/tw.out | head -80
./wisp --compiler build/avra ci_invariants 2>&1 | tail -8
