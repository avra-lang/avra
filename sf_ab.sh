set -u
cat build/.avra-built-from
curl -fsSL --retry 3 -H "Authorization: Bearer $GH_TOKEN" -o /tmp/ans.zip https://api.github.com/repos/avra-lang/avra/actions/artifacts/15426506898/zip || { echo "fetch failed"; exit 3; }
mkdir -p /tmp/ans && cd /tmp/ans && unzip -q /tmp/ans.zip && cd - >/dev/null
rm -rf build/answers && tar -xzf /tmp/ans/std-answers-*.tar.gz -C build && ls build/answers | wc -l
echo "== A: merged answers laid"
AVRA_MEM_POOL_MB=0 AVRA_COMPILE_SLOT=held:1 sh tools/gate.sh store-fuzz-1; echo "A status $?"
cat build/gate/store-fuzz-1/store-fuzz.log 2>/dev/null | head -c 1500
ls build/tapes 2>/dev/null | head -3
echo "== B: no answers laid"
rm -rf build/answers
AVRA_MEM_POOL_MB=0 AVRA_COMPILE_SLOT=held:1 sh tools/gate.sh store-fuzz-1; echo "B status $?"
