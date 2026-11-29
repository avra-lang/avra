set -u
./avra runtime-header > build/avra_rt.h.gen; r=$?
echo "== runtime-header rc=$r"
echo "== BEGIN-HEADER"; gzip -9c build/avra_rt.h.gen | base64; echo "== END-HEADER"
[ "$r" = 0 ]
