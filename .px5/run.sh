set -u
make try > /tmp/try.log 2>&1 || { tail -20 /tmp/try.log; echo "MAKE TRY FAILED"; exit 70; }
echo "MAKE TRY OK"
./wisp --compiler build/avra-try --path > /dev/null || { echo "wisp did not build"; exit 72; }
./wisp store_fuzz --compiler build/avra-try --seeds 1-3 --steps 2 > /tmp/fuzz.log 2>&1; e=$?
grep -E "FAILS|holds" /tmp/fuzz.log | head -6
echo "STORE_FUZZ exit $e"
exit $e
