# WHAT ONE RUNNER HANDS ANOTHER THROUGH THE POOL: a part of there.sh in a file of its own. What a line worked out goes to every runner of
# it, and what one half of a proof made to the other. Each bears a name the pool gives neither a compiler nor a root, so it is laid only
# where a driver names it, and never found by what it holds.
HANDED_NAME='(own-[0-9a-f]{16}|handed)[.][0-9]+-[0-9]+-answers'
# What a line worked out lies there in parts, <name>.<n>, sent and brought several at once; <name> itself says how many, and goes up last.
# How many seconds after it was put a runner still begins to lay answers handed on, and how many after which they go: what began in time
# has ended long before, since whoever asks for a laying stops it after minutes.
ANSWERS_LAID_S=6600; ANSWERS_GONE_S=7200
# How many seconds a runner takes at the most to put what a line worked out: some 60 for 3500 MB. And the most MB that is: more of it holds
# what a whole suite worked out there, and does not go up in one file.
ANSWERS_UP_S=${WARM_ANSWERS_UP_S:-120}; ANSWERS_MOST_MB=${WARM_ANSWERS_MOST_MB:-6000}
# Of the pool's names in <file>, each with its octets, the answers handed on that no runner lays any more let go of, each said: only what
# bears the whole name of one handed on, so no compiler and no root is ever one.
answers_let_go() { # <file>
  local n octets at; grep -E "^$HANDED_NAME([.][0-9]+)? " "$1" | while read -r n octets; do
    at=${n#*.}; [ $(($(date +%s) - ${at%%-*})) -gt "$ANSWERS_GONE_S" ] || continue
    if pool_off "$n"; then echo "let go of $n, $octets octets"; else echo "$n, $octets octets, is past its time and was not let go of here"; fi
  done
}
# The own store <dir> of a landing's line given links to the trunk's root as the pool laid it here and to nothing else, so all that
# lies beyond it is what the line worked out. Where no list of that root stands it begins as one beside does. Its `root` says which one the
# line's own compiler opens, which is another where that keeps answers in another form than the trunk's.
begun_line() { # <dir> <lane>
  local r n k=$STORE/wisp2-build/${1##*/line-}/avra3
  if [ ! -s "$1/root" ] && [ -x "$k" ]; then
    r=$(root_of "$k"); [ -z "$r" ] || { mkdir -p "$1/store/engine3/$r/segments" "$1/store/engine3/$r/blobs" && echo "$r" > "$1/root"; }
  fi
  if [ -s "$1/over" ]; then
    read -r _ r _ < "$1/over"; [ ! -d "$1/store/engine3/$r" ] || return 0
    # its root was let go of for room, so what is said of it holds no more
    find "$1" -maxdepth 1 \( -name over -o -name names -o -name handed.names \) -delete
  fi
  r=$(root_of "$(given "$2")"); n=$(names_of "$r")
  [ -n "$n" ] && [ ! -e "$1/store/engine3/$r/beside" ] && with_lock "$1/said" "$SELF" linked_line "$1" "$r" "$n" || begun_beside "$1" "$2"
}
# What the line's store <store> holds beyond the trunk's root it was begun from, all of it worked out by that line, put for every
# runner of it, and told as the name it went up by, its root and its MB. A segment still written is left out after ANSWERS_S. It is
# let go of once no runner lays it any more (answers_let_go). A compiler that keeps answers in another form than the trunk's has a root of
# its own, which no trunk was laid as: that goes up whole, over nothing. Where work was handed on from or to this store before, that goes
# up again and nothing of what its files worked out since. Each step is told as it ends, so one cut off says where it stood.
answers_up() { # <key> <store>
  local s; timeout -k 5 "$ANSWERS_UP_S" bash "$SELF" answers-sent "$@"; s=$?
  [ "$s" != 124 ] || echo "answers-up $1: not in the pool after $ANSWERS_UP_S s" >&2
  return "$s"
}
answers_sent() { # <key> <store>
  local o root w mb n stamp of over steps= step_at= began; began=$(date +%s); o=$(own_dir x "${2:-shared}")
  pool_there || { echo "answers-up $1: this runner's boot holds no pool" >&2; return 1; }
  root=$(root_of "$STORE/wisp2-build/$1/avra3"); [ -n "$root" ] || { echo "answers-up $1: its compiler names no store root" >&2; return 1; }
  [ ! -e "$o/store/engine3/$root/beside" ] || { echo "answers-up $1: its store began with all of $root this machine held and not with the trunk's alone, so what the line worked out is not known apart: $(tail -n 1 "$o/said" 2>/dev/null)" >&2; return 1; }
  [ -s "$o/over" ] && read -r stamp of over < "$o/over"
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/answers.XXXXXX")
  if [ "${of:-}" = "$root" ]; then cp "$o/names" "$w/names"; else stamp=whole over=-; echo "whole $root" > "$w/names"; fi
  STORE=$o/store SETTLED_S=$ANSWERS_S settled "$root" "$w" && handed_only "$w" "$root" "$o/handed.names" && (cd "$w/engine3/$root" && pooled_names - "$root" "$w" | tail -n +2 | LC_ALL=C comm -12 - <(tail -n +2 "$w/names" | LC_ALL=C sort) | tr '\n' '\0' | perl -0ne 'chomp; unlink') &&
    { echo "$stamp $root $over"; sha256sum "$STORE/wisp2-build/$1/avra3" | cut -d' ' -f1; } > "$w/over" && mb=$(du -sm "$w/engine3" | cut -f1) ||
    { emptied "$w"; echo "answers-up $1: what $root was given could not be linked" >&2; return 1; }
  [ "$mb" -le "$ANSWERS_MOST_MB" ] || { emptied "$w"; echo "answers-up $1: $mb MB stand here beyond $([ "$over" = - ] && echo nothing || echo "the trunk's root"), more than the $ANSWERS_MOST_MB of any one line's work ahead, so none of it is sent" >&2; return 1; }
  [ "$(free_mb)" -ge $((mb / 3 + 512)) ] || { emptied "$w"; echo "answers-up $1: $(free_mb) MB free, too few to pack $mb MB" >&2; return 1; }
  step_at=$began; steps=; stepped "$mb MB linked"; echo "$steps" >&2
  n=own-$1.$(date +%s)-$$-answers
  ( set -o pipefail; tar cf - -C "$w" engine3 | zstd -T0 -3 -q | penc | split -d -a 3 -b "$POOL_PART" - "$w/part." ) && ls "$w" | grep -c '^part[.]' > "$w/parts" &&
    { steps=; stepped "$(du -cm "$w"/part.* | tail -n 1 | cut -f1) MB packed"; echo "$steps" >&2; } && at_once "$(cat "$w/parts")" part_up "$w" "$n" &&
    ( set -o pipefail; tar cf - -C "$w" over names parts | zstd -q | penc > "$w/head" ) && pool_up "$w/head" "$n" || { emptied "$w"; echo "answers-up $1: $mb MB did not go up" >&2; return 1; }
  pooled_names - "$root" "$w" | tail -n +2 > "$o/handed.names"
  emptied "$w"; echo "{\"name\":\"$n\",\"root\":\"$root\",\"mb\":$mb}"
}
# Of the root <root> as <dir> links it only what <list> says was handed on: all of it where there is no such list, or some of that is gone.
handed_only() { # <dir> <root> <list>
  [ -s "$3" ] || return 0
  pooled_names - "$2" "$1" | tail -n +2 > "$1/linked"
  [ -z "$(LC_ALL=C comm -13 "$1/linked" "$3")" ] || return 0
  (cd "$1/engine3/$2" && LC_ALL=C comm -23 "$1/linked" "$3" | tr '\n' '\0' | perl -0ne 'chomp; unlink')
}
# What was handed on as <name> let go of, once no runner is to lay it: `gone`. No other name of the pool's is ever let go of so.
answers_off() { # <name>
  [[ $1 =~ ^$HANDED_NAME$ ]] || { echo "answers-off: $1 names no answers handed on" >&2; return 1; }
  local all; pool_there || return 1
  mapfile -t all < <(pool_names | cut -d' ' -f2 | grep -E "^$1([.][0-9]+)?$"); pool_off "${all[@]}" && echo gone
}
# What the pool holds as <name>, <mb> MB of the root <root>, laid in the line's store <store> here: `laid`. All of the trunk's root it
# stands over, if any, is linked there first, before the rest is fetched, whichever trunk stands here now. It fails, and lays none of it,
# where either does not come whole: an answer may name what lies in both.
answers_down() { # <name> <root> <mb> <store>
  local o w over by key at=${1#*.}; o=$(own_dir x "${4:-shared}"); [ -n "$o" ] || { echo "answers-down $1: ${4:-shared} is no line's store" >&2; return 1; }
  [ $(($(date +%s) - ${at%%-*})) -le "$ANSWERS_LAID_S" ] || { echo "answers-down $1: it was put too long ago, so it may be let go of as it is laid" >&2; return 1; }
  [ "$(free_mb)" -ge $(($3 + FLOOR)) ] || { echo "answers-down $1: $(free_mb) MB free, too few to lay $3 MB" >&2; return 1; }
  mkdir -p "$TEMP" "$o/store"; w=$(mktemp -d "$TEMP/answers.XXXXXX")
  { pool_down "$1" | penc -d | zstd -dcq | tar xf - -C "$w"; } 2>/dev/null
  [ -s "$w/over" ] && [ -s "$w/names" ] && [ -s "$w/parts" ] || { emptied "$w"; echo "answers-down $1: it did not come whole" >&2; return 1; }
  { read -r _ _ over; read -r by || :; } < "$w/over"; key=${1#own-}; key=${key%%.*}; own_down "$key" > /dev/null
  [ -z "$by" ] || [ ! -x "$STORE/wisp2-build/$key/avra3" ] || [ "$by" = "$(sha256sum "$STORE/wisp2-build/$key/avra3" | cut -d' ' -f1)" ] || { emptied "$w"; echo "answers-down $1: another compiler of $key worked it out than the one that stands here, which would find little of it" >&2; return 1; }
  [ "$over" = - ] || { mkdir "$w/$over" && mv "$w/names" "$w/$over/pooled.names" && linked_from_any "$o" "$2" "$w/$over/pooled.names" "$over"; } || { emptied "$w"; echo "answers-down $1: the root of the trunk's $over it stands over lies whole neither here nor in the pool: $(tail -n 1 "$o/said" 2>/dev/null)" >&2; return 1; }
  at_once "$(cat "$w/parts")" part_down "$w" "$1" && ( set -o pipefail; cat "$w"/part.* | penc -d | zstd -dcq | tar xf - -C "$w" ) || { emptied "$w"; echo "answers-down $1: it did not come whole" >&2; return 1; }
  pooled_names - "$2" "$w" | tail -n +2 > "$w/handed"
  STORE=$o/store root_met "$w" "$2" "$$" && mv "$w/handed" "$o/handed.names" || { emptied "$w"; echo "answers-down $1: it could not be laid" >&2; return 1; }
  emptied "$w"; echo laid
}
# All this store keeps as <key>, packed: the compiler and what it answered, where that stands beside it. Whoever was handed it hands on the same.
kept_whole() { # <key>
  local d=$STORE/wisp2-build/$1
  if [ -f "$d/avra3.tgz" ]; then cat "$d/avra3.tgz"
  elif [ -d "$d/engine3" ]; then ( set -o pipefail; tar cf - -C "$d" avra3 engine3 | gzip -1 )
  else ( set -o pipefail; tar cf - -C "$d" avra3 | gzip -1 ); fi
}
# What this store keeps as <key> put for one runner of the proof that made it: told as the name it went up by, its sha256 and its MB.
pack_up() { # <key>
  local w n
  n=handed.$(date +%s)-$$-answers
  pool_there || { echo "pack-up $1: this runner's boot holds no pool" >&2; return 1; }
  [ -x "$STORE/wisp2-build/$1/avra3" ] || { echo "pack-up $1: it is not kept here" >&2; return 1; }
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/pack.XXXXXX")
  kept_whole "$1" > "$w/whole" && penc < "$w/whole" > "$w/pack" && pool_up "$w/pack" "$n" || { emptied "$w"; echo "pack-up $1: it did not go up" >&2; return 1; }
  echo "{\"name\":\"$n\",\"sum\":\"$(sha256sum "$w/whole" | cut -d' ' -f1)\",\"mb\":$(($(stat -c %s "$w/whole") >> 20))}"; emptied "$w"
}
# What pack_up put as <name> laid in this store as <key>: `laid`. It fails, and lays nothing, unless its octets are <sha256>'s.
pack_down() { # <key> <name> <sha256>
  local w; pool_there || { echo "pack-down $2: this runner's boot holds no pool" >&2; return 1; }
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/pack.XXXXXX")
  ( set -o pipefail; pool_down "$2" | penc -d > "$w/pack" ) 2>/dev/null && [ "$(sha256sum "$w/pack" | cut -d' ' -f1)" = "$3" ] || { emptied "$w"; echo "pack-down $2: it did not come whole" >&2; return 1; }
  ( set -o pipefail; gzip -dc "$w/pack" | store_put "$1" ) || { emptied "$w"; return 1; }
  emptied "$w"; echo laid
}
