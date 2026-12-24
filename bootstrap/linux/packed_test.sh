#!/bin/bash
# What pack.sh makes and packed.sh takes, over a small tree, a stand-in compiler and a key of this run's own.
#   bash bootstrap/linux/packed_test.sh
set -eu; export LC_ALL=C; HERE=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/nobody LLVM_PREFIX=$T/llvm AVRA_PACK_PART=2K; failed=0
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@localhost GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@localhost
mkdir -p "$T/llvm/bin" "$T/tree" "$T/fill/engine3/now" "$T/fill/engine3/older" "$T/made" "$T/out"
printf '#!/bin/sh\necho ${SAID_LLVM:-22.1.8}\n' > "$T/llvm/bin/llvm-config"; printf '#!/bin/sh\ntouch "$AVRA_MACHINE_STORE_DIR/engine3/now/used"\n' > "$T/made/own"
chmod +x "$T/llvm/bin/llvm-config" "$T/made/own"; head -c 9000 /dev/urandom > "$T/fill/engine3/now/answers"; touch -d "1 hour ago" "$T/fill/engine3/older/used"
for k in key other; do openssl genpkey -algorithm ed25519 -out "$T/$k.pem"; done; openssl pkey -in "$T/key.pem" -pubout -out "$T/key.pub"
cd "$T/tree"; git init -q; git commit -q --allow-empty -m one; ONE=$(git rev-parse HEAD)
made() { AVRA_MACHINE_STORE_DIR=$T/fill bash "$HERE/pack.sh" "$T/made/own" "$1" "$2"; }
made "$T/out" "$T/key.pem" > /dev/null
git commit -q --allow-empty -m two; TWO=$(git rev-parse HEAD)

say() { echo "$*"; }
# A start over the packs in <dir>, into a store of nothing: what it says, then what stands laid.
started() {
  rm -rf "$T/at"; mkdir -p "$T/at/store"
  ( export AVRA_PACKS=file://$1 AVRA_PACK_PUB=${PUB:-$T/key.pub} AVRA_MACHINE_STORE_DIR=$T/at/store; . "$HERE/packed.sh"
    packed "$T/at/build/avra3" && echo LAID; ls -A "$T/at/store" ) 2>&1 || true
}
held() { # <case> <what it says> <said>
  case "$3" in *"$2"*) echo "ok   $1" ;; *) failed=1; echo "FAIL $1: wanted '$2' in: $3" ;; esac
}
# No case but the first lays a thing, or leaves one behind.
refused() { held "$1" "$2" "$3"; case "$3" in *LAID* | *engine3* | *pack.*) failed=1; echo "FAIL $1: something was laid: $3" ;; esac; [ ! -e "$T/at/build/avra3" ] || { failed=1; echo "FAIL $1: a compiler stands"; }; }
altered() { rm -rf "$T/bad"; cp -r "$T/out" "$T/bad"; }

said=$(started "$T/out"); held "a pack one commit behind is laid" "1 commits behind" "$said"; held "and stands" LAID "$said"
cmp -s "$T/fill/engine3/now/answers" "$T/at/store/engine3/now/answers" && [ -x "$T/at/build/avra3" ] || { failed=1; echo "FAIL what is laid is not what was packed"; }
[ ! -e "$T/at/store/engine3/older" ] && echo "ok   another compiler's root is left out" || { failed=1; echo "FAIL another compiler's root is packed"; }
altered; printf x | dd of="$T/bad/$ONE.001" conv=notrunc 2> /dev/null; refused "a part altered" "did not come whole" "$(started "$T/bad")"
altered; truncate -s 100 "$T/bad/$ONE.001"; refused "a part cut short" "did not come whole" "$(started "$T/bad")"
altered; rm "$T/bad/$ONE.001"; refused "a part gone" "did not come whole" "$(started "$T/bad")"
altered; sed -i 's/^made .*/made 1/' "$T/bad/$ONE.manifest"; refused "a manifest altered" "signature does not hold" "$(started "$T/bad")"
altered; rm "$T/bad/$ONE.sig"; refused "a manifest unsigned" "signature does not hold" "$(started "$T/bad")"
altered; for e in manifest sig; do mv "$T/bad/$ONE.$e" "$T/bad/$TWO.$e"; done; refused "an older pack under a newer one's name" "it is the pack of $ONE" "$(started "$T/bad")"
refused "another LLVM" "made with LLVM 22.1.8" "$(SAID_LLVM=22.1.2 started "$T/out")"
altered; rm "$T/bad/$ONE".[0-9]*; refused "another LLVM, known before a part is fetched" "made with LLVM 22.1.8" "$(SAID_LLVM=22.1.2 started "$T/bad")"
altered; sed -i "s/^machine .*/machine other/" "$T/bad/$ONE.manifest"; openssl pkeyutl -sign -rawin -inkey "$T/key.pem" -in "$T/bad/$ONE.manifest" -out "$T/bad/$ONE.sig"
refused "another machine's" "it is for other" "$(started "$T/bad")"
openssl pkeyutl -sign -rawin -inkey "$T/other.pem" -in "$T/out/$ONE.manifest" -out "$T/bad/$ONE.sig"; cp "$T/out/$ONE.manifest" "$T/bad/"
refused "another's key" "signature does not hold" "$(started "$T/bad")"
refused "no public key" "none can be trusted" "$(PUB=$T/none started "$T/out")"
mkdir "$T/empty"; refused "no pack" "no pack of the last" "$(started "$T/empty")"

# What a pack never carries, refused as it is made
unmade() { rm -rf "$T/new"; mkdir "$T/new"; held "$1" "$2" "$(made "$T/new" "$T/key.pem" 2>&1 || true)"; [ -z "$(ls -A "$T/new")" ] || { failed=1; echo "FAIL $1: a pack was made"; }; }
echo "$HOME/tree/x.av" > "$T/fill/engine3/now/path"; unmade "a home folder's path" "a home folder's path, the lead's notes or a secret's value"; rm "$T/fill/engine3/now/path"
echo "/elsewhere/.lead/note.md" > "$T/fill/engine3/now/lead"; unmade "a path of the lead's notes" "the lead's notes"; rm "$T/fill/engine3/now/lead"
echo "it is s3cr3tvalue" > "$T/fill/engine3/now/word"; SOME_TOKEN=s3cr3tvalue unmade "a secret's value" "a home folder's path, the lead's notes or a secret's value"; rm "$T/fill/engine3/now/word"
touch stray; unmade "a tree with a change of its own" "not its commit's alone"
[ $failed = 0 ] && echo "packed_test: all held"; exit $failed
