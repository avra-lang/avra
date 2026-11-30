set -u
make try > /tmp/try.log 2>&1 || { tail -20 /tmp/try.log; exit 70; }
cp build/avra-try build/avra && cp build/.avra-try-built-from build/.avra-built-from 2>/dev/null || :
read -r h a _g _ < build/.avra-built-from && echo "$h $a 2 held" > build/.avra-built-from
./wisp --compiler build/avra --path > /dev/null || { echo "wisp did not build"; exit 72; }
CENSUS_BUILDER=build/avra sh tools/census_compiler.sh build/avra.census > /tmp/census.log 2>&1 || { tail -20 /tmp/census.log; exit 71; }
sed 's|^places=/tmp/avra-cost$|places=/tmp/avra-cos1|' tools/cost.sh > tools/px-cos1.sh
echo "forced lines: $(grep -c '^places=/tmp/avra-cos1$' tools/px-cos1.sh)"
t=$(date +%s); COST_PART=answers sh tools/cost.sh --uncounted > /tmp/answers.log 2>&1 || { tail -30 /tmp/answers.log; exit 73; }; echo "answers made in $(( $(date +%s) - t ))s"
run() {
    rm -rf build/cost
    t=$(date +%s)
    COST_PART=$3 COST_EDITS=$4 COST_COMPILER=build/avra.census sh "$2" > "/tmp/$1.log" 2>&1; e=$?
    echo "$1 exit $e in $(( $(date +%s) - t ))s — $(grep '^cost: measured at' "/tmp/$1.log")"
    [ "$e" = 0 ] || tail -30 "/tmp/$1.log"
    mkdir -p "/tmp/out-$1" && cp -r build/cost/. "/tmp/out-$1/" 2> /dev/null
    ./wisp cost rows "/tmp/out-$1" > "/tmp/rows-$1" 2>&1 || echo "$1: no rows ($(head -3 /tmp/rows-$1))"
}
run laid0 tools/cost.sh laid ""
run laid1 tools/px-cos1.sh laid ""
COST_PART=warm-store COST_COMPILER=build/avra.census sh tools/cost.sh > /tmp/store.log 2>&1 || { tail -30 /tmp/store.log; exit 74; }
run edits0 tools/cost.sh warm-edits 1/2
run edits1 tools/px-cos1.sh warm-edits 1/2
run coldb0 tools/cost.sh cold-b ""
run coldb1 tools/px-cos1.sh cold-b ""
for pair in laid edits coldb; do
    echo "== $pair: rows $(wc -l < /tmp/rows-${pair}0) vs $(wc -l < /tmp/rows-${pair}1)"
    if cmp -s "/tmp/rows-${pair}0" "/tmp/rows-${pair}1"; then echo "ROWS EQUAL"; else echo "ROWS DIFFER"; diff "/tmp/rows-${pair}0" "/tmp/rows-${pair}1" | head -30; fi
done
