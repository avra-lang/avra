set -u
[ -x build/avra ] || { echo "no standing compiler"; exit 70; }
mkdir -p build/gate/in/answers
for p in std-prelude std-hash; do
    rm -rf build/answers
    STD_ANSWERS_COMPILER=1 STD_ANSWERS_JOBS=3 sh tools/std_answers.sh "$PWD/build/avra" "$PWD/packages" "$PWD/build/answers" $p > /tmp/a-$p.log 2>&1 || { tail -20 /tmp/a-$p.log; exit 71; }
    tar -czf build/gate/in/answers/std-answers-part-$p.tar.gz -C build answers
    echo "part $p: $(ls build/answers | tr '\n' ' ')"
done
rm -rf build/answers
echo 2 > build/gate/in/answers.parts
touch build/gate/in/answers.done build/gate/in/.all
sh tools/gate.sh share t fmt > /tmp/share.log 2>&1 &
pid=$!
i=0; while [ $i -lt 45 ]; do grep -qE "fmt started|answers was never|could not be laid|fmt [0-9a-f]* FAIL" /tmp/share.log && break; i=$((i+1)); sleep 2; done
echo "== share log"; grep -E "^gate: t|answers|not found|started" /tmp/share.log | head -20
m="${RUNNER_TEMP:-/tmp}/gate-share/pristine/build/answers"
echo "== merged: $(ls "$m" 2>/dev/null | wc -l) files"; ls "$m" 2>/dev/null | sed 's/-[0-9a-f_x]\{12,\}.*//' | sort | uniq -c
kill $pid 2>/dev/null; pkill -f "tools/gate.sh fmt" 2>/dev/null
grep -q "fmt started" /tmp/share.log && grep -q "answers laid" /tmp/share.log && echo "PATH OK" || { echo "PATH BROKEN"; exit 1; }
rm -rf build/gate/in "${RUNNER_TEMP:-/tmp}/gate-share"
make try > /tmp/try.log 2>&1 && echo "MAKE TRY OK" || { tail -30 /tmp/try.log; echo "MAKE TRY FAILED"; exit 2; }
