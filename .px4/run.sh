set -u
make try > /tmp/try.log 2>&1 || { tail -20 /tmp/try.log; exit 70; }
./wisp --compiler build/avra-try --path > /dev/null || { echo "wisp did not build"; exit 72; }
./wisp store_fuzz --compiler build/avra-try --seeds 1-3 --steps 2 > /tmp/fuzz.log 2>&1; e=$?
grep -E "FAILS|holds|passes|seed [0-9]" /tmp/fuzz.log | head -10
echo "STORE_FUZZ exit $e on $(git log --oneline -1 | cut -c1-40)"
