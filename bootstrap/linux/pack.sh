#!/bin/bash
# pack.sh: this tree's compiler and the store it filled, as a pack another machine starts from (start.sh takes it).
#   bash bootstrap/linux/pack.sh <avra3> <out> [key.pem]
# <avra3> is this commit's own compiler, <out> an empty directory, <key.pem> the Ed25519 key a pack is signed by. A pack is
# <commit>.manifest, <commit>.sig over it, and the parts it names, each by its octets and its sha256. One made with no key
# has no <commit>.sig: who holds the key signs it elsewhere, so none of a tree's code runs where the key is.
set -euo pipefail; export LC_ALL=C
AVRA=$(realpath "$1"); OUT=$(realpath "$2"); KEY=${3:+$(realpath "$3")}; STORE=${AVRA_MACHINE_STORE_DIR:?}
refused() { echo "pack: $*" >&2; exit 1; }
[ -z "$(ls -A "$OUT")" ] || refused "$OUT holds something already"
[ -z "$(git status --porcelain)" ] || refused "the tree is not its commit's alone"
C=$(git rev-parse HEAD); P=$OUT/$C
"$AVRA" --collect --force --less > /dev/null
# A store holds a root for each form of answer a compiler has kept, and a compiler opens its own form's alone, which it marks
# as used: the root this one opened last is all that is packed.
ROOT=$(cd "$STORE" && ls -t engine3/*/used | head -n 1); ROOT=${ROOT%/used}; [ -n "$ROOT" ] || refused "$AVRA opened no store at $STORE"

# WHAT A PACK NEVER CARRIES: the path of a home folder, a path of the lead's own notes, or what the environment holds
# under a secret's name
barred() {
  echo "$HOME/"; echo "/.lead/"
  env -0 | while IFS= read -r -d '' e; do
    case ${e%%=*} in *TOKEN* | *SECRET* | *PASSWORD* | *KEY* | *CREDENTIAL*) v=${e#*=}; [ ${#v} -lt 8 ] || printf '%s\n' "${v%%$'\n'*}" ;; esac
  done
}
held=$(grep -rlaF -f <(barred) "$STORE/$ROOT" "$AVRA" || true)
[ -z "$held" ] || refused "a home folder's path, the lead's notes or a secret's value stands in $(echo "$held" | wc -l) of its files, the first $(echo "$held" | head -n 1)"

# A store says the same thing far apart, so what is packed is looked for a GiB back, and packed.sh reads it by the same.
tar -C "$STORE" -cf - "$ROOT" -C "$(dirname "$AVRA")" --transform "s|^$(basename "$AVRA")\$|avra3|" "$(basename "$AVRA")" |
  zstd -q -3 -T0 --long=30 | split -b "${AVRA_PACK_PART:-256M}" -d -a 3 - "$P."
{
  echo "avra-pack 1"; echo "commit $C"; echo "machine $(uname -m)"; echo "llvm $("$LLVM_PREFIX/bin/llvm-config" --version)"
  echo "made $(date +%s)"
  for f in "$P".[0-9]*; do echo "part ${f##*/} $(stat -c %s "$f") $(sha256sum "$f" | cut -d' ' -f1)"; done
} > "$P.manifest"
[ -z "$KEY" ] || openssl pkeyutl -sign -rawin -inkey "$KEY" -in "$P.manifest" -out "$P.sig"
echo "pack: $C, $(grep -c '^part' "$P.manifest") parts, $(du -cm "$P".[0-9]* | tail -n 1 | cut -f1) MB"
