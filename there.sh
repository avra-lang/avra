#!/bin/bash
# What `wisp2 remote` asks of a runner, a verb each. Several lanes share one: a lane is a worktree of somebody's, its tree
# /w/lanes/<lane>, and it runs one line at a time. A run is the runner's own: it goes on whoever listens, what it says and
# the status it ends by are kept, and a client that lost the connection reads on from where it was.
#   up                                  0 unless this runner is ending, when the next command belongs to another
#   status                              what runs here and what is free, as JSON
#   level <lane> <id> <token> <room>    a place taken for the lane under <token>, `share` or `whole`, and its tree told:
#                                       `Same` where it is the one the client calls <id>, else `Differs` and its files.
#                                       `Busy` while the lane has a run or another's token; `Full` where there is no room,
#                                       or the disk is short once what ended runs left in it is gone
#   take <lane> <id>                    a tar on stdin, its first member `.warm-change`: lines `-<hash> <path>` and
#                                       `+<hash> <path>`; the tree is then the one called <id>
#   go <lane> <run> <dir> <room> <line> <token> <store>
#                                       the line, in base64, begun in <dir> of the tree as <run>, then `follow <run> out 0`;
#                                       the place is the lane's under <token> when it ends too, or given up where that is `-`
#                                       <store> is `shared`; `own`, an empty one made for this run alone and gone with it; or
#                                       `own:<name>`, one every run under <name> shares under /w so a save puts it by and a lay
#                                       brings it to every runner, gone once unused for `OWN_MINUTES`.
#                                       An own store holds every package's `.avra-cache` too: the lane's are set by meanwhile
#   leave <lane> <token>                a place held so given up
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
#   compiler <lane>                     the identity of the compiler its tree is built from: its source files and the
#                                       compilers the disk stands behind the lane's own
W=$HOME/warm; export LC_ALL=C
LANES=${WARM_LANES:-/w/lanes}; FIRST=${WARM_FIRST:-/w/avra}; TEMP=${LANES%/*}/tmp; NAMED=${LANES%/*}/own; STORE=${LANES%/*}/store
# The trunk's compilers, each under its commit, and `current`, the one built last, which every lane is given.
TRUNKS=${WARM_TRUNKS:-/w/trunk}
# This script, wherever it is run from: what a run calls back into stands elsewhere.
case $0 in */*) SELF=$(cd "${0%/*}" && pwd)/${0##*/} ;; *) SELF=$PWD/$0 ;; esac
# How many lanes run here at once, and how many seconds a place is kept for one that has not begun.
ROOM=1; KEPT=120
# How long a named store nothing uses stands.
OWN_MINUTES=360
# How many sets of package caches a file judged again was red over are kept, the newest, each as long as a named store.
CAUGHT=3
# How many MB of the disk stand free where a run may begin.
FLOOR=${WARM_FLOOR:-4096}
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
  sort .warm-list | comm -13 - "$r/now" > "$r/came"
  { cat "$r/left"; awk 'FILENAME == ARGV[1] { p = $0; sub(/^[^ ]* /, "", p); d[p]; next } { p = $0; sub(/^[^ ]* /, "", p) } p in d' "$r/came" .warm-list; } | sort > "$r/gone"
  [ -s "$r/came" ] || [ -s "$r/gone" ] || return 0
  cut -d' ' -f2- "$r/came" | tar cf "$r/files.tar" -T - || return 1
  jq -nc --argjson octets "$(($(wc -c < "$r/files.tar")))" --arg was "$(cat .warm-id)" --arg tree "$1" --rawfile g "$r/gone" --rawfile c "$r/came" '{was:$was,octets:$octets,tree:$tree,gone:($g|split("\n")|map(select(.!=""))),came:($c|split("\n")|map(select(.!="")))}' > "$r/made.next"
  { sort .warm-list | comm -23 - "$r/gone"; cat "$r/came"; } > .warm-next && mv .warm-next .warm-list && printf '%s\n' "$1" > .warm-id.next && mv .warm-id.next .warm-id && mv "$r/made.next" "$r/made"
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
# The packages the compiler is built from, and the runtime it links: any of their files moved, the compiler is another, and
# a package's `.avra-cache` another wrote is not this one's to read.
COMPILER_SOURCES="packages/avra3/ packages/std-avra/ packages/std-c/ packages/std-cli/ packages/std-derive/ packages/std-engine/ packages/std-errors/ packages/std-grammar/ packages/std-graph/ packages/std-io/ packages/std-ir/ packages/std-json/ packages/std-link/ packages/std-meta/ packages/std-native/ packages/std-path/ packages/std-process/ packages/std-program/ packages/std-relation/ packages/std-syntax/ packages/std-test/ packages/std-text/ packages/std-time/ packages/std-toml/ packages/std-prelude/ runtime/"
# <lane>'s compiler identity: the compiler-source lines of its tree's list, and a stamp of every compiler binary the disk
# stands behind the lane's own (its trimmed copies and the trunk's builders); another binary is another unit shape.
compiler_id() {
  {
    [ ! -f "$LANES/$1/.warm-list" ] || awk -v pre="$COMPILER_SOURCES" 'BEGIN { n = split(pre, a, " "); for (i = 1; i <= n; i++) p[a[i]] = 1 } { q = $0; sub(/^[^ ]* /, "", q); for (k in p) if (index(q, k) == 1) { print "src " $0; next } }' "$LANES/$1/.warm-list"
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
# What <dir> holds gone, and it; what still runs may write there as it goes, so it is tried again, and at last left to `swept`.
emptied() { i=0; while [ -d "$1" ] && ! find "$1" -delete 2>/dev/null && [ $i -lt 20 ]; do sleep 0.05; i=$((i + 1)); done; }
# The temporary files of every run that is not live gone: one whose end was itself cut short left them.
swept() { for t in "$TEMP"/*; do [ -f "$W/live/${t##*/}" ] || emptied "$t"; done; }
# The run <id> is begun, or it never was.
begun() { i=0; until [ -s "$W/runs/$1/pid" ]; do sleep 0.02; i=$((i + 1)); [ $i -lt 500 ] || exit 255; done; }
# A take cut short leaves files that may be neither the old nor the new: they are struck from the list, so are sent again.
mended() {
  [ ! -f .warm-was ] || { { [ -f .warm-change ] && cut -c2- .warm-change | cut -d' ' -f2- || :; } | sort -u > .warm-paths
    awk 'FILENAME == ARGV[1] { d[$0]; next } { p = $0; sub(/^[^ ]* /, "", p) } !(p in d)' .warm-paths .warm-was > .warm-list && find . -maxdepth 1 -name .warm-was -delete; }
}
# The entries of .warm-list whose file still stands here unchanged, by the identity recorded when the tree was laid:
# a missing, replaced or edited file is left out, so it is sent again.
standing() {
  perl -MTime::HiRes=stat,lstat -e '
    my $meta = shift; my $id = shift; my $t = (stat $id)[9]; my %was;
    if (-f $meta) { open my $m, "<", $meta or die; while (<$m>) { chomp; my ($s,$mt,$i,$p) = split / /, $_, 4; $was{$p} = "$s $mt $i" if defined $p } }
    while (<>) { chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p;
      my @s = lstat($p); my $t0 = @s ? ($s[2] & 0170000) : 0; next unless $t0 == 0100000 || $t0 == 0120000;
      if (-f $meta) { print "$_\n" if exists $was{$p} && "$s[7] ".sprintf("%.6f",$s[9])." $s[1]" eq $was{$p} }
      else { print "$_\n" if !defined $t || $s[9] <= $t } }' .warm-meta .warm-id .warm-list
}
# The size, time and inode of each listed file that stands, so a later level sees any edit, old time or not.
recorded() {
  perl -MTime::HiRes=stat,lstat -e '
    while (<>) { chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p;
      my @s = lstat($p); my $t0 = @s ? ($s[2] & 0170000) : 0; print join(" ", $s[7], sprintf("%.6f",$s[9]), $s[1], $p), "\n" if @s && ($t0 == 0100000 || $t0 == 0120000) }' .warm-list | sort > .warm-meta.next && mv .warm-meta.next .warm-meta
}
# Every untracked path the list does not name and git does not ignore gone, and the empty directories left.
pruned() {
  [ -d "$W/ignore" ] || git init -q "$W/ignore"
  cut -d' ' -f2- .warm-list | sort > "$W/.known.$$"
  git --git-dir="$W/ignore/.git" --work-tree=. ls-files -o --exclude-standard 2>/dev/null | perl -ne 'chomp; next if m{^build/remote/|^\.lead/|^\.tasks/|^\.claude/|^\.avra/|\.db(?:-shm|-wal)?$|^\.warm-}; print "$_\n"' | sort > "$W/.there.$$"
  comm -23 "$W/.there.$$" "$W/.known.$$" | while IFS= read -r p; do { [ -f "$p" ] || [ -L "$p" ]; } && rm -f "$p"; done
  find . -mindepth 1 -depth -type d -empty -not -path './.git*' -delete 2>/dev/null
  rm -f "$W/.known.$$" "$W/.there.$$"
}
# Runs bash with the lock <name> held, the kernel's, so it is let go of however the holder ends; the lock descriptor is
# closed across the child's exec, so no child of the locked command inherits it.
with_lock() {
  l=$1; shift
  perl -MFcntl=:flock,F_SETFD,FD_CLOEXEC -e 'open my $f, ">>", shift or die "lock: $!"; fcntl($f, F_SETFD, FD_CLOEXEC); flock($f, LOCK_EX) or die "lock: $!"; my $s = system("bash", @ARGV); exit($s == 0 ? 0 : ($s >> 8) || 1);' "$l" "$@"
}
# Who holds a place: lines `<lane> <room> <run or token>`, a run's from live/, a lane's that is about to begin from claims/.
held() {
  now=$(date +%s)
  for f in "$W"/live/*; do [ ! -f "$f" ] || echo "$(cat "$f") ${f##*/}"; done
  for f in "$W"/claims/*; do [ ! -f "$f" ] || { read -r room token at < "$f"; [ $((now - at)) -gt $KEPT ] || echo "${f##*/} $room $token"; }; done
}
# The place of <lane> held from now under <token>, or given up where that is `-`.
kept() { if [ "$3" = - ]; then find "$W/claims/$1" -delete 2>/dev/null; else mkdir -p "$W/claims"; echo "$2 $3 $(date +%s)" > "$W/claims/$1"; fi; }
# One client at a time decides who has a place: the lock is the kernel's, so it is let go of however its holder ends.
claimed() { perl -MFcntl=:flock -e '$^F = 9; open my $f, ">>", shift or die; flock $f, LOCK_EX; exec "bash", @ARGV' "$W/deciding.lock" "$0" place "$@"; }
placed() { # <lane> <token> <room>
  [ ! -e "$W/leaving" ] || { said Full; return 1; }
  all=$(held)
  echo "$all" | awk -v l="$1" -v t="$2" '$1 == l && $3 != t { f = 1 } END { exit !f }' && { said Busy; return 1; }
  echo "$all" | awk -v l="$1" -v w="$3" -v n=$ROOM 'NF && $1 != l { s[$1]; if ($2 == "whole") x = 1 } END { for (k in s) c++; exit !(x || (w == "whole" ? c > 0 : c >= n)) }' && { said Full; return 1; }
  [ "$(free_mb)" -ge "$FLOOR" ] || { swept; [ "$(free_mb)" -ge "$FLOOR" ]; } || { said Full; return 1; }
  kept "$1" "$3" "$2"
}
case $1 in
  up) [ ! -e "$W/ending" ] ;;
  status)
    echo "{\"lanes\":[$(held | awk '!s[$1]++ { printf "%s{\"lane\":\"%s\",\"room\":\"%s\",\"run\":\"%s\"}", (n++ ? "," : ""), $1, $2, $3 }')],\"free_mb\":$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo),\"disk_mb\":$(free_mb),\"load\":\"$(cut -d' ' -f1 /proc/loadavg)\",\"left_s\":$((19800 - $(date +%s) + $(cat "$W/began"))),\"leaving\":$([ -e "$W/leaving" ] && echo true || echo false)}" ;;
  level) [ ! -e "$W/ending" ] || exit 255; laid; claimed "$2" "$4" "$5" || exit 0; d=$LANES/$2; touch "$W/used"
    # a lane new here starts as a copy of the tree the saved disk holds
    [ -d "$d" ] || { mkdir -p "$d"; [ ! -f "$FIRST/.warm-list" ] || { (cd "$FIRST" && cut -d' ' -f2- .warm-list | tar cf - -T - 2>/dev/null) | tar xf - -C "$d"; cp "$FIRST/.warm-list" "$d/"; }; }
    cd "$d" && mended && touch .warm-list && pruned
    if [ -f .warm-id ] && [ "$(cat .warm-id 2>/dev/null)" = "$3" ] && standing | cmp -s - .warm-list; then said Same
    elif [ -f .warm-id ]; then standing | jq -Rnc '{tag:"Differs",files:[inputs]}'
    else jq -Rnc '{tag:"Differs",files:[inputs]}' .warm-list; fi ;;
  place) shift; placed "$@" ;;
  set_by|put_back) "$1" "$2" "$3" "$4" ;;
  store-have) [ -x "$STORE/wisp2-build/$2/avra3" ] && echo yes || echo no ;;
  store-install) src="$STORE/wisp2-build/$2/avra3"; dest=$3; [ -x "$src" ] || exit 0; mkdir -p "$(dirname "$dest")"; cp -p "$src" "$dest.next" && chmod +x "$dest.next" && mv "$dest.next" "$dest" && echo yes ;;
  store-put) k=$2; d=$STORE/wisp2-build/$k; t=$STORE/wisp2-build/.tmp.$k.$$; rm -rf "$t"; mkdir -p "$t" "$STORE/wisp2-build" && tar xf - -C "$t" && chmod +x "$t/avra3" && { if [ ! -x "$d/avra3" ]; then rm -rf "$d"; mv "$t" "$d"; else rm -rf "$t"; fi; } || { rm -rf "$t"; exit 1; } ;;
  store-clean) rm -f "$LANES/$2/$3" ;;
  store-warm-save) k=$2; sw=$3; fmt=$4; saver=${5:-mine}; d=$STORE/wisp2-build/$k; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) exit 0 ;; esac; [ -d "$s" ] || exit 0; mkdir -p "$d" || exit 1; rm -f "$d"/store.tgz.next."$saver".* "$d"/store.format.next."$saver".*; t="$d/store.tgz.next.$saver.$$"; f="$d/store.format.next.$saver.$$"; rm -f "$t" "$f"; if printf '%s\n' "$fmt" > "$f" && tar czf "$t" -C "$s" . && mv "$f" "$d/store.format" && mv "$t" "$d/store.tgz"; then :; else rm -f "$t" "$f"; exit 1; fi ;;
  blob-missing) id=$2; mkdir -p "$W/manifests" || exit 1; mf="$W/manifests/$id"; tmp="$W/manifests/.next.$$"
    if [ -f "$mf" ]; then cat >/dev/null; else gzip -dc > "$tmp" && mv "$tmp" "$mf" || { rm -f "$tmp"; exit 1; }; fi
    perl -e 'open my $m, "<", shift or die; my $b=shift; while (<$m>) { chomp; my ($mode,$bytes,$blob,$path)=split / /, $_, 4; next unless defined $blob && $blob =~ /^[0-9a-f]{40}$/; my $f="$b/".substr($blob,0,2)."/".substr($blob,2); print "$blob\n" unless -f $f && (-s $f) == $bytes; }' "$mf" "$W/blobs" | sort -u ;;
  materialize) lane=$2; id=$3; mf="$W/manifests/$id"; [ -f "$mf" ] || { echo "no manifest $id" >&2; exit 1; }
    d=$LANES/$lane; mkdir -p "$d" || exit 1; cd "$d" || exit 1
    perl -e 'open my $m,"<",shift or die; while(<$m>){chomp; my ($mode,$bytes,$blob,$path)=split / /,$_,4; print "$path\n" if defined $path}' "$mf" | sort > "$W/.want.$$"
    [ -d "$W/ignore" ] || git init -q "$W/ignore"
    git --git-dir="$W/ignore/.git" --work-tree=. ls-files -o --exclude-standard 2>/dev/null | perl -ne 'chomp; next if m{^build/remote/|^\.lead/|^\.tasks/|^\.claude/|^\.avra/|\.db(?:-shm|-wal)?$|^\.warm-}; print "$_\n"' | sort > "$W/.have.$$"
    comm -23 "$W/.have.$$" "$W/.want.$$" | while IFS= read -r p; do { [ -f "$p" ] || [ -L "$p" ]; } && rm -f "$p"; done
    find . -mindepth 1 -depth -type d -empty -not -path './.git*' -delete 2>/dev/null
    while IFS= read -r line; do
      mode=${line%% *}; rest=${line#* }; bytes=${rest%% *}; rest=${rest#* }; blob=${rest%% *}; path=${rest#* }
      b="$W/blobs/${blob:0:2}/${blob:2}"
      [ -f "$b" ] || { echo "missing blob $blob" >&2; rm -f "$W/.want.$$" "$W/.have.$$"; exit 1; }
      if [ "$mode" = "120000" ]; then
        target=$(cat "$b")
        if [ -L "$path" ] && [ "$(readlink "$path")" = "$target" ]; then :; else rm -f "$path"; mkdir -p "$(dirname "$path")"; ln -s "$target" "$path" || exit 1; fi
      elif [ "$mode" = "100755" ]; then
        if [ -f "$path" ] && [ ! -L "$path" ] && [ -x "$path" ] && cmp -s "$b" "$path"; then :; else mkdir -p "$(dirname "$path")"; rm -f "$path"; cp "$b" "$path.next.$$" && chmod 755 "$path.next.$$" && mv "$path.next.$$" "$path" || exit 1; fi
      else
        mkdir -p "$(dirname "$path")"
        if [ -f "$path" ] && [ ! -L "$path" ] && [ "$path" -ef "$b" ]; then :; else rm -f "$path"; ln "$b" "$path" 2>/dev/null || cp "$b" "$path" || exit 1; fi
      fi
    done < "$mf"
    rm -f "$W/.want.$$" "$W/.have.$$"
    cp "$mf" .warm-manifest.next && mv .warm-manifest.next .warm-manifest
    perl -e 'open my $m,"<",shift or die; while(<$m>){chomp; my ($mode,$bytes,$blob,$path)=split / /,$_,4; print "$blob $path\n" if defined $path}' "$mf" > .warm-list.next && mv .warm-list.next .warm-list
    printf '%s\n' "$id" > .warm-id.next && mv .warm-id.next .warm-id
    recorded
    find . -mindepth 1 -depth -type d -empty -not -path './.git*' -delete 2>/dev/null
    echo ok ;;
  blob-put) mkdir -p "$W/blobs" || exit 1; root="$W/blobs/.incoming.$$"; names="$W/.put-names.$$"; hashes="$W/.put-hashes.$$"; echo "bp0 prevlog=[$(tail -6 "$W/put.log" 2>/dev/null | tr '\n' '|')] prevdirs=[$(du -sb "$W/blobs"/.incoming.* 2>/dev/null | tr '\n' '|')]" >&2; rm -rf "$names" "$hashes"; mkdir -p "$root" || exit 1; echo "start $(date +%s.%N)" >> "$W/put.log"
    tar xf - -C "$root"; trc=$?; echo "end $(date +%s.%N) rc=$trc files=$(find "$root" -type f 2>/dev/null | wc -l) bytes=$(du -sb "$root" 2>/dev/null | cut -f1)" >> "$W/put.log"; echo "bp2 rc=$trc files=$(find "$root" -type f 2>/dev/null | wc -l) bytes=$(du -sb "$root" 2>/dev/null | cut -f1)" >&2; [ $trc -eq 0 ] || { echo "blob-put: tar extract failed rc=$trc" >&2; exit 1; }
    (cd "$root" && find . -type f -print | sed 's|^\./||' | LC_ALL=C sort) > "$names" || { rm -rf "$root" "$names"; exit 1; }
    n=$(wc -l < "$names" | tr -d ' ')
    if [ -s "$names" ]; then
      (cd "$root" && GIT_DIR=/nonexistent git hash-object --no-filters --stdin-paths < "$names") > "$hashes" || { echo "blob-put: hash failed" >&2; rm -rf "$root" "$names" "$hashes"; exit 1; }
      perl -e 'my ($root,$blobs,$names,$hashes)=@ARGV; open my $n,"<",$names or die; open my $h,"<",$hashes or die; my %made; while (defined(my $p=<$n>) && defined(my $id=<$h>)) { chomp $p; chomp $id; my $dir="$blobs/".substr($id,0,2); if (!$made{$dir}++) { mkdir $dir unless -d $dir; } my $dst="$dir/".substr($id,2); next if -e $dst; my $tmp="$dst.next.$$"; if (!rename("$root/$p",$tmp)) { system("cp","$root/$p",$tmp)==0 or die "copy $p"; } chmod 0444,$tmp; rename($tmp,$dst) or die "rename $dst"; }' "$root" "$W/blobs" "$names" "$hashes" || { rm -rf "$root" "$names" "$hashes"; exit 1; }
    fi
    (cd "$root" && find . -type l -print | sed 's|^\./||') > "$names" || { rm -rf "$root" "$names"; exit 1; }
    if [ -s "$names" ]; then
      while IFS= read -r p; do
        t=$(readlink "$root/$p") || exit 1
        h=$(printf '%s' "$t" | GIT_DIR=/nonexistent git hash-object --stdin) || exit 1
        d="$W/blobs/${h:0:2}/${h:2}"
        if [ ! -e "$d" ]; then mkdir -p "${d%/*}" && printf '%s' "$t" > "$d.next.$$" && chmod 0444 "$d.next.$$" && mv "$d.next.$$" "$d" || exit 1; fi
        n=$((n+1))
      done < "$names" || { rm -rf "$root" "$names" "$hashes"; exit 1; }
    fi
    rm -rf "$root" "$names" "$hashes"; echo "$n" ;;
  blob-serve) secret=$2; mkdir -p "$W/blobs" || exit 1; port=$(( 23000 + 0x${secret:0:4} % 10000 ))
    if [ -f "$W/blob.pid" ] && [ -f "$W/blob.secret" ] && [ "$(cat "$W/blob.secret")" = "$secret" ]; then
      p=$(cat "$W/blob.pid"); if ps -o args= -p "$p" 2>/dev/null | grep -q 'blob-server.pl'; then
        if perl -MIO::Socket::INET -e "exit(IO::Socket::INET->new(PeerAddr=>'127.0.0.1:$port')?0:1)"; then echo ok; exit 0; fi
      fi
    fi
    for f in "$W/blob.pid" "$W/blob-pipe.pid"; do [ -f "$f" ] || continue; p=$(cat "$f"); if ps -o args= -p "$p" 2>/dev/null | grep -Eq 'blob-server.pl|dumbpipe.*listen-tcp'; then kill "$p" 2>/dev/null || true; sleep 0.05; fi; done
    cat > "$W/blob-server.pl" <<'PL'
use strict; use warnings; use IO::Socket::INET;
my ($blobs,$port)=@ARGV;
my $srv=IO::Socket::INET->new(LocalAddr=>"127.0.0.1", LocalPort=>$port, Listen=>64, ReuseAddr=>1) or die "bind $port: $!";
$SIG{CHLD}="IGNORE";
while (my $c=$srv->accept()) {
  my $pid=fork(); next unless defined $pid;
  if ($pid==0) { close $srv; binmode $c;
    while (my $line=<$c>) {
      chomp $line;
      if ($line =~ /^GET ([0-9a-f]{40})$/) {
        my $id=$1; my $f="$blobs/".substr($id,0,2)."/".substr($id,2);
        if (-f $f && open(my $in,"<",$f)) { binmode $in; my $sz=-s $f; print $c "OK $sz\n"; my $buf; while(read($in,$buf,1048576)){ print $c $buf } close $in; }
        else { print $c "NO\n"; }
      } else { print $c "NO\n"; }
    }
    close $c; exit 0;
  }
  close $c;
}
PL
    nohup perl "$W/blob-server.pl" "$W/blobs" "$port" >"$W/blob-server.log" 2>&1 </dev/null & echo $! > "$W/blob.pid"
    IROH_SECRET="$secret" nohup "$W/dumbpipe" listen-tcp --host "127.0.0.1:$port" >"$W/blob-pipe.log" 2>&1 </dev/null & echo $! > "$W/blob-pipe.pid"
    printf '%s\n' "$secret" > "$W/blob.secret"
    i=0; while [ $i -lt 60 ]; do
      if perl -MIO::Socket::INET -e "exit(IO::Socket::INET->new(PeerAddr=>'127.0.0.1:$port')?0:1)" && [ -s "$W/blob-pipe.log" ]; then echo ok; exit 0; fi
      sleep 0.05; i=$((i+1))
    done
    if perl -MIO::Socket::INET -e "exit(IO::Socket::INET->new(PeerAddr=>'127.0.0.1:$port')?0:1)"; then echo ok; exit 0; fi
    echo "pipe=$(head -c 120 "$W/blob-pipe.log" 2>/dev/null) server=$(head -c 120 "$W/blob-server.log" 2>/dev/null) port=$port"; exit 1 ;;
  blob-fetch) secret=$2; mkdir -p "$W/blobs" || exit 1; wanted="$W/.fetch-wanted.$$"; tmp="$W/blobs/.fetch.$$"; rm -rf "$tmp"; mkdir -p "$tmp" || exit 1; cat > "$wanted" || exit 1
    if [ ! -s "$wanted" ]; then rm -f "$wanted"; rm -rf "$tmp"; exit 0; fi
    ticket=$(IROH_SECRET="$secret" "$W/dumbpipe" generate-ticket 2>/dev/null)
    if [ -z "$ticket" ]; then cat "$wanted"; rm -f "$wanted"; rm -rf "$tmp"; exit 0; fi
    perl -MIPC::Open2 -MIO::Handle -e '
      my ($tmp,$dumbpipe,$ticket,$wanted)=@ARGV;
      open my $ids,"<",$wanted or die; my @want; while(<$ids>){chomp; push @want,$_ if /^[0-9a-f]{40}$/;} close $ids;
      my ($r,$w); my $pid=eval { open2($r,$w,$dumbpipe,"connect",$ticket) };
      if ($@ || !$pid) { print "FAIL $_\n" for @want; exit 0; }
      for my $i (0..$#want) {
        my $id=$want[$i]; my $dst="$tmp/$id";
        next if -f $dst;
        print $w "GET $id\n"; $w->flush;
        my $h=<$r>; if (!defined $h) { print "FAIL $_\n" for @want[$i..$#want]; last; }
        chomp $h;
        if ($h =~ /^OK (\d+)$/) {
          my $n=$1; my $data=""; while (length($data) < $n) { my $buf; my $got=read($r,$buf,$n-length($data)); last unless $got; $data.=$buf; }
          if (length($data)==$n) { open my $o,">",$dst or die; binmode $o; print $o $data; close $o; next; }
        }
        print "FAIL $id\n";
      }
      close $w; waitpid($pid,0);
    ' "$tmp" "$W/dumbpipe" "$ticket" "$wanted" > "$tmp.list" || { cat "$wanted"; rm -rf "$tmp" "$tmp.list" "$wanted"; exit 0; }
    (cd "$tmp" && find . -type f -print | sed 's|^\./||' | LC_ALL=C sort) > "$tmp.names"
    if [ -s "$tmp.names" ]; then
      (cd "$tmp" && GIT_DIR=/nonexistent git hash-object --no-filters --stdin-paths < "$tmp.names") > "$tmp.hashes"
      paste -d '\t' "$tmp.names" "$tmp.hashes" > "$tmp.pairs"
      perl -e 'my ($tmp,$blobs,$pairs)=@ARGV; open my $p,"<",$pairs or die; my %made; while (<$p>) { chomp; my ($id,$h)=split /\t/, $_, 2; next unless defined $h; if ($h ne $id) { print "FAIL $id\n"; next; } my $dir="$blobs/".substr($id,0,2); if (!$made{$dir}++) { mkdir $dir unless -d $dir; } my $dst="$dir/".substr($id,2); next if -e $dst; my $tmpfile="$tmp/$id"; chmod 0444,$tmpfile; my $next="$dst.next.$$"; rename($tmpfile,$next) || die "move $id"; rename($next,$dst) || die "put $id"; }' "$tmp" "$W/blobs" "$tmp.pairs" >> "$tmp.list"
    fi
    grep '^FAIL ' "$tmp.list" | sed 's/^FAIL //'
    rm -rf "$tmp" "$tmp.list" "$tmp.names" "$tmp.hashes" "$tmp.pairs" "$wanted" ;;
  store-get) k=$2; n=$3; cat "$STORE/wisp2-build/$k/$n" ;;
  store-warm-take) k=$2; sw=$3; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) cat > /dev/null; exit 0 ;; esac; parent=$(dirname "$s"); mkdir -p "$parent" || exit 1; with_lock "${s}.lock" "$SELF" store-warm-restore "$k" "$sw" ;;
  store-warm-restore) k=$2; sw=$3; o=$(own_dir x "$sw"); s=$o/store; rm -rf "${s}.next."* "${s}.old."*; t="${s}.next.$$"; old="${s}.old.$$"; mkdir -p "$t" || exit 1; if tar xzf - -C "$t"; then [ ! -d "$s" ] || mv "$s" "$old"; if mv "$t" "$s"; then rm -rf "$old"; else { [ ! -e "$s" ] && [ -d "$old" ] && mv "$old" "$s"; }; rm -rf "$t"; exit 1; fi; else rm -rf "$t"; exit 1; fi ;;
  trunk) trunk_state "$2" ;;
  trunk-make) mkdir -p "$TRUNKS"; case $(trunk_state "$2") in Missing) trunk_held .claim.lock "$SELF" trunk_claimed "$2" ;; *) cat > /dev/null; trunk_state "$2" ;; esac ;;
  trunk_claimed) trunk_claimed "$2" ;;
  compiler) compiler_id "$2" ;;
  trunk_locked) trunk_locked "$2" ;;
  trunk_built) trunk_built "$2" ;;
  take) laid; cd "$LANES/$2" && find . -maxdepth 1 \( -name .warm-id -o -name .warm-change -o -name .warm-meta \) -delete && mv .warm-list .warm-was && tar xf - || exit 1
    grep '^-' .warm-change | cut -c2- | sort > .warm-gone; grep '^+' .warm-change | cut -c2- | sort > .warm-new
    comm -23 <(cut -d' ' -f2- .warm-gone | sort) <(cut -d' ' -f2- .warm-new | sort) | perl -ne 'chomp; unlink; while (s{/[^/]*$}{}) { rmdir or last }'
    { sort .warm-was | comm -23 - .warm-gone; cat .warm-new; } > .warm-next && mv .warm-next .warm-list && printf '%s\n' "$3" > .warm-id.next && mv .warm-id.next .warm-id && find . -maxdepth 1 -name .warm-was -delete
    recorded
    pruned ;;
  go) [ ! -e "$W/ending" ] || exit 255
    r=$W/runs/$3; mkdir -p "$r" "$W/live" "$LANES/$2/$4"; cat > "$r/in"; : > "$r/out"; : > "$r/err"; echo "$6" | base64 -d > "$r/line"
    equipped "$2"
    case ${8:-shared} in shared|own|own:[0-9a-z]*) ;; *) echo "remote: no store \`$8\`" > "$r/err"; exit 2 ;; esac
    restored "$2"; for k in "$W/own" "$W/caught" "$NAMED"; do [ ! -d "$k" ] || find "$k" -mindepth 1 -maxdepth 1 -type d -mmin +$OWN_MINUTES | while read -r d; do emptied "$d"; done; done
    o=$(own_dir "$3" "${8:-shared}"); [ -z "$o" ] || { mkdir -p "$o/store" "$o/cache"; touch "$o"; }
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
    echo "$2 $5" > "$W/live/$3"; kept "$2" "$5" "$7"
    set -m; bash "$0" body "$3" "$5" "$2" "$7" > /dev/null 2>&1 < /dev/null & echo $! > "$r/pid.next"; mv "$r/pid.next" "$r/pid"
    exec bash "$0" follow "$3" out 0 ;;
  body) r=$W/runs/$2; m="MemoryMax=7G"; s="MemorySwapMax=3G"; [ "$3" = share ] || { m="MemoryMax=15G"; s="MemorySwapMax=24G"; }
    if [ -d /run/systemd/system ]; then sudo -n systemd-run --quiet --scope --collect --unit="run-$2" --uid="$(id -u)" --gid="$(id -g)" -p "$m" -p "$s" -p OOMPolicy=continue bash "$r/begin" > "$r/out" 2> "$r/err" < "$r/in"; else bash "$r/begin" > "$r/out" 2> "$r/err" < "$r/in"; fi
    echo $? > "$r/status.next"; disowned "$2"; emptied "$TEMP/$2"; (cd "$LANES/$4" && changed "$2") || echo fault > "$r/fault"
    [ "$5" = - ] || kept "$4" "$3" "$5"; mv "$W/live/$2" "$W/last"; mv "$r/status.next" "$r/status"; touch "$W/used" ;;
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
  leave) read -r room token at < "$W/claims/$2"; [ "$token" != "$3" ] || kept "$2" share - ;;
  cancel) kept "$2" share -; for f in "$W"/live/*; do [ ! -f "$f" ] || [ "$(cut -d' ' -f1 "$f")" != "$2" ] || ended "${f##*/}"; done ;;
  stop) touch "$W/ending" "$W/down"; while kill -0 "$(cat "$W/sshd.pid")" 2>/dev/null; do sleep 0.1; done ;;
  save) laid; rsync -a --delete --exclude="/.warm-bin" --filter="P /build/***" --filter="P /packages/*/build/***" "$LANES/$2/" "$FIRST/" || exit 1; touch "$W/asked"; sleep 0.01; touch "$W/save"; tail -n 0 -f "$W/boot.log" & while [ -f "$W/save" ]; do sleep 0.2; done; kill $!; [ "$W/saved" -nt "$W/asked" ] ;;
esac
