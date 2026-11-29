set -u
echo "== sh is: $(ls -l /bin/sh)"
curl -fsSL -o gb.tar.gz https://github.com/avra-lang/avra/releases/download/gate-builder/compiler.tar.gz && tar xzf gb.tar.gz build/avra
st() { echo "== $1"; shift; "$@" > build/s.out 2>&1; r=$?; tail -5 build/s.out; echo "== rc=$r"; }
st key-of-head ./wisp release key-of HEAD
mkdir -p build/rl
st latest ./wisp release latest build/rl/latest-avra
tag=$(grep -o 'latest avrac-[0-9a-f]*' build/s.out | head -1 | sed 's/latest avrac-//')
echo "== latest key: $tag"
st fetch-hit ./wisp release fetch "$tag" build/rl/fetched-avra
st same-bytes cmp build/rl/latest-avra build/rl/fetched-avra
st fetch-miss ./wisp release fetch 0000000000000000000000000000000000000000 build/rl/none
st probe-hit ./wisp release probe "$tag"
st probe-miss ./wisp release probe 0000000000000000000000000000000000000000
st route ./wisp release route 0 "$tag" "$tag"
st wisp-build ./wisp --compiler build/avra --path
st publish-dry ./wisp --compiler build/avra release publish "$tag" build/rl/latest-avra --dry-run
st publish-dry-new ./wisp --compiler build/avra release publish 0000000000000000000000000000000000000001 build/rl/latest-avra --dry-run
st witness sh tools/witness_compiler_release.sh
