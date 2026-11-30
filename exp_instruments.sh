#!/bin/sh
# experiment: does the pass ledger or a read list move any census count of a cold check?
# cost's cold-b part (check-program under the deaths census, the cli's check over an empty store),
# measured plain and then with --passes --passes-rows --read-lists added to each counted run
set -u
COST_PART=cold-b sh tools/cost.sh > exp-a.log 2>&1 || { tail -30 exp-a.log; echo "EXP: plain run failed"; exit 1; }
rm -rf exp-a && cp -R build/cost exp-a
awk '!done && /taskset -c 0 build\/avra "\$@" \\$/ { sub(/build\/avra "\$@"/, "build/avra \"$@\" --passes --passes-rows --read-lists"); done = 1 } { print }' tools/cost.sh > tools/cost.exp.sh
grep -n 'passes-rows --read-lists' tools/cost.exp.sh | head -2
COST_PART=cold-b sh tools/cost.exp.sh > exp-b.log 2>&1 || { tail -30 exp-b.log; echo "EXP: instrumented run failed"; exit 1; }
rm -rf exp-b && cp -R build/cost exp-b
for f in check-program.out cold-with-store-fill.out; do
    grep -vE '^(pass-row|passes:|read-list|  )' "exp-a/$f" > a.txt
    grep -vE '^(pass-row|passes:|read-list|  )' "exp-b/$f" > b.txt
    n=$(diff a.txt b.txt | grep -c '^[<>]')
    echo "EXP $f: $(wc -l < a.txt) census lines plain, $(wc -l < b.txt) instrumented, $n differing"
    if [ "$f" = cold-with-store-fill.out ]; then diff a.txt b.txt; else diff a.txt b.txt | head -40; fi
    grep -E '^(rc|type): [0-9]' a.txt | grep -vE '^type: +[0-9]+ +[0-9.]+%' > ac.txt
    grep -E '^(rc|type): [0-9]' b.txt | grep -vE '^type: +[0-9]+ +[0-9.]+%' > bc.txt
    echo "EXP $f counters: $(wc -l < ac.txt) lines, $(diff ac.txt bc.txt | grep -c '^[<>]') differing"
    diff ac.txt bc.txt
    echo "EXP $f instrumented extra: $(grep -cE '^pass-row' "exp-b/$f") pass rows, $(grep -cE '^read-list' "exp-b/$f") read lists"
done
# a difference is the instruments' only where two plain runs agree
if diff -q exp-a/check-program.out exp-b/check-program.out > /dev/null && diff -q exp-a/cold-with-store-fill.out exp-b/cold-with-store-fill.out > /dev/null; then exit 0; fi
COST_PART=cold-b sh tools/cost.sh > exp-c.log 2>&1 || { echo "EXP: second plain run failed"; exit 1; }
for f in check-program.out cold-with-store-fill.out; do
    grep -vE '^(pass-row|passes:|read-list|  )' "exp-a/$f" > a.txt
    grep -vE '^(pass-row|passes:|read-list|  )' "build/cost/$f" > c.txt
    echo "EXP noise $f: $(diff a.txt c.txt | grep -c '^[<>]') lines differ between two plain runs"
    grep -E '^(rc|type): [0-9]' a.txt | grep -vE '^type: +[0-9]+ +[0-9.]+%' > ac.txt
    grep -E '^(rc|type): [0-9]' c.txt | grep -vE '^type: +[0-9]+ +[0-9.]+%' > cc.txt
    echo "EXP noise $f counters: $(diff ac.txt cc.txt | grep -c '^[<>]') differing"
    diff ac.txt cc.txt
    diff a.txt c.txt | head -10
done
