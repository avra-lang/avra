set -u
make try > /tmp/try.log 2>&1 || { tail -20 /tmp/try.log; exit 70; }
cp build/avra-try build/avra && cp build/.avra-try-built-from build/.avra-built-from 2>/dev/null || :
CENSUS_BUILDER=build/avra sh tools/census_compiler.sh build/avra.census > /tmp/census.log 2>&1 || { tail -20 /tmp/census.log; exit 71; }
./wisp --compiler build/avra --path || { echo "wisp did not build"; exit 72; }
for pl in /tmp/avra-cost /tmp/avra-cos1; do
    sed "s|^place=/tmp/avra-cost\$|place=$pl|" tools/cost.sh > tools/px-$(basename $pl).sh
    rm -rf build/cost
    COST_PART=cold-b COST_COMPILER=build/avra.census sh tools/px-$(basename $pl).sh > /tmp/run-$(basename $pl).log 2>&1; e=$?; echo "$pl exit $e"; [ $e = 0 ] || tail -40 /tmp/run-$(basename $pl).log
    mkdir -p /tmp/out-$(basename $pl) && cp -r build/cost/. /tmp/out-$(basename $pl)/
done
echo "== files"; ls /tmp/out-avra-cost | head -20
echo "== diff of every counted line"
for f in $(cd /tmp/out-avra-cost && find . -type f | sort); do
    cmp -s "/tmp/out-avra-cost/$f" "/tmp/out-avra-cos1/$f" && echo "same $f" || { echo "DIFF $f"; diff "/tmp/out-avra-cost/$f" "/tmp/out-avra-cos1/$f" | head -12; }
done 2>&1 | head -80
grep -h "^cost: " /tmp/run-avra-cost.log | tail -5
