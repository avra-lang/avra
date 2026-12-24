# packed.sh: a machine's start from a pack (pack.sh), read by start.sh. `packed` lays the newest pack this tree descends
# from, or says why none is laid, and then a compiler is made by the seed.
# NOTHING OF A PACK IS READ BEFORE ITS SIGNATURE HOLDS: the manifest is signed, and names each part by its sha256 and the
# commit it was asked by, so neither a part nor an older pack under a newer one's name can take its place.
PACKS=${AVRA_PACKS:-https://github.com/avra-lang/avra/releases/download/packs-$(uname -m)}
PACK_PUB=${AVRA_PACK_PUB:-$(dirname "${BASH_SOURCE[0]}")/pack.pub}
# How many commits back a pack is asked for.
PACK_BACK=60

# <names...> fetched from PACKS into <dir>, eight at once; one that stands nowhere is left out.
fetched() {
  local d=$1; shift; local n
  for n in "$@"; do printf 'url = "%s/%s"\noutput = "%s/%s"\n' "$PACKS" "$n" "$d" "$n"; done |
    curl -fsSL -Z --parallel-max 8 --retry 3 --connect-timeout 10 -K - 2> /dev/null || true
}
told_of() { sed -n "s/^$2 //p" "$1"; }

# Why the pack of <commit> in <dir> is not this machine's to run; empty where it is.
unfit() {
  local m=$1/$2.manifest
  openssl pkeyutl -verify -rawin -pubin -inkey "$PACK_PUB" -in "$m" -sigfile "$1/$2.sig" > /dev/null 2>&1 || { echo "its signature does not hold"; return; }
  [ "$(head -n 1 "$m")" = "avra-pack 1" ] || { echo "it is of another form"; return; }
  [ "$(told_of "$m" commit)" = "$2" ] || { echo "it is the pack of $(told_of "$m" commit)"; return; }
  [ "$(told_of "$m" machine)" = "$(uname -m)" ] || { echo "it is for $(told_of "$m" machine)"; return; }
  [ "$(told_of "$m" llvm)" = "$("$LLVM_PREFIX/bin/llvm-config" --version)" ] || echo "it was made with LLVM $(told_of "$m" llvm)"
}

# Why the parts in <dir> are not those the manifest <m> names; empty where they are.
torn() {
  local n size sum
  told_of "$2" part | while read -r n size sum; do
    [ "$(stat -c %s "$1/$n" 2> /dev/null)" = "$size" ] && echo "$sum  $1/$n" | sha256sum -c --status 2> /dev/null || { echo "its part $n did not come whole"; break; }
  done
}

# The newest fit pack laid: its compiler as <avra3>, its store as the machine's. It fails, having said why, where none is.
packed() {
  local at=$1 d c why began commits; began=$(date +%s)
  [ -f "$PACK_PUB" ] || { say "no pack: $PACK_PUB does not stand, so none can be trusted"; return 1; }
  [ ! -e "$AVRA_MACHINE_STORE_DIR/engine3" ] || { say "no pack: a store stands at $AVRA_MACHINE_STORE_DIR"; return 1; }
  d=$(mktemp -d "$AVRA_MACHINE_STORE_DIR/pack.XXXXXX"); commits=$(git rev-list -n $PACK_BACK HEAD)
  fetched "$d" $(for c in $commits; do echo "$c.manifest" "$c.sig"; done)
  for c in $commits; do
    [ -f "$d/$c.manifest" ] || continue
    why=$(unfit "$d" "$c"); [ -z "$why" ] || { say "the pack of ${c:0:10} is passed by: $why"; continue; }
    fetched "$d" $(told_of "$d/$c.manifest" part | cut -d' ' -f1)
    why=$(torn "$d" "$d/$c.manifest"); [ -z "$why" ] || { say "the pack of ${c:0:10} is passed by: $why"; continue; }
    mkdir "$d/laid"
    if told_of "$d/$c.manifest" part | cut -d' ' -f1 | sed "s|^|$d/|" | xargs cat | zstd -dqc --long=30 | tar -xf - -C "$d/laid" --no-same-owner; then
      mkdir -p "$(dirname "$at")"; mv "$d/laid/avra3" "$at" && mv "$d/laid/engine3" "$AVRA_MACHINE_STORE_DIR/engine3" || return 1
      say "THE PACK OF ${c:0:10}, $(git rev-list --count "$c..HEAD") commits behind, made $((($(date +%s) - $(told_of "$d/$c.manifest" made)) / 60)) min ago, laid in $(($(date +%s) - began)) s"
      rm -rf "$d"; return 0
    fi
    say "the pack of ${c:0:10} is passed by: it did not unpack"; rm -rf "$d/laid"
  done
  rm -rf "$d"; say "no pack of the last $PACK_BACK commits is this machine's"; return 1
}
