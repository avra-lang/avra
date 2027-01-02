# boot.sh: what a held runner does, every part beside the others; each part's time goes to ~/warm/boot.log
W=$HOME/warm; mkdir -p "$W"; T0=$(date +%s%N)
# What a runner started with: the commit of the published host it booted from, beside the sshd host key.
stamped() { printf '%s\n' "${SHA:-}" > "$W/host_commit"; }
stamped
# How many seconds into its life this runner takes no more places: spread by name over fifty minutes (from 4 h 10 m to
# 5 h), so runners started in one wave leave one at a time instead of expiring in a wave of their own.
leaves_in() { echo $(( 15000 + $(printf %s "$1" | cksum | cut -d" " -f1) % 3000 )); }
# Its life is stamped first, before anything can reach it, so no ask ever reads a life not yet written.
BEGAN=$(date +%s); LEAVES_IN=$(leaves_in "$NAME"); END_IN=$(( LEAVES_IN + 2400 ))
echo "$BEGAN" > "$W/began.next" && mv "$W/began.next" "$W/began"
echo $(( BEGAN + LEAVES_IN )) > "$W/leaves_at.next" && mv "$W/leaves_at.next" "$W/leaves_at"
# A RUNNER APART, warm/x64-<name>, is of another processor than the pool's (warm.yml), begun by a client that names it, for one run, and ends after
# that: it takes nothing from the queue, and lays an empty disk, since the compilers of the pool and of the saved one cannot run on it,
# and keeps no room there for a swap file, since none is built on it.
is_apart() { case $NAME in warm/x64-*) ;; *) false ;; esac; }
# How long it stands idle, in seconds: one set aside for whoever looks an hour, and one apart, once its run is over, as long as what that
# made is brought home.
idles_for() { if [ -e "$W/kept" ]; then echo 3600; elif is_apart && [ -e "$W/last" ]; then echo 120; else echo "$IDLE"; fi; }
said() { echo "$(( ($(date +%s%N) - T0) / 1000000 )) ms $*" | tee -a "$W/boot.log"; }
api() { curl -fsS --retry 3 -H @<(echo "Authorization: Bearer $GH_TOKEN") -H "Accept: application/vnd.github+json" "$@"; }
# Known to every bash this one starts, so several run at once and none is handed the token another way.
export -f api
# THE QUEUE: work is asked for and claimed by git's own protocol, so no API is spent per run.
QURL="https://github.com/$REPO"
qgit() { GIT_TERMINAL_PROMPT=0 git --git-dir="$W/q.git" -c credential.helper= -c credential.helper='!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f' "$@"; }
queue_up() { mkdir -p "$W/q.git"; [ -d "$W/q.git/objects" ] || git init -q --bare "$W/q.git"; }
# The requests under warmq/ in the order they are taken: those that have a client made first, since a row waits for each.
asked_in_line() { awk '$2 ~ /^refs\/heads\/warmq\// { sub(/^refs\/heads\/warmq\//, "", $2); print ($2 !~ /^wisp2-maker-/), $2 }' "$W/q.next" | sort -s -k1,1 | cut -d' ' -f2; }
# A request under warmq/ is taken by the first runner that asks, which reserves the place and writes its name under warmc/.
pull_work() {
  ! is_apart || return 0
  [ ! -e "$W/leaving" ] && [ ! -e "$W/ending" ] && [ ! -e "$W/down" ] && [ ! -e "$W/save" ] || return 0
  queue_up
  qgit ls-remote --heads "$QURL" 'refs/heads/warmq/*' 'refs/heads/warmc/*' > "$W/q.next" 2>/dev/null || return 0
  grep -q 'refs/heads/warmq/' "$W/q.next" || return 0
  awk '$2 ~ /^refs\/heads\/warmc\// { sub(/^refs\/heads\/warmc\//, "", $2); print $2 }' "$W/q.next" > "$W/q.claimed"
  me=${NAME#warm/}
  asked_in_line | while read -r key; do
    grep -qxF "$key" "$W/q.claimed" && continue
    lane=${key%%/*}; rest=${key#*/}; room=${rest%%/*}; rest=${rest#*/}; token=${rest%%/*}
    told=$(bash "$W/there.sh" level "$lane" 0 "$token" "$room" 2>/dev/null) || continue
    case "$told" in '{"tag":"Same"}'|'{"tag":"Differs"'*) ;; *) continue ;; esac
    t=$(printf '' | git --git-dir="$W/q.git" mktree 2>/dev/null) || { bash "$W/there.sh" leave "$lane" "$token" >/dev/null 2>&1; continue; }
    c=$(GIT_AUTHOR_NAME=warm GIT_AUTHOR_EMAIL=warm@localhost GIT_COMMITTER_NAME=warm GIT_COMMITTER_EMAIL=warm@localhost \
      qgit commit-tree "$t" -m "$me" 2>/dev/null) || { bash "$W/there.sh" leave "$lane" "$token" >/dev/null 2>&1; continue; }
    if ! qgit push -q "$QURL" "$c:refs/heads/warmc/$key" >/dev/null 2>&1; then
      bash "$W/there.sh" leave "$lane" "$token" >/dev/null 2>&1
    fi
  done
}
# Whether the runner goes on: no save or ending in flight.
host_stays() { [ ! -e "$W/ending" ] && [ ! -e "$W/down" ] && [ ! -e "$W/leaving" ] && [ ! -e "$W/save" ]; }
# Whether it is between runs too: no live run, no place claimed for one about to begin.
host_idle() {
  host_stays || return 1
  [ -z "$(ls "$W"/live 2>/dev/null)" ] || return 1
  for f in "$W"/claims/*/*; do
    [ -f "$f" ] || continue
    read -r _ _ _ at < "$f"; case $at in '' | *[!0-9]*) continue ;; esac
    [ $(( $(date +%s) - at )) -le 120 ] && return 1
  done
  return 0
}
# The protocol the there.sh at <file> speaks, whatever swap is on its way.
host_speaks() { WARM_SWAPPING_SELF=1 bash "$1" protocol 2>/dev/null | tr -d '[:space:]'; }

# A standing runner's scripts renewed from the commit published as warm-runner, checked before any is swapped. Each version of there.sh
# stands in a folder of its own and the one called is a link, moved at once: a run ends by the version it began by, so a busy runner is
# renewed too. Only where the two versions speak different protocols does it wait until nothing runs.
host_refresh() {
  host_stays || return 0
  queue_up
  local new T
  new=$(qgit ls-remote "$QURL" "refs/heads/warm-runner" 2>/dev/null | awk 'NR==1{print $1}')
  [ -n "$new" ] && [ "$new" != "$(cat "$W/host_commit" 2>/dev/null)" ] || return 0
  qgit fetch -q "$QURL" "+refs/heads/warm-runner:refs/heads/warm-runner" 2>/dev/null || return 0
  T=$(mktemp -d "$W/host.XXXXXX") || return 0
  host_renewed "$new" "$T"
  find "$T" -delete
}
host_renewed() { # <commit> <folder>
  local new=$1 T=$2 f why= apart=
  for f in boot.sh there.sh disk.sh PACK; do qgit show "${new}:${f}" > "$T/$f" 2>/dev/null || return 0; done
  if ! bash -n "$T/boot.sh" "$T/there.sh" "$T/disk.sh" 2>/dev/null; then why="its scripts did not parse"
  else
    case $(host_speaks "$T/there.sh") in '' | *[!0-9]*) why="there.sh does not answer a protocol number" ;; esac
    [ -n "$why" ] || WARM_SWAPPING_SELF=1 bash "$T/there.sh" up >/dev/null 2>&1 || why="there.sh up refused"
    [ -n "$why" ] || awk 'NF==2 && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+/{yes=1} END{exit !yes}' "$T/PACK" || why="PACK is not a saved-disk pointer"
  fi
  [ -z "$why" ] || { said "host ${new:0:10}: $why, kept $(cut -c1-10 "$W/host_commit" 2>/dev/null)"; return 0; }
  if [ "$(host_speaks "$T/there.sh")" != "$(host_speaks "$W/there.sh")" ]; then
    # what is called meanwhile waits for the swap
    host_idle && mkdir "$W/swapping" 2>/dev/null || return 0
    apart=1
  fi
  if { [ -z "$apart" ] || host_idle; } && mkdir -p "$W/host" &&
    { [ -d "$W/host/$new" ] || { mkdir "$T/one" && mv "$T/there.sh" "$T/one/" && mv "$T/one" "$W/host/$new"; }; } &&
    ln -s "host/$new/there.sh" "$T/link" && mv -f "$T/link" "$W/there.sh" && mv -f "$T/disk.sh" "$T/PACK" "$T/boot.sh" "$W/"; then
    printf '%s\n' "$new" > "$W/host_commit"; said "host refreshed in place to ${new:0:10}"
  fi
  [ -z "$apart" ] || find "$W/swapping" -delete
}
said "start, $(nproc) cores, $(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo) MB, $(df -Pm / | awk 'NR==2{print $4}') MB of disk free"
# The least MB of free disk a runner serves with, as `there.sh` says it; one under it once no run is live lets go of what it can,
# and where that is too little takes no more places and ends, so a fresh runner of the same name returns with its room back.
FLOOR=$(bash "$W/there.sh" floor)
LANES=${WARM_LANES:-/w/lanes}
free_mb() { bash "$W/there.sh" free; }
# Whether the runner goes on: a disk under FLOOR with no run live marks it short, taking no more places, and it ends once no
# place is claimed for a run about to begin (a claim older than the 120 s `there.sh` holds it for stands ignored, as there).
serving() {
  if [ ! -e "$W/short" ] && [ -z "$(ls "$W"/live 2>/dev/null)" ]; then
    left=$(free_mb)
    [ -z "$left" ] || [ "$left" -ge "$FLOOR" ] || { bash "$W/there.sh" roomy > "$W/roomy.log" 2>&1; left=$(free_mb); }
    [ -z "$left" ] || [ "$left" -ge "$FLOOR" ] || { said "its disk is short"; touch "$W/short" "$W/leaving"; }
  fi
  [ ! -e "$W/short" ] && return 0
  [ -n "$(ls "$W"/live 2>/dev/null)" ] && return 0
  for f in "$W"/claims/*/*; do
    [ -f "$f" ] || continue
    read -r _ _ _ at < "$f"; case $at in '' | *[!0-9]*) continue ;; esac
    [ $(( $(date +%s) - at )) -le 120 ] && return 0
  done
  return 1
}

# A runner with no run makes room before it is asked for it, looked at once in five minutes, beside the loop.
roomier() {
  [ $(( $(date +%s) - $(cat "$W/roomier" 2>/dev/null || echo 0) )) -ge 300 ] || return 0
  date +%s > "$W/roomier"; stood_down > "$W/roomy.log" 2>&1 &
}
# Room made, and where that leaves too little for a build and nobody holds this runner, it stands down, if few others do.
stood_down() {
  bash "$W/there.sh" roomy; bash "$W/there.sh" tight && down_taken || return 0
  bash "$W/there.sh" stands-down || down_over
}
# OF ALL THE RUNNERS AT MOST DOWN_MOST STAND DOWN AT ONCE, those that end by their age or a torn disk counted. Each has a name of that
# many under warmd/, which one push alone can take, until the runner started in its place is up, or for DOWN_S seconds where none is.
DOWN_MOST=4; DOWN_S=900
downs() { queue_up; qgit fetch -q --prune "$QURL" "+refs/heads/warmd/*:refs/heads/warmd/*" 2>/dev/null; }
down_taken() {
  local n c old at; downs || return 1
  ! qgit for-each-ref --format='%(subject)' refs/heads/warmd | grep -qxF "$NAME" || return 0
  c=$(GIT_AUTHOR_NAME=warm GIT_AUTHOR_EMAIL=warm@localhost GIT_COMMITTER_NAME=warm GIT_COMMITTER_EMAIL=warm@localhost \
    qgit commit-tree "$(printf '' | qgit mktree)" -m "$NAME") || return 1
  for n in $(seq 1 $DOWN_MOST); do
    read -r old at <<< "$(qgit for-each-ref --format='%(objectname) %(committerdate:unix)' "refs/heads/warmd/$n")"
    [ -z "$old" ] || [ $(( $(date +%s) - at )) -gt "$DOWN_S" ] || continue
    qgit push -q --force-with-lease="refs/heads/warmd/$n:$old" "$QURL" "$c:refs/heads/warmd/$n" 2>/dev/null && return 0
  done
  return 1
}
# What this runner's name still has of them let go.
down_over() {
  local r of; downs || return 0
  qgit for-each-ref --format='%(refname) %(subject)' refs/heads/warmd | while read -r r of; do [ "$of" != "$NAME" ] || qgit push -q "$QURL" ":$r" 2>/dev/null; done
}

sshd_up() {
  mkdir -p ~/.ssh && echo "$PUB" > "$W/authorized" && chmod 600 "$W/authorized"
  (umask 077; printf '%s\n' "$WARM_HOST_KEY" > "$W/host")
  printf '%s\n' "Port 2222" "ListenAddress 127.0.0.1" "HostKey $W/host" "AuthorizedKeysFile $W/authorized" "PidFile $W/sshd.pid" \
    "PasswordAuthentication no" "KbdInteractiveAuthentication no" "UsePAM no" "StrictModes no" "MaxSessions 256" "MaxStartups 100:30:300" \
    "AcceptEnv AVRA_*" "Subsystem sftp internal-sftp" > "$W/sshd.conf"
  command -v /usr/sbin/sshd >/dev/null || sudo apt-get install -y -qq openssh-server >/dev/null
  sudo mkdir -p /run/sshd; /usr/sbin/sshd -f "$W/sshd.conf" -E "$W/sshd.log"; said sshd
}
# THE WAY IN: a peer-to-peer pipe whose address is a key both sides work out from the pack's and this runner's name,
# so nothing is registered, and none runs out. What passes is ssh's, sealed by the host's own key.
PIPE=0.40.4
# The sha256 of its program for the processor <machine>; it fails for one it is not had for.
pipe_sum() { case $1 in aarch64) echo 71da64f13fec9f429626ea42df36d91fbed3b3b8e8dedd4038f41661d0eed9d7 ;; x86_64) echo 579cca9f0a52fe5ffff4e5872afa70c5d7c35f9400e271d5fdfc2f2eb0799d46 ;; *) false ;; esac; }
pipe_up() {
  local m; m=$(uname -m)
  curl -fsSL --retry 3 "https://github.com/n0-computer/dumbpipe/releases/download/v$PIPE/dumbpipe-v$PIPE-linux-$m.tar.gz" -o "$W/pipe.tar.gz" &&
    echo "$(pipe_sum "$m")  $W/pipe.tar.gz" | sha256sum -c --quiet && tar xzf "$W/pipe.tar.gz" -C "$W" || { said "no pipe: its program did not come whole"; return 1; }
  IROH_SECRET=$(printf '%s\n%s' "$WARM_PACK_KEY" "$(echo "$NAME" | cut -d/ -f2)" | sha256sum | cut -d' ' -f1) "$W/dumbpipe" listen-tcp --host 127.0.0.1:2222 > "$W/pipe.log" 2>&1 & echo $! > "$W/pipe.pid"
  said pipe
}
# THE PACK: /w's own disk as a runner left it, in parts under the pack's key (disk.sh); a command waits for `ready`
enc() { openssl enc "$@" -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY; }
pack_laid() {
  ! is_apart || { WARM_SWAP_MB=0 bash "$W/disk.sh" lay /dev/null && touch "$W/ready"; said "an empty disk laid, $(free_mb) MB free"; return; }
  bash "$W/disk.sh" lay "$W/PACK" || { said "the saved disk was not laid: an empty one"; sudo umount /w; sudo losetup -d /dev/loop7; find /pack -name disk.img -delete; bash "$W/disk.sh" lay /dev/null; }
  touch "$W/ready"
  ( bash "$W/there.sh" trunk-first > "$W/first.log" 2>&1; said "the pool's root: $(cat /w/trunk/current/laid.log "$W/first.log" 2>/dev/null | tail -n 1)"
    # its list takes some six calls of the thousand an hour all runners have together, so of many that start at once few read it
    [ $((RANDOM % 10)) != 0 ] || bash "$W/there.sh" pool-swept 2>&1 | while read -r l; do said "the pool: $l"; done ) &
  said "disk laid, $(du -sm /pack/disk.img | cut -f1) MB"
}
# Of `<asset> <save>.<part>` lines, the assets no start will read: all but those of the save PACK names, <1>, and the four
# before it. One newer than PACK's never went up whole.
past() { awk -v cur="$1" '{ split($2, p, "."); id[NR] = $1; v[NR] = p[1]; if (p[1] <= cur && !seen[p[1]]++) at[++n] = p[1] }
  END { for (i = 1; i <= n; i++) { newer = 0; for (j = 1; j <= n; j++) newer += at[j] > at[i]; if (newer < 5) keep[at[i]] = 1 }
    if (keep[cur]) for (i = 1; i <= NR; i++) if (!keep[v[i]]) print id[i] }'; }
# Those assets gone, before a save adds its own: a release holds 1000.
pruned() {
  for p in 1 2 3 4 5 6 7 8 9 10; do api "https://api.github.com/repos/$REPO/releases/$1/assets?per_page=100&page=$p" | jq -r '.[] | "\(.id) \(.name)"'; done | past "$2" |
    xargs -r -P 4 -L 1 bash -c 'api -X DELETE "https://api.github.com/repos/$REPO/releases/assets/$0"' || said "save: an old part stands still"
}
# Each part in <dir> put in the release <id> as the save <v>'s, eight at a time. It fails where one did not go up.
parts_up() { # <dir> <id> <v>
  ls "$1" | id=$2 v=$3 from=$1 xargs -P 8 -L 1 bash -c 'api --retry-all-errors --max-time 120 -H "Content-Type: application/octet-stream" --data-binary "@$from/$0" "https://uploads.github.com/repos/$REPO/releases/$id/assets?name=$v.$0" >/dev/null'
}
# Whether a lane has a run here or a place held for one about to begin.
in_use() { for f in "$W"/live/*; do [ ! -f "$f" ] || [ "$(cut -d' ' -f1 "$f")" != "$1" ] || return 0; done
  for f in "$W"/claims/*/*; do [ ! -f "$f" ] || { read -r l _ _ _ < "$f"; [ "$l" != "$1" ] || return 0; }; done
  return 1
}
# What a save keeps of the disk: the tree a lane starts as, every store and cache a compiler keeps its answers in,
# and the trunk's compilers; never a lane's own tree or a run's temporary files. A lane with a run or a place keeps its
# tree, and while a run is live the stores stand as they are. The stores are never pruned: a fresh runner that lost their
# answers compiles every spec cold (avra-drer.32).
kept_only() {
  LANES=${WARM_LANES:-/w/lanes}; TEMP=${LANES%/*}/tmp
  for d in "$LANES"/*; do [ ! -e "$d" ] || in_use "${d##*/}" || find "$d" -delete 2>/dev/null; done
  for t in "$TEMP"/*; do [ ! -e "$t" ] || [ -f "$W/live/${t##*/}" ] || find "$t" -delete 2>/dev/null; done
}
# The most MB a saved disk holds: every later start waits for what it lays.
MOST=12288
# THE PACK IS NOT PUBLISHED UNTIL IT BOOTS AND ANSWERS FOR ITSELF (avra-drer.60): a candidate is laid on one runner of its
# own, named warm/validate-<v>-<n>, which checks its compilers' architecture and its trees, and
# writes ok or bad to warmv/<v>; only an ok lets warm-runner's PACK pointer move.
runner_machine() { case $(uname -m) in aarch64|arm64) echo 183 ;; x86_64|amd64) echo 62 ;; armv7l) echo 40 ;; *) echo 0 ;; esac; }
# What is wrong with the ELF program <path> for machine <want>, empty where it is whole.
elf_problem() {
  f=$1; want=$2
  [ -f "$f" ] || { echo "missing $f"; return; }
  [ -x "$f" ] || { echo "$f is not executable"; return; }
  read -r -a b <<< "$(od -An -tu1 -N20 "$f" 2>/dev/null | tr '\n' ' ')"
  [ "${#b[@]}" -ge 20 ] || { echo "$f is not a whole ELF header"; return; }
  [ "${b[0]}" = 127 ] && [ "${b[1]}" = 69 ] && [ "${b[2]}" = 76 ] && [ "${b[3]}" = 70 ] || { echo "$f is not an ELF program"; return; }
  [ "${b[4]}" = 2 ] || { echo "$f is not a 64-bit ELF program"; return; }
  m=$(( b[18] + 256 * b[19] ))
  [ "$m" = "$want" ] || echo "$f is built for machine $m, and this runner is $want"
}
# What is wrong with the tree <dir> and its list of files, empty where it is whole. `.warm-change` stands after every
# finished take; only `.warm-was` or `.warm-tx` mark one cut short. Each path is hashed as git hashes it: a file by its
# bytes, a link by the path it names, never followed.
tree_problem() {
  d=$1; label=$2
  [ -d "$d" ] || { echo "$label is missing"; return; }
  [ -d "$d/packages" ] || echo "$label holds no packages directory"
  [ ! -e "$d/.warm-was" ] && [ ! -e "$d/.warm-tx" ] || echo "$label holds a half-applied change"
  [ -f "$d/.warm-list" ] || { echo "$label holds no file list"; return; }
  (cd "$d" && perl -MDigest::SHA=sha1_hex -ne '
    chomp; my ($h, $p) = split / /, $_, 2; next unless defined $p;
    if (-l $p) { my $t = readlink $p; $b = defined $t ? $t : "" }
    elsif (-f _) { open my $f, "<:raw", $p or next; local $/; $b = <$f> // "" }
    else { print "is missing $p\n"; exit }
    next if sha1_hex("blob " . length($b) . "\0" . $b) eq $h;
    print "has $p unlike its list\n"; exit' .warm-list) | sed "s|^|$label |"
}
# What is wrong with the disk laid at /w, one line each; empty where whole.
pack_problems() {
  first=${WARM_FIRST:-/w/avra}; lanes=${WARM_LANES:-/w/lanes}; trunks=${WARM_TRUNKS:-/w/trunk}
  want=$(runner_machine)
  [ "$want" != 0 ] || { echo "this runner's architecture $(uname -m) is unknown"; return; }
  for c in avra avra3; do p=$(elf_problem "$first/build/$c" "$want"); [ -z "$p" ] || echo "$p"; done
  [ ! -e "$trunks/current/avra3" ] || { p=$(elf_problem "$trunks/current/avra3" "$want"); [ -z "$p" ] || echo "$p"; }
  p=$(tree_problem "$first" "the saved tree")
  [ -z "$p" ] || echo "$p"
  for l in "$lanes"/*; do
    [ -d "$l" ] || continue
    name=${l##*/}
    p=$(tree_problem "$l" "lane $name")
    [ -z "$p" ] || echo "$p"
    [ ! -d "$l/.warm-bin" ] || for c in avra avra3; do
      [ ! -e "$l/.warm-bin/$c" ] || { p=$(elf_problem "$l/.warm-bin/$c" "$want"); [ -z "$p" ] || echo "$p"; }
    done
  done
}
# <message> written to ref <ref>, one commit holding no workflow file; git's own words where it is refused.
noted() {
  queue_up
  blob=$(printf '%s\n' "$2" | qgit hash-object -w --stdin) || return 1
  tree=$(printf '100644 blob %s\tverdict\n' "$blob" | qgit mktree) || return 1
  commit=$(GIT_AUTHOR_NAME=warm GIT_AUTHOR_EMAIL=warm@localhost GIT_COMMITTER_NAME=warm GIT_COMMITTER_EMAIL=warm@localhost qgit commit-tree "$tree" -m "$2") || return 1
  qgit push -q --force "$QURL" "$commit:refs/heads/$1" 2>&1 >/dev/null
}
# Write the verdict <message> of pack <v> to warmv/<v>.
published() { noted "warmv/$1" "$2"; }
# The check a validation runner makes of the disk it laid. Answers ok or bad, with what it found, to warmv/<v>.
validation() {
  cand=${NAME#warm/validate-}; v=${cand%-*}; n=${cand##*-}
  case "$cand" in *-*) ;; *) v= ;; esac
  case "$v" in ''|*[!0-9]*) said "validate: $NAME names no pack"; return 1 ;; esac
  case "$n" in ''|*[!0-9]*) said "validate: $NAME names no pack parts"; return 1 ;; esac
  printf '%s %s\n' "$v" "$n" > "$W/PACK"
  # warmb/<v> stands while this check runs, so the saver tells a check that ended from one not yet begun
  noted "warmb/$v" began >/dev/null || true
  trap 'qgit push -q "$QURL" ":refs/heads/warmb/$v" >/dev/null 2>&1 || true' EXIT
  said "validate: laying pack $v, $n parts"
  if ! timeout 300 bash "$W/disk.sh" lay "$W/PACK"; then
    said "validate: the saved disk was not laid"
    published "$v" "bad: the saved disk was not laid"
    return 1
  fi
  touch "$W/ready"
  problems=$(pack_problems)
  if [ -z "$problems" ]; then
    said "validate: pack $v passed"
    published "$v" "ok: pack $v, $n parts: architecture, compilers and trees are whole" || { said "validate: its verdict did not go up"; return 1; }
    return 0
  fi
  said "validate: pack $v failed: $(echo "$problems" | tr '\n' ';')"
  published "$v" "bad: $problems" || { said "validate: its verdict did not go up"; return 1; }
  return 1
}
# The verdict a validation runner wrote to warmv/<v>, waited for; nonzero and what was waited when none came.
wait_verdict() {
  v=$1; limit=${WARM_VALIDATE_SECS:-420}; waited=0; seen=
  while [ "$waited" -lt "$limit" ]; do
    found=$(qgit ls-remote --heads "$QURL" "refs/heads/warmv/$v" 2>/dev/null | cut -f1)
    if [ -n "$found" ]; then
      qgit fetch -q "$QURL" "+refs/heads/warmv/$v:refs/heads/warmv/$v" >/dev/null 2>&1 || true
      qgit log -1 --format=%B "refs/heads/warmv/$v" 2>/dev/null
      return 0
    fi
    began=$(qgit ls-remote --heads "$QURL" "refs/heads/warmb/$v" 2>/dev/null | cut -f1)
    if [ -n "$began" ]; then seen=1; elif [ -n "$seen" ]; then echo "its runner ended without a verdict"; return 1; fi
    sleep 5; waited=$((waited + 5))
  done
  echo "no verdict within ${limit} s"; return 1
}
# A candidate pack laid on a runner of its own and waited for: echoes its verdict, nonzero where none came; the result
# ref is let go of either way. The runner is DISPATCHED on warm-runner, never started by a pushed ref: a push made with
# the job's token starts no workflow, and a ref at a commit holding a workflow file is refused to it.
validated() {
  v=$1; n=$2; vname="warm/validate-${v}-${n}"
  queue_up
  why=$(api -X POST "https://api.github.com/repos/$REPO/actions/workflows/warm.yml/dispatches" -d "{\"ref\":\"warm-runner\",\"inputs\":{\"name\":\"$vname\"}}" 2>&1 >/dev/null) ||
    { echo "its runner did not start: ${why:-the dispatch was refused}"; return 1; }
  said "save: validating pack $v, $n parts on $vname" >/dev/null
  verdict=$(wait_verdict "$v") && { qgit push -q "$QURL" ":refs/heads/warmv/$v" >/dev/null 2>&1 || true; echo "$verdict"; return 0; }
  why=$verdict
  qgit push -q "$QURL" ":refs/heads/warmb/$v" >/dev/null 2>&1 || true
  qgit push -q "$QURL" ":refs/heads/warmv/$v" >/dev/null 2>&1 || true
  echo "$why"; return 1
}
# /w put by as the next pack
saved() {
  [ ! -e "$W/torn" ] || { said "save: this disk lost a write: the one before it stands"; return 1; }
  kept_only
  u=$(df -Pm /w | awk 'NR == 2 { print $3 }'); [ "$u" -le $MOST ] || { said "save: the disk holds $u MB, more than the $MOST a start may lay: the one before it stands"; return 1; }
  v=$(date +%Y%m%d%H%M%S); bash "$W/disk.sh" cut /pack/parts || { said "save: the disk was not cut"; return 1; }
  find /pack/parts -name list -delete
  id=$(api "https://api.github.com/repos/$REPO/releases/tags/warm-pack" | jq .id); [ -n "$id" ] || id=$(api "https://api.github.com/repos/$REPO/releases" -d '{"tag_name":"warm-pack","target_commitish":"warm-runner","prerelease":true,"name":"warm-pack","body":"What wisp2 remote lays on a held runner: encrypted, of no use elsewhere."}' | jq .id)
  case $id in "" | null) said "save: no release to put it in"; return 1 ;; esac
  n=$(ls /pack/parts | wc -l)
  pruned "$id" "$(api "https://api.github.com/repos/$REPO/contents/PACK?ref=warm-runner" | jq -r .content | base64 -d | cut -d' ' -f1)"
  parts_up /pack/parts "$id" "$v" 2>> "$W/save.log" ||
    { said "save: a part did not go up, the pack before it stands"; return 1; }
  # it boots on one runner and passes its identity check before any lane starts from it
  verdict=$(validated "$v" "$n") || { said "save: pack $v was not validated: $verdict"; return 1; }
  case "$verdict" in
    ok*) said "save: pack $v passed its check: ${verdict#ok: }" ;;
    *) said "save: pack $v did not pass its check: ${verdict#bad: }"; return 1 ;;
  esac
  # the pointer moves last, so a start reads a whole pack or the one before
  f=$(api "https://api.github.com/repos/$REPO/contents/PACK?ref=warm-runner" | jq -r .sha)
  api -X PUT "https://api.github.com/repos/$REPO/contents/PACK" -d "{\"message\":\"warm: pack $v (avra-1dab)\",\"branch\":\"warm-runner\",\"content\":\"$(echo "$v $n" | base64 -w0)\"$([ "$f" = null ] || [ -z "$f" ] || echo ",\"sha\":\"$f\"")}" >/dev/null || { said "save: the pointer did not move"; return 1; }
  touch "$W/saved"
  said "saved $v, $n parts, $(du -sm /pack/parts | cut -f1) MB"
}
# lld as the compiler loads it, beside the LLVM `there.sh settings` names: the system carries its archives alone, so its two shared
# libraries are made of them, once, and kept on the disk a save puts by. No run waits for it: without it the compiler links by
# `ld` and says so.
LLD=/w/lld
linking() {
  [ ! -d $LLD ] || return 0
  ( eval "$(bash "$W/there.sh" settings)"; d=$(mktemp -d /w/lld.XXXXXX) && trap 'find "$d" -delete 2>/dev/null' EXIT && cd "$d" && mkdir lib && apt-get download "liblld-${LLVM_PREFIX##*-}" && dpkg-deb -x ./*.deb x || exit 1
    a=x$LLVM_PREFIX/lib; all() { echo "-Wl,--whole-archive $a/$1.a -Wl,--no-whole-archive"; }
    with="-L$LLVM_PREFIX/lib -lLLVM-${LLVM_PREFIX##*-} -Wl,-z,defs"
    "${CC:-clang}++" -shared -o lib/liblldCommon.so $(all liblldCommon) $with && "${CC:-clang}++" -shared -o lib/liblldELF.so $(all liblldELF) -Llib -llldCommon -lz -lzstd '-Wl,-rpath,$ORIGIN' $with || exit 1
    find . -mindepth 1 ! -path ./lib ! -path './lib/*' -delete; chmod 755 "$d"; mv -T "$d" $LLD ) > "$W/lld.log" 2>&1 && said lld
}
# A write of /w is made by the kernel for the run that asked for it. Charged to that run, one at the memory it may hold loses the
# write: the file keeps zeros there, and only the kernel's log says so. Where no limit of a run reaches its disk's writes, none does.
uncharged() { echo -io | sudo tee /sys/fs/cgroup/system.slice/cgroup.subtree_control > /dev/null || said "a run's memory limit still reaches its disk's writes"; }
case $NAME in warm/validate-*) validation; exit $? ;; esac
uncharged
# The kernel heard as it speaks, since its log keeps only its newest lines: a disk that lost a write holds what no one can tell
# from an answer, so no lane is given a place here again, its store is never saved, and the runner ends with its last run.
heard() { grep -q -m1 "error.*loop7" < <(sudo dmesg --follow) && { said "its disk lost a write"; touch "$W/torn" "$W/leaving"; }; }
heard &
sshd_up & s=$!; pipe_up & t=$!; pack_laid & p=$!
wait $s $t $p
said "all up"
is_apart || linking &
# the LLVM a compiler carries, brought beside the runs: a line that wants it waits for it, and one that does not never does
is_apart || { bash "$W/there.sh" llvm-laid > /dev/null 2> "$W/llvm.log"; said "$(tail -n 1 "$W/llvm.log")"; } &
# a debugger for a trap's backtrace: lldb as the LLVM the system carries names it, and gdb, fetched beside the runs;
# none waits for it
debuggers() {
  l=$(ls /usr/bin/lldb-[0-9]* 2>/dev/null | sort -V | tail -1); [ -z "$l" ] || sudo ln -sf "$l" /usr/local/bin/lldb
  command -v gdb >/dev/null || sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends gdb > "$W/gdb.log" 2>&1
  said "debuggers: $(command -v lldb gdb | tr '\n' ' ')"
}
# what a page's module is made with, beside the LLVM the system carries: its C library, its builtins and wasm-opt. A page's spec is red without
page_tools() {
  v=$(ls -d /usr/lib/llvm-* 2>/dev/null | sort -V | tail -1); v=${v##*-}
  [ -z "$(page_lacks)" ] || sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends wasi-libc "lld-$v" "libclang-rt-$v-dev-wasm32" binaryen > "$W/page.log" 2>&1
  l=$(page_lacks); said "a page's tools: ${l:+none of }${l:-all}"
}
# which of those are not here
page_lacks() {
  { command -v wasm-opt >/dev/null || echo wasm-opt; command -v "wasm-ld-$v" >/dev/null || echo "wasm-ld-$v"; [ -f /usr/include/wasm32-wasi/stdio.h ] || echo "WebAssembly's libc"
    ls /usr/lib/llvm-"$v"/lib/clang/*/lib/wasi/*builtins* >/dev/null 2>&1 || echo "WebAssembly's builtins"; } | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }'
}
# one after the other, since apt lets in one at a time
is_apart || { page_tools; debuggers; } &
# a compiler built cold may pass the machine's memory; made after the disk is laid, since making it holds up every write
is_apart || bash "$W/disk.sh" swap > /dev/null 2>&1 &
touch "$W/used"
down_over &
# held while a command runs or one ran within IDLE seconds
while :; do
  sleep 2
  [ ! -f "$W/save" ] || { saved; find "$W/save" -delete; }
  pull_work
  [ $(( $(date +%s) - $(cat "$W/host_checked" 2>/dev/null || echo 0) )) -ge 30 ] && { date +%s > "$W/host_checked"; host_refresh; }
  [ -f "$W/down" ] && { said "ended: asked"; break; }
  if [ -n "$(ls "$W"/live 2>/dev/null)" ]; then touch "$W/used"; elif [ ! -e "$W/kept" ] && ! is_apart; then roomier; fi
  # so does a job left running behind its command
  awk '$1 > 0.8 { exit 1 }' /proc/loadavg || touch "$W/used"
  [ $(( $(date +%s) - $(stat -c %Y "$W/used") )) -gt "$(idles_for)" ] && { said "ended: idle"; break; }
  # under GitHub's six hours, with the time a save takes: from LEAVES_IN no lane is given a place, so each goes to
  # another runner at its next run; what still runs has until END_IN
  a=$(( $(date +%s) - $(cat "$W/began") )); [ "$a" -gt "$LEAVES_IN" ] && touch "$W/leaving"
  [ ! -e "$W/torn" ] || [ -n "$(ls "$W"/live 2>/dev/null)" ] || { said "ended: its disk lost a write"; break; }
  serving || { said "ended: its disk is short"; break; }
  [ "$a" -gt $(( LEAVES_IN + 60 )) ] && { [ -z "$(ls "$W"/live 2>/dev/null)" ] || [ "$a" -gt "$END_IN" ]; } && { said "ended: its six hours"; break; }
done
# Ending: no command is taken from here on. Its ref is let go of first, by it alone and once, since the next of this name may
# have one a moment later; then every connection, so a client asks for another runner and is never answered by this one, gone.
touch "$W/ending" "$W/let-go"
[ ! -e "$W/leaving" ] || down_taken
queue_up; qgit push -q "$QURL" ":refs/heads/$NAME" >/dev/null 2>&1 || true
kill "$(cat "$W/sshd.pid")"; pkill -u "$(id -u)" sshd; sleep 0.3; kill -INT "$(cat "$W/pipe.pid")"
# the runner named main keeps what it learned, where a command ran since the last save: the store, never a lane's own tree
case $NAME in warm/main) [ -d /w/store ] && [ "$W/last" -nt "$W/saved" ] && saved ;; esac
exit 0
