# A LANDING'S RELEASE, MADE AND TRIED ONCE IT STANDS ON THE TRUNK: a part of there.sh in a file of its own, which packs.sh reads.
#   release-tried <key>   the release of the tree the asking run stands in, by that tree's install/make.sh, tried on bare systems by its
#                         install/bare.sh and put in the pool as <key>'s: 0 where every system was tried whole and nothing went wrong.
#                         Where the pool holds <key>'s, what came of that is said again, and none is made
# IT IS GIVEN OUT TO NOBODY. The pool keeps it encrypted, and it is signed by a key of the pool's own, which no installer a user has
# knows. That key is made with the LLVM it signs too and kept beside it, so an LLVM is made once for as long as its script stands.
# A name in the pool says that it is an `after-` or the `base-` it is made over, and a key: the pool's names are for all to read.
RELEASES_KEPT=2
# Where a release of the pool's own says it comes from: the machine that tries it.
RELEASE_FROM=http://127.0.0.1:8099
# The newest name of the pool's that begins by <begin>, without the number of its one part.
release_newest() { pool_names | cut -d' ' -f2 | grep -F "$1" | grep -m 1 "^$1" | sed 's/[.]0$//'; } # <begin>
# What the pool holds as <name> unpacked in <dir>.
release_down() ( set -o pipefail; pool_down "$1.0" | penc -d | tar xf - -C "$2" ) 2>/dev/null # <name> <dir>
# <what...> of <dir> sent as <name>, and of those that begin by <begin> all but the <kept> newest let go of. What was not encrypted by the
# pool's key is sent nowhere, whatever its making ended by: only `openssl enc` begins its work by that word and a salt.
release_up() { # <name> <begin> <kept> <dir> <what...>
  local name=$1 begin=$2 kept=$3 dir=$4; shift 4
  : > "$dir/part.000"
  ( set -o pipefail; [ -n "$(pool_key)" ] && tar cf - -C "$dir" "$@" | penc > "$dir/part.000" ) && [ "$(head -c 8 "$dir/part.000")" = Salted__ ] ||
    { echo "WRONG $name was not encrypted, so it is laid nowhere"; return 1; }
  part_up "$dir" "$name" 0 || { echo "WRONG $name did not go up"; return 1; }
  pool_off $(pool_names | cut -d' ' -f2 | grep "^$begin" | tail -n +$((kept + 1)))
}
# What came of <key>'s, as whoever tried it said last, with each check that went wrong; it fails where the pool holds no word of it.
release_known() { # <key> <dir>
  pool_names | cut -d' ' -f2 | grep -qxF "after-$1.0" && mkdir "$2/known" && release_down "after-$1" "$2/known" && [ -s "$2/known/out/verdict" ] || return 1
  echo "release-tried $1: tried before, and this is what came of it"; grep '^WRONG' "$2/known/out/tried"; cat "$2/known/out/verdict"
}
# What stands in <dir> gone, and the containers that still read it: a run that is stopped tells none of its own.
release_over() { # <dir>
  local c; for c in $($DOCKER ps -q 2>/dev/null); do ! $DOCKER inspect -f '{{range .Mounts}}{{.Source}} {{end}}' "$c" 2>/dev/null | grep -qF "$1/" || $DOCKER kill "$c" > /dev/null 2>&1; done
  emptied "$1"
}
# The last word on <key>'s, in <dir>, whose trying ended by <status>.
release_word() { echo "$([ "$1" = 0 ] && echo green || echo RED): $(tail -n 1 "$2/out/tried"); $(sed -n 's/^size //p' "$2"/out/newest/*.list) octets of $3, signed by the pool's own key and given out to nobody, in $(($(date +%s) - t0)) s"; } # <status> <dir> <key>
release_tried() { # <key>
  local key=$1 w had made base s t0 install=packages/avra3/install
  pool_there || { echo "release-tried $key: this runner's boot holds no pool" >&2; return 1; }
  cd "$TREE" || return 1
  if [ -z "${DOCKER:-}" ]; then DOCKER=docker; ! lays_tree || DOCKER="sudo -n docker"; fi; export DOCKER
  # a container sees a folder of the disk's own, and never the tree as this run is laid over it
  t0=$(date +%s); mkdir -p "$NAMED"; w=$(mktemp -d "$NAMED/release.XXXXXX"); trap "release_over '$w'" EXIT
  if release_known "$key" "$w"; then grep -q '^green: ' "$w/known/out/verdict"; return; fi
  mkdir "$w/tree" "$w/out"; cp -R $(sed -n "s/^TREE='\(.*\)'\$/\1/p" $install/make.sh) "$w/tree/" || return 1
  had=$(release_newest base-); [ -z "$had" ] || release_down "$had" "$w" || echo "release-tried $key: the LLVM the pool keeps did not come whole, so one is made"
  openssl pkey -in "$w/key.pem" -noout 2>/dev/null || openssl genpkey -algorithm ed25519 -out "$w/key.pem"
  sh "$w/tree/$install/make.sh" "$key" "$w/key.pem" "$RELEASE_FROM" "$w/out" 2>&1; s=$?
  # what is dear is kept whatever became of the release
  made=$(cd "$w/out/llvm" 2>/dev/null && ls -t -- *.sig 2>/dev/null | head -n 1)
  base=base-$(printf %s "${made%%.tar*}" | sha256sum | cut -c1-16)
  if [ -n "$made" ] && [ "$base" != "$had" ]; then release_up "$base" base- 1 "$w" key.pem "out/llvm/${made%.sig}" "out/llvm/$made"; fi
  [ $s = 0 ] || { echo "RED: no release was made of $key"; return 1; }
  sh "$w/tree/$install/bare.sh" "$w/out" 2>&1 | tee "$w/out/tried"; s=${PIPESTATUS[0]}
  release_word "$s" "$w" "$key" > "$w/out/verdict"
  release_up "after-$key" after- "$RELEASES_KEPT" "$w" $(cd "$w" && ls -d out/* | grep -vx out/llvm) || s=1
  release_word "$s" "$w" "$key"
  return "$s"
}
