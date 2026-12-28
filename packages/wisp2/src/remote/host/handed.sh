# WHAT ONE RUNNER HANDS ANOTHER THROUGH THE POOL: a part of there.sh in a file of its own. What a line worked out goes to every runner of
# it, and what one half of a proof made to the other. Each bears a name the pool gives neither a compiler nor a root, so it is laid only
# where a driver names it, and never found by what it holds.
HANDED_NAME='(own-[0-9a-f]{16}|handed)[.][0-9]+-[0-9]+-answers'
# How many seconds after it was put a runner still begins to lay answers handed on, and how many after which they go: what began in time
# has ended long before, since whoever asks for a laying stops it after minutes.
ANSWERS_LAID_S=6600; ANSWERS_GONE_S=7200
# Of the pool's names in <file>, each with its octets, the answers handed on that no runner lays any more let go of, each said: only what
# bears the whole name of one handed on, so no compiler and no root is ever one.
answers_let_go() { # <file>
  local n octets at; grep -E "^$HANDED_NAME " "$1" | while read -r n octets; do
    at=${n#*.}; [ $(($(date +%s) - ${at%%-*})) -gt "$ANSWERS_GONE_S" ] || continue
    if pool_off "$n"; then echo "let go of $n, $octets octets"; else echo "$n, $octets octets, is past its time and was not let go of here"; fi
  done
}
# What the line's store <store> holds beyond the trunk's root it was begun from, all of it worked out by that line, put for every
# runner of it, and told as the name it went up by, its root and its MB. A segment still written is left out after ANSWERS_S. It is
# let go of once no runner lays it any more (answers_let_go). A compiler that keeps answers in another form than the trunk's has a root of
# its own, which no trunk was laid as: that goes up whole, over nothing.
answers_up() { # <key> <store>
  local o root w mb n stamp of over; o=$(own_dir x "${2:-shared}")
  pool_there || { echo "answers-up $1: this runner's boot holds no pool" >&2; return 1; }
  root=$(root_of "$STORE/wisp2-build/$1/avra3"); [ -n "$root" ] || { echo "answers-up $1: its compiler names no store root" >&2; return 1; }
  [ -s "$o/over" ] && read -r stamp of over < "$o/over"
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/answers.XXXXXX")
  if [ "${of:-}" = "$root" ]; then cp "$o/names" "$w/names"; else stamp=whole over=-; echo "whole $root" > "$w/names"; fi
  STORE=$o/store SETTLED_S=$ANSWERS_S settled "$root" "$w" && (cd "$w/engine3/$root" && pooled_names - "$root" "$w" | tail -n +2 | LC_ALL=C comm -12 - <(tail -n +2 "$w/names") | tr '\n' '\0' | perl -0ne 'chomp; unlink') &&
    { echo "$stamp $root $over"; sha256sum "$STORE/wisp2-build/$1/avra3" | cut -d' ' -f1; } > "$w/over" && mb=$(du -sm "$w/engine3" | cut -f1) &&
    [ "$(free_mb)" -ge $((mb / 3 + 512)) ] || { emptied "$w"; echo "answers-up $1: what $root was given could not be linked, or has no room" >&2; return 1; }
  n=own-$1.$(date +%s)-$$-answers
  ( set -o pipefail; tar cf - -C "$w" over names engine3 | zstd -T0 -3 -q | penc > "$w/pack" ) && pool_up "$w/pack" "$n" || { emptied "$w"; echo "answers-up $1: $mb MB did not go up" >&2; return 1; }
  emptied "$w"; echo "{\"name\":\"$n\",\"root\":\"$root\",\"mb\":$mb}"
}
# What was handed on as <name> let go of, once no runner is to lay it: `gone`. No other name of the pool's is ever let go of so.
answers_off() { # <name>
  [[ $1 =~ ^$HANDED_NAME$ ]] || { echo "answers-off: $1 names no answers handed on" >&2; return 1; }
  pool_there && pool_off "$1" && echo gone
}
# What the pool holds as <name>, <mb> MB of the root <root>, laid in the line's store <store> here: `laid`. All of the trunk's root it
# stands over, if any, is linked there first, before the rest is fetched, whichever trunk stands here now. It fails, and lays none of it,
# where either does not come whole: an answer may name what lies in both.
answers_down() { # <name> <root> <mb> <store>
  local o w over by key at=${1#*.}; o=$(own_dir x "${4:-shared}"); [ -n "$o" ] || { echo "answers-down $1: ${4:-shared} is no line's store" >&2; return 1; }
  [ $(($(date +%s) - ${at%%-*})) -le "$ANSWERS_LAID_S" ] || { echo "answers-down $1: it was put too long ago, so it may be let go of as it is laid" >&2; return 1; }
  [ "$(free_mb)" -ge $(($3 + FLOOR)) ] || { echo "answers-down $1: $(free_mb) MB free, too few to lay $3 MB" >&2; return 1; }
  mkdir -p "$TEMP" "$o/store"; w=$(mktemp -d "$TEMP/answers.XXXXXX")
  # its first two files say what it stands over, and no more of it is read for them
  { pool_down "$1" | penc -d | zstd -dcq | tar xf - -C "$w" --occurrence=1 over names; } 2>/dev/null
  [ -s "$w/over" ] && [ -s "$w/names" ] || { emptied "$w"; echo "answers-down $1: it did not come whole" >&2; return 1; }
  { read -r _ _ over; read -r by || :; } < "$w/over"; key=${1#own-}; key=${key%%.*}; own_down "$key" > /dev/null
  [ -z "$by" ] || [ ! -x "$STORE/wisp2-build/$key/avra3" ] || [ "$by" = "$(sha256sum "$STORE/wisp2-build/$key/avra3" | cut -d' ' -f1)" ] || { emptied "$w"; echo "answers-down $1: another compiler of $key worked it out than the one that stands here, which would find little of it" >&2; return 1; }
  [ "$over" = - ] || { mkdir "$w/$over" && mv "$w/names" "$w/$over/pooled.names" && linked_from_any "$o" "$2" "$w/$over/pooled.names" "$over"; } || { emptied "$w"; echo "answers-down $1: the root of the trunk's $over it stands over lies whole neither here nor in the pool: $(tail -n 1 "$o/said" 2>/dev/null)" >&2; return 1; }
  ( set -o pipefail; pool_down "$1" | penc -d | zstd -dcq | tar xf - -C "$w" ) || { emptied "$w"; echo "answers-down $1: it did not come whole" >&2; return 1; }
  STORE=$o/store root_met "$w" "$2" "$$" || { emptied "$w"; echo "answers-down $1: it could not be laid" >&2; return 1; }
  emptied "$w"; echo laid
}
# What this store keeps packed as <key> put for one runner of the proof that made it: told as the name it went up by, its sha256 and its MB.
pack_up() { # <key>
  local w f=$STORE/wisp2-build/$1/avra3.tgz n
  n=handed.$(date +%s)-$$-answers
  pool_there || { echo "pack-up $1: this runner's boot holds no pool" >&2; return 1; }
  [ -f "$f" ] || { echo "pack-up $1: it is not kept packed here" >&2; return 1; }
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/pack.XXXXXX")
  penc < "$f" > "$w/pack" && pool_up "$w/pack" "$n" || { emptied "$w"; echo "pack-up $1: it did not go up" >&2; return 1; }
  emptied "$w"; echo "{\"name\":\"$n\",\"sum\":\"$(sha256sum "$f" | cut -d' ' -f1)\",\"mb\":$(($(stat -c %s "$f") >> 20))}"
}
# What pack_up put as <name> laid in this store as <key>: `laid`. It fails, and lays nothing, unless its octets are <sha256>'s.
pack_down() { # <key> <name> <sha256>
  local w; pool_there || { echo "pack-down $2: this runner's boot holds no pool" >&2; return 1; }
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/pack.XXXXXX")
  ( set -o pipefail; pool_down "$2" | penc -d > "$w/pack" ) 2>/dev/null && [ "$(sha256sum "$w/pack" | cut -d' ' -f1)" = "$3" ] || { emptied "$w"; echo "pack-down $2: it did not come whole" >&2; return 1; }
  ( set -o pipefail; gzip -dc "$w/pack" | store_put "$1" ) || { emptied "$w"; return 1; }
  emptied "$w"; echo laid
}
