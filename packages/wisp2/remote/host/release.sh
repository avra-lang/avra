# A LANDING'S RELEASE, MADE AND TRIED ONCE IT STANDS ON THE TRUNK: a part of there.sh in a file of its own, which packs.sh reads.
#   release-tried <key> [<commit>]   the release of the tree the asking run stands in, that landing's, by that tree's install/make.sh, tried
#                         on bare systems by its install/bare.sh and put in the pool as <key>'s: 0 where every system was tried whole and
#                         nothing went wrong. Where the pool holds <key>'s, what came of that is said again, and none is made
#   release-laid [<key>]  the newest green release of the pool, or <key>'s whatever came of it, laid whole in a folder of this runner's disk,
#                         with what came of it, its key, its sizes, and the lines that install it here
#   release-made <key>    the release of the tree the asking run stands in, made as release-tried makes one and laid as release-laid lays one:
#                         the pool is given nothing of it but an LLVM it lacked, and it is tried by nobody
#   llvm-laid [<by>]      the LLVM a compiler carries, made of its source by the install/llvm.sh whose sha256 begins by <by>, this script's own
#                         where none is said, laid here from the pool where it does not stand: the folder it lies in. It fails, and names
#                         it, where the pool has none that comes whole: no other LLVM is laid in its place
# IT IS GIVEN OUT TO NOBODY. The pool keeps it encrypted, and the key it is signed by is made for it and gone with the run that made it, so
# no installer a user has knows it. To hand one out, whoever holds the real key signs it as it lies: install/sign.sh, which moves no
# octet of what was tried. A name in the pool says that it is an `after-`, which came out green, a `red-` or an `llvm-`, the processor it
# is for, and a key: the pool's names are for all to read.
# A RELEASE IS ITS PROCESSOR'S: its key says its sources alone, so those of two processors have one, and a runner asks for, keeps and lays
# its own processor's and no other. IT MAY BE GIVEN OUT ONLY WHERE EVERY PROCESSOR'S CAME OUT GREEN, which release-laid says last. The x86-64 one is
# made once a day, so before a release is given out it is asked for by its key, from a tree of its commit:
#   ./wisp2 remote run --whole --on x64-release <task> 'bash packages/wisp2/remote/host/there.sh release-tried <key> <commit>'
RELEASES_KEPT=2; REDS_KEPT=1; RELEASES=${LANES%/*}/releases; INSTALL=packages/avra3/install
# Where a release of the pool's own says it comes from: the machine that tries it.
RELEASE_FROM=http://127.0.0.1:8099
# The names of this processor's releases, or of <processor>'s, that are of <kind>, and of <key> where one is said, as a pattern. One that names no processor was
# put before any did, and is arm64's.
release_like() { # <kind> [<key> [<processor>]]
  local of; of=${3:-$(uname -m)}-; [ "$of" != aarch64- ] || of="($of)?"; echo "$1-$of${2:-[^-]+}"
}
# Those of the pool's names that are like <pattern>, the newest first, without the number of its one part.
release_names() { pool_names | cut -d' ' -f2 | sed 's/[.]0$//' | grep -xE "$1"; } # <pattern>
# The newest name of the pool's that begins by <begin>, without the number of its one part.
release_newest() { pool_names | cut -d' ' -f2 | grep -F "$1" | grep -m 1 "^$1" | sed 's/[.]0$//'; } # <begin>
# What the pool holds as <name> unpacked in <dir>.
release_down() ( set -o pipefail; pool_down "$1.0" | penc -d | tar xf - -C "$2" ) 2>/dev/null # <name> <dir>
# <what...> of <dir> sent as <name>, and of those like <pattern> all but the <kept> newest let go of. What was not encrypted by the
# pool's key is sent nowhere, whatever its making ended by: only `openssl enc` begins its work by that word and a salt.
release_up() { # <name> <pattern> <kept> <dir> <what...>
  local name=$1 like=$2 kept=$3 dir=$4; shift 4
  : > "$dir/part.000"
  ( set -o pipefail; [ -n "$(pool_key)" ] && tar cf - -C "$dir" "$@" | penc > "$dir/part.000" ) && [ "$(head -c 8 "$dir/part.000")" = Salted__ ] ||
    { echo "WRONG $name was not encrypted, so it is laid nowhere"; return 1; }
  part_up "$dir" "$name" 0 || { echo "WRONG $name did not go up"; return 1; }
  pool_off $(release_names "$like" | tail -n +$((kept + 1)) | sed 's/$/.0/')
}
# THE LLVM A COMPILER CARRIES, as the pool holds it and as it is laid: `llvm-<processor>-<by>-<of>`, <by> the first 16 of the sha256 of the
# install/llvm.sh that made it, the trunk's here, and <of> what that script calls it, by its source, the C library, the clang and all else
# it is made of. It is sealed as a pack is, with the sha256 of what is inside and the key install/llvm.sh knows it by, which signs nothing
# else. The two newest stay.
LLVM_BY=c59adf5c01c2b916; LLVMS=${LANES%/*}/llvm; LLVMS_KEPT=2
# How long the making of one may take before another begins, and how often one that waits looks for it, in seconds.
LLVM_MOST_S=${WARM_LLVM_MOST_S:-9000}; LLVM_ASKED_S=${WARM_LLVM_ASKED_S:-60}
llvm_name() { echo "llvm-$(uname -m)-${1:-$LLVM_BY}"; } # [<by>]
# The LLVM by <by> the pool holds, or that this runner is to make: nothing. One is made by a single runner: whoever finds it claimed waits.
llvm_awaited() { # <by>
  local n at mine; n=$(llvm_name "$1"); mine=making-$n
  while :; do
    at=$(release_newest "$n-"); [ -z "$at" ] || { echo "$at"; return; }
    ! pool_up <(date +%s) "$mine" || return 0
    at=$(pool_down "$mine")
    [ $(($(date +%s) - ${at:-0})) -lt "$LLVM_MOST_S" ] || { pool_off "$mine"; continue; }
    echo "$n: another runner makes it, which is waited for" >&2; sleep "$LLVM_ASKED_S"
  done
}
# <file> of <dir> put as the LLVM by <by>, in place of <bad> where that did not come whole.
llvm_up() { # <by> <dir> <file> [<bad>]
  local n of; of=${3%.tar*}; n=$(llvm_name "$1")-${of##*-}
  [ -z "${4:-}" ] || pool_off "$4.0"
  ! pool_names | cut -d' ' -f2 | grep -qxF "$n.0" || return 0
  sha256sum < "$2/out/llvm/$3" | cut -d' ' -f1 > "$2/sha256" && release_up "$n" "llvm-$(uname -m)-.*" "$LLVMS_KEPT" "$2" key.pem sha256 "out/llvm/$3" "out/llvm/$3.sig" && echo "$n: put in the pool"
}
llvm_laid() { # [<by>]
  local d; d=$LLVMS/$(llvm_name "${1:-}"); mkdir -p "$LLVMS"
  [ -d "$d" ] || with_lock "$LLVMS/lock" "$SELF" llvm-brought "${d##*/}" >&2 || return 1
  echo "$d"
}
llvm_brought() ( # <name>
  [ ! -d "$LLVMS/$1" ] || exit 0
  pool_there || { echo "$1: this runner's boot holds no pool"; exit 1; }
  t0=$(date +%s%N); since() { echo $((($(date +%s%N) - t0) / 1000000)); }; w=$(mktemp -d "$LLVMS/next.XXXXXX"); trap 'emptied "$w"' EXIT
  n=$(release_newest "$1-"); [ -n "$n" ] && release_down "$n" "$w" && [ "$(sha256sum < "$(ls "$w"/out/llvm/*.zst)" | cut -d' ' -f1)" = "$(cat "$w/sha256")" ] || { echo "$1: the pool has none that comes whole, and no other LLVM is laid for it"; exit 1; }
  came=$(since); ( set -o pipefail; zstd -dcq --long=27 "$w"/out/llvm/*.zst | tar xf - -C "$w" ) && [ -f "$w/llvm/lib/libavra_llvm.a" ] || { echo "$1: what the pool holds is no LLVM to carry"; exit 1; }
  mv -T "$w/llvm" "$LLVMS/$1" || exit 1
  ls -dt "$LLVMS"/llvm-* | tail -n +$((LLVMS_KEPT + 1)) | while read -r d; do emptied "$d"; done
  echo "$1: laid in $(since) ms, of which $came to bring and open it"
)
# The name this processor's of <key> stands by in the pool, green or red; nothing where it holds none.
release_named() { release_names "$(release_like '(after|red)' "$1")" | head -n 1; } # <key>
# What came of <key>'s, as whoever tried it said last, with each check that went wrong; it fails where the pool holds no word of it.
release_known() { # <key> <dir>
  local n; n=$(release_named "$1"); [ -n "$n" ] && mkdir "$2/known" && release_down "$n" "$2/known" && [ -s "$2/known/out/verdict" ] || return 1
  echo "release-tried $1: tried before, and this is what came of it"; grep '^WRONG' "$2/known/out/tried"; cat "$2/known/out/verdict"
}
# Whether what lies in <dir> is a release as it was signed: its list by the key its installer knows, its archive by the sum of its list.
release_whole() { # <dir>
  local list key; list=$(ls "$1"/newest/*.list 2>/dev/null) && key=$(sed -n "s/^KEY='\(.*\)'\$/\1/p" "$1/install.sh") &&
    openssl pkeyutl -verify -pubin -inkey <(printf '%s\n' '-----BEGIN PUBLIC KEY-----' "$key" '-----END PUBLIC KEY-----') -rawin -in "$list" -sigfile "$list.sig" > /dev/null 2>&1 &&
    [ "$(sha256sum < "$1/$(sed -n 's/^archive //p' "$list")" | cut -d' ' -f1)" = "$(sed -n 's/^sha256 //p' "$list")" ]
}
# <dir>/out laid as <key>'s in place of one that stood, and the three newest kept; then where it lies, what it is and how it is installed.
release_set() { # <key> <dir>
  local at=$RELEASES/$1 h=${RELEASE_FROM#http://} d; release_whole "$2/out" || { echo "$1: what came is not a release as it was signed, so it is laid nowhere" >&2; return 1; }
  mkdir -p "$RELEASES"; emptied "$at"; mv -T "$2/out" "$at" || return 1
  ls -dt "$RELEASES"/*/ | tail -n +4 | while read -r d; do emptied "$d"; done
  echo "$at"; grep -h -E '^(release|machine|glibc|size|laid) ' "$at"/newest/*.list; cat "$at/verdict" 2>/dev/null || echo "tried by nobody"
  echo "to install it on this runner, in a folder of your own:"
  echo "  (cd $at && exec python3 -m http.server -b ${h%:*} ${h#*:} > /dev/null 2>&1) &"
  echo "  AVRA_HOME=<folder> sh $at/install.sh"
}
# Whether <key>'s may be given out, by what the pool says of each processor's.
release_stands() { # <key>
  local m whys=; for m in aarch64 x86_64; do
    case $(release_names "$(release_like '(after|red)' "$1" "$m")" | head -n 1) in after-*) ;; red-*) whys+=", $m's is red" ;; *) whys+=", $m's is not in the pool" ;; esac
  done
  echo "to be given out: ${whys:-yes, green on each processor}" | sed 's/: , /: no, /'
}
release_laid() { # [<key>]
  local n w names; pool_there || { echo "release-laid: this runner's boot holds no pool" >&2; return 1; }
  mkdir -p "$NAMED"; w=$(mktemp -d "$NAMED/release.XXXXXX"); trap "emptied '$w'" EXIT
  if [ -n "${1:-}" ]; then names=$(release_named "$1"); else names=$(release_names "$(release_like after)"); fi
  for n in $names; do
    mkdir "$w/$n" && release_down "$n" "$w/$n" || { echo "$n: it did not come whole" >&2; continue; }
    [ -n "${1:-}" ] || grep -qs '^green: ' "$w/$n/out/verdict" || continue
    release_set "${1:-${n##*-}}" "$w/$n" && { release_stands "${n##*-}"; return 0; }
  done
  echo "release-laid: the pool holds no ${1:+release }${1:-green release} that comes whole" >&2; return 1
}
# What stands in <dir> gone, and the containers that still read it: a run that is stopped tells none of its own.
release_over() { # <dir>
  local c; for c in $($DOCKER ps -q 2>/dev/null); do ! $DOCKER inspect -f '{{range .Mounts}}{{.Source}} {{end}}' "$c" 2>/dev/null | grep -qF "$1/" || $DOCKER kill "$c" > /dev/null 2>&1; done
  emptied "$1"
}
# The last word on <key>'s, of the landing <commit> where one is named, in <dir>, whose trying ended by <status>.
release_word() { echo "$([ "$1" = 0 ] && echo green || echo RED): $(tail -n 1 "$2/out/tried"); $(sed -n 's/^size //p' "$2"/out/newest/*.list) octets of $3${4:+, the landing $4}, signed by a key of its own that is gone and given out to nobody, in $(($(date +%s) - t0)) s"; } # <status> <dir> <key> [<commit>]
# The release <key> of the tree this stands in, made in <dir>/out by an LLVM of the pool's and signed by a key that is made for it.
release_making() { # <key> <dir>
  local key=$1 w=$2 by had bad= made s
  mkdir "$w/tree" "$w/out"; ( set -o pipefail; tar cf - $(sed -n "s/^TREE='\(.*\)'\$/\1/p" $INSTALL/make.sh) | tar xf - -C "$w/tree" ) || return 1
  by=$(sha256sum "$INSTALL/llvm.sh" | cut -c1-16); had=$(llvm_awaited "$by")
  [ -n "$had" ] || trap "pool_off 'making-$(llvm_name "$by")'; release_over '$w'" EXIT
  # one laid before an LLVM was named by its script is the trunk's
  [ -n "$had" ] || [ "$by" != "$LLVM_BY" ] || had=$(release_newest base-)
  [ -z "$had" ] || release_down "$had" "$w" || { echo "release $key: the LLVM the pool keeps did not come whole, so one is made"; bad=$had; }
  openssl pkey -in "$w/key.pem" -noout 2>/dev/null || openssl genpkey -algorithm ed25519 -out "$w/key.pem"
  sh "$w/tree/$INSTALL/make.sh" "$key" "$w/key.pem" "$RELEASE_FROM" "$w/out" 2>&1; s=$?
  # a container run by root leaves root's files, which the key made here is to sign
  [ "${DOCKER#sudo }" = "$DOCKER" ] || sudo -n chown -R "$(id -u):$(id -g)" "$w/out"
  # what is dear is kept whatever became of the release
  made=$(cd "$w/out/llvm" 2>/dev/null && ls -t -- *.sig 2>/dev/null | head -n 1)
  [ -z "$made" ] || llvm_up "$by" "$w" "${made%.sig}" "$bad"
  [ "${had#llvm-}" != "$had" ] || pool_off "making-$(llvm_name "$by")"; trap "release_over '$w'" EXIT
  [ $s = 0 ] && openssl genpkey -algorithm ed25519 -out "$w/own.pem" && sh "$w/tree/$INSTALL/sign.sh" "$w/out" "$w/own.pem" "$RELEASE_FROM" || { echo "RED: no release was made of $key"; return 1; }
}
# A folder of the disk's own, where a container sees what lies in it, gone as this ends; and what runs a container.
release_begun() {
  pool_there || { echo "$1 $2: this runner's boot holds no pool" >&2; return 1; }
  cd "$TREE" || return 1
  if [ -z "${DOCKER:-}" ]; then DOCKER=docker; ! lays_tree || DOCKER="sudo -n docker"; fi; export DOCKER
  t0=$(date +%s); mkdir -p "$NAMED"; w=$(mktemp -d "$NAMED/release.XXXXXX"); trap "release_over '$w'" EXIT
}
release_made() { # <key>
  local w t0; release_begun release-made "$1" && release_making "$1" "$w" || return 1
  emptied "$w/out/llvm"; release_set "$1" "$w"
}
release_tried() { # <key> [<commit>]
  local key=$1 w s t0 as=red kept=$REDS_KEPT
  release_begun release-tried "$key" || return 1
  if release_known "$key" "$w"; then grep -q '^green: ' "$w/known/out/verdict"; return; fi
  release_making "$key" "$w" || return 1
  sh "$w/tree/$INSTALL/bare.sh" "$w/out" 2>&1 | tee "$w/out/tried"; s=${PIPESTATUS[0]}
  release_word "$s" "$w" "$key" "${2:-}" > "$w/out/verdict"
  [ "$s" != 0 ] || { as=after; kept=$RELEASES_KEPT; }
  release_up "$as-$(uname -m)-$key" "$(release_like "$as")" "$kept" "$w" $(cd "$w" && ls -d out/* | grep -vx out/llvm) || s=1
  release_word "$s" "$w" "$key" "${2:-}"
  return "$s"
}
