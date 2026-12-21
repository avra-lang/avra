#!/bin/bash
# What `wisp2 remote` asks of a runner, a verb each. Several lanes share one: a lane is a worktree of somebody's, its tree
# /w/lanes/<lane>, and it runs one line at a time. A run is the runner's own: it goes on whoever listens, what it says and
# the status it ends by are kept, and a client that lost the connection reads on from where it was.
#   up                                  0 unless this runner is ending, when the next command belongs to another
#   host                                the published host commit this runner runs under (display; never judged)
#   protocol                            the host protocol number this runner and driver must share
#   status                              what runs here and what is free, as JSON
#   level <lane> <id> <token> <room>    a place taken for the lane under <token>, `share` or `whole`, and its tree told:
#                                       `Differs` and the files it holds, read there; <id> is not trusted.
#                                       A live run of the lane stands first, so a sibling's level waits for its tree.
#                                       `Busy` while the lane has a run or token of another round; `Full` where there is
#                                       no room, or the disk is short once what ended runs left in it is gone
#   take <lane> <id>                    a tar on stdin, its first member `.warm-change`: lines `-<hash> <path>` and
#                                       `+<hash> <path>`; the tree is then the one called <id>
#   go <lane> <run> <dir> <room> <line> <token> <store>
#                                       the line, in base64, begun in <dir> of the tree as <run>, then `follow <run> out 0`;
#                                       one run of a lane's tree at a time: a sibling waits while another stands live;
#                                       the place is the lane's under <token> when it ends too, or given up where that is `-`
#                                       <store> is `shared`; `own`, an empty one made for this run alone and gone with it; or
#                                       `own:<name>`, one every run under <name> shares under /w so a save puts it by and a lay
#                                       brings it to every runner, gone once unused for `OWN_MINUTES`.
#                                       An own store holds every package's `.avra-cache` too: the lane's are set by meanwhile
#   leave <lane> <token>                the place held under <token> given up, and no other
#   follow <run> out|err <octets>       what it says past <octets>, until it ends: its status
#   made <run>                          once it ends, what it changed of the tree, as JSON: the tree's id before and since, how much comes, and
#                                       the lines gone and come
#   files <run>                         a tar of those that came
#   ended <run>                         `Running`, `Ended` and its status, or `Never` where it never began
#   cancel <lane>                       its run and all that started stopped, and its place given up
#   save <lane>                         the lane's tree made the one a new lane starts as, with what it built over what was built
#                                       before, and the disk put by
#   stop                                the runner ends, its save made after; answered once its name is free
#   trunk <commit>                      `Stands` where the trunk's compiler of <commit> is built here, `Building` while one
#                                       is, `Failed <log>` where it did not build, else `Missing`
#   trunk-make <commit>                 its sources on stdin, a tar.gz in base64, taken once under a lock and built apart
#                                       from any caller by the saved compiler and once more by what that made, under one lock:
#                                       answered as `trunk`
#   pool-put <key> <store> <lane> <mark> <key>'s build and the answers it made under <store> since <mark> of <lane>'s tree, put on the pool's
#                                       release: `<MB> MB in <s> s`
#   pool-get <key> <store>              <key>'s build and its answers laid under <store> from that release: `had`, `none`, or
#                                       `<MB> MB in <s> s`
#   compiler <lane>                     the identity of the compiler its tree is built from: its source files and the
#                                       compilers the disk stands behind the lane's own
W=$HOME/warm; export LC_ALL=C
LANES=${WARM_LANES:-/w/lanes}; FIRST=${WARM_FIRST:-/w/avra}; TEMP=${LANES%/*}/tmp; NAMED=${LANES%/*}/own; STORE=${LANES%/*}/store
# The trunk's compilers, each under its commit, and `current`, the one built last, which every lane is given.
TRUNKS=${WARM_TRUNKS:-/w/trunk}
# This script, wherever it is run from: what a run calls back into stands elsewhere.
case $0 in */*) SELF=$(cd "${0%/*}" && pwd)/${0##*/} ;; *) SELF=$PWD/$0 ;; esac
# How many lanes run here at once, and how many seconds a place is kept for one that has not begun.
ROOM=1; KEPT=120; SHARE_LEFT=300; WHOLE_LEFT=1800
# How long a named store nothing uses stands, and a compiler's own root under a machine store no process marked used.
OWN_MINUTES=360
ROOT_MINUTES=${WARM_ROOT_MINUTES:-360}
# How long a lane home no run holds and nothing touched stands where the disk is short, and how long a finished run's files stand.
LANE_MINUTES=${WARM_LANE_MINUTES:-120}
RUN_MINUTES=${WARM_RUN_MINUTES:-30}
# How many sets of package caches a file judged again was red over are kept, the newest, each as long as a named store.
CAUGHT=3
# How many MB of the disk stand free where a run may begin.
FLOOR=${WARM_FLOOR:-5120}
# The host protocol a driver and runner must share; bump only when an older driver or runner would mis-read the other,
# and move pool.av's HOST_PROTOCOL_MIN with it in the same commit.
HOST_PROTOCOL=3
# An answer by its name, as `remote/wire.av` reads it.
said() { echo "{\"tag\":\"$1\"}"; }
# The disk is there; a runner without one after a minute is as good as gone.
laid() { i=0; while [ ! -f "$W/ready" ]; do sleep 0.02; i=$((i + 1)); [ $i -lt 3000 ] || exit 255; done; }
# The run <id> stopped with all it started: asked to end, then made to.
ended() {
  sudo -n systemctl kill --signal=TERM "run-$1.scope"; i=0; while [ ! -f "$W/runs/$1/status" ] && [ $i -lt 40 ]; do sleep 0.05; i=$((i + 1)); done
  [ -f "$W/runs/$1/status" ] || sudo -n systemctl kill --signal=KILL "run-$1.scope"
}
# What the run <id> changed of the tree it ran in, by the rules a tree is sent by: the list then says what stands, the tree
# has the run's name for its own, and the files it made or changed are kept beside it as they were when it ended.
changed() {
  r=$W/runs/$1; [ -d "$W/ignore" ] || git init -q "$W/ignore"
  git --git-dir="$W/ignore/.git" --work-tree=. ls-files -o --exclude-standard -z 2>/dev/null | perl -MTime::HiRes=stat,lstat -e '
    my ($list, $began, $r) = @ARGV; my $t = (stat $began)[9]; my (%was, %new);
    open my $l, "<", $list or die; while (<$l>) { chomp; $was{(split / /, $_, 2)[1]} = $_ }
    { local $/ = "\0"; while (<STDIN>) { chomp; $new{$_} = 1 unless exists $was{$_} || m{/$|\n|^\.warm-} } }
    open my $look, ">", "$r/look"; open my $left, ">", "$r/left";
    for (sort keys %was) { my @s = lstat; if (!@s) { print $left "$was{$_}\n" } elsif (($s[2] & 0170000) == 0100000 && $s[10] > $t) { print $look "$_\n" } }
    for (sort keys %new) { my @s = lstat; print $look "$_\n" if @s && ($s[2] & 0170000) == 0100000 }' .warm-list "$r/begin" "$r" || return 1
  [ -s "$r/look" ] || [ -s "$r/left" ] || return 0
  git --git-dir="$W/ignore/.git" --work-tree=. hash-object --no-filters --stdin-paths < "$r/look" | paste -d' ' - "$r/look" | sort > "$r/now"; [ "${PIPESTATUS[0]}" = 0 ] || return 1
  LC_ALL=C sort -u .warm-list | comm -13 - "$r/now" > "$r/came"
  { cat "$r/left"; awk 'FILENAME == ARGV[1] { p = $0; sub(/^[^ ]* /, "", p); d[p]; next } { p = $0; sub(/^[^ ]* /, "", p) } p in d' "$r/came" .warm-list; } | LC_ALL=C sort -u > "$r/gone"
  [ -s "$r/came" ] || [ -s "$r/gone" ] || return 0
  cut -d' ' -f2- "$r/came" | tar cf "$r/files.tar" -T - || return 1
  jq -nc --argjson octets "$(($(wc -c < "$r/files.tar")))" --arg was "$(tip)" --arg tree "$1" --rawfile g "$r/gone" --rawfile c "$r/came" '{was:$was,octets:$octets,tree:$tree,gone:($g|split("\n")|map(select(.!=""))),came:($c|split("\n")|map(select(.!="")))}' > "$r/made.next"
  { LC_ALL=C sort -u .warm-list | comm -23 - "$r/gone"; cat "$r/came"; } | awk '!/ wisp-bin-/' | one_each > .warm-next || return 1
  # the list and the report stand together: a marker left by an interrupted commit is undone at the next lock
  if [ -f .warm-list ]; then cp -p .warm-list .warm-list.prev; else : > .warm-list.prev; fi
  if [ -f .warm-meta ]; then cp -p .warm-meta .warm-meta.prev; else : > .warm-meta.prev; fi
  printf '%s\n' "$r" > .warm-tx
  mv .warm-next .warm-list && recorded "$1" && mv "$r/made.next" "$r/made" || return 1
  rm -f .warm-tx .warm-list.prev .warm-meta.prev
}
# The compilers the disk holds, copied beside <lane>'s packages: one reads `@std` from the packages beside itself, so from
# anywhere else a lane's change to one would be judged by the saved tree's.
equipped() {
  mkdir -p "$LANES/$1/.warm-bin"
  for c in avra avra2 avra3; do f=$FIRST/build/$c; t=$LANES/$1/.warm-bin/$c
    [ $c != avra3 ] || [ ! -x "$TRUNKS/current/avra3" ] || f=$TRUNKS/current/avra3
    if [ -x "$f" ] && { [ ! -e "$t" ] || [ "$f" -nt "$t" ] || [ "$f" -ot "$t" ] || ! cmp -s "$f" "$t"; }; then cp -p "$f" "$t.next" && mv "$t.next" "$t"; fi
  done
}
# How the trunk's compiler of <commit> stands here.
trunk_state() {
  if [ -x "$TRUNKS/$1/avra3" ]; then echo Stands
  elif [ -d "$TRUNKS/$1.failed" ]; then echo "Failed $TRUNKS/$1.failed"
  elif [ -e "$TRUNKS/$1.tgz" ]; then echo Building
  else echo Missing; fi
}
# The trunk's compiler of <commit> built from its sources, with the lock held: by the saved compiler, then by what that
# made, under the memory a shared run may hold, behind every run for the cores and the disk, and the first the kernel
# stops where memory runs short, never a lane's run. Made `current`, and all but the two newest let go.
trunk_built() {
  t=$TRUNKS/$1; n=$t.next; [ ! -x "$t/avra3" ] || return 0
  find "$n" "$t.failed" -delete 2>/dev/null; mkdir -p "$n/src"
  a=$n/src/packages/avra3
  cat > "$n/build" <<B
set -o pipefail
echo 1000 > /proc/self/oom_score_adj
[ ! -f /w/env ] || . /w/env
export AVRA_STD="$n/src/packages" TMPDIR="$n"
tar xzf "$t.tgz" -C "$n/src" || exit 1
"$FIRST/build/avra3" "$a" link=whole 2>&1 | tee "$n/first.log" && cp "$a/build/avra3" "$n/first" || exit 1
"$n/first" "$a" link=whole 2>&1 | tee "$n/second.log" && cp "$a/build/avra3" "$n/avra3"
B
  if [ -d /run/systemd/system ]; then sudo -n systemd-run --quiet --scope --collect --uid="$(id -u)" --gid="$(id -g)" -p MemoryMax=7G -p MemorySwapMax=3G -p CPUWeight=10 -p IOWeight=10 -p OOMPolicy=continue nice -n 15 bash "$n/build"; else nice -n 15 bash "$n/build"; fi > "$n/build.log" 2>&1
  if [ -x "$n/avra3" ]; then find "$n/src" "$n/first" -delete; mv "$n" "$t"; ln -sfn "$t" "$TRUNKS/current"
  else find "$n/src" -delete 2>/dev/null; mv "$n" "$t.failed"; fi
  find "$t.tgz" -delete
  k=$(readlink "$TRUNKS/current")
  ls -dt "$TRUNKS"/* | while read -r o; do [ -d "$o" ] && [ ! -L "$o" ] && echo "$o"; done | tail -n +3 | while read -r o; do [ "$o" = "$k" ] || find "$o" -delete; done
}
# Runs bash with the lock <name> held, the kernel's, so it is let go of however the holder ends.
trunk_held() {
  l=$TRUNKS/$1; shift
  perl -MFcntl=:flock -e '$^F = 1024; open my $f, ">>", shift or die; flock $f, LOCK_EX; $ENV{WARM_LOCK_FD} = fileno($f); exec "bash", @ARGV' "$l" "$@"
}
# trunk_built under the lock every build holds, so one build stands at a time.
trunk_locked() { trunk_held .build.lock "$SELF" trunk_built "$1"; }
# trunk-make under the lock that decides who takes a missing commit: the state is read again inside it, the sources
# land whole on a name of their own before they are moved into place, and one build is begun.
trunk_claimed() {
  case $(trunk_state "$1") in Missing) ;; *) eval "exec ${WARM_LOCK_FD:-3}>&-"; cat > /dev/null; trunk_state "$1"; exit 0 ;; esac
  t=$TRUNKS/$1; x=$(mktemp "$t.tgz.XXXXXX") || exit 1
  base64 -d > "$x" && mv "$x" "$t.tgz" || { find "$x" -delete 2>/dev/null; exit 1; }
  ( eval "exec ${WARM_LOCK_FD:-3}>&-"; exec nohup bash "$SELF" trunk_locked "$1" ) > /dev/null 2>&1 < /dev/null &
  trunk_state "$1"
}
# The ephemeral store <run> had of its own gone, and first whatever it left running, which may be writing there. It stands
# apart from /w, which a save puts by whole; a named store stands under /w and is put by with it.
disowned() {
  [ -d "$W/runs/$1/own" ] || return 0
  sudo -n systemctl kill --signal=KILL "run-$1.scope" 2>/dev/null; i=0
  while ! find "$W/runs/$1/own" -delete 2>/dev/null && [ -d "$W/runs/$1/own" ] && [ $i -lt 100 ]; do sleep 0.05; i=$((i + 1)); done
}
# Where the stores of a run under <store> stand: none where it is `shared`, an ephemeral one beside its run, a named one
# under /w so a save puts it by and a lay brings it to every runner.
own_dir() { case $2 in shared) ;; own) echo "$W/runs/$1/own" ;; own:*) echo "$NAMED/${2#own:}" ;; esac; }
# The `.avra-cache` of each package of <lane>'s tree, from its root.
caches() { (cd "$LANES/$1" && find packages -mindepth 2 -maxdepth 3 -type d -name .avra-cache -prune 2>/dev/null); }
# The packages a lane that predates `tools/compiler-sources.sh` is built from, its cache identity read from these.
COMPILER_SOURCES_OLD="packages/avra3/ packages/std-avra/ packages/std-c/ packages/std-cli/ packages/std-derive/ packages/std-engine/ packages/std-errors/ packages/std-grammar/ packages/std-graph/ packages/std-io/ packages/std-ir/ packages/std-json/ packages/std-link/ packages/std-meta/ packages/std-native/ packages/std-path/ packages/std-process/ packages/std-program/ packages/std-relation/ packages/std-syntax/ packages/std-test/ packages/std-text/ packages/std-time/ packages/std-toml/ packages/std-prelude/ runtime/"
# The compiler-source lines of the tree's list come from the tree's one definition (`tools/compiler-sources.sh`), and a
# stamp of every compiler binary the disk stands behind the lane's own (its trimmed copies and the trunk's builders);
# another source generation or another binary is another unit shape, so a package cache written by one is not the other's.
# <lane>'s compiler identity.
compiler_id() {
  {
    if [ -f "$LANES/$1/tools/compiler-sources.sh" ]; then
      [ ! -f "$LANES/$1/.warm-list" ] ||
        (cd "$LANES/$1" && sh tools/compiler-sources.sh filter-warm . < .warm-list | sed 's/^/src /')
    else
      [ ! -f "$LANES/$1/.warm-list" ] ||
        awk -v pre="$COMPILER_SOURCES_OLD" 'BEGIN { n = split(pre, a, " "); for (i = 1; i <= n; i++) p[a[i]] = 1 } { q = $0; sub(/^[^ ]* /, "", q); for (k in p) if (index(q, k) == 1) { print "src " $0; next } }' "$LANES/$1/.warm-list"
    fi
    for d in "$LANES/$1/.warm-bin" "$TRUNKS"/*; do
      [ -d "$d" ] || continue
      for c in avra avra2 avra3; do
        b="$d/$c"; [ -f "$b" ] || continue
        printf 'bin %s %s\n' "$b" "$(perl -MTime::HiRes=stat -e 'my @s = stat shift; printf "%s %s %.6f %.6f", $s[1], $s[7], $s[9], $s[10]' "$b")"
      done
    done
  } | LC_ALL=C sort | sha256sum | cut -c1-12
}
# <lane>'s package caches, and those of the own store <dir> where one is named, let go where the compiler its tree is built
# from is not the one that wrote them; <id> is then written as the one that will.
caches_by() { # <lane> <id> <own dir or empty>
  [ "$(cat "$LANES/$1/.warm-compiler" 2>/dev/null)" = "$2" ] || {
    for c in $(caches "$1"); do emptied "$LANES/$1/$c"; done
    echo "$2" > "$LANES/$1/.warm-compiler"
  }
  [ -z "$3" ] || [ "$(cat "$3/.warm-compiler" 2>/dev/null)" = "$2" ] || {
    [ ! -d "$3/caches" ] || emptied "$3/caches"
    echo "$2" > "$3/.warm-compiler"
  }
}
# <lane>'s package caches set by under <run>, and those its own store <dir> holds put in their place. Under a store that
# judges again, a copy of them as they were is caught first, once a name, so what judged red there can be read after.
set_by() {
  case ${3##*/} in again-*) caught "$1" "${3##*/}" ;; esac
  for c in $(caches "$1"); do mv "$LANES/$1/$c" "$LANES/$1/$c.by-$2"; done
  [ ! -d "$3/caches" ] || (cd "$3/caches" && find . -type d -name .avra-cache -prune) | while read -r c; do mkdir -p "$LANES/$1/${c%/*}"; mv "$3/caches/$c" "$LANES/$1/$c"; done
}
# What <run> made of <lane>'s package caches put in its own store <dir>, and those set by put back.
put_back() {
  for c in $(caches "$1"); do mkdir -p "$3/caches/${c%/*}"; emptied "$3/caches/$c"; mv "$LANES/$1/$c" "$3/caches/$c"; done
  restored "$1"
}
# <lane>'s package caches copied to `$W/caught/<name>` where none stands yet, the newest `CAUGHT` alone kept.
caught() {
  [ ! -d "$W/caught/$2" ] || return 0
  for c in $(caches "$1"); do mkdir -p "$W/caught/$2/${c%/*}"; cp -a "$LANES/$1/$c" "$W/caught/$2/$c"; done
  mkdir -p "$W/caught/$2"; ls -dt "$W"/caught/*/ | tail -n +$((CAUGHT + 1)) | while read -r d; do emptied "$d"; done
}
# Every package cache of <lane> a run set by put back: one whose run ended before it could, the cache in its place let go.
restored() {
  (cd "$LANES/$1" && find packages -mindepth 2 -maxdepth 3 -type d -name '.avra-cache.by-*' -prune 2>/dev/null) | while read -r h; do
    c=${h%.by-*}; emptied "$LANES/$1/$c"; mv "$LANES/$1/$h" "$LANES/$1/$c"; done
}
# How many MB of the disk stand free: asked of the disk itself, since a runner just started holds no lane's directory.
free_mb() { df -Pm "${LANES%/*}" | awk 'NR == 2 { print $4 }'; }
# The seconds this runner has before it takes no more places, or nothing while its start has not yet written its life.
life_left() { local at; at=$(cat "$W/leaves_at" 2>/dev/null); case $at in ""|*[!0-9]*) return 0 ;; esac; echo $(( at - $(date +%s) )); }
# What <dir> holds gone, and it; what still runs may write there as it goes, so it is tried again, and at last left to `swept`.
emptied() { i=0; while [ -d "$1" ] && ! find "$1" -delete 2>/dev/null && [ $i -lt 20 ]; do sleep 0.05; i=$((i + 1)); done; }
# The temporary files of every run that is not live gone: one whose end was itself cut short left them.
swept() { for t in "$TEMP"/*; do [ -f "$W/live/${t##*/}" ] || emptied "$t"; done; }
# A lane was seen: what a runner may let go of once its disk is short.
seen() { mkdir -p "$W/seen"; touch "$W/seen/$1"; }
# The named stores that no live run names and nobody touched for OWN_MINUTES gone; `go` touches its store each run.
stale_stores() {
  local live d name
  live=$(awk '$4 ~ /^own:/ { sub(/^own:/, "", $4); print $4 }' "$W"/live/* 2>/dev/null)
  for d in "$NAMED"/*; do
    [ -d "$d" ] || continue
    name=${d##*/}
    printf '%s\n' "$live" | grep -qxF "$name" && continue
    [ -n "$(find "$d" -maxdepth 0 -mmin +$OWN_MINUTES 2>/dev/null)" ] && emptied "$d"
  done
}
# The per-compiler roots under the machine stores gone, oldest-used first, where the disk is short: one root a
# 64-hex digest or an `unnamed-` process name, never a root a store stands on (`standing` locked), touched in
# ROOT_MINUTES, or not a root at all.
stale_roots() {
  local base root
  for base in "$STORE" "$NAMED"/*/store; do
    [ -d "$base" ] || continue
    while read -r root; do
      [ -d "$root" ] || continue
      [ -f "$root/standing" ] && perl -MFcntl=:flock -e 'open my $f, "<", shift or exit 0; exit(flock($f, LOCK_EX|LOCK_NB) ? 1 : 0)' "$root/standing" 2>/dev/null && continue
      if [ -f "$root/used" ]; then
        [ -n "$(find "$root/used" -maxdepth 0 -mmin +$ROOT_MINUTES 2>/dev/null)" ] || continue
      else
        [ -n "$(find "$root" -maxdepth 0 -mmin +$ROOT_MINUTES 2>/dev/null)" ] || continue
        [ -z "$(find "$root" -type f -mmin -$ROOT_MINUTES -print -quit 2>/dev/null)" ] || continue
      fi
      emptied "$root"
    done < <(perl -e '
      my @found;
      for my $base (@ARGV) {
        for my $name (glob "$base/*") {
          next unless -d $name;
          for my $root (glob "$name/*") {
            next unless -d $root;
            my $key = $root; $key =~ s{.*/}{};
            next unless $key =~ /^(?:[0-9a-f]{64}|unnamed-)/;
            my $mark = -e "$root/used" ? (stat("$root/used"))[9] : (stat($root))[9];
            push @found, [$mark || 0, $root];
          }
        }
      }
      print "$_->[1]\n" for sort { $a->[0] <=> $b->[0] } @found;
    ' "$base")
  done
}
# The disk is short: what no run holds and nothing touched for its minutes gone, lanes first, then run files and stores.
reclaimed() {
  local active d l stamp skip=${1:-}
  active=$(held | awk '{print $1}' | LC_ALL=C sort -u)
  for d in "$LANES"/*; do
    [ -d "$d" ] || continue
    l=${d##*/}
    [ "$l" = "$skip" ] && continue
    printf '%s\n' "$active" | grep -qxF "$l" && continue
    for f in "$W"/live/*; do [ -f "$f" ] || continue; [ "$(cut -d' ' -f1 "$f")" = "$l" ] && continue 2; done
    stamp=$W/seen/$l
    if [ -f "$stamp" ]; then [ -z "$(find "$stamp" -maxdepth 0 -mmin +$LANE_MINUTES 2>/dev/null)" ] && continue
    else [ -z "$(find "$d" -maxdepth 0 -mmin +$LANE_MINUTES 2>/dev/null)" ] && continue; fi
    emptied "$d"
  done
  for d in "$W"/runs/*; do
    [ -d "$d" ] || continue
    [ -f "$W/live/${d##*/}" ] && continue
    [ -n "$(find "$d" -maxdepth 0 -mmin +$RUN_MINUTES 2>/dev/null)" ] && emptied "$d"
  done
  for d in "$STORE"/wisp2-build/*; do
    [ -d "$d" ] || continue
    [ -n "$(find "$d" -maxdepth 0 -mmin +$OWN_MINUTES 2>/dev/null)" ] && emptied "$d"
  done
  stale_stores
  stale_roots
  for k in "$W/own" "$W/caught"; do
    [ ! -d "$k" ] || find "$k" -mindepth 1 -maxdepth 1 -type d -mmin +$OWN_MINUTES | while read -r d; do emptied "$d"; done
  done
}
# The run <id> is begun, or it never was.
begun() { i=0; until [ -s "$W/runs/$1/pid" ]; do sleep 0.02; i=$((i + 1)); [ $i -lt 500 ] || exit 255; done; }
# One line a path: the last of it wins, sorted as the list is, so a tree's list is a set.
one_each() {
  awk '{ p = $0; sub(/^[^ ]* /, "", p); keep[p] = $0 } END { for (p in keep) print keep[p] }' | LC_ALL=C sort -u
}
# A changed() commit moves the list and the report together: a marker left by an interrupted commit undoes it.
unsettled() {
  [ -f .warm-tx ] || return 0
  r=$(cat .warm-tx)
  if [ -f .warm-list.prev ]; then mv .warm-list.prev .warm-list; else rm -f .warm-list; fi
  if [ -f .warm-meta.prev ]; then mv .warm-meta.prev .warm-meta; else rm -f .warm-meta; fi
  [ -z "$r" ] || rm -f "$r/made" "$r/made.next"
  rm -f .warm-list.prev .warm-meta.prev .warm-list.next .warm-tx
}
# A take cut short leaves files that may be neither the old nor the new: they are struck from the list, so are sent again.
mended() {
  [ ! -f .warm-was ] || { { [ -f .warm-change ] && cut -c2- .warm-change | cut -d' ' -f2- || :; } | sort -u > .warm-paths
    awk 'FILENAME == ARGV[1] { d[$0]; next } { p = $0; sub(/^[^ ]* /, "", p) } !(p in d)' .warm-paths .warm-was | one_each > .warm-next && mv .warm-next .warm-list && find . -maxdepth 1 -name .warm-was -delete; }
}
# The tree id an older driver compares its sent record with: what the list stood for when it was laid, kept as the
# first line of .warm-meta, not a second mark file; a tree laid by an older host still names it in .warm-id.
tip() {
  local t=
  if [ -f .warm-meta ]; then t=$(sed -n 's/^@tip //p' .warm-meta | head -n 1); fi
  if [ -z "$t" ] && [ -f .warm-id ]; then t=$(cat .warm-id); fi
  printf '%s' "$t"
}
# The entries of .warm-list whose file still stands here unchanged, by the identity recorded when the tree was laid:
# a missing, replaced or edited file is left out, so it is sent again. Called only where .warm-meta stands: a tree with no
# recorded identity is read by hashed(), never trusted by its times.
standing() {
  perl -MTime::HiRes=stat,lstat -e '
    my $meta = shift; my %was;
    if (-f $meta) { open my $m, "<", $meta or die; while (<$m>) { chomp; next if /^@tip /; my ($s,$mt,$i,$c,$p) = split / /, $_, 5; $was{$p} = "$s $mt $i $c" if defined $p } }
    while (<>) { chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p;
      my @s = lstat($p); next unless @s && ((($s[2] & 0170000) == 0100000) || (($s[2] & 0170000) == 0120000));
      print "$_\n" if exists $was{$p} && "$s[7] ".sprintf("%.6f",$s[9])." $s[1] ".sprintf("%.6f",$s[10]) eq $was{$p} }' .warm-meta .warm-list
}
# The entries of .warm-list whose file's content is its listed hash: a tree with no recorded identity (a lane new here,
# a take cut short) is read, never assumed.
hashed() {
  perl -ne 'chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p; my @s = lstat($p); print "$h $p\n" if @s && (($s[2] & 0170000) == 0100000)' .warm-list > "$W/.listed.$$"
  [ -d "$W/ignore" ] || git init -q "$W/ignore"; cut -d" " -f2- "$W/.listed.$$" | git --git-dir="$W/ignore/.git" --work-tree=. hash-object --no-filters --stdin-paths 2>/dev/null | paste -d' ' - "$W/.listed.$$" | perl -ne 'my ($c,$h,$p) = split / /, $_, 3; print "$h $p" if defined $p && $c eq $h'
  # a link is held where git's hash of the path it names is its listed one, as `git ls-files -s` hashes a link
  perl -MDigest::SHA=sha1_hex -ne 'chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p; my @s = lstat($p); next unless @s && ($s[2] & 0170000) == 0120000;
    my $t = readlink($p); print "$h $p\n" if defined $t && sha1_hex("blob " . length($t) . "\0" . $t) eq $h' .warm-list
  rm -f "$W/.listed.$$"
}
# What a lane's tree holds of its list: by the identity recorded when it was laid, else by its content.
holding() { if [ -f .warm-meta ]; then standing; else hashed; fi; }
# The size, time, inode and change time of each listed file that stands, so a later level sees any edit, old time or not;
# the tree id, when one is given, else the one already standing.
recorded() {
  local t=${1:-$(tip)}
  { [ -z "$t" ] || printf '@tip %s\n' "$t"
    perl -MTime::HiRes=stat,lstat -e '
      while (<>) { chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p;
        my @s = lstat($p); print @s && ((($s[2] & 0170000) == 0100000) || (($s[2] & 0170000) == 0120000)) ? join(" ", $s[7], sprintf("%.6f",$s[9]), $s[1], sprintf("%.6f",$s[10]), $p)."\n" : "0 0 0 0 $p\n" }' .warm-list | sort
  } > .warm-meta.next && mv .warm-meta.next .warm-meta && rm -f .warm-id
}
# Every untracked path the list does not name and git does not ignore gone, and the directories it alone held.
pruned() {
  [ -d "$W/ignore" ] || git init -q "$W/ignore"
  cut -d' ' -f2- .warm-list | sort > "$W/.known.$$"
  git --git-dir="$W/ignore/.git" --work-tree=. ls-files -o --exclude-standard 2>/dev/null | perl -ne 'chomp; next if m{^build/remote/|^\.lead/|^\.tasks/|^\.claude/|^\.avra/|\.db(?:-shm|-wal)?$|^\.warm-}; print "$_\n"' | sort > "$W/.there.$$"
  comm -23 "$W/.there.$$" "$W/.known.$$" | while IFS= read -r p; do { [ -f "$p" ] || [ -L "$p" ]; } && rm -f "$p"; d=$(dirname "$p"); while [ "$d" != "." ] && rmdir "$d" 2>/dev/null; do d=$(dirname "$d"); done; done
  rm -f "$W/.known.$$" "$W/.there.$$"
}
# One run of <lane>'s tree at a time: the lock stands while its run body runs, whatever its caller does.
run_held() { # <lane> <command...>
  l=$W/locks/run.$1.lock; shift
  mkdir -p "$W/locks"
  perl -MFcntl=:flock -e '$^F = 1024; open my $f, ">>", shift or die; flock $f, LOCK_EX; exec "bash", @ARGV' "$l" "$@"
}
# Runs bash with the lock <name> held, the kernel's, so it is let go of however the holder ends.
with_lock() {
  l=$1; shift
  perl -MFcntl=:flock -e '$^F = 1024; open my $f, ">>", shift or die; flock $f, LOCK_EX; $ENV{WARM_LOCK_FD} = fileno($f); exec "bash", @ARGV' "$l" "$@"
}
# A lane's tree is changed by one process at a time: take, level and a run's changed each hold its lane lock,
# and take and level wait on the lane's run lock too, so a sibling never rewrites the tree under a live run.
lane_held() { # <lane> <command...>
  l=$W/locks/lane.$1.lock; shift
  mkdir -p "$W/locks"
  perl -MFcntl=:flock -e '$^F = 1024; open my $f, ">>", shift or die; flock $f, LOCK_EX; exec "bash", @ARGV' "$l" "$@"
}
# Who holds a place: lines `<lane> <room> <run or token> <token>`, a run's from live/, a lane's about to begin from
# claims/<lane>/<token>; the run's line keeps its own name before the token that holds it.
held() {
  now=$(date +%s)
  for f in "$W"/live/*; do
    [ -f "$f" ] || continue
    r=$W/runs/${f##*/}
    [ -f "$r/status" ] && { rm -f "$f"; continue; }
    p=$(cat "$r/pid" 2>/dev/null)
    [ -z "$p" ] || kill -0 "$p" 2>/dev/null || { rm -f "$f"; continue; }
    read -r ll rr lt _st < "$f"
    echo "$ll $rr ${f##*/} $lt"
  done
  for f in "$W"/claims/*/*; do
    [ -f "$f" ] || continue
    read -r ll rr lt at < "$f"
    case $at in '' | *[!0-9]*) continue ;; esac
    [ $((now - at)) -gt $KEPT ] || echo "$ll $rr $lt $lt"
  done
}
# The place of <lane> held from now under <token>, or the lane's own place given up where that is `-`.
kept() { if [ "$3" = - ]; then given_up "$1"; else mkdir -p "$W/claims/$1"; echo "$1 $2 $3 $(date +%s)" > "$W/claims/$1/$3"; fi; }
# The lane's own place given up, keeping each sibling worker's `-<n>` token.
given_up() {
  for f in "$W"/claims/"$1"/*; do
    [ ! -f "$f" ] || { printf '%s\n' "${f##*/}" | grep -Eq -- '-[0-9]+$' || rm -f "$f"; }
  done
  rmdir "$W/claims/$1" 2>/dev/null || :
  return 0
}
# The place of <lane> under <token> gone, and no other.
unclaimed() { rm -f "$W/claims/$1/$2"; rmdir "$W/claims/$1" 2>/dev/null || :; return 0; }
# Every place of <lane> gone.
cleared() { find "$W/claims/$1" -delete 2>/dev/null; return 0; }
# One client at a time decides who has a place: the lock is the kernel's, so it is let go of however its holder ends.
claimed() { perl -MFcntl=:flock -e '$^F = 9; open my $f, ">>", shift or die; flock $f, LOCK_EX; exec "bash", @ARGV' "$W/deciding.lock" "$0" place "$@"; }
# What a place request would be told before anything is kept: `Full` where leaving or no room, `Busy` for another round of the lane.
refused() { # <lane> <token> <room>
  [ ! -e "$W/leaving" ] || { said Full; return 1; }
  all=$(held)
  echo "$all" | awk -v l="$1" -v t="$2" '
    function rb(tok) { if (match(tok, /-[0-9]+$/)) return substr(tok, 1, RSTART - 1); return tok }
    $1 == l && $4 != t && rb($4) != rb(t) { f = 1 }
    END { exit !f }' && { said Busy; return 1; }
  echo "$all" | awk -v l="$1" -v w="$3" -v n=$ROOM 'NF && $1 != l { s[$1]; if ($2 == "whole") x = 1 } END { for (k in s) c++; exit !(x || (w == "whole" ? c > 0 : c >= n)) }' && { said Full; return 1; }
  return 0
}
placed() { # <lane> <token> <room>
  refused "$1" "$2" "$3" || return 1
  seen "$1"
  local left need
  left=$(life_left)
  [ -n "$left" ] || { echo "runner still starting: its life is not yet written" >&2; said Full; return 1; }
  need=$([ "$3" = whole ] && echo "${WHOLE_LEFT:-1800}" || echo "${SHARE_LEFT:-300}")
  [ "$left" -ge "$need" ] || { echo "runner life short: ${left} s left, needs ${need} s" >&2; said Full; return 1; }
  [ "$(free_mb)" -ge "$FLOOR" ] || { swept; reclaimed "$1"; [ "$(free_mb)" -ge "$FLOOR" ]; } || { echo "runner disk full: $(free_mb) MB free, needs ${FLOOR} MB" >&2; said Full; return 1; }
  kept "$1" "$3" "$2"
}
# What a place request is told, read-only, under the deciding lock, so a second round hears Busy before waiting on a run.
place_asked() { with_lock "$W/deciding.lock" "$SELF" check "$@"; }
# <key>'s compiler build put in the official store from a tar on stdin. Each failing step says what failed on stderr, with
# the key and the disk's room where a write failed, so the driver can say why the compiler did not arrive.
store_put() {
  local k=$1 d t
  d="$STORE/wisp2-build/$k"; t="$STORE/wisp2-build/.tmp.$k.$$"
  rm -rf "$t"
  if ! mkdir -p "$t" "$STORE/wisp2-build"; then echo "store-put $k: could not make $STORE/wisp2-build ($(free_mb) MB free)" >&2; rm -rf "$t"; exit 1; fi
  if ! tar xf - -C "$t"; then echo "store-put $k: could not unpack the compiler archive into $t" >&2; rm -rf "$t"; exit 1; fi
  if ! chmod +x "$t/avra3"; then echo "store-put $k: the archive holds no avra3 or it could not be made executable" >&2; rm -rf "$t"; exit 1; fi
  if [ ! -x "$d/avra3" ]; then
    if ! { rm -rf "$d" && mv "$t" "$d"; }; then echo "store-put $k: could not put $d in place ($(free_mb) MB free)" >&2; rm -rf "$t"; exit 1; fi
  else
    rm -rf "$t"
  fi
}
# THE POOL'S STORE: a compiler build and the answers it made, packed once by the runner that made them and laid on every
# other from GitHub's release, encrypted under the pack's key, since anyone reads that release. The runner's own secrets
# stand in its boot process alone: read there, handed to the one command that needs them, never put on the disk.
POOL_RELEASE=warm-stores
# How many pool packs the release keeps, the newest: a release holds 1000 assets.
POOL_KEPT=200
secret() { local p; p=$(pgrep -o -u "$(id -u)" -f "$W/boot.sh") || return 1; tr '\0' '\n' < "/proc/$p/environ" | sed -n "s/^$1=//p"; }
penc() { WARM_PACK_KEY=$(secret WARM_PACK_KEY) openssl enc "$@" -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY; }
papi() { curl -fsS --retry 3 -H @<(echo "Authorization: Bearer $(secret GH_TOKEN)") -H "Accept: application/vnd.github+json" "$@"; }
# The store a run under <store> reads, and the root a compiler of print <print> keeps its answers under there.
store_base() { case $1 in own:*) echo "$(own_dir x "$1")/store" ;; *) echo "$STORE" ;; esac; }
store_root() { echo "$(store_base "$2")/engine3/$1"; }
# The print of the one compiler that opened a root under <store> since <mark> was made: a root's `used` is stamped as a
# compiler opens it, and a runner runs one lane's line at a time. Nothing where none or more than one did.
print_since() { local found; found=$(find "$(store_base "$1")/engine3" -mindepth 2 -maxdepth 2 -name used -newer "$2" 2>/dev/null); [ "$(printf '%s\n' "$found" | grep -c .)" = 1 ] && basename "${found%/used}"; }
# <key>'s build and the answers it made under <store> since <mark> of <lane>'s tree, packed and put on the pool's
# release; said as `<MB> MB in <s> s`.
pool_put() {
  local k=$1 bin="$STORE/wisp2-build/$1/avra3" print root repo id t0 f
  [ -x "$bin" ] || { echo "pool-put $k: no build of it here" >&2; return 1; }
  print=$(print_since "$2" "$LANES/$3/$4"); [ -n "$print" ] || { echo "pool-put $k: no one compiler opened a store under $2 since $4" >&2; return 1; }
  echo "$print" > "${bin%/*}/print"
  root=$(store_root "$print" "$2"); [ -d "$root" ] || { echo "pool-put $k: no answers of it here" >&2; return 1; }
  repo=$(secret REPO); [ -n "$repo" ] || { echo "pool-put $k: this runner's boot holds no repository" >&2; return 1; }
  t0=$(date +%s%N); f="$TEMP/pool.$k.$$"; mkdir -p "$TEMP"
  tar cf - -C "${bin%/*}" avra3 -C "${root%/engine3/*}" "engine3/${root##*/}" | zstd -T0 -3 -q | penc > "$f" || { rm -f "$f"; echo "pool-put $k: not packed" >&2; return 1; }
  id=$(papi "https://api.github.com/repos/$repo/releases/tags/$POOL_RELEASE" 2>/dev/null | jq -r .id)
  case $id in "" | null) id=$(papi "https://api.github.com/repos/$repo/releases" -d "{\"tag_name\":\"$POOL_RELEASE\",\"target_commitish\":\"warm-runner\",\"prerelease\":true,\"name\":\"$POOL_RELEASE\",\"body\":\"What one runner built and every other lays: encrypted, of no use elsewhere.\"}" | jq -r .id) ;; esac
  case $id in "" | null) rm -f "$f"; echo "pool-put $k: no release to put it in" >&2; return 1 ;; esac
  papi "https://api.github.com/repos/$repo/releases/$id/assets?per_page=100" | jq -r --arg k "$k" '.[] | select(.name == $k) | .id' |
    xargs -r -I{} curl -fsS --retry 3 -X DELETE -H @<(echo "Authorization: Bearer $(secret GH_TOKEN)") "https://api.github.com/repos/$repo/releases/assets/{}"
  curl -fsS --retry 3 --retry-all-errors --max-time 600 -H @<(echo "Authorization: Bearer $(secret GH_TOKEN)") -H "Content-Type: application/octet-stream" \
    --data-binary "@$f" "https://uploads.github.com/repos/$repo/releases/$id/assets?name=$k" > /dev/null || { rm -f "$f"; echo "pool-put $k: did not go up" >&2; return 1; }
  echo "$(( $(stat -c %s "$f") >> 20 )) MB in $(( ($(date +%s%N) - t0) / 1000000000 )) s"; rm -f "$f"
  for p in 1 2 3 4 5 6 7 8 9 10; do papi "https://api.github.com/repos/$repo/releases/$id/assets?per_page=100&page=$p" | jq -r '.[] | "\(.created_at) \(.id)"'; done |
    sort -r | tail -n +$((POOL_KEPT + 1)) | cut -d' ' -f2 | xargs -r -I{} curl -fsS --retry 3 -X DELETE -H @<(echo "Authorization: Bearer $(secret GH_TOKEN)") "https://api.github.com/repos/$repo/releases/assets/{}" || :
}
# <key>'s build and its answers laid under <store> from the pool's release: `had` where both stand here already, `none`
# where nobody put them, else `<MB> MB in <s> s`. Answers that stand here are kept: they are the same compiler's.
pool_get() {
  local k=$1 d="$STORE/wisp2-build/$1" repo t0 t root
  if [ -x "$d/avra3" ] && [ -s "$d/print" ] && [ -d "$(store_root "$(cat "$d/print")" "$2")" ]; then touch "$d"; echo had; return 0; fi
  repo=$(secret REPO); [ -n "$repo" ] || { echo "pool-get $k: this runner's boot holds no repository" >&2; return 1; }
  t0=$(date +%s%N); t="$TEMP/pool.$k.$$"; mkdir -p "$t" "$STORE/wisp2-build"
  curl -fsSL --retry 3 -o "$t.enc" "https://github.com/$repo/releases/download/$POOL_RELEASE/$k" 2> /dev/null || { rm -rf "$t" "$t.enc"; echo none; return 0; }
  penc -d < "$t.enc" | zstd -dcq | tar xf - -C "$t" || { rm -rf "$t" "$t.enc"; echo "pool-get $k: its pack did not unpack" >&2; return 1; }
  chmod +x "$t/avra3"; root=$(store_root "$(ls "$t/engine3")" "$2"); mkdir -p "${root%/*}" "$d"
  [ -x "$d/avra3" ] || mv "$t/avra3" "$d/avra3"
  [ -d "$root" ] || mv "$t/engine3/${root##*/}" "$root"
  echo "${root##*/}" > "$d/print"
  echo "$(( $(stat -c %s "$t.enc") >> 20 )) MB in $(( ($(date +%s%N) - t0) / 1000000000 )) s"; rm -rf "$t" "$t.enc"; touch "$d"
}
if [ -z "$WARM_SWAPPING_SELF" ] && [ -e "$W/swapping" ]; then
  sw=0
  while [ -e "$W/swapping" ] && [ "$sw" -lt 50 ]; do sleep 0.05; sw=$((sw + 1)); done
  [ ! -e "$W/swapping" ] || exit 255
fi
case $1 in
  up) [ ! -e "$W/ending" ] ;;
  host) cat "$W/host_commit" 2>/dev/null ;;
  protocol) printf '%s\n' "$HOST_PROTOCOL" ;;
  status)
    left=$(life_left)
    echo "{\"lanes\":[$(held | awk '!s[$1]++ { printf "%s{\"lane\":\"%s\",\"room\":\"%s\",\"run\":\"%s\"}", (n++ ? "," : ""), $1, $2, $3 }')],\"free_mb\":$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 0),\"disk_mb\":$(free_mb),\"load\":\"$(cut -d' ' -f1 /proc/loadavg 2>/dev/null)\",\"left_s\":${left:-null},\"leaving\":$([ -e "$W/leaving" ] && echo true || echo false)}" ;;
  level) [ ! -e "$W/ending" ] || exit 255; seen "$2"; laid; place_asked "$2" "$4" "$5" || exit 0; run_held "$2" "$SELF" level_locked "$2" "$3" "$4" "$5" ;;
  level_locked) claimed "$2" "$4" "$5" || exit 0; touch "$W/used"; lane_held "$2" "$SELF" level_own "$2" "$3" ;;
  level_own) d=$LANES/$2; seen "$2"
    # a lane new here starts as a copy of the tree the saved disk holds
    [ -d "$d" ] || { mkdir -p "$d"; [ ! -f "$FIRST/.warm-list" ] || { (cd "$FIRST" && cut -d' ' -f2- .warm-list | tar cf - -T - 2>/dev/null) | tar xf - -C "$d"; cp "$FIRST/.warm-list" "$d/"; }; }
    cd "$d" && unsettled && mended && { [ ! -f .warm-list ] || one_each < .warm-list > .warm-next && mv .warm-next .warm-list; } && touch .warm-list
    # always what is held, never a name: the list becomes what is held, so a file the client no longer has is pruned and
    # one that drifted is sent again
    holding | one_each > .warm-next && mv .warm-next .warm-list && recorded && pruned && jq -Rnc '{tag:"Differs",files:[inputs]}' .warm-list ;;
  place) shift; placed "$@" ;;
  check) shift; refused "$@" ;;
  set_by|put_back) "$1" "$2" "$3" "$4" ;;
  store-have) d="$STORE/wisp2-build/$2"; [ -x "$d/avra3" ] && { touch "$d"; echo yes; } || echo no ;;
  store-install) k=$2; if [ -n "$4" ]; then dest="$LANES/$3/$4"; else dest=$3; fi; src="$STORE/wisp2-build/$k/avra3"; [ -x "$src" ] || exit 0; mkdir -p "$(dirname "$dest")"; cp -p "$src" "$dest.next" && chmod +x "$dest.next" && mv "$dest.next" "$dest" && rm -f "${dest}.stamp" && touch "$STORE/wisp2-build/$k" && echo yes ;;
  store-put) store_put "$2" ;;
  pool-put) pool_put "$2" "$3" "$4" "$5" ;;
  pool-get) pool_get "$2" "$3" ;;
  store-clean) rm -f "$LANES/$2/$3" ;;
  store-warm-save) k=$2; sw=$3; fmt=$4; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) exit 0 ;; esac; mkdir -p "$o" || exit 1; with_lock "${s}.lock" "$SELF" store-warm-save-key "$k" "$sw" "$fmt" ;;
  store-warm-save-key) k=$2; sw=$3; fmt=$4; d=$STORE/wisp2-build/$k; mkdir -p "$d" || exit 1; with_lock "$d/.save.lock" "$SELF" store-warm-save-locked "$k" "$sw" "$fmt" ;;
  store-warm-save-locked) k=$2; sw=$3; fmt=$4; d=$STORE/wisp2-build/$k; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) exit 0 ;; esac; rm -f "$d"/store.tgz.next.* "$d"/store.format.next.*; [ -d "$s" ] || exit 0; t="$d/store.tgz.next.$$"; f="$d/store.format.next.$$"; rm -f "$t" "$f"; if printf '%s\n' "$fmt" > "$f" && tar czf "$t" -C "$s" . && mv "$f" "$d/store.format" && mv "$t" "$d/store.tgz"; then :; else rm -f "$t" "$f"; exit 1; fi ;;
  store-get) k=$2; n=$3; cat "$STORE/wisp2-build/$k/$n" ;;
  store-warm-take) k=$2; sw=$3; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) cat > /dev/null; exit 0 ;; esac; parent=$(dirname "$s"); mkdir -p "$parent" || exit 1; with_lock "${s}.lock" "$SELF" store-warm-restore "$k" "$sw" ;;
  store-warm-restore) k=$2; sw=$3; o=$(own_dir x "$sw"); s=$o/store; rm -rf "${s}.next."* "${s}.old."*; t="${s}.next.$$"; old="${s}.old.$$"; mkdir -p "$t" || exit 1; if tar xzf - -C "$t"; then [ ! -d "$s" ] || mv "$s" "$old"; if mv "$t" "$s"; then rm -rf "$old"; else { [ ! -e "$s" ] && [ -d "$old" ] && mv "$old" "$s"; }; rm -rf "$t"; exit 1; fi; else rm -rf "$t"; exit 1; fi ;;
  trunk) trunk_state "$2" ;;
  trunk-make) mkdir -p "$TRUNKS"; case $(trunk_state "$2") in Missing) trunk_held .claim.lock "$SELF" trunk_claimed "$2" ;; *) cat > /dev/null; trunk_state "$2" ;; esac ;;
  trunk_claimed) trunk_claimed "$2" ;;
  compiler) compiler_id "$2" ;;
  trunk_locked) trunk_locked "$2" ;;
  trunk_built) trunk_built "$2" ;;
  take) laid; run_held "$2" "$SELF" take_locked "$2" "$3" ;;
  take_locked) lane_held "$2" "$SELF" take_own "$2" "$3" ;;
  take_own) cd "$LANES/$2" || exit 1; seen "$2"; unsettled
    find . -maxdepth 1 \( -name .warm-change -o -name .warm-meta \) -delete && mv .warm-list .warm-was && tar xf - || exit 1
    grep '^-' .warm-change | cut -c2- | LC_ALL=C sort -u > .warm-gone; grep '^+' .warm-change | cut -c2- | LC_ALL=C sort -u > .warm-new
    comm -23 <(cut -d' ' -f2- .warm-gone | LC_ALL=C sort -u) <(cut -d' ' -f2- .warm-new | LC_ALL=C sort -u) | perl -ne 'chomp; unlink; while (s{/[^/]*$}{}) { rmdir or last }'
    { LC_ALL=C sort -u .warm-was | comm -23 - .warm-gone; cat .warm-new; } | one_each > .warm-next && mv .warm-next .warm-list && recorded "$3" && find . -maxdepth 1 -name .warm-was -delete
    pruned ;;
  changed_own) cd "$LANES/$2" || exit 1; unsettled; changed "$3" ;;
  checked_own) cd "$LANES/$2" || { echo "the lane tree cannot be entered"; exit 1; }; unsettled
    if [ -f .warm-list ] && grep -q ' wisp-bin-' .warm-list; then grep -v ' wisp-bin-' .warm-list > "$W/.warm-next.$$" && mv "$W/.warm-next.$$" .warm-list; fi
    [ -f .warm-meta ] && [ -f .warm-list ] || exit 0
    awk 'FILENAME == ARGV[1] { if ($0 ~ /^@tip /) next; p = $0; sub(/^[^ ]* [^ ]* [^ ]* [^ ]* /, "", p); seen[p] = 1; next } { p = $0; sub(/^[^ ]* /, "", p) } p in seen' .warm-meta .warm-list > "$W/.checked.$$"
    comm -23 <(LC_ALL=C sort -u "$W/.checked.$$") <(standing | LC_ALL=C sort -u) | cut -d' ' -f2-
    rm -f "$W/.checked.$$" ;;
  go) [ ! -e "$W/ending" ] || exit 255
    shift; r=$W/runs/$2; mkdir -p "$r"; cat > "$r/in"
    run_held "$1" "$SELF" go_own "$@" ;;
  go_own) [ ! -e "$W/ending" ] || exit 255
    seen "$2"
    r=$W/runs/$3; mkdir -p "$r" "$W/live" "$LANES/$2/$4"; : > "$r/out"; : > "$r/err"; echo "$6" | base64 -d > "$r/line"
    bad=$(lane_held "$2" "$SELF" checked_own "$2") || bad="the lane's list cannot be read"
    if [ -n "$bad" ]; then echo "remote: this runner's tree is not what was sent: ${bad}" > "$r/err"; echo "remote: this runner's tree is not what was sent: ${bad}"; echo 2 > "$r/status"; exit 2; fi
    equipped "$2"
    case ${8:-shared} in shared|own|own:[0-9a-z]*) ;; *) echo "remote: no store \`$8\`" > "$r/err"; exit 2 ;; esac
    restored "$2"
    o=$(own_dir "$3" "${8:-shared}"); [ -z "$o" ] || { mkdir -p "$o/store" "$o/cache"; touch "$o"; }
    for k in "$W/own" "$W/caught"; do [ ! -d "$k" ] || find "$k" -mindepth 1 -maxdepth 1 -type d -mmin +$OWN_MINUTES | while read -r d; do emptied "$d"; done; done
    stale_stores
    caches_by "$2" "$(compiler_id "$2")" "$o"
    cat > "$r/begin" <<B
export HOME=$HOME TMPDIR=$TEMP/$3 AVRA_STD=$LANES/$2/packages USER=$(id -un); mkdir -p "\$TMPDIR"
[ ! -f /w/env ] || . /w/env
[ ! -d /w/lld ] || export LLD_PREFIX=/w/lld
[ ! -f "$LANES/$2/tools/toolchain.env" ] || . "$LANES/$2/tools/toolchain.env"
$([ -z "$o" ] || printf 'export AVRA_MACHINE_STORE_DIR="%s" AVRA_CACHE_DIR="%s"; WARM_LANES="%s" bash "%s" set_by "%s" "%s" "%s"' "$o/store" "$o/cache" "$LANES" "$SELF" "$2" "$3" "$o")
# the compilers the disk holds, behind the ones this lane built
export PATH="$LANES/$2/build:$LANES/$2/.warm-bin:\$PATH"
cd "$LANES/$2/$4" || exit 2
bash "$r/line"; s=\$?
$([ -z "$o" ] || printf 'WARM_LANES="%s" bash "%s" put_back "%s" "%s" "%s"' "$LANES" "$SELF" "$2" "$3" "$o")
grep -qs "^oom_kill [1-9]" "/sys/fs/cgroup\$(cut -d: -f3 /proc/self/cgroup 2>/dev/null)/memory.events" && echo "remote: stopped for passing the memory a lane may hold; --whole gives it a runner of its own" >&2
[ \$s = 0 ] || [ "\$(df -Pm . | awk 'NR == 2 { print \$4 }')" -ge 256 ] || echo "remote: this runner's disk is full, which may be why" >&2
[ ! -e "$W/torn" ] || echo "remote: this runner's disk lost a write, so what this run read or made may be wrong: run it again, another runner takes it" >&2
exit \$s
B
    # what the lane's runs before this made was asked for as they ended
    find "$W/runs" -path "*/$2-*/files.tar" -delete
    echo "$2 $5 $7 ${8:-shared}" > "$W/live/$3"; kept "$2" "$5" "$7"
    set -m; bash "$0" body "$3" "$5" "$2" "$7" > /dev/null 2>&1 < /dev/null & echo $! > "$r/pid.next"; mv "$r/pid.next" "$r/pid"
    exec bash "$0" follow "$3" out 0 ;;
  body) r=$W/runs/$2; m="MemoryMax=7G"; s="MemorySwapMax=3G"; [ "$3" = share ] || { m="MemoryMax=15G"; s="MemorySwapMax=24G"; }
    if [ -d /run/systemd/system ]; then sudo -n systemd-run --quiet --scope --collect --unit="run-$2" --uid="$(id -u)" --gid="$(id -g)" -p "$m" -p "$s" -p OOMPolicy=continue bash "$r/begin" > "$r/out" 2> "$r/err" < "$r/in"; else bash "$r/begin" > "$r/out" 2> "$r/err" < "$r/in"; fi
    echo $? > "$r/status.next"; disowned "$2"; emptied "$TEMP/$2"; lane_held "$4" "$SELF" changed_own "$4" "$2" || echo fault > "$r/fault"; mv "$r/status.next" "$r/status"
    [ "$5" = - ] || kept "$4" "$3" "$5"; mv "$W/live/$2" "$W/last"; touch "$W/used" ;;
  follow) r=$W/runs/$2; begun "$2"
    # looked at often while it speaks or is young, less often as it falls quiet; whether it ended is asked before what it said
    n=$4; w=2; while :; do
      over=; { [ -f "$r/status" ] || ! kill -0 "$(cat "$r/pid")" 2>/dev/null; } && over=1
      now=$(($(wc -c < "$r/$3"))); if [ "$now" -gt "$n" ]; then tail -c +$((n + 1)) "$r/$3" | head -c $((now - n)) || exit 255; n=$now; w=2; fi
      [ -z "$over" ] || break; sleep "$(printf '0.%02d' $w)"; [ $w -ge 20 ] || w=$((w + 1))
    done
    [ -f "$r/status" ] && exit "$(cat "$r/status")"; exit 255 ;;
  made) r=$W/runs/$2; begun "$2"; w=2; while [ ! -f "$r/status" ]; do kill -0 "$(cat "$r/pid")" 2>/dev/null || [ -f "$r/status" ] || exit 255; sleep "$(printf '0.%02d' $w)"; [ $w -ge 20 ] || w=$((w + 1)); done
    [ ! -f "$r/fault" ] || exit 1; cat "$r/made" 2>/dev/null || echo '{"was":"","octets":0,"tree":"","gone":[],"came":[]}' ;;
  files) cat "$W/runs/$2/files.tar" ;;
  ended) r=$W/runs/$2; if [ -f "$r/status" ]; then echo "{\"tag\":\"Ended\",\"status\":$(cat "$r/status")}"; elif [ -s "$r/pid" ] && kill -0 "$(cat "$r/pid")" 2>/dev/null; then said Running; else said Never; fi ;;
  leave) unclaimed "$2" "$3" ;;
  cancel) cleared "$2"; for f in "$W"/live/*; do [ ! -f "$f" ] || [ "$(cut -d' ' -f1 "$f")" != "$2" ] || ended "${f##*/}"; done ;;
  stop) touch "$W/ending" "$W/down"; while kill -0 "$(cat "$W/sshd.pid")" 2>/dev/null; do sleep 0.1; done ;;
  save) laid; rsync -a --delete --exclude="/.warm-bin" --filter="P /build/***" --filter="P /packages/*/build/***" "$LANES/$2/" "$FIRST/" || exit 1; touch "$W/asked"; sleep 0.01; touch "$W/save"; tail -n 0 -f "$W/boot.log" & while [ -f "$W/save" ]; do sleep 0.2; done; kill $!; [ "$W/saved" -nt "$W/asked" ] ;;
esac
