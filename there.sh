#!/bin/bash
# What `wisp2 remote` asks of a runner, a verb each. Several lanes share one: a lane is a worktree of somebody's, its tree
# /w/lanes/<lane>, and it runs one line at a time. A run is the runner's own: it goes on whoever listens, what it says and
# the status it ends by are kept, and a client that lost the connection reads on from where it was.
#   up                                  0 unless this runner is ending, when the next command belongs to another
#   host                                the published host commit this runner runs under (display; never judged)
#   protocol                            the host protocol number this runner and driver must share
#   status                              what runs here and what is free, as JSON
#   level <lane> <id> <token> <room> [<s>]  a place, on a runner that gives any for <s> seconds yet, taken for the lane under <token>, `share` or `whole`, and its tree told:
#                                       `Differs` and the files it holds, read there; <id> is not trusted.
#                                       A live run of the lane stands first, so a sibling's level waits for its tree.
#                                       `Busy` while the lane has a run or token of another round; `Full` where there is
#                                       no room, or the disk is short once what ended runs left in it is gone
#   take <lane> <id>                    a tar on stdin, its first member `.warm-change`: lines `-<hash> <path>` and
#                                       `+<hash> <path>`; the tree is then the one called <id>
#   go <lane> <run> <dir> <room> <line> <token> <store>
#                                       the line, in base64, begun in <dir> of the tree as <run>, then `follow <run> out 0`;
#                                       one run of a lane's tree at a time: a sibling waits while another stands live;
#                                       it never begins where another lane has the runner by now, which is answered as a runner gone;
#                                       the place is the lane's under <token> when it ends too, or given up where that is `-`
#                                       <store> is `shared`; `own`, an empty one made for this run alone and gone with it; or
#                                       `own:<name>`, one every run under <name> shares under /w so a save puts it by and a lay
#                                       brings it to every runner, gone once unused for `OWN_MINUTES`.
#                                       `own:beside-<engine>` begins as links to what the shared one holds, `own:line-<key>` as
#                                       links to what the pool laid of the trunk.
#                                       An own store holds every package's `.avra-cache` too: the lane's are set by meanwhile
#   leave <lane> <token>                the place held under <token> given up, and no other
#   place-lines                         a line for each place given and let go here, and each run begun and ended: when, which lane, its token
#   promise <lane> <seconds>            the next place here <lane>'s, whoever asks before it, `Full` where it is another's; what runs goes on, and
#                                       it is over as <lane> has its place, or the time is; 0 gives it up
#   took <run>                          how many MB of the disk it filled at its fullest
#   follow <run> out|err <octets>       what it says past <octets>, until it ends: its status
#   made <run>                          once it ends, what it changed of the tree, as JSON: the tree's id before and since, how much comes, and
#                                       the lines gone and come
#   files <run>                         a tar of those that came
#   ended <run>                         `Running`, `Ended` and its status, or `Never` where it never began
#   cancel <lane>                       its runs and all they started stopped, and its places given up: the name of each it stopped
#   cancel-named <lane> <name>...       the same of those alone that a name calls, a run's own or the token its place is held under; a
#                                       word of its own, since a runner that knew no names would take `cancel` for the whole lane
#   save <lane>                         the lane's tree made the one a new lane starts as, with what it built over what was built
#                                       before, and the disk put by
#   roomy                               what ended lanes left gone where the disk has too little for a whole runner: the MB free then
#   roomy-asked                         the same begun for a run that wants the disk, by shorter waits: it is not waited for
#   tight                               whether the disk has too little for a build and nobody holds this runner
#   stands-down                         where that is so, no more places are given here, and the runner ends itself
#   stop [<lane>]                       the runner ends, its save made after; answered once its name is free. Held by any but <lane> it stays, and names those
#   trunk <commit> [<lane>]             asked for by <lane> from now on: `Stands` where the trunk's compiler of <commit> is built here, `Building` while one
#                                       is, `Failed <log>` where it did not build, else `Missing`; then, on the same line, the
#                                       avra3 a line here is given, one of <lane> where that is named, `<commit> <seconds>` or `saved <seconds>` by how long ago it was made,
#                                       and `pooled` where its store root holds what the pool does, or `none` where the pool had
#                                       no compiler of the trunk to lay here
#   trunk-met <commit> [base]           the same, `base` where a tree stands on it and it is not the head, begun without its sources where the pool holds its compiler or another runner
#                                       builds or puts it: `Missing` where neither is, so this runner is the one to build it
#   trunk-make <commit> [<octets>]      its sources on stdin, a tar.gz in base64, <octets> long or not taken, once under a lock; then, apart from any
#                                       caller, its compiler laid from the pool, or where no runner put it there built by the
#                                       trunk's compiler that stands, or that of the last head laid from the pool, never by the
#                                       saved one, and once more by what that made, under one lock: answered as `trunk`
#   trunk-put <commit> [<avra3> [<word>]]  its compiler, <avra3> where none stands yet, and what the asking run's tree was built
#                                       from of the store root that compiler opens put on the pool, for every other
#                                       runner to lay instead of building: `<MB> MB as <MB> MB in <s> s: <root>`. A runner that
#                                       builds one puts it by itself; asked again once more is known, it is put anew
#   trunk-ready <commit> <avra3>        that of a store begun by `store-based` sent: what it added alone, as one pack more, which nobody is given
#                                       before it has a name, `ready`: none is ever given one that is more than a runner lays, which
#                                       a table asks for. Nothing, and refused, where that comes to over half a whole one
#   trunk-name <commit>                 what was sent so given its name, by any runner: `named`; trunk-name-of <commit> <word> <sha256>: a put's by its <word>
#   trunk-more <commit> <avra3>         both, one after the other
#   trunk-named <commit> <as>           what stands on the pool as <as>'s told as <commit>'s too, and no octet of it sent again: `named`
#   trunk-headed <commit>               the pool told once that <commit> was the trunk's head: a client asks for the head alone, and a landing says its own
#   trunk-left <kept>                   what a proof left in the folder <kept>, its compiler as `avra3` and what that answered as `store`, laid as
#                                       links in <kept>/table, with all a put has its root hold built over it: what a table reads as the
#                                       pool's, before anything is put
#   store-based <dir>                   the store <dir> begun as links to the packs of the compiler a line is given and to nothing else,
#                                       so what a run adds to it is all `trunk-more` sends
#   store-beside <store> <dir> [<secs>] the store <dir> begun as links to all <store> answered, which nothing asked over it writes to
#   trunk-await <commit> <lane>         the place of <lane> held, answered as `trunk` once its compiler is laid from the pool
#   compiler <lane>                     the identity of the compiler its tree is built from: its source files and the
#                                       compilers the disk stands behind the lane's own
W=$HOME/warm; export LC_ALL=C
LANES=${WARM_LANES:-/w/lanes}; FIRST=${WARM_FIRST:-/w/avra}; TEMP=${LANES%/*}/tmp; NAMED=${LANES%/*}/own
# THE MACHINE'S STORE is a link to the one of STORES that stands, laid anew by `store_anew`. A process and all it begins keep the one it
# was begun over, by its own name, and hold it, so it is not let go of before they end.
MACHINE=${LANES%/*}/store; STORES=${LANES%/*}/stores; STORE=${WARM_OVER:-$MACHINE}
[ -n "${WARM_OVER:-}" ] || for _ in 1 2 3 4 5; do
  [ -L "$MACHINE" ] || break
  STORE=$(readlink "$MACHINE"); { exec 8< "$STORE"; } 2> /dev/null && flock -s 8 && [ "$(readlink "$MACHINE")" = "$STORE" ] && break
done
[ "$STORE" = "$MACHINE" ] || export WARM_OVER=$STORE
# What every line and every build here is given, said here and nowhere else, so a runner that began with an empty disk names it too.
LLVM=/usr/lib/llvm-22
SETTINGS="export LLVM_PREFIX=$LLVM PATH=$LLVM/bin:\$PATH CC=$LLVM/bin/clang NO_COLOR=1 AVRA_CXX_RUNTIME=stdc++ AVRA_SYS_SEARCH=/usr/lib AVRA_MACHINE_STORE_DIR='$STORE' AVRA_CACHE_DIR='${LANES%/*}/cache' AVRA_HOT_LEAVES=1; ulimit -n 65536 2> /dev/null"
# The trunk's compilers, each under its commit, and `current`, the one built last, which every lane is given.
TRUNKS=${WARM_TRUNKS:-/w/trunk}
# WHERE A RUN FINDS ITS TREE, whichever lane's it is: a compiler takes up what the program at the same path left, and lets go
# of what a program that stands no more left. At a lane's own path each lane would begin from nothing, and what the pool
# brought would go with the next compaction.
TREE=${LANES%/*}/tree
# The systemd unit the run <run> is: a machine takes one of a name at a time, and more than one home may stand on it.
unit_of() { echo "run-$(cksum <<< "$W" | cut -d" " -f1)-$1"; }
# Whether this machine may lay a tree there for one run alone.
lays_tree() { [ -d /run/systemd/system ]; }
# The command run as root with <dir> standing at $TREE and, where it is given one, $OWN_TMP at /tmp, seen by what it starts and by
# nothing else. In /tmp what every process of this user shares stands for it too.
at_tree() {
  local d=$1; shift; mkdir -p "$TREE"
  sudo -n ${TOLD:+"$TOLD"} unshare -m bash -c 'mount --bind "$1" "$2" && { [ -z "$3" ] || { mount --bind "/tmp/$4" "$3/$4" && mount --rbind "$3" /tmp; }; } && shift 4 && exec "$@"' at_tree "$d" "$TREE" "${OWN_TMP:-}" "$SHARED_TMP" "$@"
}
# What this script may be told, which a command begun as root is told too, by name: a command line is read by every process
# here and logged, so no value goes on one. No secret is among them: what needs one reads it where `secret` does.
TOLD_ON=HOME,WARM_OVER,WARM_LANES,WARM_FIRST,WARM_TRUNKS,WARM_FLOOR,WARM_POOL,WARM_POOL_PART,WARM_POOL_MOST,WARM_PACKS_MOST,WARM_SETTLED_S,WARM_TOLD_S,WARM_STALLED_S,WARM_HELD_S,WARM_ASKED_S
# What root starts a command by to run as this user again.
AS_ME=(setpriv --reuid "$(id -u)" --regid "$(id -g)" --init-groups)
# The command run as this user where <dir> stands at $TREE.
in_tree() { local d=$1; shift; if lays_tree; then TOLD=--preserve-env=$TOLD_ON at_tree "$d" "${AS_ME[@]}" "$@"; else "$@"; fi; }
# The command run where the tree at $TREE alone stands of all a run may have left a program in: the lanes, /tmp, that tree's own
# `build`, where a landing lays other commits, and every run's temporary directory but <dir>. So a compiler takes each program
# as gone but the packages of that tree, whatever a landing's proof built beside them, and a pool holds what a lane asks for.
# Of what is set here it is given what TOLD_ON names and no more, by whichever way it is begun: the rest is handed to it.
alone() { # <dir> <command...>
  local keep=$1 d hidden; shift
  if ! lays_tree; then
    local n told=(PATH="$PATH"); for n in ${TOLD_ON//,/ }; do [ -z "${!n+set}" ] || told+=("$n=${!n}"); done
    env -i "${told[@]}" "$@"; return
  fi
  hidden=("$LANES" /tmp "$TREE/build"); for d in "$TEMP"/*/; do [ "${d%/}" = "$keep" ] || hidden+=("${d%/}"); done
  sudo -n "--preserve-env=$TOLD_ON" unshare -m bash -c 'n=$1; shift; while [ "$n" -gt 0 ]; do [ ! -d "$1" ] || mount -t tmpfs none "$1"; shift; n=$((n - 1)); done; exec "$@"' alone "${#hidden[@]}" "${hidden[@]}" "${AS_ME[@]}" "$@"
}
# The command run as this user where the tree at $TREE stands as it is, but all that is written there lies in <dir>: nothing of
# it is ever seen by the run whose tree it is.
over_tree() { # <dir> <command...>
  local d=$1; shift; mkdir -p "$d/upper" "$d/work"
  sudo -n "--preserve-env=$TOLD_ON" unshare -m bash -c 'mount -t overlay overlay -o "lowerdir=$1,upperdir=$2/upper,workdir=$2/work" "$1" && shift 2 && exec "$@"' over_tree "$TREE" "$d" "${AS_ME[@]}" "$@"
}
# The directory of /tmp by which the processes of one user here agree what each may take (`runtime/avra_door.h`).
SHARED_TMP=avra-$UID
# Where runs left what they wrote to /tmp before it was each its own, and how many minutes what nobody holds or writes stands there.
MACHINE_TMP=${WARM_TMP:-/tmp}; TMP_MINUTES=${WARM_TMP_MINUTES:-120}; LEFT_MINUTES=${WARM_LEFT_MINUTES:-30}
# This script, wherever it is run from, and by its own version's name: a run calls back into the one it began by, whatever stands by then.
[ ! -L "$0" ] || exec bash "$(readlink -f "$0")" "$@"; case $0 in */*) SELF=$(cd "${0%/*}" && pwd)/${0##*/} ;; *) SELF=$PWD/$0 ;; esac
# How many lanes run here at once, and how many seconds a place is kept for one that has not begun.
ROOM=1; KEPT=120; SHARE_LEFT=300; WHOLE_LEFT=1800
# How long a named store nothing uses stands, and a compiler's own root under a machine store no process marked used.
OWN_MINUTES=360; LINE_MINUTES=60
ROOT_MINUTES=${WARM_ROOT_MINUTES:-360}
# Past how many MB the machine's store is laid anew with no trunk to lay: under what the store's own job could go over in the memory a
# run's group holds, were one begun.
STORE_MB=${WARM_STORE_MB:-12000}
# How long a store's own job may stand, what part of the memory it may hold, and for how many seconds the job of a root it was ended in
# is held back.
JOB_MINUTES=${WARM_JOB_MINUTES:-10}; JOB_SHARE=${WARM_JOB_SHARE:-4}; JOB_HELD_S=${WARM_JOB_HELD_S:-3600}
# How long a lane home no run holds and nothing touched stands where the disk is short, and how long a finished run's files stand.
LANE_MINUTES=${WARM_LANE_MINUTES:-120}
RUN_MINUTES=${WARM_RUN_MINUTES:-30}
# How many sets of package caches a file judged again was red over are kept, the newest, each as long as a named store.
CAUGHT=3
# How many MB of the disk stand free where a run may begin.
FLOOR=${WARM_FLOOR:-5120}
# Where the file /w is stands, and how many MB of its disk are the machine's own. Lanes told to stand elsewhere are on no such file.
IMAGES=${WARM_IMAGES:-${WARM_LANES:+none}}; IMAGES=${IMAGES:-/pack}; KEEPS=8192
# How many MB stand free where a runner builds a compiler from nothing, which it sees to while it has no run: as pool.av's `RemoteRoom.Whole`.
ROOMY=${WARM_ROOMY:-18432}
# The host protocol a driver and runner must share; bump only when an older driver or runner would mis-read the other,
# and move pool.av's HOST_PROTOCOL_MIN with it in the same commit.
HOST_PROTOCOL=3
# An answer by its name, as `remote/wire.av` reads it.
said() { echo "{\"tag\":\"$1\"}"; }
# The disk is there; a runner without one after a minute is as good as gone.
laid() { i=0; while [ ! -f "$W/ready" ]; do sleep 0.02; i=$((i + 1)); [ $i -lt 3000 ] || exit 255; done; }
# The run <id> stopped with all it started: asked to end, then made to. One that waits its turn never begins.
ended() {
  : > "$W/runs/$1/stopped"; [ -f "$W/live/$1" ] || return 0
  sudo -n systemctl kill --signal=TERM "$(unit_of "$1").scope"; i=0; while [ ! -f "$W/runs/$1/status" ] && [ $i -lt 40 ]; do sleep 0.05; i=$((i + 1)); done
  [ -f "$W/runs/$1/status" ] || sudo -n systemctl kill --signal=KILL "$(unit_of "$1").scope"
}
# The runs that live and those that wait their turn, a line each: its name, and who asked for it, as `go` was told.
unended() {
  local f r
  for f in "$W"/live/*; do [ ! -f "$f" ] || echo "${f##*/} $(cat "$f")"; done
  for f in "$W"/runs/*/asked; do
    r=${f%/asked}; [ ! -f "$f" ] || [ -f "$W/live/${r##*/}" ] || [ -f "$r/status" ] || [ -f "$r/stopped" ] || echo "${r##*/} $(cat "$f")"; done
}
# Whether the run <run> of <by>, its place held under <token>, is <lane>'s and called one of <name>..., or any of its where none is
# given: by its own name, or by that token, a round's with or without its worker.
is_called() { # <run> <by> <token> <lane> [<name>...]
  local r=$1 lt=$3 n; [ "$2" = "$4" ] || return 1
  shift 4; [ $# -gt 0 ] || return 0
  for n; do case "$n" in "$r" | "$lt" | "${lt%-*}") return 0 ;; esac; done
  return 1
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
  git --git-dir="$W/ignore/.git" --work-tree=. hash-object --no-filters --stdin-paths < "$r/look" | paste -d' ' - "$r/look" | { if grep -q '^[0-9a-f]*x ' .warm-list; then perl -ne 'chomp; my ($h,$p) = split / /, $_, 2; print $h, (-x $p ? "x" : ""), " $p\n"'; else cat; fi; } | sort > "$r/now"; [ "${PIPESTATUS[0]}" = 0 ] || return 1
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
  for c in avra avra3; do f=$FIRST/build/$c; t=$LANES/$1/.warm-bin/$c
    [ $c != avra3 ] || f=$(given "$1")
    if [ -x "$f" ] && { [ ! -e "$t" ] || [ "$f" -nt "$t" ] || [ "$f" -ot "$t" ] || ! cmp -s "$f" "$t"; }; then cp -p "$f" "$t.next" && mv "$t.next" "$t"; fi
  done
}
# Whether the compiler <lane> is given starts here and has a store to write, asked once of each compiler but a text, a spec's stand-in.
# Where it does not, or none stands or is on its way, a line may end by 0 though it did nothing: none is begun here again.
able() {
  local c=$LANES/$1/.warm-bin/avra3 id why; [ -x "$c" ] || [ ! -s "$TRUNKS/asked" ] || case $(trunk_head "$(cat "$TRUNKS/asked")") in Building|Put) ;; *) echo "no compiler stands here, neither the trunk's nor a saved one" >> "$W/boot.log"; touch "$W/leaving"; return 1 ;; esac
  [ -x "$c" ] && ! grep -Iq . "$c" || return 0
  id=$(stat -c "%Y %s" "$c"); [ "$(cat "$W/able" 2>/dev/null)" != "$id" ] || return 0
  why=$( (eval "$SETTINGS"; mkdir -p "$AVRA_MACHINE_STORE_DIR" && [ -w "$AVRA_MACHINE_STORE_DIR" ] && "$c" --version) 2>&1) && { echo "$id" > "$W/able"; return 0; }
  echo "the compiler given here does not start: $why" >> "$W/boot.log"; touch "$W/leaving"; return 1
}
# How the trunk's compiler of <commit> stands here. A failure older than this script is no answer of it, nor one of a while ago:
# the commit is asked for again.
trunk_head() {
  if [ -x "$TRUNKS/$1/avra3" ]; then echo Stands
  elif [ -d "$TRUNKS/$1.failed" ] && [ ! "$SELF" -nt "$TRUNKS/$1.failed" ] && ! failed_before "$1"; then echo "Failed $TRUNKS/$1.failed"
  elif [ -e "$TRUNKS/$1.tgz" ]; then if [ -e "$TRUNKS/$1.put" ]; then echo Put; else echo Building; fi
  else echo Missing; fi
}
# Whether <commit>'s compiler failed here FAILED_MINUTES ago or more.
FAILED_MINUTES=${WARM_FAILED_MINUTES:-5}
failed_before() { [ -z "$(find "$TRUNKS/$1.failed" -maxdepth 0 -mmin -"$FAILED_MINUTES" 2>/dev/null)" ]; }
# That, and the avra3 a line here is given meanwhile, `none` after it where the pool had no compiler of the trunk to lay.
trunk_state() { s=$(given_told "${2:-}"); echo "$(trunk_head "$1")${s:+ $s}$([ ! -e "$TRUNKS/$1.failed/none" ] || echo " none")$(! given_late "$1" "${2:-}" || echo " late")"; }
# The trunk's compiler of <commit> built from its sources, with the lock held: by the trunk compiler that stands here, else the last
# head's laid from the pool, then by what that made, under the memory a shared run may hold, behind every run for the cores and the disk, and
# the first the kernel stops where memory runs short, never a lane's run. Laid from the pool instead where a runner put it there; put
# there once built. It ends by 75, nothing built, where another runner builds it or puts it. The saved one builds nothing: where no
# other comes, why is the failure.
trunk_built() {
  local brought; t=$TRUNKS/$1; n=$t.next; [ ! -x "$t/avra3" ] || { find "$t.tgz" -delete 2>/dev/null; return 0; }
  find "$n" "$t.failed" -delete 2>/dev/null
  trunk_brought "$1" 2> "$t.why"; brought=$?
  [ $brought = 0 ] || ! by_saved || trunk_first "$1" 2>> "$t.why"
  if [ $brought != 0 ] && by_saved; then
    # another builds it or puts it, or did since the pool was asked
    [ $brought = 2 ] || { [ -z "$(claim_told "$1")" ] && ! pool_has "$1"; } || { find "$t.why" -delete; put_marked "$1"; return 75; }
    mkdir -p "$n"; mv "$t.why" "$n/build.log"
    if [ $brought = 2 ]; then echo "the pool holds the trunk's compiler of $1, and it was not laid here"
    elif [ -n "$(pool_newest "$1")" ]; then echo "the pool has no compiler of $1, and that of a head before it was not laid here, so nothing here builds it"
    else : > "$n/none"; echo "the pool has neither the trunk's compiler of $1 nor that of a head before it, so nothing here builds it"; fi >> "$n/build.log"
    mv -T "$n" "$t.failed"; find "$t.tgz" -delete; return 0
  fi
  find "$t.why" -delete
  # begun without its sources, it is another's to build: where that one gave up, this is missing here again
  [ -x "$t/avra3" ] || [ -s "$t.tgz" ] || { [ -z "$(claim_told "$1")" ] || { put_marked "$1"; return 75; }; find "$t.tgz" "$t.put" -delete 2>/dev/null; return 0; }
  [ -x "$t/avra3" ] || trunk_mine "$1" || { put_marked "$1"; return 75; }
  # another may have put it, and let go of its claim, since the pool was asked
  [ $brought != 1 ] || ! pool_has "$1" || { pool_off "trunk-$1.claim"; return 75; }
  find "$t.put" -delete 2>/dev/null; if [ -x "$t/avra3" ]; then find "$t.tgz" -delete; return 0; fi
  mkdir -p "$n/src"
  if lays_tree; then at=$TREE; else at=$n/src; fi; a=$at/packages/avra3
  b=$(given)
  cat > "$n/build" <<B
set -o pipefail
echo 1000 > /proc/self/oom_score_adj
$SETTINGS
export AVRA_STD="$at/packages" TMPDIR="$n" AVRA_MEM_CEILING_MB=10000
tar xzf "$t.tgz" -C "$n/src" || exit 1
"$b" "$a" link=whole 2>&1 | tee "$n/first.log" && cp "$a/build/avra3" "$n/first" || exit 1
"$n/first" "$a" link=whole 2>&1 | tee "$n/second.log" && cp "$a/build/avra3" "$n/avra3"
B
  if lays_tree; then at_tree "$n/src" systemd-run --quiet --scope --collect --uid="$(id -u)" --gid="$(id -g)" -p MemoryMax=7G -p MemorySwapMax=3G -p CPUWeight=10 -p IOWeight=10 -p OOMPolicy=continue nice -n 15 bash "$n/build"; else nice -n 15 bash "$n/build"; fi > "$n/build.log" 2>&1
  if [ -x "$n/avra3" ]; then find "$n/first" -delete; trunk_stood "$1"; ! pool_there || in_tree "$t/src" bash "$SELF" trunk_put "$1" > "$t/put.log" 2>&1; find "$t/src" -delete
  else find "$n/src" -delete 2>/dev/null; mv "$n" "$t.failed"; fi
  find "$t.tgz" -delete; pool_off "trunk-$1.claim"; return 0
}
# <commit> marked as being put, where that is what its claim says.
put_marked() { case $(claim_told "$1") in *put) : > "$TRUNKS/$1.put" ;; esac; }
# <commit>'s compiler, whole in its `.next`, put in its place and, but where it comes `beside`, made `current`, and all but the two newest let go of. One that was
# `current` while a run stood stays until that run ends: its line may have named it by its folder, and starts it again by that name.
trunk_stood() { # <commit> [beside]
  local k f was; was=$(readlink "$TRUNKS/current"); held > /dev/null
  # a folder without a compiler goes first: what is moved to it would come to lie inside it
  [ ! -d "$TRUNKS/$1" ] || [ -x "$TRUNKS/$1/avra3" ] || emptied "$TRUNKS/$1"
  mv -T "$TRUNKS/$1.next" "$TRUNKS/$1" || return 1; for f in "$W"/live/*; do [ -z "$was" ] || [ ! -f "$f" ] || { mkdir -p "$W/runs/${f##*/}"; echo "$was" >> "$W/runs/${f##*/}/compilers"; }; done
  [ -n "${2:-}" ] || { ln -sfn "$TRUNKS/$1" "$TRUNKS/current.next" && mv -T "$TRUNKS/current.next" "$TRUNKS/current"; }
  k=$(readlink "$TRUNKS/current"; for f in "$W"/live/*; do cat "$W/runs/${f##*/}/compilers" 2>/dev/null; done)
  ls -dt "$TRUNKS"/* | while read -r o; do [ -d "$o" ] && [ ! -L "$o" ] && echo "$o"; done | tail -n +3 | while read -r o; do grep -qxF "$o" <<< "$k" || find "$o" -delete; done
}
# Runs bash with the lock <name> held, the kernel's, so it is let go of however the holder ends.
trunk_held() {
  mkdir -p "$TRUNKS"
  l=$TRUNKS/$1; shift
  perl -MFcntl=:flock -e '$^F = 1024; open my $f, ">>", shift or die; flock $f, LOCK_EX; $ENV{WARM_LOCK_FD} = fileno($f); exec "bash", @ARGV' "$l" "$@"
}
# trunk_built under the lock every build holds, so one build stands at a time; let go of while another runner has the commit,
# since what that one puts may be put from here.
trunk_locked() { while trunk_held .build.lock "$SELF" trunk_built "$1"; [ $? = 75 ]; do sleep "$CLAIM_ASKED_S"; done; }
# trunk-make under the lock that decides who takes a missing commit: the state is read again inside it, the sources
# land whole on a name of their own before they are moved into place, and one build is begun.
# Given `met` for the sources, none are read: it is begun where another builds it or it is in the pool, and stays missing else.
trunk_claimed() { # <commit> [<octets> | met [base]]
  case $(trunk_head "$1") in Missing) ;; *) eval "exec ${WARM_LOCK_FD:-3}>&-"; [ "$2" = met ] || cat > /dev/null; trunk_state "$1"; exit 0 ;; esac
  [ "$2" != met ] || { pool_there && { [ -n "$(claim_told "$1")" ] || pool_has "$1"; }; } || { trunk_state "$1"; exit 0; }
  noted_as "$1" "${3:-}"
  t=$TRUNKS/$1; x=$(mktemp "$t.tgz.XXXXXX") || exit 1
  if [ "$2" = met ]; then mv "$x" "$t.tgz"; put_marked "$1"
  else
    cat > "$x.text"; [ -z "$2" ] || [ "$(wc -c < "$x.text")" -eq "$2" ] && base64 -d < "$x.text" > "$x" && mv "$x" "$t.tgz" || { find "$x" "$x.text" -delete 2>/dev/null; exit 1; }
    find "$x.text" -delete
  fi
  ( eval "exec ${WARM_LOCK_FD:-3}>&-"; exec nohup bash "$SELF" trunk_locked "$1" ) > /dev/null 2>&1 < /dev/null &
  trunk_state "$1"
}
# THE POOL: what one runner made and every other lays instead of making it, on a release of its own, encrypted under the
# pack's key since anyone reads that release: the trunk's compiler of a commit, and the store root that compiler opens. The
# runner's secrets stand in its boot process alone: read there, handed to the one command that needs them, never put on
# the disk. `WARM_POOL` names a directory that stands for the release.
POOL_RELEASE=warm-trunk
# How large one part is, which a release takes under 2 GB, and how many go up or come down at once; how many commits the pool keeps; the
# most MB of a root it takes; how long a claim to one stands, and how often it is asked after, in seconds; what ends an ask that stands still.
POOL_PART=${WARM_POOL_PART:-128m}; POOL_AT_ONCE=8; POOL_KEPT=3; POOL_AHEAD=6; POOL_MOST=${WARM_POOL_MOST:-9500}; CLAIMED_S=${WARM_CLAIMED_S:-2400}; CLAIM_ASKED_S=${WARM_CLAIM_ASKED_S:-20}; MOVES="--speed-limit 1000 --speed-time ${WARM_STILL_S:-30}"
# How many seconds a put waits for the writers of a store to end.
export SETTLED_S=${WARM_SETTLED_S:-60} TOLD_S=${WARM_TOLD_S:-10} STALLED_S=${WARM_STALLED_S:-300}
# How many seconds a job of a store is given to end, and a compiler to build itself from the root about to be put, which holds all it needs or is refused.
HELD_S=${WARM_HELD_S:-300}; ASKED_S=${WARM_ASKED_S:-$HELD_S}
secret() {
  [ -z "${!1}" ] || { echo "${!1}"; return 0; }
  local p; p=$(pgrep -o -u "$(id -u)" -f "$W/boot.sh") || return 1
  tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null | sed -n "s/^$1=//p"
}
pool_there() { [ -n "$WARM_POOL" ] || [ -n "$(secret GH_TOKEN)" ]; }
# The pack's key; a directory that stands for the release hides nothing, so its key is no secret.
pool_key() { if [ -n "$WARM_POOL" ]; then echo bench; else secret WARM_PACK_KEY; fi; }
penc() { WARM_PACK_KEY=$(pool_key) openssl enc "$@" -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY; }
papi() { curl -fsS --retry 3 $MOVES -H @<(echo "Authorization: Bearer $(secret GH_TOKEN)") -H "Accept: application/vnd.github+json" "$@"; }
pool_url() { echo "https://$1.github.com/repos/$(secret REPO)/releases"; }
# The release's id; made where none stands, by one of those that ask at once.
pool_id() {
  local id; id=$(papi "$(pool_url api)/tags/$POOL_RELEASE" 2>/dev/null | jq -r '.id // empty')
  [ -n "$id" ] || id=$(papi "$(pool_url api)" -d "{\"tag_name\":\"$POOL_RELEASE\",\"target_commitish\":\"warm-runner\",\"prerelease\":true,\"name\":\"$POOL_RELEASE\",\"body\":\"What one runner built and every other lays: encrypted, of no use elsewhere.\"}" 2>/dev/null | jq -r '.id // empty')
  [ -n "$id" ] || id=$(papi "$(pool_url api)/tags/$POOL_RELEASE" 2>/dev/null | jq -r '.id // empty')
  echo "$id"
}
# What the pool holds, the newest first: lines `<id> <name> <octets>`. A list one page of which did not come is none: it says nothing, and fails.
pool_names() {
  if [ -n "$WARM_POOL" ]; then ls -t "$WARM_POOL" | while read -r n; do echo "$n $n $(stat -c %s "$WARM_POOL/$n" 2>/dev/null)"; done; return; fi
  local n id page p=1 all=; id=$(pool_id); [ -n "$id" ] || { echo "the pool's list did not come: its release does not answer" >&2; return 1; }
  while :; do
    page=$(set -o pipefail; papi "$(pool_url api)/$id/assets?per_page=100&page=$p" | jq -r '.[] | "\(.created_at) \(.id) \(.name) \(.size)"') || { echo "the pool's list did not come: its page $p failed" >&2; return 1; }
    [ -z "$page" ] || all+=$page$'\n'
    [ "$(grep -c . <<< "$page")" = 100 ] || break; p=$((p + 1))
  done
  printf %s "$all" | sort -r | cut -d' ' -f2-
}
# The names the pool holds as <file>, each with its octets where `sized` is asked, the newest first, for whoever lets go by them: read
# twice and alike, since what another runner lets go of between two pages takes a name out of the second. It fails where they did not
# come so.
UNTOLD="the pool's list did not come whole, so nothing in it was let go of"
pool_told() { # <file> [sized]
  local n s=1; for n in 1 2 3; do
    pool_names > "$1.one" && pool_names > "$1.two" || break
    ! cmp -s "$1.one" "$1.two" || { cut -d' ' -f2${2:+-} "$1.one" > "$1"; s=0; break; }
  done; find "$1.one" "$1.two" -delete 2>/dev/null; return $s
}
# <name> said whole, or left as <file>, which one begun again begins anew; it fails where the pool has none. Asked under the second it is asked in: GitHub answers a name it had
# not a moment ago as if it still had none.
pool_down() {
  if [ -n "$WARM_POOL" ]; then ( [ -z "${2:-}" ] || exec > "$2"; cat "$WARM_POOL/$1" ) 2>/dev/null; return; fi
  curl -fsSL --retry 3 $MOVES -o "${2:--}" "https://github.com/$(secret REPO)/releases/download/$POOL_RELEASE/$1?t=$(date +%s)" 2>/dev/null
}
# <file> put as <name>; it fails where the pool has one of that name, so of those that put one at once a single one did.
pool_up() {
  if [ -n "$WARM_POOL" ]; then (set -o noclobber; cat "$1" > "$WARM_POOL/$2") 2>/dev/null; return; fi
  local id; id=$(pool_id); [ -n "$id" ] || return 1
  curl -fsS --retry 3 --max-time 900 $MOVES -H @<(echo "Authorization: Bearer $(secret GH_TOKEN)") -H "Content-Type: application/octet-stream" --data-binary "@$1" "$(pool_url uploads)/$id/assets?name=$2" > /dev/null 2>&1
}
# Each asset of the pool named <name...> gone.
pool_off() {
  pool_there || return 0
  local n i
  if [ -n "$WARM_POOL" ]; then for n in "$@"; do find "$WARM_POOL/$n" -delete 2>/dev/null; done; return 0; fi
  [ $# = 0 ] || pool_names | awk 'NR == FNR { goes[$1]; next } $2 in goes { print $1 }' <(printf '%s\n' "$@") - | while read -r i; do papi -X DELETE "$(pool_url api)/assets/$i" > /dev/null; done
}
# Whether the pool holds <commit>'s compiler.
pool_has() { pool_there && [ -n "$(pool_down "trunk-$1")" ]; }
# What the claim to <commit>'s compiler says: when it was made, and `put` where a landing proved that compiler and puts it, else
# a runner builds it. Nothing where none stands: one past CLAIMED_S is none, whoever made it.
claim_told() {
  local at how; read -r at how <<< "$(pool_down "trunk-$1.claim")"
  [ -n "$at" ] && [ $(($(date +%s) - at)) -lt "$CLAIMED_S" ] && echo "$at $how"
}
# Whether this runner is the one that builds <commit>'s compiler: the first to claim it, or any where no pool takes a claim.
trunk_mine() {
  pool_there || return 0
  [ -z "$(claim_told "$1")" ] || return 1
  [ -z "$(pool_down "trunk-$1.claim")" ] || pool_off "trunk-$1.claim"
  pool_up <(date +%s) "trunk-$1.claim" || [ -z "$(claim_told "$1")" ]
}
# <commit> claimed for the compiler <avra3>, which a landing proved and puts once the trunk stands there: until that is done, or
# the claim is past its time, every runner goes on with the compiler it has and none builds this one.
trunk_soon() { # <commit> <avra3>
  [ -x "$2" ] || { echo "trunk-soon $1: what was proven of it does not stand here" >&2; return 1; }
  pool_there || { echo "trunk-soon $1: this runner's boot holds no pool" >&2; return 1; }
  pool_off "trunk-$1.claim"; pool_up <(echo "$(date +%s) put") "trunk-$1.claim" || { echo "trunk-soon $1: its claim did not go up" >&2; return 1; }
}
# The name of the store root <compiler> opens, asked of itself over a machine store of nothing.
root_of() {
  local d; d=$(mktemp -d); AVRA_MACHINE_STORE_DIR=$d "$1" --collect --owed > /dev/null 2>&1
  ls "$d/engine3" 2>/dev/null | head -n 1; find "$d" -delete
}
# The own store <dir> given links to what the shared one holds under the root the compiler a line is given opens, once a root,
# which its `beside` says; what is left out, or a root that could not be linked, is worked out again there, and told in <dir>/said.
begun_beside() { # <dir> <lane>
  local r; r=$(root_of "$(given "$2")")
  [ -z "$r" ] || [ ! -d "$STORE/engine3/$r" ] || [ -e "$1/store/engine3/$r/beside" ] || with_lock "$1/said" "$SELF" linked_beside "$1" "$r"
}
linked_beside() { # <dir> <root>
  [ ! -e "$1/store/engine3/$2/beside" ] || return 0
  local w=$1/links.$$; mkdir -p "$w"
  SETTLED_S=0 settled "$2" "$w" 2>> "$1/said" && STORE=$1/store root_met "$w" "$2" shared 2>> "$1/said" && : > "$1/store/engine3/$2/beside"
  emptied "$w"
}
# The newest list of what a trunk's root <root> was laid here as; nothing where none was laid.
names_of() { ls -t "$TRUNKS"/*/pooled.names 2>/dev/null | while read -r n; do [ "$(head -n 1 "$n" | cut -d' ' -f2)" != "$1" ] || { echo "$n"; break; }; done; }
# What a run holds as long as it lasts, over a store that is let go of whole: the machine's own, or <dir>'s, a landing's line's. It is
# the store's own job, so none of its builds sweeps the disk.
unswept() { # <store> <dir>
  local of; case $1 in
    shared) [ ! -s "$STORE/laid" ] || { read -r _ of < "$STORE/laid"; echo "exec 9>> \"$STORE/engine3/$of/job\"; flock -ns 9 || :"; }; return 0 ;;
    own:line-*) ;;
    *) return 0 ;;
  esac
  if [ -s "$2/root" ]; then read -r of < "$2/root"; elif [ -s "$2/over" ]; then read -r _ of _ < "$2/over"; fi
  [ -z "${of:-}" ] || echo "exec 9>> \"$2/store/engine3/$of/job\"; flock -ns 9 || :"
}
# All of the shared root <root> that the list <names> of a trunk says linked into the store of <dir>, whose `over` says each trunk so
# linked by its stamp, its root and its commit, and `names` what the first one is made of; a segment `root_met` gave another name is taken by that. It fails where one of them is gone.
linked_line() { # <dir> <root> <names>
  local w=$1/links.$$ over s; over="$(head -n 1 "$3") $(basename "$(dirname "$3")")"; mkdir -p "$w/engine3/$2/segments" "$w/engine3/$2/blobs"
  tail -n +2 "$3" | perl -e 'my ($from, $to, $stamp) = @ARGV; while (<STDIN>) { chomp; my $met = s/\.seg$/-$stamp.seg/r; $met = $_ if !-e "$from/$met"; link "$from/$met", "$to/$_" or die "$from/$_: $!\n" }' \
    "$STORE/engine3/$2" "$w/engine3/$2" "${over%% *}" 2>> "$1/said" && STORE=$1/store root_met "$w" "$2" line 2>> "$1/said"; s=$?
  emptied "$w"; [ "$s" -eq 0 ] || return "$s"
  [ -s "$1/over" ] || cp "$3" "$1/names"; grep -qxF "$over" "$1/over" 2>/dev/null || echo "$over" >> "$1/over"
}
# The store <dir> let go of everything in <root> but what the programs of the tree at $TREE were last built from: the
# compiler's own compaction, over links, so no store a lane stands on loses a file. Its words, last the MB that stay.
leaned() { # <compiler> <root> <dir>
  alone "$3" env AVRA_MACHINE_STORE_DIR="$3" "$1" --collect --force --less
  du -scm "$3/engine3/$2/blobs" "$3/engine3/$2/segments" | tail -n 1 | cut -f1
}
# The commits the pool's list <file>, newest first, holds a root of that was the trunk's head, by when each root was put: a mark
# is made whenever a client first asks, so an older commit's may be the younger.
pool_landed() { awk '{ all[++n] = $0; has[$0] } END { for (i = 1; i <= n; i++) if (all[i] ~ /^trunk-[^.]*$/ && (all[i] ".landed") in has) print substr(all[i], 7) }' "$1"; }
# Those of <file> that stay as <commit> is put: it, the newest POOL_KEPT compilers that were the trunk's head, each by the newest
# commit that has it and the oldest of those it stands through in a row, where the next table begins, and the newest POOL_AHEAD commits that were not, so one put before it landed takes the place of no landed one, and
# landings that leave the compiler as it is take the place of no other. <file>.sums says `<commit> <sha256>` of each; a commit it says nothing of has a compiler of its own.
pool_stays() { # <file> <commit>
  local landed; landed=$(pool_landed "$1")
  { echo "$2"; [ -z "$landed" ] || echo "$landed" | awk -v sums="$1.sums" -v most="$POOL_KEPT" 'BEGIN { while ((getline l < sums) > 0) if (split(l, a, " ") == 2) of[a[1]] = a[2] }
      { k = $1 in of ? of[$1] : $1; if (k == was) { if (on) old = $1; next } }
      { if (old != "") print old; old = ""; was = k; on = !seen[k]++ && ++n <= most; if (on) print }
      END { if (old != "") print old }'; grep -x 'trunk-[^.]*' "$1" | cut -d- -f2 | grep -vxF "${landed:- }" | head -n "$POOL_AHEAD"; } | tr '\n' ' '
}
# Waits until nothing runs that was started with <NAME=value>. A build starts its store's jobs beside itself and ends before them,
# some under no lock of the store's; each has the build's environment, by which it is known from its first moment on. It fails,
# naming them, where one goes on past HELD_S.
left_alone() { # <NAME=value>
  local on until=$(($(date +%s) + HELD_S))
  while on=$(grep -lszxF "$1" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3); [ -n "$on" ]; do
    [ "$(date +%s)" -lt "$until" ] || { echo "still written by:" >&2; ps -o pid=,args= -p "$(echo $on | tr ' ' ',')" >&2; return 1; }
    sleep 0.2
  done
}
# <commit>'s compiler, and of the store root it opens what the tree at $TREE was built from, put on the pool: the parts, then
# the one name that tells of them, then what stood there before let go, and the claim to it. <avra3> is that compiler where a
# landing proved one: that very one is put, and no lane here is given it. The root is the one in the store of the run that asks, which a
# lane that lays its store out anew has of its own. It is refused where that compiler must work anything
# of itself out again from it, and over POOL_MOST: a runner's disk holds one of these beside its lanes.
# The seconds since the step before, kept in `steps` as what `$1` took.
stepped() { local at; at=$(date +%s); steps="${steps:+$steps, }$1 $((at - ${step_at:-at})) s"; step_at=$at; }
# Whether what is built here may be written over the tree: a run's own is not written over, but a copy of it.
over_copy() { ! lays_tree || [ ! -d "$TREE/packages" ] || [ -n "${PUT_OVER:-}" ]; }
# <verb> <word...> of this script asked over a copy of the tree, which goes with it.
over_run() {
  local over s; mkdir -p "$TEMP"; over=$(mktemp -d "$TEMP/over.XXXXXX")
  over_tree "$over" env PUT_OVER=1 PATH="$PATH" AVRA_MACHINE_STORE_DIR="${AVRA_MACHINE_STORE_DIR:-$STORE}" bash "$SELF" "$@"; s=$?
  sudo -n find "$over" -delete; return $s
}
# What the proof kept in <kept> came to, laid beside it for a table: nothing of <kept> is written, so a put still finds it as it was left.
trunk_left() { # <kept>
  if ! over_copy; then over_run trunk_left "$@"; return; fi
  local k=$1 d=$1/table root
  [ -x "$k/avra3" ] && [ -d "$k/store/engine3" ] || { echo "trunk-left: no proof stands at $k" >&2; return 1; }
  root=$(root_of "$k/avra3"); [ -n "$root" ] || { echo "trunk-left: the compiler at $k names no store root" >&2; return 1; }
  emptied "$d"; mkdir -p "$d/store"; cp -p "$k/avra3" "$d/avra3"; step_at=$(date +%s); steps=
  STORE=$k/store SETTLED_S=ended settled "$root" "$d/store" || { echo "trunk-left: what the proof answered could not be linked" >&2; return 1; }
  stepped linked
  store_filled trunk-left "$d/avra3" "$d/store" "$d" || return 1
  stepped "what a put holds built"; echo "$steps"
}
headed() { pool_names | cut -d' ' -f2 | grep -qx "trunk-$1.landed" || pool_up <(echo "$1") "trunk-$1.landed"; } # <commit>
# A TREE'S OWN COMPILER, put by the runner that has it and laid by every other. It goes up under a name of its own, and only once
# it stands there whole is it named: `own-<key>.whole`, by the key of what it is built from and how, says `<name> <sha256> <which>
# <by>`: the octets under that name, which compiler of the tree it is (first, second, or settled:<LLVM>:<commit>, a proof's), and the one that built it. So one
# whose put was cut short is never found. As many as OWN_KEPT stay, the newest, and an unnamed one an hour (pool_swept).
OWN_KEPT=${WARM_OWN_KEPT:-60}; OWN_UNNAMED_S=3600; ANSWERS_S=${WARM_ANSWERS_S:-10}
# What the pool says of <key>'s compiler; nothing where it has none.
own_told() { pool_down "own-$1.whole" | awk 'NF == 4'; }
# The compiler this runner's store keeps as <key>, or as <kept>, put as <key>'s, the <which> of its tree: its sha256 after
# `stands`, or after `other` where the pool holds another file of that key. A landing waits for it, so nothing old is looked for here.
own_up() { # <key> <which> [<kept>]
  local key=$1 which=$2 d=$STORE/wisp2-build/${3:-$1} n w sum by there
  [ -x "$d/avra3" ] || { echo "own-up $key: it does not stand here as $d" >&2; return 1; }
  pool_there || { echo "own-up $key: this runner's boot holds no pool" >&2; return 1; }
  sum=$(sha256sum "$d/avra3" | cut -d' ' -f1)
  # one that makes itself was built by its own like
  by=$(cat "$d/by" 2>/dev/null); [ "${which%%:*}" != settled ] || by=${sum:0:12}
  if [ -z "$(own_told "$key")" ]; then
    n=own-$key.$(date +%s)-$$; mkdir -p "$TEMP"; w=$(mktemp "$TEMP/own.XXXXXX")
    ( set -o pipefail; zstd -T0 -3 -q < "$d/avra3" | penc > "$w" ) && pool_up "$w" "$n" && echo "$n $sum $which ${by:-unknown}" > "$w" && { pool_up "$w" "own-$key.whole" || pool_off "$n"; }
    find "$w" -delete
  fi
  read -r _ there _ <<< "$(own_told "$key")"; [ -n "$there" ] || { echo "own-up $key: it did not go up" >&2; return 1; }
  if [ "$there" = "$sum" ]; then echo "stands $sum"; else echo "other $sum"; fi
}
# Of the pool's names in <file>, the newest first, those of a tree's own compiler that go: first what names one of more than OWN_KEPT,
# then what is named by none, once it is no put that goes on. Answers handed on are none of them (answers_let_go).
own_stale() {
  awk -v kept="$OWN_KEPT" -v old=$(($(date +%s) - OWN_UNNAMED_S)) '!/^own-/ { next } { k = $1; sub(/[.].*/, "", k); part = substr($1, length(k) + 2) }
    part ~ /-answers([.][0-9]+)?$/ { next }
    part == "whole" { if (++n <= kept) stays[k] = 1; else print $1; next } { of[$1] = k; at[$1] = part + 0 }
    END { for (p in of) if (!(of[p] in stays) && at[p] < old) print p }' "$1"
}
# That, and the compilers that go, by one list of the pool.
pool_swept() {
  local w old; pool_there || return 0; mkdir -p "$TEMP"; w=$(mktemp "$TEMP/swept.XXXXXX")
  if pool_told "$w" sized; then own_stale "$w" > "$w.own"; mapfile -t old < "$w.own"; pool_off "${old[@]}"; answers_let_go "$w"; else echo "$UNTOLD"; fi; find "$w" "$w.own" -delete 2>/dev/null
}
# What the pool holds of the compiler it calls <name>, as <file>; it fails unless its octets are <sha256>'s.
own_got() { # <name> <sha256> <file>
  ( set -o pipefail; pool_down "$1" | penc -d | zstd -dq > "$3" ) 2>/dev/null && [ "$(sha256sum "$3" | cut -d' ' -f1)" = "$2" ]
}
# What a trunk's root as the pool holds it is made of: its stamp and its root, then every file of it, by name.
pooled_names() { echo "$1 $2"; (cd "$3/engine3/$2" && find segments blobs -type f | LC_ALL=C sort); } # <stamp> <root> <dir>
# All of the root <root> that the list <names> of <commit>'s trunk says linked into the line's store <dir>: from the store that stands, or
# from another this machine still holds; where none has it whole, from what the pool holds of that trunk, unpacked for this alone. The
# machine's own store and its trunk stay as they are.
linked_from_any() { # <dir> <root> <names> <commit>
  local d t s
  for d in "$STORE" "$STORES"/*; do
    [ -d "$d/engine3/$2" ] && WARM_OVER=$d with_lock "$1/said" "$SELF" linked_line "$1" "$2" "$3" && return 0
  done
  t=$(mktemp -d "$TEMP/aside.XXXXXX"); trunk_aside "$4" "$t" && WARM_OVER=$t with_lock "$1/said" "$SELF" linked_line "$1" "$2" "$3"; s=$?
  emptied "$t"; return $s
}
# THE POOL'S PACKS: a part of there.sh in a file of its own. A tree's there.sh reads it from beside itself; the one a runner starts with holds
# it (`remote/publish.av`), so a runner is given no file more.
# Whoever reads this file alone has no there.sh to say where it stands.
SELF=${SELF:-$BASH_SOURCE}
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
  mkdir "$w/tree" "$w/out"; cp -R $(sed -n "s/^TREE='\(.*\)'\$/\1/p" $INSTALL/make.sh) "$w/tree/" || return 1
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

# Of how many packs a root is made at the most before the next put is whole, which their size mostly says first; and how long a part that nothing names is taken for one of a put under way, in seconds.
PACKS_MOST=${WARM_PACKS_MOST:-16}; PART_UNNAMED_S=3600
# What each pack laid here brought, by its name.
PACKS=${LANES%/*}/packs
# <count> times `<command...> <n>`, n from 0 on, POOL_AT_ONCE at once; it fails where one did.
at_once() { # <count> <command...>
  local n=0 s=0 count=$1 on=(); shift
  while [ $n -lt "$count" ]; do
    "$@" "$n" & on+=($!); n=$((n + 1))
    [ ${#on[@]} -lt "$POOL_AT_ONCE" ] || { wait "${on[0]}" || s=1; on=("${on[@]:1}"); }
  done
  for n in "${on[@]}"; do wait "$n" || s=1; done
  return $s
}
# The part <n> of the pack <pack> put from <dir>, or brought there; one that did not go up whole is put again, PART_TRIES times in all.
PART_TRIES=4
part_up() { local p t; p=$(printf '%s/part.%03d' "$1" "$3"); for t in $(seq $PART_TRIES); do ! pool_up "$p" "$2.$3" || return 0; pool_off "$2.$3"; done; return 1; }
part_down() { pool_down "$2.$3" "$(printf '%s/part.%03d' "$1" "$3")"; }
# A ROOT IS PUT AS PACKS: each holds the files no pack before it does, the full one first, so what a landing brought is all it sends.
# Every pack holds the compiler of its commit too. What the pool says of <commit>, as `trunk-<commit>`: `packs <root> <MB> <sha256>`,
# the compiler's, then a line a pack, `<pack> <parts> <MB>`. An older script put one pack and a line, `<stamp> <parts> <root> <MB>
# <sha256> [<commit it was put as>]`, which is said the same.
packs_told() { # <commit>
  pool_down "trunk-$1" | awk -v c="$1" 'NR == 1 && (NF == 5 || NF == 6) { print "packs", $3, $4, $5; print "trunk-" (NF == 6 ? $6 : c) "." $1, $2, $4; exit } NR == 1 && ($1 != "packs" || NF != 4) { exit } { print }'
}
# Whether this runner's store holds the pack <name> whole: the names each brought here lie under PACKS, behind a line of the pack and its
# root.
pack_stands() { [ -s "$PACKS/$1" ] && linked_whole "$PACKS/$1" "$MACHINE" 2>/dev/null; }
# How many MB of what <told> tells of do not stand here.
lacked_mb() { sed 1d <<< "$1" | while read -r p; do pack_stands "${p%% *}" || echo "$p"; done | awk '{ mb += $3 } END { print mb + 0 }'; }
# The packs on stdin laid as the root <root> of <dir>, one after another: one that stands here by links, any other brought from the
# pool. Where the last was brought its compiler is left as <dir>/avra3.
packs_laid() { # <root> <dir>
  local p; while read -r p; do
    if pack_stands "${p%% *}"; then linked_whole "$PACKS/${p%% *}" "$MACHINE" "$2" || return 1; find "$2/avra3" -delete 2>/dev/null
    else pack_brought "$p" "$1" "$2" || return 1; fi
  done; return 0
}
# The pack <line> tells of brought from the pool into <dir>: its compiler, and but for [only] its files of the root <root>, whose names are
# kept once all of them came. It writes over no file: one of a name that stands there already refuses it.
pack_brought() { # <line> <root> <dir> [only]
  local p n; read -r p n _ <<< "$1"; mkdir -p "$PACKS" "$3"; find "$3/avra3" -delete 2>/dev/null
  at_once "$n" part_down "$3" "$p" < /dev/null && ( set -o pipefail; cat "$3"/part.* | penc -d | zstd -dcq | tar xvkf - -C "$3" ${4:+avra3} > "$3/came" ) || return 1
  find "$3" -maxdepth 1 -name 'part.*' -delete
  [ -n "${4:-}" ] || { { echo "$p $2"; sed -n "s|^engine3/$2/\(.*[^/]\)$|\1|p" "$3/came" | LC_ALL=C sort; } > "$PACKS/$p.next" && mv "$PACKS/$p.next" "$PACKS/$p"; }
}
# Every name of the packs on stdin, behind a line of the last one's stamp and their root <root>.
chain_names() { # <root>
  local l; l=$(cat); echo "$(tail -n 1 <<< "$l" | cut -d' ' -f1 | sed 's/.*[.]//') $1"; while read -r p _; do tail -n +2 "$PACKS/$p"; done <<< "$l"
}
# The compiler in <dir> known here as what the one pack that <chain> tells of holds, whose files <names> says.
pack_known() { # <dir> <chain> <root> <names>
  local p; p=$(cut -d' ' -f1 "$2"); mkdir -p "$PACKS"; { echo "$p $3"; cat "$4"; } > "$PACKS/$p"
  chain_names "$3" < "$2" > "$1/pooled.names"; cp "$2" "$1/pooled"
}
# The files of the store root <root> that are whole for good linked into the store <dir>, which takes no room, no sweep
# letting one of them go meanwhile. A segment is whole once its writer ended, waited for up to SETTLED_S, or as long as it works where that is
# `ended`: one is left out whose writer is gone while what that began keeps the lock, or has stood still for STALLED_S, the segment no longer
# and no processor time used by it or by what it began. One begun since the segments were looked at is left out too, for it goes on being
# written and would name blobs laid after those linked. Who is waited for past TOLD_S is told on stderr, and what is left out and why.
# A file two stores hold is written by neither again, so it may be written by none.
# The index's tiers are left out: a store reads the segments no tier covers as it opens, and writes a tier of its own.
settled() { # <root> <dir>
  perl -MFcntl=:flock -e '
    my ($store, $root, $out) = @ARGV; my $d = "$store/engine3/$root"; my $to = "$out/engine3/$root"; my @held;
    my $ended = $ENV{SETTLED_S} eq "ended"; my $began = time; my $tells = $began + $ENV{TOLD_S}; my ($looked, %seen, %gone, %left) = (0);
    # who locks each of the files and lives: the file, the process and its command
    sub lockers {
      my %at = map { (stat $_)[1] => $_ } @_; open my $l, "<", "/proc/locks" or return;
      map { my ($p, $i) = (split)[4, 5]; my $f = /WRITE/ && $at{(split /:/, $i)[2]}; my $c = ""; if ($f && open my $h, "<", "/proc/$p/cmdline") { local $/; ($c = <$h> // "") =~ tr/\0/ / } $c ? [$f, $p, $c] : () } <$l>;
    }
    sub writers { join "; ", map { "$$_[1] $$_[2]" } lockers(@_) }
    # the processor time of each process, and which one began it
    sub worked {
      my (%by, %used);
      for (glob "/proc/[0-9]*/stat") { open my $h, "<", $_ or next; (<$h> // "") =~ /^(\d+) .*\) \S (\d+) (?:\S+ ){9}(\d+) (\d+) (\d+) (\d+) / or next; $by{$1} = $2; $used{$1} = $3 + $4 + $5 + $6 }
      delete $used{$$}; return (\%by, \%used);
    }
    # what <pid> and all it began have used
    sub used_by { my ($p, $by, $used) = @_; join " ", map { my $q = $_; $q = $$by{$q} while $q && $q != $p; $q ? "$_:$$used{$_}" : () } sort keys %$used }
    # one turn of the wait for who locks the files; whether any is worth another
    sub waits_for {
      select undef, undef, undef, 0.2; my $now = time;
      if ($now != $looked) {
        $looked = $now; my @who = lockers(@_); my @worked = worked(); my %lives = map { $$_[0] => 1 } @who;
        for my $f (@_) { if ($lives{$f}) { delete $gone{$f} } elsif ($now - ($gone{$f} //= $now) > 1) { $left{$f} = "who locked it is gone" } }
        for (@who) {
          my ($f, $p, $c) = @$_; my $as = (-s $f // 0) . " " . used_by($p, @worked); my $was = $seen{"$p $f"};
          if (!$was || $$was[0] ne $as) { $seen{"$p $f"} = [$as, $now] } elsif ($now - $$was[1] >= $ENV{STALLED_S}) { $left{$f} = "who writes it stood still for $ENV{STALLED_S} s: $p $c" }
        }
        if (@who && $now >= $tells) { $tells = $now + 60; print STDERR "waited ", $now - $began, " s so far for who writes the store: ", join("; ", map { "$$_[1] $$_[2]" } @who), "\n" }
      }
      return grep { !$left{$_} } @_;
    }
    my ($newest) = sort { $b <=> $a } grep { /^\d+$/ } map { s{.*/}{}r } glob "$d/leaving/*";
    for my $f ("$d/standing", defined $newest ? "$d/leaving/$newest" : ()) {
      open my $h, "<", $f or next; push @held, $h;
      until (flock $h, LOCK_SH | LOCK_NB) { waits_for($f) or print(STDERR "goes on without the lock of $f: $left{$f}\n"), last }
    }
    sub linked { my ($f, $as) = @_; chmod((stat $f)[2] & 07555, $f) or die "$f: $!\n"; link $f, "$to/$as" or die "$f: $!\n" }
    mkdir $_ for $out, "$out/engine3", $to, "$to/segments", "$to/blobs";
    my $until = $ended || time + $ENV{SETTLED_S}; my (@stood, %written);
    sub held_by_writer { my $f = shift; open my $h, "<", $f or return 0; return !flock $h, LOCK_SH | LOCK_NB }
    while (1) { @stood = glob "$d/segments/*.seg"; %written = map { $_ => 1 } grep { held_by_writer($_) } @stood; last if !%written || !$ended && time >= $until || !waits_for(keys %written) && $ended }
    print STDERR scalar(keys %written), " segment(s) still written left out", $ended ? ": " . join("; ", map { $left{$_} // () } sort keys %written) : " after $ENV{SETTLED_S} s: " . writers(keys %written), "\n" if %written;
    for (@stood) { linked($_, "segments/" . s{.*/}{}r) if !$written{$_} && -s $_ }
    opendir my $in, "$d/blobs" or exit; for (sort readdir $in) { linked("$d/blobs/$_", "blobs/$_") if !/^\./ && !/\.staged$/ && -s "$d/blobs/$_" }' "$STORE" "$@"
}
# The store <dir> begun as links to the packs of the compiler a line is given, and to nothing else that stands here, so that all a run
# adds is what a put over it sends: `based` says which they are, and `based.names` what they hold. Where they do not stand here it
# begins as the whole root, and what is put of it is whole.
store_based() { # <dir>
  local g root; g=$(given); root=$(root_of "$g"); g=${g%/avra3}; mkdir -p "$1"; [ -n "$root" ] || return 0
  if awk 'NF != 3 { bad = 1 } END { exit bad || !NR }' "$g/pooled" 2>/dev/null && linked_whole "$g/pooled.names" "$STORE" "$1"; then
    tail -n +2 "$g/pooled.names" > "$1/based.names"; { echo "$root"; cat "$g/pooled"; } > "$1/based"
    echo "a store begun with $(wc -l < "$g/pooled") pack(s) of $root"
  else
    echo "a store begun with all of $root that stands here: its packs do not" >&2; emptied "$1/engine3"; SETTLED_S=0 settled "$root" "$1"
  fi
}
# The store <dir> begun as links to all the store <store> answered: what is asked over it adds nothing to that one. What is still being
# written is waited for <secs>, and as long as its writer lives where none are said.
store_beside() { # <store> <dir> [<secs>]
  local r; mkdir -p "$2"; for r in "$1"/engine3/*/; do r=${r%/}; STORE=$1 SETTLED_S=${3:-ended} settled "${r##*/}" "$2" || return 1; done
}
# Whether the pool holds every part of the packs on stdin.
packs_stand() { local l; l=$(pool_names | cut -d' ' -f2); awk 'NR == FNR { has[$1]; next } { for (i = 0; i < $2; i++) if (!(($1 "." i) in has)) exit 1 }' <(echo "$l") -; }
# Whether <mb> more beside the packs on stdin come to over half the full one, or to more than the <most> MB a runner lays: one full pack
# then sends less than the small ones and the full one after them.
packs_due() { awk -v more="$1" -v most="${2:-$POOL_MOST}" '{ mb += $3 } NR == 1 { full = $3 } END { exit !(mb - full + more > full / 2 || mb + more > most) }'; }
# The files stdin names of the root <root> in <dir>, and its `avra3`, packed, encrypted and cut into parts there.
packed() { # <dir> <root>
  ( set -o pipefail; cd "$1" && { sed "s|^|engine3/$2/|"; echo avra3; } | tar cf - -T - | zstd -T0 -3 -q | penc | split -d -a 3 -b "$POOL_PART" - part. )
}
# A record a package's kept build reaches and the root in <dir> has not is a fault of what wrote it or of what compacted it, and the
# first runner to compact would let that build go; what a tool of one lacks is told, and refuses nothing.
verified() { # <compiler> <dir>
  local s; alone "$2" env AVRA_MACHINE_STORE_DIR="$2" "$1" --verify > "$2/verified" 2>&1; s=$?; [ $s = 0 ] || cat "$2/verified" >&2
  [ $s -le 1 ] && ! grep -q "^build $TREE/packages/[^/]*, laid as " "$2/verified"
}
# The parts in <dir> sent as the last of <commit>'s packs, <chain> before it, and named by nobody: `$w/told` is what will tell of them and
# `$pack` the pack, called by <word> where one is given. <check> is a process that must end well too: where it does not, or a part did not go up, they go again.
pack_sent() { # <commit> <dir> <root> <mb> <chain> <check> [<word>]
  local c=$1 n why=; pack=trunk-$c.${7:-$(date +%s)-$$}; n=$(ls "$2" | grep -c '^part\.')
  at_once "$n" part_up "$2" "$pack" || why="its parts did not go up"
  wait "$6" || why=${why:-"what was sent of it does not hold"}
  [ -n "$why" ] || [ -z "$5" ] || packs_stand <<< "$5" || why="a pack it stands on is gone from the pool"
  [ -z "$why" ] || { pool_off $(seq -f "$pack.%g" 0 $((n - 1))); echo "a pack of $c: $why" >&2; return 1; }
  { [ -z "$5" ] || echo "$5"; echo "$pack $n $4"; } > "$2/chain"
  { echo "packs $3 $(awk '{ mb += $3 } END { print mb }' "$2/chain") $(sha256sum "$2/avra3" | cut -d' ' -f1)"; cat "$2/chain"; } > "$2/told"
}
# What the file <told> tells of given the name <commit>, whose claim goes, and so does what no kept commit is made of then.
pack_named() { # <commit> <told>
  sed 1d "$2" > "$2.chain"
  pool_off "trunk-$1"; pool_up "$2" "trunk-$1" || { echo "what tells of $1 did not go up" >&2; return 1; }
  pool_off "trunk-$1.claim"; packs_swept "$1" "$2.chain"
}
# What the pool holds of the trunk's gone, but the commits that stay as <commit> is put, the packs they are made of, <chain> its own,
# and a part no name tells of yet while it is young. Nothing goes where what one of them is made of could not be read.
packs_swept() { # <commit> <chain>
  local l=$2.pool k n; pool_told "$l" || { echo "$UNTOLD"; return 0; }
  : > "$l.sums"; cut -d' ' -f1 "$2" > "$l.packs"
  for n in $(grep -x 'trunk-[^.]*' "$l" | cut -d- -f2); do
    packs_told "$n" > "$l.$n"; [ -s "$l.$n" ] || { echo "what the pool tells of $n did not come, so nothing in it was let go of"; return 0; }
    echo "$n $(head -n 1 "$l.$n" | cut -d' ' -f4)" >> "$l.sums"
  done
  k=$(pool_stays "$l" "$1")
  for n in $k; do [ "$n" = "$1" ] || [ ! -s "$l.$n" ] || sed 1d "$l.$n" | cut -d' ' -f1 >> "$l.packs"; done
  # the names first, so none tells of a part that is gone
  pool_off $(awk -v k=" $k" -v c="$1" -v old=$(($(date +%s) - PART_UNNAMED_S)) 'FILENAME == ARGV[1] { pack[$1]; next } !/^trunk-/ || /[.]claim$/ { next }
    { split(substr($0, 7), w, "."); of = w[1]; stays = index(k, " " of " ") }
    w[2] == "" || w[2] == "landed" { if (w[2] == "") told[of]; if (!stays && of != c) print; next }
    { p = $0; sub(/[.]([0-9]+|told)$/, "", p); if (!(p in pack)) { part[$0] = of; at[$0] = w[2] + 0 } }
    END { for (p in part) if (part[p] == c || part[p] in told || at[p] < old) print p }' "$l.packs" "$l")
}
# The files of the root at <dir> that no pack holds which the asking run's store was begun with, and their MB.
added_names() { ( cd "$1" && find blobs segments -type f | LC_ALL=C sort ) | awk 'NR == FNR { has[$1]; next } !($1 in has)' "$STORE/based.names" -; }
added_mb() { echo $(( ($(added_names "$1" | (cd "$1" && tr '\n' '\0' | du -cb --files0-from=- 2>/dev/null) | tail -n 1 | cut -f1) + 1048575) / 1048576 )); }
# As what <mb> more beside the packs the asking run's store was begun with are sent for <commit>: nothing is said where the trunk may be given
# them. Where it may only be given a whole pack, since a runner lays no more, they go <apart> if the asker takes that: for a table alone, which
# lays them once, and no name is ever given them. It fails where that is not taken, and where they come to over half a whole one.
sent_as() { # <commit> <mb> [<apart>]
  local chain; chain=$(sed 1d "$STORE/based")
  packs_due "$2" <<< "$chain" || return 0
  [ -z "${3:-}" ] || packs_due "$2" 1e9 <<< "$chain" || { echo ".$3"; return 0; }
  echo "trunk-ready $1: $2 MB are new, too much for a pack beside the others: a whole one is to be put" >&2; return 1
}
# What tells of the packs sent last for <commit> that nobody has named, apart or not.
packs_sent() { # <commit>
  local n; n=$(pool_names | cut -d' ' -f2 | grep -E "^trunk-$1[.][0-9]+-[0-9]+([.]apart)?[.]told\$" | sort -t. -k2,2n | tail -n 1)
  [ -z "$n" ] || packs_told "${n#trunk-}"
}
# <commit>'s compiler <dir>/avra3 and what its proof answered over the packs its store was begun with, sent as one pack more: what else a
# root is to hold is built over it first, and nothing is compacted. It is looked at while it is sent.
trunk_grown() { # <commit> <dir> <root> [<apart>]
  local c=$1 w=$2 root=$3 mb check pack as
  sent_as "$c" "$(added_mb "$STORE/engine3/$root")" "${4:-}" > /dev/null || return 1
  put_built "trunk-ready $c" "$w/avra3" "$STORE" "$root" "$w" || return 1
  stepped "what it is to hold built"
  SETTLED_S=ended settled "$root" "$w" || { echo "trunk-ready $c: its root could not be linked" >&2; return 1; }
  added_names "$w/engine3/$root" > "$w/new"
  mb=$(added_mb "$w/engine3/$root"); as=$(sent_as "$c" "$mb" "${4:-}") || return 1
  # before anything is asked of it, since an answer may have it let go of a file
  packed "$w" "$root" < "$w/new" || { echo "trunk-ready $c: not packed" >&2; return 1; }; stepped "linked and packed"
  ( held_whole "$w/avra3" "$root" "$w" > "$w/held" || { cat "$w/held" >&2; echo "trunk-ready $c: what is packed of $STORE/engine3/$root does not hold what it is to" >&2; exit 1; }
    left_alone "AVRA_MACHINE_STORE_DIR=$w" && verified "$w/avra3" "$w" || { echo "trunk-ready $c: a kept build of its root reaches what lies nowhere in it" >&2; exit 1; } ) & check=$!
  pack_sent "$c" "$w" "$root" "$mb" "$(sed 1d "$STORE/based")" "$check" || return 1
  pool_up "$w/told" "$pack$as.told" || { echo "trunk-ready $c: what tells of its pack did not go up" >&2; return 1; }
  stepped "sent, asked again and verified"; cat "$w/held"; echo "$steps"
  [ -z "$as" ] || echo "sent for a table alone: with it a runner would lay more than $POOL_MOST MB, so the trunk is to be given a whole one"
  echo "ready $mb MB as $(( $(cat "$w"/part.* | wc -c) >> 20 )) MB in $(($(date +%s) - t0)) s, the last of $(wc -l < "$w/chain") packs: $root"
}
# What a pooled root holds of the tree at $TREE, built over the store <dir>: the compiler and std-avra, each checked, and the compiler linked whole and as a development
# build, whose objects an edit's build links; and of each package the lanes ask most of one spec, the one of the whole package
# where it has it, else the first; and each tool that runs a generator for the compiler's build. A tool's build is kept by where
# the tool stands, and a build with nothing edited asks for none; a compiler of other bytes asks each tool its codes again, so
# one build by a copy that ends in <word> asks for all of them. A FN ADDED AND CALLED asks what no build of the tree as it stands does, some
# 5,000 questions, so one is put at the end of FN_IN, under a name of <word>'s, and taken back: whoever adds the first finds them, and a build that asks
# after what is packed adds another, which would work them all again were they let go of. Each image leaves its library in the store, for a tree
# that has none of its own; one that looks whether a root holds all (`held`) asks as a lane does. It fails at the first that does not build.
FN_IN=packages/avra3/objects.av
pooled_built() { # <compiler> <dir> <scratch> <word>
  mkdir -p "$3"; env HELD_BY="$1" HELD_IN="$2" HELD_AT="$3" HELD_WORD="$4" FN_IN="$FN_IN" HELD_BY_ALL="$SETTINGS" bash -c '
    eval "$HELD_BY_ALL"
    [ ! -d /w/lld ] || export LLD_PREFIX=/w/lld
    cd "$1" || exit 1; [ ! -f tools/toolchain.env ] || . tools/toolchain.env
    export AVRA_STD="$1/packages" AVRA_MACHINE_STORE_DIR="$HELD_IN" AVRA_CACHE_DIR="$HELD_AT/cache" TMPDIR="$HELD_AT"
    [ "$HELD_WORD" = held ] || export AVRA_LIBRARIES_KEPT=1
    built() { echo "== $1"; shift; "$HELD_BY" "$@" --time || exit 1; }
    # a table has the compiler before a change check the tree after it: what it refuses there is for the table to judge, and one that came to
    # its count has filled the store
    judged() {
      [ -n "${WARM_PUT_LETS:-}" ] || { built "$@"; return; }
      echo "== $1"; shift; local s=0; "$HELD_BY" "$@" --time > "$HELD_AT/judged-${2##*/}" 2>&1 || s=$?; cat "$HELD_AT/judged-${2##*/}"
      [ $s = 0 ] || { [ $s = 1 ] && grep -q "^[0-9]* packages, .* refused" "$HELD_AT/judged-${2##*/}"; } || exit 1
    }
    # where the sources of a package stand: its src where it has one, else the package
    sources() { if [ -d "packages/$1/src" ]; then echo "packages/$1/src"; else echo "packages/$1"; fi; }
    specs() { find "$(sources "$1")" \( -name build -o -name vendor -o -name "[._]*" \) -prune -o -name "$2" -print | LC_ALL=C sort; }
    built packages/avra3 packages/avra3 link=whole
    # the longest of them goes on beside the rest: it reads nothing of packages/avra3, where a fn is added, and the two hold 4 GB. Whatever
    # fails, it is waited for: it writes the store its caller empties
    trap wait EXIT; [ ! -d packages/std-avra ] || { ( judged check-of-packages/std-avra check packages/std-avra ) > "$HELD_AT/checked" 2>&1 & checks=$!; }
    if [ -f "$FN_IN" ]; then
      cp -p "$FN_IN" "$HELD_AT/stood"; trap "cp -p \"\$HELD_AT/stood\" \"\$FN_IN\"; wait" EXIT
      printf "\nfn added_%s() -> int { called_%s() }\n\nfn called_%s() -> int { 0 }\n" "$HELD_WORD" "$HELD_WORD" "$HELD_WORD" >> "$FN_IN"
      built a-fn-added-to-packages/avra3 packages/avra3 link=whole
      cp -p "$HELD_AT/stood" "$FN_IN"; trap wait EXIT; built packages/avra3 packages/avra3 link=whole
    fi
    built packages/avra3 packages/avra3
    cp "$HELD_BY" "$HELD_AT/other"; printf "\n# %s\n" "$HELD_WORD" >> "$HELD_AT/other"
    HELD_BY=$HELD_AT/other built tools-of-packages/avra3 packages/avra3
    built packages/avra3 packages/avra3
    judged check-of-packages/avra3 check packages/avra3
    [ -z "${checks:-}" ] || { wait "$checks"; s=$?; cat "$HELD_AT/checked"; [ $s = 0 ] || exit 1; }
    for p in std-avra std-engine wisp2; do
      [ -d "packages/$p" ] || continue
      s=$({ specs "$p" package_spec.av; specs "$p" "*_spec.av"; } | head -n 1); [ -n "$s" ] || { echo "packages/$p has no spec to build" >&2; exit 1; }
      built "$s" "$1/$s"
    done
    # THE C OF EACH STD PACKAGE THAT HAS SOME: a build keeps only what it links, and a check asks for none, so the first of a runner to need it
    # would compile it, half a minute for SQLite. One whose manifest names no `avra3` is judged by another compiler
    for p in packages/std-*; do
      [ -d "$(sources "${p#packages/}")/c" ] || [ -d "$p/vendor" ] || continue
      ! grep -qE "^by *= *\"avra3\"" "$p/avra.toml" || "$HELD_BY" --c-beside "$AVRA_STD" "@std.${p#packages/std-}" "$1/$p" || exit 1
    done' pooled_built "$TREE"
}
# The packages of the tree at $TREE whose kept build a compaction, by the words on stdin, let go whole; a tool of one is none.
packages_lost() { sed -n 's/.*lies nowhere: //p' | tr ',' '\n' | sed -n "s|^ *build $TREE/packages/\([^/]*\)\$|\1|p" | paste -sd ' ' -; }
# How many questions a build with nothing edited may still work out from a packed root: an object is asked outside every kept
# build, so a compaction keeps none of the few hundred a test image has, and each takes milliseconds. A package whose own kept
# build is missing works out a hundred thousand.
WORKED_MOST=${WARM_WORKED_MOST:-2000}
# Whether <compiler> finds in the store <dir> all of that, by what each build there says it worked out again; one that is not done
# within ASKED_S found too little. A command over many programs says a count for each process, and all are added. What it says, the builds and their questions, is on stdout: where one worked too much, that one's
# ten dearest. It ends by 2 where a build of it failed, which says nothing of what the store holds.
held_whole() { # <compiler> <root> <dir>
  alone "$3" timeout "$ASKED_S" bash -c "$(declare -f pooled_built; declare -p SETTINGS FN_IN); TREE=\$1; pooled_built \"\$2\" \"\$3\" \"\$3/scratch\" held" held "$TREE" "$1" "$3" > "$3/held.log" 2>&1
  held_told "$?" "$WORKED_MOST" < "$3/held.log"
}
held_told() { # <status> <most>
  awk -v status="$1" -v most="$2" -v secs="$ASKED_S" '
    function told() { if (name != "") { printf "%s%s worked out %d", (said++ ? "; " : "asked again: "), name, worked; if (worked > most) { short = 1; dear = dear "\n" name " worked out " worked " questions again, most of them:" rows } } }
    /^== / { told(); name = $2; worked = 0; rows = ""; n = 0; on = 0; next }
    / worked +found +again +query/ { on = 1; next }
    on && $2 ~ /%$/ && n < 10 { n++; rows = rows "\n  " $0; next }
    / CPU s / { on = 0 }
    /^[0-9]+ questions worked out/ { worked += $1 }
    { last = $0 }
    END { told(); printf "\n"; if (status != 0) { print name " did not end well: " (status == 124 ? "past " secs " s" : "status " status ", " last); exit status == 124 ? 1 : 2 } if (short) { print substr(dear, 2); exit 1 } }'
}
# What a put of <commit> begins by, in its caller's names: its compiler at $t, the store root $root that opens, and the folder $w to work in.
put_begun() { # <commit> [<avra3>]
  local verb=${FUNCNAME[1]//_/-}
  # one that no trunk is yet stands apart while it is put, where `alone` hides nothing: a lane is given it once the trunk's head
  # is asked for and laid
  [ -z "${2:-}" ] || { [ -x "$2" ] || { echo "$verb $c: what was proven of it does not stand here" >&2; return 1; }; t=$W/proven; trap "emptied '$t'" EXIT; mkdir -p "$t"; cp "$2" "$t/avra3"; }
  [ -x "$t/avra3" ] || { echo "$verb $c: its compiler does not stand here" >&2; return 1; }
  pool_there || { echo "$verb $c: this runner's boot holds no pool" >&2; return 1; }
  ! lays_tree || [ -d "$TREE/packages" ] || { echo "$verb $c: no tree stands at $TREE, so nothing says what its root is to hold: ask from a run" >&2; return 1; }
  root=$(root_of "$t/avra3"); [ -n "$root" ] || { echo "$verb $c: its compiler names no store root" >&2; return 1; }
  t0=$(date +%s); step_at=$t0; steps=; mkdir -p "$TEMP" "$STORE/engine3/$root"; w=$(mktemp -d "$TEMP/put.XXXXXX"); cp "$t/avra3" "$w/avra3"
}
# Every graph the store <store> keeps a build or a check of the tree at $TREE by laid in columns anew by <compiler> where that is owed, the tools' among them, whose builds start
# no job for it: what the runs since learned over a graph is played back by each run after them, and past a share of it an edit
# walks the whole. <dir> is a scratch of the caller's. A build whose program
# stands no more is let go of by the compaction, so those that stand are all. Said: how many, and which were laid; it fails, naming it, where one is owed it still.
graphs_laid() ( # <compiler> <store> <root> <dir>
  # a compaction owed after each is not begun meanwhile: the caller compacts what it takes of the store
  exec 9>> "$2/engine3/$3/job"; flock -ns 9 || :
  local n=0 laid= owed= d of word log=$2/engine3/$3/laying.log
  for d in "$TREE"/packages/*/.avra-cache "$TREE"/packages/*/.avra-cache/tool/*; do
    d=${d%/.avra-cache}; case $d in */run-*) continue ;; esac; [ -d "$d" ] || continue
    # a check's is `check` in a store of an older compiler: a name nothing is kept under owes nothing
    for of in build check checked; do
      n=$((n + 1)); : > "$log"
      TMPDIR=$4 AVRA_MACHINE_STORE_DIR=$2 "$1" --graph-aside $of "$d" > /dev/null 2>&1 < /dev/null
      left_alone "TMPDIR=$4" || return 1
      # a tool's is the second line, and the one line there is of an older compiler
      case $d in */.avra-cache/tool/*) word=$(sed -n 2p "$log") ;; *) word=$(sed -n 1p "$log") ;; esac; word=${word:-$(cat "$log")}
      case $word in laid|"laid, after "*) laid="$laid $of:${d#"$TREE"/packages/}" ;; *"none is owed"*) ;; *) owed="$owed $of:${d#"$TREE"/packages/}: ${word:-it said nothing};" ;; esac
    done
  done
  [ -z "$owed" ] || { echo "a graph is still dear to play back, so each run that takes it up would walk the whole:$owed" >&2; return 1; }
  echo "graphs: $n, laid anew $(wc -w <<< "$laid" | tr -d ' ')${laid:+:$laid}; none is owed it"
)
# What the asking run's store added to the packs it was begun with, sent as one pack more beside them that nobody names yet: `ready`. It
# fails and leaves nothing where that is too much, where they are too many, or where the pool holds them no more: a store begun with them holds what every compiler before
# this one answered too, so the whole one is put from another.
trunk_ready() { # <commit> <avra3> [<apart>]
  if ! over_copy; then over_run trunk_ready "$@"; return; fi
  local c=$1 t=$TRUNKS/$1 root w s t0 chain
  local STORE=${AVRA_MACHINE_STORE_DIR:-$STORE}
  put_begun "$@" || return 1
  chain=$(sed 1d "$STORE/based" 2>/dev/null)
  if [ -z "$chain" ]; then echo "trunk-ready $c: its store was begun with no packs" >&2; s=1
  elif [ "$(head -n 1 "$STORE/based")" != "$root" ]; then echo "trunk-ready $c: its store was begun with the packs of $(head -n 1 "$STORE/based"), and its compiler opens $root, where they answer nothing" >&2; s=1
  elif [ "$(wc -l <<< "$chain")" -ge "$PACKS_MOST" ]; then echo "trunk-ready $c: it stands on $(wc -l <<< "$chain") packs already" >&2; s=1
  elif ! packs_stand <<< "$chain"; then echo "trunk-ready $c: a pack it stands on is gone from the pool" >&2; s=1
  else trunk_grown "$c" "$w" "$root" "${3:-}"; s=$?; fi
  emptied "$w"; return $s
}
# What was last sent for <commit> and left without a name given it, or what was sent by <word>, however much was sent since, whose compiler
# has to be <sha256>'s: `named`, and so where the pool tells of it as that already, since whoever asks gives one runner up and asks the next.
# It fails, and names nothing, where none was, or where the pool holds a part of it or of what it stands on no more.
trunk_name() { # <commit> [<word> <sha256>]
  local n w s=1; pool_there || { echo "trunk-name $1: this runner's boot holds no pool" >&2; return 1; }
  n=$(pool_names | cut -d' ' -f2 | grep "^trunk-$1[.]${2:-[0-9]*-[0-9]*}[.]told\$" | sort -t. -k2,2n | tail -n 1)
  if [ -z "$n" ]; then w=$(packs_told "$1" | head -n 1 | cut -d' ' -f4); if [ -n "$w" ] && { [ -z "${2:-}" ] || [ "$w" = "${3:-}" ]; }; then echo named; return 0; fi; fi
  [ -n "$n" ] || { echo "trunk-name $1: nothing was sent for it that waits for a name" >&2; return 1; }
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/name.XXXXXX"); pool_down "$n" > "$w/told"
  if [ ! -s "$w/told" ] || ! sed 1d "$w/told" | packs_stand; then echo "trunk-name $1: a part of it is gone from the pool" >&2
  elif [ -n "${2:-}" ] && [ "$(head -n 1 "$w/told" | cut -d' ' -f4)" != "${3:-}" ]; then echo "trunk-name $1: what was sent by $2 is another compiler than the one that was proven" >&2
  else pack_named "$1" "$w/told" && pool_off "$n" && echo named; s=$?; fi
  emptied "$w"; return $s
}
# A <word> has it end as `trunk_ready` does: sent, and named by nobody.
# All that a put holds of the tree at $TREE worked out by <compiler> over <root> of the store <store>, its jobs ended, since a segment one
# of them still writes is a build the root does not hold, and its graphs laid. <dir> is a scratch of the caller's; <as> says what failed.
put_built() { # <as> <compiler> <store> <root> <dir>
  pooled_built "$2" "$3" "$5/scratch" put > "$5/built.log" 2>&1 || { tail -n 5 "$5/built.log" >&2; echo "$1: what its root is to hold does not build at $TREE" >&2; return 1; }
  left_alone "TMPDIR=$5/scratch" || { echo "$1: a job of what was built for its root did not end in $HELD_S s" >&2; return 1; }
  graphs_laid "$2" "$3" "$4" "$5/scratch" || { echo "$1: its graphs are not laid" >&2; return 1; }
}
# The store <store> filled as a put fills the one it packs, and compacted as that is: EACH SIDE OF A LANDING'S TABLE IS FILLED BY THIS, so
# none reads how its store came to be.
store_filled() { # <as> <compiler> <store> <dir>
  local root; root=$(root_of "$2"); [ -n "$root" ] || { echo "$1: its compiler names no store root" >&2; return 1; }
  put_built "$1" "$2" "$3" "$root" "$4" || return 1; emptied "$4/scratch"
  leaned "$2" "$root" "$3" > "$4/leaned" || { echo "$1: its store was not compacted" >&2; return 1; }
}
trunk_put() { # <commit> [<avra3> [<word>]]
  if ! over_copy; then over_run trunk_put "$@"; return; fi
  local c=$1 t=$TRUNKS/$1 root w s mb was t0 lost check pack own=$STORE
  local STORE=${AVRA_MACHINE_STORE_DIR:-$STORE}
  put_begun "$@" || return 1
  # what the pool is to hold is built here first, so no script that asks for a put can leave it out
  put_built "trunk-put $c" "$t/avra3" "$STORE" "$root" "$w" || { emptied "$w"; return 1; }
  stepped "what it is to hold built"
  # no other lane writes a store of the asking run's own, so whoever still does is waited for
  [ "$STORE" = "$own" ] || SETTLED_S=ended
  was=$(du -sm "$STORE/engine3/$root" | cut -f1)
  settled "$root" "$w" && leaned "$t/avra3" "$root" "$w" > "$w/leaned" || { emptied "$w"; echo "trunk-put $c: its root could not be linked and compacted" >&2; return 1; }
  mb=$(tail -n 1 "$w/leaned"); echo "of $was MB: $(head -n 1 "$w/leaned")"
  lost=$(packages_lost < "$w/leaned"); [ -z "$lost" ] || { emptied "$w"; echo "trunk-put $c: the compaction let go of what was kept of $lost, since records it reaches lie nowhere: build it again at $TREE, then ask again" >&2; return 1; }
  stepped "linked and compacted"
  [ "$mb" -le "$POOL_MOST" ] || { emptied "$w"; echo "trunk-put $c: $mb MB is more than the $POOL_MOST MB a runner lays" >&2; return 1; }
  [ "$(free_mb)" -ge $((mb / 3 + 512)) ] || { emptied "$w"; echo "trunk-put $c: $(free_mb) MB free, too few to pack $mb MB" >&2; return 1; }
  # before anything is asked of it, since an answer keeps what it learned there
  ( cd "$w/engine3/$root" && find blobs segments -type f | LC_ALL=C sort ) > "$w/new"; packed "$w" "$root" < "$w/new" || { emptied "$w"; echo "trunk-put $c: not packed" >&2; return 1; }
  stepped packed
  held_whole "$t/avra3" "$root" "$w" > "$w/told"; s=$?
  [ $s != 2 ] || { cat "$w/told" >&2; emptied "$w"; echo "trunk-put $c: a build that asks what is packed of $STORE/engine3/$root, $was MB, FAILED, so nothing says whether it holds what it is to" >&2; return 1; }
  [ $s = 0 ] || { cat "$w/told" >&2; emptied "$w"; echo "trunk-put $c: what is packed of $STORE/engine3/$root, $was MB, does not hold what it is to" >&2; return 1; }
  cat "$w/told"
  left_alone "AVRA_MACHINE_STORE_DIR=$w" || { emptied "$w"; echo "trunk-put $c: a job of its root did not end in $HELD_S s, so it cannot be packed whole" >&2; return 1; }
  stepped "asked again"
  ( verified "$t/avra3" "$w" || { echo "trunk-put $c: a kept build of its root reaches what lies nowhere in it" >&2; exit 1; } ) & check=$!
  pack_sent "$c" "$w" "$root" "$mb" "" "$check" "${3:-}" && if [ -n "${3:-}" ]; then pool_up "$w/told" "$pack.told"; else pack_named "$c" "$w/told"; fi || { emptied "$w"; return 1; }
  stepped "sent and verified"; echo "$steps"
  # this runner's own root holds it only where it was put from there and nothing was compacted for it: else it is brought as any is
  [ "$STORE" != "$own" ] || ! { echo "- $root"; cat "$w/new"; } > "$w/names" || ! linked_whole "$w/names" "$own" 2>/dev/null || pack_known "$t" "$w/chain" "$root" "$w/new"
  echo "$mb MB as $(( $(cat "$w"/part.* | wc -c) >> 20 )) MB in $(($(date +%s) - t0)) s: $root"; emptied "$w"
}
# THE PACK OF A PROOF GOES ON ONCE THAT HAS ENDED, by itself. <dir> is where the proof keeps what it came to, and all it answered stands there
# as `ahead`. The run that began it may end and another begin meanwhile: it works over a copy of the tree and a /tmp of its own, and holds
# `ahead.lock` until it is through. What did not go up is begun once more, over what was built for it. `ahead.ended` says how it ended.
trunk_ahead() { # <commit> <avra3> <dir> <word>
  local c=$1 d word=$4 t s=1 n over=(); d=$(readlink -f "$3"); t=$d/ahead.tmp
  find "$d/ahead.begun" "$d/ahead.ended" -delete 2>/dev/null; mkdir -p "$t/tree" "$t/$SHARED_TMP" && cp -p "$2" "$t/avra3" || return 1
  if lays_tree; then
    find "$TREE" -mindepth 1 -maxdepth 1 ! -name build ! -name .git -exec cp -Rp {} "$t/tree/" ';' || return 1
    mkdir -p "$t/tree/build"; over=(env PUT_OVER=1)
  fi
  : > "$d/ahead.begun"
  for n in 1 2; do
    OWN_TMP=$t in_tree "$t/tree" "${over[@]}" env PATH="$PATH" TMPDIR="$t" AVRA_MACHINE_STORE_DIR="$d/ahead" bash "$SELF" trunk-put "$c" "$t/avra3" "$word" && { s=0; break; }
  done
  emptied "$t"; echo "$s" > "$d/ahead.ended"; return "$s"
}
# How that stands in <dir>: `none` was begun, or it is `going`, or `up`, with what each step took and how large it is, or `failed` and its last words.
ahead_at() { # <dir>
  if [ ! -e "$1/ahead.lock" ]; then echo none
  elif ! perl -MFcntl=:flock -e 'open my $f, "<", shift or exit 1; exit !flock $f, LOCK_SH | LOCK_NB' "$1/ahead.lock"; then echo going
  elif [ "$(cat "$1/ahead.ended" 2>/dev/null)" = 0 ]; then echo "up $(tail -n 2 "$1/ahead.said" 2>/dev/null | paste -sd ';' -)"
  else echo "failed $(tail -n 2 "$1/ahead.said" 2>/dev/null | tr '\n' ' ')"; fi
}
# Whoever goes on from what stands in <dir> waits for that, AHEAD_S at the most, and hears how it stands where any was begun.
AHEAD_S=${WARM_AHEAD_S:-900}
ahead_awaited() { # <dir>
  local n=0 at; at=$(ahead_at "$1")
  while [ "$at" = going ] && [ "$n" -lt "$AHEAD_S" ]; do sleep 1; n=$((n + 1)); at=$(ahead_at "$1"); done
  [ "$at" = none ] || echo "    the pack of what the proof answered, waited for $n s: $at"
}
# What the pool holds as <as>'s told as <commit>'s too, whose claim goes: the packs stay under the names they were put by. It fails, and
# names nothing, where a part of one is there no more.
trunk_named() { # <commit> <as>
  local told
  pool_there || { echo "trunk-named $1: this runner's boot holds no pool" >&2; return 1; }
  told=$(packs_told "$2"); [ -n "$told" ] || { echo "trunk-named $1: the pool holds none of $2" >&2; return 1; }
  sed 1d <<< "$told" | packs_stand || { echo "trunk-named $1: a part of $2 is gone from the pool" >&2; return 1; }
  pool_off "trunk-$1"; pool_up <(echo "$told") "trunk-$1" || { echo "trunk-named $1: what tells of it did not go up" >&2; return 1; }
  pool_off "trunk-$1.claim"; echo named
}
# The packs <told> tells of laid in <dir> with the compiler they are of, or that compiler alone: it fails where they did not come whole.
trunk_unpacked() { # <told> <dir> [only]
  local root sum chain; read -r _ root _ sum <<< "$1"; chain=$(sed 1d <<< "$1")
  { [ -n "${3:-}" ] || packs_laid "$root" "$2" <<< "$chain"; } && { [ -x "$2/avra3" ] || pack_brought "$(tail -n 1 <<< "$chain")" "$root" "$2" only; } &&
    [ "$(sha256sum "$2/avra3" | cut -d' ' -f1)" = "$sum" ]
}
# Whether a line here would be given a compiler older than LATE_S while the pool holds <commit>'s, which is laid in seconds: what kept it
# from here is a fault, and a line judged by one so old is judged wrong.
LATE_S=${WARM_LATE_S:-10800}
given_late() { # <commit> [<lane>]
  local g; g=$(given "${2:-}"); [ -x "$g" ] && [ ! -x "$TRUNKS/$1/avra3" ] && [ $(($(date +%s) - $(stat -c %Y "$g"))) -gt "$LATE_S" ] && pool_has "$1"
}
# The store <dir> gone in one step for whoever looks for it, and then what it held: a run that begins as it goes finds it whole or not at all.
# LET_GO says its name.
shed() { # <dir>
  local to=$TEMP/shed-${1##*/}.$$; mkdir -p "$TEMP"
  # the shared stores laid since name one of an older store by a link, which would name nothing
  [ -z "${STORES:-}" ] || find "$STORES" -mindepth 2 -maxdepth 2 -type l -lname "$(readlink -f "$1")" -delete 2>/dev/null
  mv "$1" "$to" 2>/dev/null && { LET_GO="${LET_GO:-} ${1##*/}"; emptied "$to"; }
}
# Whether no run at work may still want the folder <dir>, which one made by hand and no live line names as its store: none is older than it,
# none says its name in its line, in what that reads or in a script of its tree one of them calls, and no process stands in it, holds it
# open or was told of it. Where that cannot be read, one may.
unwanted() { # <dir>
  local as=; ! lays_tree || as="sudo -n"
  [ "$(echo "$1" | $as perl -e '
    my ($w, $lanes, $tree) = @ARGV; chomp(my $d = <STDIN>); my ($name) = $d =~ m{([^/]+)$}; my $made = (stat $d)[9] or exit;
    my $named = qr{/\Q$name\E(?![\w.-])};
    sub said { my $f = shift; return "" if !-f $f || -s _ > 1 << 21; open my $h, "<", $f or return ""; local $/; <$h> // "" }
    for my $f (glob "$w/live/*") {
      my $since = (stat $f)[9]; exit if !$since || $since <= $made;
      my ($run) = $f =~ m{([^/]+)$}; my ($lane) = said($f) =~ /^(\S+)/; my %read;
      my @text = map { said("$w/runs/$run/$_") } "line", "in";
      while (@text) {
        my $t = shift @text; exit if $t =~ $named;
        for ($t =~ m{[\w./+-]+}g) { s{^\Q$tree\E/|^\./}{}; push @text, said("$lanes/$lane/$_") if m{^[^/].*\.(?:sh|in|js|pl)$} && !$read{$_}++ }
      }
    }
    for my $p (glob "/proc/[0-9]*") {
      my $told = join "\n", map { readlink($_) // "" } "$p/cwd", "$p/root", "$p/exe", glob "$p/fd/*";
      for my $f ("maps", "environ", "cmdline") { open my $h, "<", "$p/$f" or next; local $/; $told .= "\n" . (<$h> // "") }
      exit if $told =~ m{/(?:own|store|stores/[^/\s]+)$named};
    }
    print "unwanted"' "$W" "$LANES" "$TREE")" = unwanted ]
}
# The stores of a run's own that no live run names, and nothing wrote for OWN_MINUTES, gone, a landing's line's after LINE_MINUTES: each run
# touches its own as it begins and ends. So do the folders lanes made by hand, there or beside what the tools keep in a shared store,
# never before HAND_MINUTES, since none of them comes back by itself.
HAND_MINUTES=30
stale_stores() {
  local live d name old
  live=$(awk '$4 ~ /^own:/ { sub(/^own:/, "", $4); print $4 }' "$W"/live/* 2>/dev/null)
  for d in "$NAMED"/* ${STORES:+"$STORES"/*/*}; do
    [ -d "$d" ] && [ ! -L "$d" ] || continue
    name=${d##*/}; old=$OWN_MINUTES
    case $d in "$NAMED"/*) ! printf '%s\n' "$live" | grep -qxF "$name" || continue ;; *) case $name in engine*|answers|wisp2-*) continue ;; esac ;; esac
    case $name in line-*) old=$LINE_MINUTES ;; beside-*) ;; *) [ "$old" -ge "$HAND_MINUTES" ] || old=$HAND_MINUTES ;; esac
    [ -z "$(find "$d" -mmin -"$old" -print -quit 2>/dev/null)" ] || continue
    case $name in line-*|beside-*) ;; *) unwanted "$d" || continue ;; esac
    shed "$d"
  done
}
# The named store of the live run <run> marked used, so its wait is counted from the end of the last run there.
own_used() { # <run>
  local o; o=$(own_dir "$1" "$(cut -d' ' -f4 "$W/live/$1")"); [ -z "$o" ] || [ ! -d "$o" ] || touch "$o"
}
# Where fewer than <mb> MB stand free: those stores gone by shorter and shorter waits, until as many do.
# Each begins as links to what the shared store holds, so one that comes back costs its next run a colder start alone, and a
# lane that was here in the last half hour finds its own, as it does its home.
OWN_WAITS="180 60 30"
own_shed() { # <mb>
  local OWN_MINUTES; for OWN_MINUTES in $OWN_WAITS; do [ "$(free_mb)" -ge "$1" ] || stale_stores; done
}
# The same while the run <run> is at work, once its disk has less than a run begins with, at most once a minute: it is told what went.
own_lacking() { # <run>
  local LET_GO= was; was=$(free_mb)
  [ "$was" -lt "$FLOOR" ] && [ -z "$(find "$W/runs/$1/cleared" -mmin -1 2>/dev/null)" ] || return 0
  touch "$W/runs/$1/cleared"; own_shed "$ROOMY"
  [ -z "$LET_GO" ] || echo "remote: this runner's disk had $was MB left, so it let go of what no live run names and nothing wrote for a while:$LET_GO; $(free_mb) MB are free now" >> "$W/runs/$1/err"
}

# THE COMPILER A LINE IS GIVEN: a part of there.sh in a file of its own. Which one that is, how it is told, and how long a line waits for the
# trunk's before it begins.
# The avra3 a line here is given: that of the trunk's commit its <lane> asked for, where it stands, else the trunk's built last, else the saved one.
given() { # [<lane>]
  local c=; [ -z "${1:-}" ] || c=$(cat "$TRUNKS/asked.$1" 2>/dev/null)
  if [ -n "$c" ] && [ -x "$TRUNKS/$c/avra3" ]; then echo "$(readlink -f "$TRUNKS/$c")/avra3"
  elif [ -x "$TRUNKS/current/avra3" ]; then echo "$(readlink -f "$TRUNKS/current")/avra3"; else echo "$FIRST/build/avra3"; fi
}
# <commit>'s compiler asked for by <lane>, whose tree stands on it, until it asks for another.
asks_for() { [ -z "${2:-}" ] || { mkdir -p "$TRUNKS"; echo "$1" > "$TRUNKS/asked.$2.next" && mv "$TRUNKS/asked.$2.next" "$TRUNKS/asked.$2"; }; } # <commit> [<lane>]
# <commit> noted as the trunk's head, or as the `base` a tree stands on, which is laid beside the head's and never in its place.
noted_as() { # <commit> [base]
  if [ "${2:-}" = base ]; then : > "$TRUNKS/$1.base"; else echo "$1" > "$TRUNKS/asked"; find "$TRUNKS/$1.base" -delete 2>/dev/null; fi
}
# Whether <commit>'s compiler comes beside the one built last: it is a tree's base, or stood here before that one. Where none of the trunk's stands it is the first.
is_beside() { ! by_saved && { [ -e "$TRUNKS/$1.base" ] || { [ -x "$TRUNKS/$1/avra3" ] && [ "$(readlink -f "$TRUNKS/$1")" != "$(readlink -f "$TRUNKS/current")" ]; }; }; }
# Whether that is the saved one, days old, which may be too old to read a source of today: it builds no compiler of the trunk.
by_saved() { [ "$(given)" = "$FIRST/build/avra3" ]; }
# That one as `<commit> <seconds>` or `saved <seconds>`, by how long ago it was made, and `pooled` where the store root it
# opens holds what the pool does; nothing where none stands.
given_told() { # [<lane>]
  g=$(given "${1:-}"); [ -x "$g" ] || return 0; b=${g%/avra3}; b=${b##*/}; [ "$g" != "$FIRST/build/avra3" ] || b=saved
  echo "$b $(perl -e 'print time - (stat shift)[9]' "$g")$([ ! -f "${g%/avra3}/pooled" ] || echo " pooled")"
}
# The trunk's compiler <lane> asked for, or the last asked of this runner, where the pool holds it and it does not stand here yet, waited for up to
# AWAITED_S with the place of <lane> held; how many seconds that took is left in `waited`, and none is where nothing is
# awaited: one that has to be built takes minutes, and a line goes on without it, but never by the saved one while the pool holds
# that of a head before it. Where any other stands, a line of a tree's own compiler awaits none, and no head is awaited again that did not
# come in that time.
AWAITED_S=${WARM_AWAITED_S:-120}
trunk_awaited() { # <lane> <store>
  local c began f ll rr lt any=; waited=
  c=$(cat "$TRUNKS/asked.$1" 2>/dev/null || cat "$TRUNKS/asked" 2>/dev/null)
  by_saved || case ${2:-} in own:line-*) return 0 ;; *) [ "$(cat "$TRUNKS/unmet" 2>/dev/null)" != "$c" ] || return 0 ;; esac
  [ -n "$c" ] && case $(trunk_head "$c") in Building|Put) ;; *) false ;; esac || return 0
  pool_has "$c" || { by_saved && [ -n "$(pool_newest "$c")" ] && any=1; } || return 0
  began=$(date +%s); waited=0
  while [ "$(given "$1")" != "$(readlink -f "$TRUNKS")/$c/avra3" ] && { [ -z "$any" ] || by_saved; } && case $(trunk_head "$c") in Failed*|Missing) false ;; esac && [ "$waited" -lt "$AWAITED_S" ]; do
    for f in "$W/claims/$1"/*; do [ ! -f "$f" ] || { read -r ll rr lt _ < "$f"; echo "$ll $rr $lt $(date +%s)" > "$f"; }; done
    sleep 0.2; waited=$(($(date +%s) - began))
  done
  [ "$waited" -lt "$AWAITED_S" ] || echo "$c" > "$TRUNKS/unmet"
}
# What a line is told of its compiler before it begins, on stderr: how long it waited for the trunk's, and that it is given
# the saved one, which is days old, where no compiler of the trunk stands, or none.
given_said() {
  [ -z "$waited" ] || echo "remote: waited $waited s for the trunk's compiler"
  [ ! -s "$TRUNKS/asked" ] || case "$(given_told)" in saved*) echo "remote: GIVEN THE SAVED COMPILER, $(($(given_told | cut -d' ' -f2) / 86400)) days old: the trunk's $(cut -c1-10 "$TRUNKS/asked") does not stand here ($(trunk_head "$(cat "$TRUNKS/asked")" | cut -d' ' -f1))" ;; '') echo "remote: NO COMPILER STANDS HERE: neither the trunk's $(cut -c1-10 "$TRUNKS/asked") nor a saved one" ;; esac
}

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

# What the pool holds of <commit>'s trunk unpacked in <dir>, and nothing of it laid here.
trunk_aside() { # <commit> <dir>
  local told; told=$(packs_told "$1"); [ -n "$told" ] && [ "$(free_mb)" -ge $(($(lacked_mb "$told") * 5 / 4 + FLOOR)) ] && trunk_unpacked "$told" "$2"
}
# <key>'s compiler laid from the pool into this runner's store, where it is not: `laid`, and which it is and what built it. It fails
# where the pool has none that comes whole.
own_down() { # <key>
  local w n sum which by
  [ ! -x "$STORE/wisp2-build/$1/avra3" ] || { echo laid; return 0; }
  pool_there || return 1
  read -r n sum which by <<< "$(own_told "$1")"; [ -n "$by" ] || return 1
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/own.XXXXXX")
  own_got "$n" "$sum" "$w/avra3" && ( tar cf - -C "$w" avra3 | store_put "$1" ) && { emptied "$w"; echo "laid $which $by"; return 0; }
  emptied "$w"; return 1
}
# Whether what the pool answers as <key>'s compiler is the very file whose octets are <sha256>'s, asked for whole.
own_is() { # <key> <sha256>
  local n sum w ok=1
  pool_there || return 1
  read -r n sum _ <<< "$(own_told "$1")"; [ -n "$sum" ] && [ "$sum" = "$2" ] || return 1
  mkdir -p "$TEMP"; w=$(mktemp "$TEMP/own.XXXXXX"); own_got "$n" "$2" "$w" && ok=0; find "$w" -delete; return $ok
}
# <commit>'s compiler laid from the pool where it does not stand, and what the pool holds of its root laid into this
# runner's own; nothing where what stands there was laid before; `sent` takes what nobody named too, and the compiler is laid `alone` where that is asked. It fails where the pool has none, or it did not come whole.
trunk_got() { # <commit> [unasked | sent [alone]]
  local c=$1 t=$TRUNKS/$1 told root sum chain mb w t0 t1 only=${3:+avra3} p beside=; ! is_beside "$1" || beside=beside
  pool_there || return 1
  told=$(packs_told "$c"); [ "${2:-}" != sent ] || [ -n "$told" ] || told=$(packs_sent "$c"); read -r _ root _ sum <<< "$told"
  [ -n "$sum" ] || { [ -z "${2:-}" ] || if pool_names | cut -d" " -f2 | grep -qxF "trunk-$c"; then echo "trunk $c: the pool names it, and what tells of it did not come" >&2; else echo "trunk $c: the pool holds none of it" >&2; fi; return 1; }
  chain=$(sed 1d <<< "$told")
  # a client asks for the trunk's head alone, and the pool is told once that this was one
  [ -n "${2:-}$beside" ] || [ -f "$t.landed" ] || headed "$c" || :; [ -n "${2:-}$beside" ] || : > "$t.landed"
  [ ! -x "$t/avra3" ] || [ "$(cat "$t/pooled" 2>/dev/null)" != "$chain" ] || return 0
  # what this runner lacks is known before any of it is asked for, and all else of the root is links to what stands here
  [ -z "$only" ] || [ ! -x "$t/avra3" ] || return 0; mb=$(lacked_mb "$told")
  # what a lane may still need stays free: roots no compiler opened within the half hour go for it, and where that is not
  # enough the compiler is laid alone
  [ -n "$only" ] || [ "$(free_mb)" -ge $((mb * 5 / 4 + FLOOR)) ] || ROOT_MINUTES=30 reclaimed
  [ "$(free_mb)" -ge $((mb * 5 / 4 + FLOOR)) ] || only=avra3
  [ -z "$only" ] || [ ! -x "$t/avra3" ] || { echo "trunk $c: $(free_mb) MB free, too few to lay $mb MB and leave $FLOOR MB" >&2; return 1; }
  t0=$(date +%s); mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/laid.XXXXXX")
  # a root another compiler opened, idle for the half hour, makes room for this one
  [ -n "$only" ] || ROOT_MINUTES=30 stale_roots
  trunk_unpacked "$told" "$w" "$only" || { emptied "$w"; echo "trunk $c: what the pool holds of it did not come whole" >&2; return 1; }
  [ -n "$only" ] || { mkdir -p "$TRUNKS"; chain_names "$root" <<< "$chain" > "$t.names"; }
  [ -n "$only" ] || { [ -z "$beside" ] && with_lock "$W/stores.lock" "$SELF" store_anew "$w" "$root" "$t.names"; } || root_met "$w" "$root" "$(head -n 1 "$t.names" | cut -d' ' -f1)" || { emptied "$w"; echo "trunk $c: its store root could not be laid" >&2; return 1; }
  if [ ! -x "$t/avra3" ]; then mkdir -p "$t.next"; mv "$w/avra3" "$t.next/avra3"; trunk_stood "$c" $beside || { emptied "$w"; echo "trunk $c: its compiler came, and could not be put in its place" >&2; return 1; }; fi
  emptied "$w"
  [ -z "$only" ] || { echo "the compiler alone: $([ -n "${3:-}" ] && echo "as it was asked" || echo "$(free_mb) MB free, too few for its root, $mb MB")" > "$t/laid.log"; return 0; }
  # opened once here, which writes the index of what came, so a lane's first compiler finds it written
  t1=$(date +%s); [ -n "$beside" ] || AVRA_MACHINE_STORE_DIR=$MACHINE "$t/avra3" --collect --owed > /dev/null 2>&1
  echo "$mb MB laid in $((t1 - t0)) s, its index in $(($(date +%s) - t1)) s: $root" > "$t/laid.log"; [ -z "$beside" ] || touch -t 200001010000 "$t.names"; mv "$t.names" "$t/pooled.names"; echo "$chain" > "$t/pooled"
  # a pack no commit here is made of any more is not asked after again
  for p in "$PACKS"/*; do [ ! -f "$p" ] || cat "$TRUNKS"/*/pooled 2>/dev/null | grep -qF "${p##*/} " || find "$p" -delete; done
}
# trunk_got, asked for again while the pool holds what did not come: three times in all. It ends by 1 where the pool has none, and by
# 2 where it holds what did not come.
trunk_brought() { # <commit>
  local n; for n in 1 2 3; do trunk_got "$1" && return 0; pool_has "$1" || return 1; [ "$n" = 3 ] || sleep "$CLAIM_ASKED_S"; done; return 2
}
# The commit of the newest compiler the pool holds of those that were the trunk's head, or of all where none is told to have been,
# <but> left out; nothing where it has none.
pool_newest() { # [<but>]
  local c l; pool_there || return 0
  l=$(mktemp); pool_names | cut -d' ' -f2 | grep -vxF "trunk-${1:- }" > "$l"; c=$(pool_landed "$l" | head -n 1)
  [ -n "$c" ] || c=$(grep -x 'trunk-[^.]*' "$l" | head -n 1 | cut -d- -f2); find "$l" -delete; echo "$c"
}
# That one laid with its root, before any client asks: a runner is found a minute after its disk stands, and holds it by then.
trunk_first() { # [<but>]
  local c; c=$(pool_newest "${1:-}"); [ -z "$c" ] || trunk_got "$c" unasked
}
# What <dir> holds of the store root <root> put in this runner's own, which keeps all it learned: a blob is named by its
# content and a segment is never written again, so each is moved in whole where none of its name stands. A segment whose
# name another writer took here, by its process and second, goes in under a name with <stamp>. The blobs go before the
# segments that name them; a store that stands open meets the segments at its next look.
root_met() {
  mkdir -p "$STORE/engine3/$2/blobs" "$STORE/engine3/$2/segments"
  perl -MFile::Compare -e '
    my ($from, $to, $stamp) = @ARGV;
    for my $k ("blobs", "segments") { opendir my $in, "$from/$k" or next; for (readdir $in) {
      next if /^\.\.?$/; my $at = "$to/$k/$_";
      if (-e $at) { next if $k eq "blobs" || !compare("$from/$k/$_", $at); $at =~ s/\.seg$/-$stamp.seg/; next if -e $at }
      rename "$from/$k/$_", $at or die "$at: $!" } }' "$1/engine3/$2" "$STORE/engine3/$2" "$3" || return 1
  touch "$STORE/engine3/$2/used"
}
# THE MACHINE'S STORE LAID ANEW, never added to, so none is swept: in a directory of its own, the root <root> as <dir> holds it and nothing
# worked out here, since a part of that may read what is not in it; every other root still in use, and all else, by a link to where it
# lies. It stands once the machine's link says so, whole before that. <names> says what of <root> a trunk laid.
store_anew() { # <dir> <root> <names>
  local was n k
  [ -L "$MACHINE" ] || with_lock "$W/deciding.lock" "$SELF" store_first || return 1
  was=$(readlink "$MACHINE"); n=$(mktemp -d "$STORES/$(date +%s).XXXXXX") && mkdir "$n/engine3" && mv "$1/engine3/$2" "$n/engine3/$2" && cp "$3" "$n/laid" || return 1
  for k in "$was"/*; do case ${k##*/} in engine3|laid) ;; *) ln -s "$(readlink -f "$k")" "$n/${k##*/}" ;; esac; done
  for k in "$was"/engine3/*; do
    [ -d "$k" ] && [ "${k##*/}" != "$2" ] && [ -n "$(find "$k/used" -mmin -"$ROOT_MINUTES" 2>/dev/null)" ] && ln -s "$(readlink -f "$k")" "$n/engine3/${k##*/}"
  done
  touch "$n/engine3/$2/used"
  # opened once, which writes its index, so the first build over it finds one
  [ ! -x "$1/avra3" ] || AVRA_MACHINE_STORE_DIR=$n "$1/avra3" --collect --owed > /dev/null 2>&1
  ln -s "$n" "$MACHINE.$$" && perl -e 'rename $ARGV[0], $ARGV[1] or die "$!\n"' "$MACHINE.$$" "$MACHINE" || { mv "$n/engine3/$2" "$1/engine3/$2"; return 1; }
}
# The machine's store moved to the first of STORES, and its name made a link to it.
first_named() {
  # the folder and the link to where it goes change places in one step of the kernel's, so the store's name always names it
  ln -s "$STORES/first" "$STORES/first" && perl -e '$n = { x86_64 => 316, aarch64 => 276 }->{$ARGV[0]} or exit 1; exit !!syscall($n, -100, $ARGV[1], -100, $ARGV[2], 2)' "$(uname -m)" "$MACHINE" "$STORES/first" && return 0
  # where the kernel has no such step, in two
  find "$STORES/first" -type l -delete; mv "$MACHINE" "$STORES/first" && ln -s "$STORES/first" "$MACHINE"
}
# The machine's store made the first of STORES, and a link to it put in its place: never while a run stands in it by its old name. It
# says what a trunk laid of it where all of that still lies there.
store_first() {
  local names
  [ ! -L "$MACHINE" ] || return 0
  # a place given and not begun holds nothing back: its run reads the store's name as it begins
  held > /dev/null; [ -z "$(find "$W/live" -type f 2>/dev/null | head -n 1)" ] || return 1
  mkdir -p "$STORES" "$MACHINE/wisp2-build" "$MACHINE/engine3"; first_named || return 1
  names=$(ls -t "$TRUNKS"/*/pooled.names 2>/dev/null | head -n 1); [ -n "$names" ] || return 0
  linked_whole "$names" "$STORES/first" 2>/dev/null || return 0
  cp "$names" "$STORES/first/laid"
}
# Every file <names> lists of a root linked from the store <from> into <to>, or, with no <to>, looked for: it fails where one is gone.
linked_whole() { # <names> <from> [to]
  local root; read -r _ root < "$1"; [ -z "${3:-}" ] || mkdir -p "$3/engine3/$root/segments" "$3/engine3/$root/blobs"
  tail -n +2 "$1" | perl -e 'my ($from, $to) = @ARGV; while (<STDIN>) { chomp; ($to ? link "$from/$_", "$to/$_" : -e "$from/$_") or die "$from/$_: $!\n" }' \
    "$2/engine3/$root" "${3:+$3/engine3/$root}"
}
# Every store that stands no more and nothing holds let go, but for what the one that stands links to.
stores_left() {
  local d k now; now=$(readlink "$MACHINE")
  for d in "$STORES"/*; do
    [ "$d" != "$now" ] && [ -d "$d" ] && perl -MFcntl=:flock -e 'open my $f, "<", shift or exit 1; exit !flock $f, LOCK_EX | LOCK_NB' "$d" || continue
    for k in "$d"/engine3/*; do [ ! -d "$k" ] || [ -L "$k" ] || [ "$(readlink -f "$now/engine3/${k##*/}")" = "$(readlink -f "$k")" ] || emptied "$k"; done
    find "$d" -maxdepth 2 \( -type l -o -path "$d/laid" \) -delete; rmdir "$d/engine3" "$d" 2>/dev/null
  done
}
# The same, and the one that stands, where it holds more than STORE_MB, laid anew from the newest a trunk laid of its root that still
# lies there whole.
stores_looked() {
  local names now root w
  [ -L "$MACHINE" ] || with_lock "$W/deciding.lock" "$SELF" store_first || return 0
  stores_left; now=$(readlink "$MACHINE")
  [ -s "$now/laid" ] && read -r _ root < "$now/laid" && [ "$(du -sm "$now/engine3/$root" | cut -f1)" -gt "$STORE_MB" ] || return 0
  names=$(names_of "$root"); [ -n "$names" ] && linked_whole "$names" "$now" 2>/dev/null || names=$now/laid
  mkdir -p "$TEMP"; w=$(mktemp -d "$TEMP/laid.XXXXXX")
  linked_whole "$names" "$now" "$w" && { ln "$TRUNKS/current/avra3" "$w/avra3" 2>/dev/null; store_anew "$w" "$root" "$names"; }
  emptied "$w"
  # what this process itself holds is let go of first
  { exec 8<&-; } 2>/dev/null; stores_left
}
# The same beside whatever runs, by a process that holds none of them, nor the lock its caller may stand under.
stores_seen() { ( unset WARM_OVER; eval "exec ${WARM_LOCK_FD:-3}>&-"; exec nohup bash "$SELF" stores ) > /dev/null 2>&1 < /dev/null 8<&- & }
# What was put of <commit> since it stood here laid beside whatever runs, looked for at most every five minutes.
trunk_topped() {
  [ -x "$TRUNKS/$1/avra3" ] && [ -z "$(find "$TRUNKS/$1/looked" -mmin -5 2>/dev/null)" ] && pool_there || return 0
  touch "$TRUNKS/$1/looked"; ( exec nohup bash "$SELF" trunk_later "$1" ) > /dev/null 2>&1 < /dev/null &
}
# THE JOB OF A STORE, a compaction that a build begins and leaves behind, ended where it stood JOB_MINUTES or holds more than its share
# of the memory, the pages of the store it reads not counted, and wherever one stands where `all` is asked. What it leaves is a whole
# store: it lets nothing go before its copy stands, and its drafts are named by its process. Its root's job is held back then, since the
# next build there would begin it again.
jobs_ended() { # [all]
  local p age holds root most; most=$(awk -v n="$JOB_SHARE" '/^MemTotal:/ { print int($2 / n) }' /proc/meminfo 2>/dev/null)
  [ -n "$most" ] || return 0
  for p in $(pgrep -u "$(id -u)" -f -- --collect-aside); do
    root=$(find "/proc/$p/fd" -lname "${LANES%/*}/*/job" -printf '%l\n' 2>/dev/null | head -n 1)
    [ -n "$root" ] && job_is "$p" || continue
    age=$(ps -o etimes= -p "$p" | tr -d ' '); holds=$(awk '/^(RssAnon|VmSwap):/ { s += $2 } END { print s + 0 }' "/proc/$p/status" 2>/dev/null)
    [ "${1:-}" = all ] || [ "${age:-0}" -ge $((JOB_MINUTES * 60)) ] || [ "${holds:-0}" -gt "$most" ] || continue
    job_is "$p" && kill -KILL "$p" 2>/dev/null || continue
    echo "$(date +%T) a store's job ended: $p, ${age:-0} s old, $((${holds:-0} / 1024)) MB its own, of $root" >> "$W/boot.log"
    job_held "$root"
  done
}
# Whether <pid> is such a job now, by its own words.
job_is() { tr '\0' ' ' < "/proc/$1/cmdline" 2>/dev/null | grep -qE '^[^ ]*avra3 --collect-aside *$'; }
# The lock <file> that a store's job takes, taken for JOB_HELD_S by a process that runs none, which holds nothing else open.
job_held() { # <file>
  perl -MFcntl=:flock -MPOSIX -e 'exit if fork; setsid; POSIX::close($_) for 3 .. 255; open my $f, "+<", $ARGV[0] or exit;
    for (1 .. 100) { if (flock $f, LOCK_EX | LOCK_NB) { truncate $f, 0; sleep $ARGV[1]; exit } select undef, undef, undef, 0.1 }' "$1" "$JOB_HELD_S" > /dev/null 2>&1 < /dev/null
}
# The ephemeral store <run> had of its own gone, and first whatever it left running, which may be writing there. It stands
# apart from /w, which a save puts by whole; a named store stands under /w and is put by with it.
disowned() {
  [ -d "$W/runs/$1/own" ] || return 0
  sudo -n systemctl kill --signal=KILL "$(unit_of "$1").scope" 2>/dev/null; i=0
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
  local src=; if [ ! -f "$LANES/$1/.warm-list" ]; then :
  elif [ -f "$LANES/$1/tools/compiler-sources.sh" ]; then
    src=$(cd "$LANES/$1" && sh tools/compiler-sources.sh filter-warm . < .warm-list) || return 2
  else
    src=$(awk -v pre="$COMPILER_SOURCES_OLD" 'BEGIN { n = split(pre, a, " "); for (i = 1; i <= n; i++) p[a[i]] = 1 } { q = $0; sub(/^[^ ]* /, "", q); for (k in p) if (index(q, k) == 1) { print; next } }' "$LANES/$1/.warm-list")
  fi
  {
    [ -z "$src" ] || sed 's/^/src /' <<< "$src"
    for d in "$LANES/$1/.warm-bin" "$TRUNKS"/*; do
      [ -d "$d" ] && [ ! -e "$d.base" ] || continue
      for c in avra avra3; do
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
# How many MB of the disk stand free: asked of the disk itself, since a runner just started holds no lane's directory. /w is a
# file of the machine's, so what that has left is asked too, less what it keeps, and the lower of the two is told.
free_mb() { { df -Pm "${LANES%/*}" | awk 'NR == 2 { print $4 }'; [ ! -d "$IMAGES" ] || df -Pm "$IMAGES" | awk -v k="$KEEPS" 'NR == 2 { print ($4 > k ? $4 - k : 0) }'; } | sort -n | head -n 1; }
# The seconds this runner has before it takes no more places, or nothing while its start has not yet written its life.
life_left() { local at; at=$(cat "$W/leaves_at" 2>/dev/null); case $at in ""|*[!0-9]*) return 0 ;; esac; echo $(( at - $(date +%s) )); }
# What <dir> holds gone, and it; what still runs may write there as it goes, so it is tried again, then as root, whose files a run
# may leave, and at last left to `swept`.
emptied() { i=0; while [ -d "$1" ] && ! find "$1" -delete 2>/dev/null && [ $i -lt 20 ]; do sleep 0.05; i=$((i + 1)); done; [ ! -d "$1" ] || ! lays_tree || sudo -n find "$1" -delete 2>/dev/null; }
# The temporary files of every run that is not live gone, one whose end was itself cut short having left them, and what ended runs
# left in the machine's own /tmp.
swept() { for t in "$TEMP"/*; do [ -f "$W/live/${t##*/}" ] || emptied "$t"; done; left_in_tmp; }
left_in_tmp() { left_in "$MACHINE_TMP" .; }
# Every directory of this user's in <dir>, its name as <like> has it, gone that no process stands in, runs from, holds open or was told
# of, and where nothing was written for TMP_MINUTES. Never one whose name begins with a dot, systemd's, the one every process here
# shares, or one named by the number of a process that lives.
left_in() { # <dir> <like>
  local d
  lays_tree || return 0
  sudo -n perl -e '
    my ($tmp, $uid, $shared, $like) = @ARGV; opendir my $in, $tmp or exit; my %left;
    for (readdir $in) { next if !/^[\w][\w.+-]*$/ || /^systemd-/ || $_ eq $shared || !/$like/ || /[.](\d+)$/ && -d "/proc/$1"; my @s = lstat "$tmp/$_"; $left{$_} = 1 if -d _ && $s[4] == $uid }
    for my $p (glob "/proc/[0-9]*") {
      last if !%left;
      my $said = join "\n", map { readlink($_) // "" } "$p/cwd", "$p/root", "$p/exe", glob "$p/fd/*";
      for my $f ("maps", "environ", "cmdline") { open my $h, "<", "$p/$f" or next; local $/; $said .= "\n" . (<$h> // "") }
      delete $left{$1} while $said =~ m{\Q$tmp\E/+([\w][\w.+-]*)}g;
    }
    print "$_\n" for sort keys %left' "$1" "$UID" "$SHARED_TMP" "$2" < /dev/null 2>/dev/null | while IFS= read -r d; do
    [ -n "$(sudo -n find "$1/$d" \( -mmin "-$TMP_MINUTES" -o -cmin "-$TMP_MINUTES" \) -print -quit 2>/dev/null)" ] || emptied "$1/$d"
  done
}
# The same begun beside whatever runs, at most every ten minutes.
tmp_looked() {
  [ -z "$(find "$W/tmp-looked" -mmin -10 2>/dev/null)" ] || return 0
  touch "$W/tmp-looked"; ( exec nohup nice -n 15 bash "$SELF" tmp-left ) > /dev/null 2>&1 < /dev/null &
}
# A lane was seen: what a runner may let go of once its disk is short.
seen() { mkdir -p "$W/seen"; touch "$W/seen/$1"; }
# The per-compiler roots under the machine stores gone, oldest-used first, where the disk is short: one root a
# 64-hex digest, a `noted-` engine or an `unnamed-` process name, never a root a store stands on (`standing` locked),
# touched in ROOT_MINUTES, or not a root at all.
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
            next unless $key =~ /^(?:[0-9a-f]{64}|noted-|unnamed-)/;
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
# Room made where there is too little for a whole runner: what no run holds gone by the waits of a short disk, and by shorter ones
# only where a run [asked] for it, since a lane that comes back builds again what went. The root of the compiler every lane is given stands, however long unused.
roomy() { # [asked]
  local root; [ "$(free_mb)" -lt "$ROOMY" ] || return 0
  root=$(root_of "$(given)"); [ -z "$root" ] || [ ! -d "$STORE/engine3/$root" ] || touch "$STORE/engine3/$root/used"
  swept; reclaimed
  [ "${1:-}" != asked ] || [ "$(free_mb)" -ge "$ROOMY" ] || { LANE_MINUTES=30 ROOT_MINUTES=60 OWN_MINUTES=60 reclaimed; own_shed "$ROOMY"; }
  # a folder a process made for itself beside the lanes' trees, named by its number, goes once that process is gone, held or not;
  # where nobody holds this runner, every dotted one, and each store of a run's own, which began as links to what the shared one holds
  [ "$(free_mb)" -ge "$ROOMY" ] || TMP_MINUTES=$LEFT_MINUTES left_in "${LANES%/*}" '[.][0-9]+$'
  [ "$(free_mb)" -ge "$ROOMY" ] || [ -n "$(held)" ] || { OWN_MINUTES=0 stale_stores; left_in "${LANES%/*}" '[.]'; }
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
# The files .warm-list names that do not stand, or that no list stands here at all: a lane's folder is made anew where it is gone.
lost_told() { [ -s .warm-list ] || { echo "nothing of it stands here"; return 0; }; perl -ne 'chomp; s/^\S+ //; print "$_\n" unless -e || -l' .warm-list; }
# What a run is told whose tree is not the one it was sent, as `remote/infra.av` reads it: <what is wrong>, on one line.
unsent_told() { echo "remote: this runner's tree is not what was sent: $(echo "$1" | sort -u | head -n 5 | paste -sd' ' -)"; }
# The entries of .warm-list whose file's content is its listed hash: a tree with no recorded identity (a lane new here,
# a take cut short) is read, never assumed.
hashed() {
  perl -MDigest::SHA=sha1_hex -ne 'chomp; my ($h,$p) = split / /, $_, 2; next unless defined $p; my $runs = $h =~ s/x$//; my @s = lstat $p or next; my $t;
    # a link is held where git hashes the path it names to its listed one, as `git ls-files -s` lists a link
    if (-l _) { $t = readlink $p } elsif (-f _ && (!$runs || $s[2] & 0100)) { open my $f, "<:raw", $p or next; local $/; $t = <$f> // "" } else { next }
    print "$_\n" if sha1_hex("blob " . length($t) . "\0" . $t) eq $h' .warm-list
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
# A line kept of what became of a place: when, what, and whose. One given and never begun nor let go of ran out after KEPT seconds.
placed_so() { echo "$(date +%T) $*" >> "$W/places.log"; }
# The place of <lane> held from now under <token>, or the lane's own place given up where that is `-`.
kept() { if [ "$3" = - ]; then given_up "$1"; else mkdir -p "$W/claims/$1"; echo "$1 $2 $3 $(date +%s)" > "$W/claims/$1/$3"; fi; }
# The lane's own place given up, keeping each sibling worker's `-<n>` token.
given_up() {
  for f in "$W"/claims/"$1"/*; do
    [ ! -f "$f" ] || { printf '%s\n' "${f##*/}" | grep -Eq -- '-[0-9]+$' || unclaimed "$1" "${f##*/}"; }
  done
  rmdir "$W/claims/$1" 2>/dev/null || :
  return 0
}
# The place of <lane> under <token> gone, and no other.
unclaimed() { [ ! -f "$W/claims/$1/$2" ] || { rm -f "$W/claims/$1/$2"; placed_so let go "$1" "$2"; }; rmdir "$W/claims/$1" 2>/dev/null || :; return 0; }
# Every place of <lane> gone.
cleared() { local f; for f in "$W/claims/$1"/*; do unclaimed "$1" "${f##*/}"; done; }
# One client at a time decides who has a place: the lock is the kernel's, so it is let go of however its holder ends.
claimed() { perl -MFcntl=:flock -e '$^F = 9; open my $f, ">>", shift or die; flock $f, LOCK_EX; exec "bash", @ARGV' "$W/deciding.lock" "$0" place "$@"; }
# Whether the places on stdin, as `held` says them, leave <lane> none in a <room>: those of other lanes, counted.
crowded() { awk -v l="$1" -v w="$2" -v n=$ROOM 'NF && $1 != l { s[$1]; if ($2 == "whole") x = 1 } END { for (k in s) c++; exit !(x || (w == "whole" ? c > 0 : c >= n)) }'; }
# Who the next place here is promised to; nobody once its time is over.
promised() { local l u; [ ! -f "$W/promised" ] || { read -r l u < "$W/promised"; [ "$u" -le "$(date +%s)" ] || echo "$l"; }; }
promise() { # <lane> <seconds>
  local to; to=$(promised); [ -z "$to" ] || [ "$to" = "$1" ] || { said Full; return 0; }
  echo "$1 $(($(date +%s) + $2))" > "$W/promised.next" && mv "$W/promised.next" "$W/promised" && said Same
}
# What a place request would be told before anything is kept: `Full` where leaving, no room or promised to another, which holds no client's maker; `Busy` for another round of the lane.
refused() { # <lane> <token> <room>
  [ ! -e "$W/leaving" ] || { said Full; return 1; }
  all=$(held)
  echo "$all" | awk -v l="$1" -v t="$2" '
    function rb(tok) { if (match(tok, /-[0-9]+$/)) return substr(tok, 1, RSTART - 1); return tok }
    $1 == l && $4 != t && rb($4) != rb(t) { f = 1 }
    END { exit !f }' && { said Busy; return 1; }
  echo "$all" | crowded "$1" "$3" && { said Full; return 1; }
  case $1 in wisp2-maker-*) to= ;; *) to=$(promised) ;; esac; [ -z "$to" ] || [ "$to" = "$1" ] || echo "$all" | awk -v l="$1" '$1 == l { f = 1 } END { exit !f }' || { said Full; return 1; }
  return 0
}
placed() { # <lane> <token> <room>
  refused "$1" "$2" "$3" || return 1
  seen "$1"
  local left need
  left=$(life_left)
  [ -n "$left" ] || { echo "runner still starting: its life is not yet written" >&2; said Full; return 1; }
  need=${4:-$([ "$3" = whole ] && echo "${WHOLE_LEFT:-1800}" || echo "${SHARE_LEFT:-300}")}
  [ "$left" -ge "$need" ] || { echo "runner life short: ${left} s left, needs ${need} s" >&2; said Full; return 1; }
  [ "$(free_mb)" -ge "$FLOOR" ] || { swept; reclaimed "$1"; own_shed "$FLOOR"; [ "$(free_mb)" -ge "$FLOOR" ]; } || { echo "runner disk full: $(free_mb) MB free, needs ${FLOOR} MB" >&2; said Full; return 1; }
  [ "$(promised)" != "$1" ] || promise "$1" 0 > /dev/null
  held | awk -v l="$1" -v t="$2" '$1 == l && $4 == t { f = 1 } END { exit !f }' || placed_so given "$1" "$2" "$3"
  kept "$1" "$3" "$2"
}
# Whether a run of <lane> may begin: its place taken anew, since one that no run stood on in KEPT seconds ran out and may be
# another's by now, and then what began here would run beside it.
begins() { # <lane> <token> <room>
  [ ! -e "$W/short" ] || { echo "this runner stands down, its disk too full for a build: another gives $1 its place" >&2; return 1; }
  held | crowded "$1" "$3" && { echo "another lane has this runner by now: the place of $1 ran out" >&2; return 1; }
  [ "$2" = - ] || kept "$1" "$3" "$2"
}
# The run <run> live as <line> says, and the store its line is given named by the name that stands now: both in one step, under the
# lock a store is first made a link under, so no run goes on by the name that was.
goes_live() { # <run> <line>
  echo "$2" > "$W/live/$1"
  [ ! -L "$MACHINE" ] || sed -i.was "s|AVRA_MACHINE_STORE_DIR='$MACHINE'|AVRA_MACHINE_STORE_DIR='$(readlink "$MACHINE")'|" "$W/runs/$1/begin"
}
# The claims past KEPT gone. No client needs a longer one: a run takes its place anew as it begins, so one that comes later goes on
# where nobody else has the place, and is told at once where somebody has.
claims_ended() {
  local f at; for f in "$W"/claims/*/*; do
    [ -f "$f" ] || continue; read -r _ _ _ at < "$f"; case $at in '' | *[!0-9]*) at=0 ;; esac
    [ $(($(date +%s) - at)) -le "$KEPT" ] || find "$f" -delete
  done
}
# Whether this runner has too little disk for a build and nobody holds it: no run, no place given lately, and no compiler a landing
# proved here and may still put.
tight() { [ "$(free_mb)" -lt "$ROOMY" ] && [ -z "$(held)" ] && [ -z "$(find "$STORE/wisp2-build/" -maxdepth 1 -name 'put-*' -mmin -40 2>/dev/null)" ]; }
# Where that still holds, no more places are given here, so the runner ends itself.
stands_down() { tight || return 1; echo "$(date +%T) stands down: $(free_mb) MB free, too few for a build" >> "$W/boot.log"; touch "$W/short" "$W/leaving"; }
# What a place request is told, read-only, under the deciding lock, so a second round hears Busy before waiting on a run.
place_asked() { with_lock "$W/deciding.lock" "$SELF" check "$@"; }
# The compilers kept by key lie in the shared store, for the run whose own store is <dir> too: what it puts there another runner is
# handed, and what is handed here it finds. Nothing to do where it opens the shared one.
compilers_shared() { # <dir>
  local k=$1/wisp2-build; [ "$1" != "$STORE" ] && [ ! -L "$k" ] || return 0
  emptied "$k"; mkdir -p "$1" "$STORE/wisp2-build" && ln -sn "$(readlink -f "$STORE/wisp2-build")" "$k"
}
# The file <name> of what the official store keeps as <key>. The pack of a compiler that came here without one, as each from the pool
# does, is made as it is asked for.
store_get() { # <key> <name>
  local d=$STORE/wisp2-build/$1
  if [ "$2" = avra3.tgz ]; then kept_whole "$1"; else cat "$d/$2"; fi
}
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
if [ -z "$WARM_SWAPPING_SELF" ] && [ -e "$W/swapping" ]; then
  sw=0; while [ -e "$W/swapping" ] && [ "$sw" -lt 50 ]; do sleep 0.05; sw=$((sw + 1)); done; [ ! -e "$W/swapping" ] || exit 255
fi
# HOW MANY WORDS EACH VERB TAKES AFTER ITS NAME: a part of there.sh in a file of its own, read where its verbs begin. One given another
# count, or that is none of these, does nothing and ends by 2, so a word a newer client says is never dropped unheard.
counted() { # <verb> <words...>
  local n=$(($# - 1)) least most verbs
  while read -r least most verbs; do
    [[ " $verbs " == *" $1 "* ]] || continue
    [ "$n" -lt "$least" ] || [ "$n" -gt "$most" ] || return 0
    [ "$most" -lt 999 ] || most="any number of"
    [ "$least" = "$most" ] || least="$least to $most"
    echo "there.sh: $1 takes $least word(s), and was given $n" >&2; return 2
  done <<'END'
0 0 up tight stands-down stands_down roomy-asked tmp-left host protocol floor keeps settings free status pool-swept place-lines
0 0 trunk-first trunk_first store_first stores stores_looked
0 1 roomy roomy_held stop llvm-laid release-laid
1 1 answers-off cancel checked_own compiler compilers-shared ended files made own-down pack-up save store-have store-put took
1 1 store-based store_based trunk-headed trunk-left trunk_left trunk_later trunk_locked trunk_built release-made llvm-brought ahead-at ahead-awaited store-filled
1 2 answers-sent answers-up release-tried trunk trunk-make trunk-met
1 3 trunk_got trunk_claimed trunk-put trunk_put trunk-name trunk-name-of
2 2 changed_own goes_live leave level_own own-is promise promise_held take take_locked take_own
2 2 linked_beside store-clean store-get store-warm-take store-warm-restore
2 2 trunk-await trunk-more trunk-named trunk-ready trunk-soon
2 3 trunk_ready own-up store-beside store-install
2 999 cancel-named
3 3 begins check follow linked_line pack-down put_back set_by store_anew store-warm-save store-warm-save-key store-warm-save-locked
3 4 answers-down place
4 4 body trunk-ahead trunk_ahead
4 5 level level_locked
6 7 go go_own
END
  echo "there.sh: no verb of its is ${1:-named}" >&2; return 2
}

counted "$@" || exit 2
case $1 in
  up) [ ! -e "$W/ending" ] ;;
  # the stores first, and by a process that holds none of them
  roomy) unset WARM_OVER; { exec 8<&-; } 2>/dev/null; jobs_ended; with_lock "$W/stores.lock" "$SELF" stores_looked; with_lock "$W/deciding.lock" "$SELF" roomy_held "${2:-}" ;;
  tight) tight ;;
  stands-down) with_lock "$W/deciding.lock" "$SELF" stands_down ;;
  stands_down) stands_down ;;
  goes_live) goes_live "$2" "$3" ;;
  roomy-asked) ( exec nohup bash "$SELF" roomy asked ) > "$W/roomy.log" 2>&1 < /dev/null & echo asked ;;
  tmp-left) left_in_tmp ;;
  roomy_held) claims_ended; roomy "${2:-}"; echo "$(free_mb) MB free" ;;
  host) cat "$W/host_commit" 2>/dev/null ;;
  protocol) printf '%s\n' "$HOST_PROTOCOL" ;;
  floor) echo "$FLOOR" ;;
  keeps) echo "$KEEPS" ;;
  settings) echo "$SETTINGS" ;;
  free) free_mb ;;
  status)
    left=$(life_left)
    echo "{\"lanes\":[$(held | awk '!s[$1]++ { printf "%s{\"lane\":\"%s\",\"room\":\"%s\",\"run\":\"%s\"}", (n++ ? "," : ""), $1, $2, $3 }')],\"free_mb\":$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 0),\"disk_mb\":$(free_mb),\"floor_mb\":$FLOOR,\"load\":\"$(cut -d' ' -f1 /proc/loadavg 2>/dev/null)\",\"left_s\":${left:-null},\"idle_s\":$([ -e "$W/used" ] && echo $(($(date +%s) - $(stat -c %Y "$W/used"))) || echo null),\"leaving\":$([ -e "$W/leaving" ] && echo true || echo false),\"promised\":\"$(promised)\",\"core\":\"$(awk '/^CPU part/ { print $4; exit }' /proc/cpuinfo 2>/dev/null)\",\"sweeps\":$(pgrep -f -- "avra3 --collect-aside" > /dev/null && echo true || echo false)}" ;;
  level) [ ! -e "$W/ending" ] || exit 255; seen "$2"; laid; place_asked "$2" "$4" "$5" || exit 0; run_held "$2" "$SELF" level_locked "$2" "$3" "$4" "$5" "${6:-}" ;;
  level_locked) claimed "$2" "$4" "$5" "${6:-}" || exit 0; touch "$W/used"; lane_held "$2" "$SELF" level_own "$2" "$3" ;;
  level_own) d=$LANES/$2; seen "$2"
    # a lane new here starts as a copy of the tree the saved disk holds
    [ -d "$d" ] || { echo "no tree of this lane stood here" >&2; mkdir -p "$d"; [ ! -f "$FIRST/.warm-list" ] || { (cd "$FIRST" && cut -d' ' -f2- .warm-list | tar cf - -T - 2>/dev/null) | tar xf - -C "$d"; cp "$FIRST/.warm-list" "$d/"; }; }
    cd "$d" && unsettled && mended && { [ ! -f .warm-list ] || one_each < .warm-list > .warm-next && mv .warm-next .warm-list; } && touch .warm-list
    # always what is held, never a name: the list becomes what is held, so a file the client no longer has is pruned and
    # one that drifted is sent again
    holding | one_each > .warm-next && mv .warm-next .warm-list && recorded && pruned && jq -Rnc '{tag:"Differs",files:[inputs]}' .warm-list ;;
  place) shift; placed "$@" ;;
  check) shift; refused "$@" ;;
  begins) shift; begins "$@" ;;
  set_by|put_back) "$1" "$2" "$3" "$4" ;;
  store-have) d="$STORE/wisp2-build/$2"; [ -x "$d/avra3" ] && { touch "$d"; echo yes; } || echo no ;;
  store-install) k=$2; if [ -n "$4" ]; then dest="$LANES/$3/$4"; else dest=$3; fi; src="$STORE/wisp2-build/$k/avra3"; [ -x "$src" ] || exit 0; mkdir -p "$(dirname "$dest")"; cp -p "$src" "$dest.next" && chmod +x "$dest.next" && mv "$dest.next" "$dest" && rm -f "${dest}.stamp" && touch "$STORE/wisp2-build/$k" && echo yes ;;
  store-put) store_put "$2" ;;
  compilers-shared) compilers_shared "$2" ;;
  own-up) own_up "$2" "$3" "${4:-}" ;;
  own-is) own_is "$2" "$3" ;;
  answers-up|answers-sent) answers_${1#*-} "$2" "${3:-}" ;;
  pack-up) pack_up "$2" ;;
  pack-down) pack_down "$2" "$3" "$4" ;;
  answers-off) answers_off "$2" ;;
  answers-down) answers_down "$2" "$3" "$4" "${5:-}" ;;
  pool-swept) pool_swept ;;
  own-down) own_down "$2" ;;
  store-clean) rm -f "$LANES/$2/$3" ;;
  store-warm-save) k=$2; sw=$3; fmt=$4; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) exit 0 ;; esac; mkdir -p "$o" || exit 1; with_lock "${s}.lock" "$SELF" store-warm-save-key "$k" "$sw" "$fmt" ;;
  store-warm-save-key) k=$2; sw=$3; fmt=$4; d=$STORE/wisp2-build/$k; mkdir -p "$d" || exit 1; with_lock "$d/.save.lock" "$SELF" store-warm-save-locked "$k" "$sw" "$fmt" ;;
  store-warm-save-locked) k=$2; sw=$3; fmt=$4; d=$STORE/wisp2-build/$k; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) exit 0 ;; esac; rm -f "$d"/store.tgz.next.* "$d"/store.format.next.*; [ -d "$s" ] || exit 0; t="$d/store.tgz.next.$$"; f="$d/store.format.next.$$"; rm -f "$t" "$f"; if printf '%s\n' "$fmt" > "$f" && (cd "$s" && find . ! -type d -links 1 ! -name beside ! -path ./wisp2-build -print0 | tar czf "$t" --null -T -) && mv "$f" "$d/store.format" && mv "$t" "$d/store.tgz"; then :; else rm -f "$t" "$f"; exit 1; fi ;;
  store-get) store_get "$2" "$3" ;;
  store-warm-take) k=$2; sw=$3; o=$(own_dir x "$sw"); case $sw in own:*) s=$o/store ;; *) cat > /dev/null; exit 0 ;; esac; parent=$(dirname "$s"); mkdir -p "$parent" || exit 1; with_lock "${s}.lock" "$SELF" store-warm-restore "$k" "$sw" ;;
  store-warm-restore) k=$2; sw=$3; o=$(own_dir x "$sw"); s=$o/store; rm -rf "${s}.next."* "${s}.old."*; t="${s}.next.$$"; old="${s}.old.$$"; mkdir -p "$t" || exit 1; if tar xzf - -C "$t"; then [ ! -d "$s" ] || mv "$s" "$old"; if mv "$t" "$s"; then rm -rf "$old"; else { [ ! -e "$s" ] && [ -d "$old" ] && mv "$old" "$s"; }; rm -rf "$t"; exit 1; fi; else rm -rf "$t"; exit 1; fi ;;
  trunk) asks_for "$2" "${3:-}"; trunk_state "$2" "${3:-}"; trunk_topped "$2" ;;
  trunk-put) trunk_held .build.lock "$SELF" trunk_put "$2" ${3:+"$(readlink -f "$3")"} ${4:+"$4"} ;;
  trunk_put) trunk_put "$2" "${3:-}" "${4:-}" ;;
  trunk-ready | trunk-more) trunk_held .build.lock "$SELF" trunk_ready "$2" "$(readlink -f "$3")" $([ "$1" = trunk-more ] || echo apart) && { [ "$1" = trunk-ready ] || trunk_name "$2"; } ;;
  trunk_ready) trunk_ready "$2" "$3" "${4:-}" ;;
  trunk-name | trunk-name-of) trunk_name "$2" "${3:-}" "${4:-}" ;;
  trunk-named) trunk_named "$2" "$3" ;; trunk-headed) headed "$2" ;; release-tried) release_tried "$2" "${3:-}" ;; release-laid) release_laid "${2:-}" ;; release-made) release_made "$2" ;; llvm-laid) llvm_laid "${2:-}" ;;
  trunk-ahead) with_lock "$4/ahead.lock" "$SELF" trunk_ahead "$2" "$3" "$4" "$5" ;;
  trunk_ahead) trunk_ahead "$2" "$3" "$4" "$5" ;;
  store-beside) store_beside "$2" "$3" "${4:-}" ;;
  store-based) trunk_held .build.lock "$SELF" store_based "$2" ;;
  store_based) store_based "$2" ;;
  trunk-left | trunk_left) trunk_left "$2" ;;
  ahead-at) ahead_at "$STORE/wisp2-build/$2" ;;
  ahead-awaited) ahead_awaited "$2" ;; llvm-brought) llvm_brought "$2" ;;
  trunk-soon) trunk_soon "$2" "$3" ;;
  trunk-first) trunk_held .build.lock "$SELF" trunk_first ;;
  trunk_first) trunk_first ;;
  trunk_later) trunk_held .build.lock "$SELF" trunk_got "$2" ;;
  trunk_got) trunk_got "$2" "${3:-}" "${4:-}" ;;
  trunk-make) case $(trunk_head "$2") in Missing) trunk_held .claim.lock "$SELF" trunk_claimed "$2" "${3:-}" ;; *) cat > /dev/null; trunk_state "$2" ;; esac ;;
  trunk-met) trunk_held .claim.lock "$SELF" trunk_claimed "$2" met "${3:-}" ;;
  trunk_claimed) trunk_claimed "$2" "${3:-}" "${4:-}" ;;
  store-filled) mkdir -p "$TEMP/filled"; store_filled store-filled "$2" "$STORE" "$TEMP/filled" ;;
  linked_beside) linked_beside "$2" "$3" ;;
  linked_line) linked_line "$2" "$3" "$4" ;;
  store_anew) store_anew "$2" "$3" "$4" ;;
  stores) with_lock "$W/stores.lock" "$SELF" stores_looked ;;
  stores_looked) stores_looked ;;
  store_first) store_first ;;
  trunk-await) trunk_awaited "$3"; trunk_state "$2" "$3" ;;
  compiler) compiler_id "$2" ;;
  trunk_locked) trunk_locked "$2" ;;
  trunk_built) trunk_built "$2" ;;
  take) laid; run_held "$2" "$SELF" take_locked "$2" "$3" ;;
  take_locked) lane_held "$2" "$SELF" take_own "$2" "$3" ;;
  take_own) cd "$LANES/$2" || exit 1; seen "$2"; unsettled
    find . -maxdepth 1 \( -name .warm-change -o -name .warm-meta \) -delete && mv .warm-list .warm-was && tar xf - || exit 1
    grep '^-' .warm-change | cut -c2- | LC_ALL=C sort -u > .warm-gone; grep '^+' .warm-change | cut -c2- | LC_ALL=C sort -u > .warm-new
    comm -23 <(cut -d' ' -f2- .warm-gone | LC_ALL=C sort -u) <(cut -d' ' -f2- .warm-new | LC_ALL=C sort -u) | perl -ne 'chomp; unlink; while (s{/[^/]*$}{}) { rmdir or last }'
    { LC_ALL=C sort -u .warm-was | comm -23 - .warm-gone; cat .warm-new; } | one_each > .warm-next && mv .warm-next .warm-list
    hashed > .warm-next; bad=$(LC_ALL=C sort -u .warm-list | comm -23 - <(LC_ALL=C sort -u .warm-next)); mv .warm-next .warm-list && recorded "$3" && find . -maxdepth 1 -name .warm-was -delete
    pruned; [ -z "$bad" ] || { unsent_told "$(echo "$bad" | cut -d' ' -f2-)" >&2; exit 1; }; LC_ALL=C sort -u .warm-list | git hash-object --stdin ;;
  # 3 where the tree the run stood in is gone, which is no change of the run's
  changed_own) cd "$LANES/$2" 2>/dev/null && [ -s .warm-list ] || exit 3; unsettled; [ "$(lost_told | wc -l)" -lt "$(wc -l < .warm-list)" ] || exit 3; changed "$3" ;;
  checked_own) cd "$LANES/$2" || { echo "the lane tree cannot be entered"; exit 1; }; unsettled
    if [ -f .warm-list ] && grep -q ' wisp-bin-' .warm-list; then grep -v ' wisp-bin-' .warm-list > "$W/.warm-next.$$" && mv "$W/.warm-next.$$" .warm-list; fi
    lost_told; [ -s .warm-meta ] && [ -s .warm-list ] || exit 0
    awk 'FILENAME == ARGV[1] { if ($0 ~ /^@tip /) next; p = $0; sub(/^[^ ]* [^ ]* [^ ]* [^ ]* /, "", p); seen[p] = 1; next } { p = $0; sub(/^[^ ]* /, "", p) } p in seen' .warm-meta .warm-list > "$W/.checked.$$"
    comm -23 <(LC_ALL=C sort -u "$W/.checked.$$") <(standing | LC_ALL=C sort -u) | cut -d' ' -f2-
    rm -f "$W/.checked.$$" ;;
  go) [ ! -e "$W/ending" ] || exit 255
    shift; r=$W/runs/$2; mkdir -p "$r"; cat > "$r/in"; echo "$1 $4 $6 ${7:-shared}" > "$r/asked"; tmp_looked
    run_held "$1" "$SELF" go_own "$@" ;;
  go_own) [ ! -e "$W/ending" ] || exit 255
    [ ! -f "$W/runs/$3/stopped" ] || { echo 143 > "$W/runs/$3/status"; exit 143; }
    with_lock "$W/deciding.lock" "$SELF" begins "$2" "$7" "$5" || exit 255
    seen "$2"
    r=$W/runs/$3; mkdir -p "$r" "$W/live" "$LANES/$2/$4"; : > "$r/out"; : > "$r/err"; echo "$6" | base64 -d > "$r/line"
    bad=$(lane_held "$2" "$SELF" checked_own "$2") || bad="the lane's list cannot be read"
    if [ -n "$bad" ]; then unsent_told "$bad" | tee "$r/err"; echo 2 > "$r/status"; exit 2; fi
    equipped "$2"; able "$2" || exit 255
    case ${8:-shared} in shared|own|own:[0-9a-z]*) ;; *) echo "remote: no store \`$8\`" > "$r/err"; exit 2 ;; esac
    restored "$2"
    o=$(own_dir "$3" "${8:-shared}"); [ -z "$o" ] || { mkdir -p "$o/store" "$o/cache"; touch "$o"; }
    case ${8:-} in own:beside-*) begun_beside "$o" "$2" ;; own:line-*) begun_line "$o" "$2" ;; esac
    for k in "$W/own" "$W/caught"; do [ ! -d "$k" ] || find "$k" -mindepth 1 -maxdepth 1 -type d -mmin +$OWN_MINUTES | while read -r d; do emptied "$d"; done; done
    stale_stores
    id=$(compiler_id "$2" 2> "$r/err") || { cat "$r/err" >&2; echo 2 > "$r/status"; exit 2; }; caches_by "$2" "$id" "$o"
    if lays_tree; then at=$TREE; else at=$LANES/$2; fi
    cat > "$r/begin" <<B
[ ! -f "$r/stopped" ] || exit 143; unset WARM_OVER
export HOME=$HOME TMPDIR=$TEMP/$3 AVRA_STD=$at/packages USER=$(id -un); mkdir -p "\$TMPDIR"
$SETTINGS
[ ! -d /w/lld ] || export LLD_PREFIX=/w/lld
[ ! -f "$at/tools/toolchain.env" ] || . "$at/tools/toolchain.env"
$([ -z "$o" ] || printf 'export AVRA_MACHINE_STORE_DIR="%s" AVRA_CACHE_DIR="%s"; WARM_LANES="%s" bash "%s" set_by "%s" "%s" "%s"' "$o/store" "$o/cache" "$LANES" "$SELF" "$2" "$3" "$o")
# the compilers the disk holds, behind the ones this lane built
export PATH="$at/build:$at/.warm-bin:\$PATH"
$(unswept "${8:-shared}" "$o")
cd "$at/$4" || exit 2
bash "$r/line"; s=\$?
$([ -z "$o" ] || printf 'WARM_LANES="%s" bash "%s" put_back "%s" "%s" "%s"' "$LANES" "$SELF" "$2" "$3" "$o")
grep -qs "^oom_kill [1-9]" "/sys/fs/cgroup\$(cut -d: -f3 /proc/self/cgroup 2>/dev/null)/memory.events" && echo "remote: stopped for passing the memory a lane may hold; --whole gives it a runner of its own" >&2
[ \$s = 0 ] || ! df -Pm . / | awk 'NR > 1 && \$4 < 256 { f = 1 } END { exit !f }' || echo "remote: this runner's disk is full, which may be why" >&2
[ ! -e "$W/torn" ] || echo "remote: this runner's disk lost a write, so what this run read or made may be wrong: run it again, another runner takes it" >&2
exit \$s
B
    # what the lane's runs before this made was asked for as they ended
    find "$W/runs" -path "*/$2-*/files.tar" -delete
    with_lock "$W/deciding.lock" "$SELF" goes_live "$3" "$2 $5 $7 ${8:-shared}"; kept "$2" "$5" "$7"; placed_so begun "$2" "$7" "$3"
    set -m; bash "$0" body "$3" "$5" "$2" "$7" > /dev/null 2>&1 < /dev/null & echo $! > "$r/pid.next"; mv "$r/pid.next" "$r/pid"
    exec bash "$0" follow "$3" out 0 ;;
  body) r=$W/runs/$2; m="MemoryMax=7G"; s="MemorySwapMax=3G"; [ "$3" = share ] || { m="MemoryMax=15G"; s="MemorySwapMax=24G"; }
    # what came meanwhile is given to the lane, and the caches another compiler wrote let go, as `go` did before
    trunk_awaited "$4" "$(cut -d' ' -f4 "$W/live/$2")"; cmp -s "$(given "$4")" "$LANES/$4/.warm-bin/avra3" || { equipped "$4"; id=$(compiler_id "$4") && caches_by "$4" "$id" "$(own_dir "$2" "$(cut -d' ' -f4 "$W/live/$2")")"; }
    given_said > "$r/err"; [ "$3" = share ] || jobs_ended all
    free_mb > "$r/free"; while sleep 5 && [ -e "$W/live/$2" ]; do free_mb >> "$r/free"; jobs_ended; own_lacking "$2"; done & looks=$!
    OWN_TMP=$TEMP/$2; mkdir -p "$OWN_TMP/$SHARED_TMP"; chmod 1777 "$OWN_TMP"; mkdir -p -m 700 "/tmp/$SHARED_TMP"
    if lays_tree; then at_tree "$LANES/$4" systemd-run --quiet --scope --collect --unit="$(unit_of "$2")" --uid="$(id -u)" --gid="$(id -g)" -p "$m" -p "$s" -p OOMPolicy=continue bash "$r/begin" > "$r/out" 2>> "$r/err" < "$r/in"; else bash "$r/begin" > "$r/out" 2>> "$r/err" < "$r/in"; fi
    echo $? > "$r/status.next"; kill "$looks"; free_mb >> "$r/free"; own_used "$2"; disowned "$2"; emptied "$TEMP/$2"; lane_held "$4" "$SELF" changed_own "$4" "$2"; c=$?
    [ $c = 0 ] || echo fault > "$r/fault"; [ $c != 3 ] || { unsent_told "it went as the run stood" >> "$r/err"; echo 2 > "$r/status.next"; }; mv "$r/status.next" "$r/status"
    [ "$5" = - ] || kept "$4" "$3" "$5"; placed_so ended "$4" "$5" "$2"; mv "$W/live/$2" "$W/last"; touch "$W/used"; own_shed "$ROOMY"; stores_seen ;;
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
  place-lines) cat "$W/places.log" 2>/dev/null ;;
  promise) with_lock "$W/deciding.lock" "$SELF" promise_held "$2" "$3" ;;
  promise_held) promise "$2" "$3" ;;
  took) awk 'NR == 1 { a = l = $1 } $1 < l { l = $1 } END { if (NR) print a - l }' "$W/runs/$2/free" ;;
  cancel | cancel-named) l=$2; shift 2
    [ $# -gt 0 ] || cleared "$l"
    for n; do for f in "$W/claims/$l/$n" "$W/claims/$l/$n"-*; do unclaimed "$l" "${f##*/}"; done; done
    # each is told to stop before the first is ended, whose end lets the next begin
    theirs=$(unended | while read -r r by _ t _; do ! is_called "$r" "$by" "$t" "$l" "$@" || { : > "$W/runs/$r/stopped"; echo "$r"; }; done)
    for r in $theirs; do ended "$r"; echo "$r"; done ;;
  stop) h=$(held | awk -v l="${2:-}" '$1 != l { print $1 }' | sort -u | paste -sd' ' -); [ -z "$h" ] || { echo "$h"; exit 0; }; touch "$W/ending" "$W/down"; while kill -0 "$(cat "$W/sshd.pid")" 2>/dev/null; do sleep 0.1; done ;;
  save) laid; rsync -a --delete --exclude="/.warm-bin" --filter="P /build/***" --filter="P /packages/*/build/***" "$LANES/$2/" "$FIRST/" || exit 1; find "$FIRST/build" -maxdepth 1 -name 'avra*' ! -name avra ! -name avra3 -delete; touch "$W/asked"; sleep 0.01; touch "$W/save"; tail -n 0 -f "$W/boot.log" & while [ -f "$W/save" ]; do sleep 0.2; done; kill $!; [ "$W/saved" -nt "$W/asked" ] ;;
esac
