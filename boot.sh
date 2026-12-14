# boot.sh: what a held runner does, every part beside the others; each part's time goes to ~/warm/boot.log
W=$HOME/warm; mkdir -p "$W"; T0=$(date +%s%N)
said() { echo "$(( ($(date +%s%N) - T0) / 1000000 )) ms $*" | tee -a "$W/boot.log"; }
api() { curl -fsS --retry 3 -H @<(echo "Authorization: Bearer $GH_TOKEN") -H "Accept: application/vnd.github+json" "$@"; }
said "start, $(nproc) cores, $(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo) MB, $(df -Pm / | awk 'NR==2{print $4}') MB of disk free"

sshd_up() {
  mkdir -p ~/.ssh && echo "$PUB" > "$W/authorized" && chmod 600 "$W/authorized"
  (umask 077; printf '%s\n' "$WARM_HOST_KEY" > "$W/host")
  printf '%s\n' "Port 2222" "ListenAddress 127.0.0.1" "HostKey $W/host" "AuthorizedKeysFile $W/authorized" "PidFile $W/sshd.pid" \
    "PasswordAuthentication no" "KbdInteractiveAuthentication no" "UsePAM no" "StrictModes no" "MaxSessions 64" \
    "AcceptEnv AVRA_*" "Subsystem sftp internal-sftp" > "$W/sshd.conf"
  command -v /usr/sbin/sshd >/dev/null || sudo apt-get install -y -qq openssh-server >/dev/null
  sudo mkdir -p /run/sshd; /usr/sbin/sshd -f "$W/sshd.conf" -E "$W/sshd.log"; said sshd
}
tunnel_up() {
  curl -fsSL --retry 3 https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm64 -o "$W/cloudflared" && chmod +x "$W/cloudflared"
  w=$(basename "$NAME" | tr -- '-_' '+/'); while [ $(( ${#w} % 4 )) -ne 0 ]; do w="$w="; done
  read -r id account secret < <(echo "$w" | base64 -d | openssl enc -d -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY)
  (umask 077; echo "{\"AccountTag\":\"$account\",\"TunnelSecret\":\"$secret\",\"TunnelID\":\"$id\"}" > "$W/tunnel.json")
  said "cloudflared here"
  "$W/cloudflared" tunnel --no-autoupdate --credentials-file "$W/tunnel.json" --url ssh://127.0.0.1:2222 run "$id" > "$W/tunnel.log" 2>&1 &
  until grep -q 'Registered tunnel connection' "$W/tunnel.log"; do sleep 0.02; done; said tunnel
}
# THE PACK: /w as a runner left it, a squashfs in PARTS of PART MB, each under the pack's key and fetched beside the
# others straight to its place in the file; nothing is unpacked, it is mounted with a writable layer over it
PART=64
enc() { openssl enc "$@" -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY; }
pack_laid() {
  sudo mkdir -p /w /pack && sudo chown "$(id -un)" /w /pack
  read -r v n < "$W/PACK" || { said "no pack"; return 0; }
  for i in $(seq 0 $((n - 1))); do
    { curl -fsSL --retry 3 "https://github.com/$REPO/releases/download/warm-pack/$v.$i" | enc -d | dd of=/pack/pack.sqfs bs=1M seek=$((i * PART)) conv=notrunc iflag=fullblock status=none; } &
  done; wait; said "pack here, $n parts, $(stat -c %s /pack/pack.sqfs | awk '{print int($1/1048576)}') MB"
  mkdir -p /pack/lower /pack/upper /pack/work /pack/usr /pack/usrwork
  sudo mount -t squashfs -o loop,ro /pack/pack.sqfs /pack/lower && sudo mount -t overlay overlay -o lowerdir=/pack/lower,upperdir=/pack/upper,workdir=/pack/work /w &&
    { [ ! -d /pack/lower/sys/usr ] || sudo mount -t overlay overlay -o lowerdir=/pack/lower/sys/usr:/usr,upperdir=/pack/usr,workdir=/pack/usrwork /usr; }
  said "pack laid"
}
# what apt added since this image was made, kept as files under /w/sys; then /w put by as the next pack
saved() {
  mkdir -p /w/sys
  awk '$3 == "install" && $1 >= d { print $4 }' d="$(date +%F)" /var/log/dpkg.log | sort -u | xargs -r dpkg -L | sort -u | while read -r f; do [ -d "$f" ] && [ ! -L "$f" ] || echo "${f#/}"; done |
    sudo tar cf - -C / -T - --ignore-failed-read 2>/dev/null | sudo tar xf - -C /w/sys
  sudo find /tmp/pack.* -delete 2>/dev/null
  sudo mksquashfs /w /tmp/pack.sqfs -comp zstd -Xcompression-level 3 -no-progress -quiet -e /w/lost+found || { said "save: mksquashfs refused"; return 1; }
  v=$(date +%Y%m%d%H%M%S); sudo chmod a+r /tmp/pack.sqfs; split -b ${PART}M -d -a 3 /tmp/pack.sqfs /tmp/pack.part.
  id=$(api "https://api.github.com/repos/$REPO/releases/tags/warm-pack" | jq .id); [ -n "$id" ] || id=$(api "https://api.github.com/repos/$REPO/releases" -d '{"tag_name":"warm-pack","target_commitish":"warm-runner","prerelease":true,"name":"warm-pack","body":"What ./warm lays on a held runner: encrypted, of no use elsewhere."}' | jq .id)
  case $id in "" | null) said "save: no release to put it in"; return 1 ;; esac
  # eight at a time; the token is read from a file, never a word another process here could list
  (umask 077; echo "Authorization: Bearer $GH_TOKEN" > "$W/auth"); export WARM_PACK_KEY REPO W id v; n=$(ls /tmp/pack.part.* | wc -l)
  ls /tmp/pack.part.* | awk '{ print NR - 1, $0 }' | xargs -P 8 -L 1 bash -c 'openssl enc -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY < "$1" > "$1.enc" &&
    curl -fsS --retry 3 --retry-all-errors --max-time 120 -H @"$W/auth" -H "Content-Type: application/octet-stream" --data-binary "@$1.enc" "https://uploads.github.com/repos/$REPO/releases/$id/assets?name=$v.$0" >/dev/null' ||
    { said "save: a part did not go up, the pack before it stands"; return 1; }
  # the pointer moves last, so a start reads a whole pack or the one before
  f=$(api "https://api.github.com/repos/$REPO/contents/PACK?ref=warm-runner" | jq -r .sha)
  api -X PUT "https://api.github.com/repos/$REPO/contents/PACK" -d "{\"message\":\"warm: pack $v (avra-2xxs)\",\"branch\":\"warm-runner\",\"content\":\"$(echo "$v $n" | base64 -w0)\"$([ "$f" = null ] || [ -z "$f" ] || echo ",\"sha\":\"$f\"")}" >/dev/null || { said "save: the pointer did not move"; return 1; }
  touch "$W/saved"
  said "saved $v, $n parts, $(stat -c %s /tmp/pack.sqfs | awk '{print int($1/1048576)}') MB"
}
# held.sh <dir> <line in base64>: one command; while it runs a file in live/ names it, so the idle clock waits
cat > "$W/held.sh" <<'H'
W=$HOME/warm; l=$W/live/$$; mkdir -p "$W/live" "$1"; : > "$l"
trap 'mv "$l" "$W/last"; touch "$W/used"' EXIT
cd "$1" || exit 2; AVRA_STD=$(echo "$1" | cut -d/ -f1-3)/packages; export AVRA_STD
[ ! -f /w/env ] || . /w/env
echo "$2" | base64 -d > "$W/line.$$" && bash "$W/line.$$"
H
# level.sh start|gone|done <tree>: a worktree there made level with the client's (./warm's `sent`)
cat > "$W/level.sh" <<'H'
d=$2; export LC_ALL=C
case $1 in
  start) [ -d "$d" ] || { mkdir -p "$d"; [ ! -f /w/avra/.warm-list ] || { (cd /w/avra && cut -d' ' -f2- .warm-list | tar cf - -T - 2>/dev/null) | tar xf - -C "$d"; cp /w/avra/.warm-list "$d/"; }; }
    touch "$d/.warm-list"; gzip -1 < "$d/.warm-list" ;;
  # until `done` the list names only what surely stands, so a send cut short is made whole by the next
  gone) cd "$d" && gunzip > .warm-next && cut -d' ' -f2- .warm-next | sort > .warm-a && cut -d' ' -f2- .warm-list | sort > .warm-b && comm -13 .warm-a .warm-b | tr '\n' '\0' | xargs -0 -r -I{} find ./{} -maxdepth 0 -delete
    comm -12 .warm-list .warm-next > .warm-a && mv .warm-a .warm-list ;;
  done) cd "$d" && mv .warm-next .warm-list ;;
esac
H
# a compiler built cold may pass the machine's memory
{ sudo fallocate -l 24G /swap.warm && sudo chmod 600 /swap.warm && sudo mkswap -q /swap.warm && sudo swapon /swap.warm; } >/dev/null 2>&1 &
sshd_up & s=$!; tunnel_up & t=$!; pack_laid & p=$!
wait $s $t $p
said "all up"
touch "$W/used"
# held while a command runs or one ran within IDLE seconds
B=$(date +%s); while :; do
  sleep 2
  [ ! -f "$W/save" ] || { saved; find "$W/save" -delete; }
  [ -f "$W/down" ] && { said "ended: asked"; break; }
  [ -n "$(ls "$W"/live 2>/dev/null)" ] && touch "$W/used"
  [ $(( $(date +%s) - $(stat -c %Y "$W/used") )) -gt "$IDLE" ] && { said "ended: idle"; break; }
  # under GitHub's six hours, with the time a save takes; a command still running has 10 minutes more
  a=$(( $(date +%s) - B )); [ "$a" -gt 19800 ] && { [ -z "$(ls "$W"/live 2>/dev/null)" ] || [ "$a" -gt 20400 ]; } && { said "ended: its six hours"; break; }
done
# the runner named main keeps what it learned, where a command ran since the last save
case $NAME in warm/main/*) [ -d /w/store ] && [ "$W/last" -nt "$W/saved" ] && saved ;; esac
# the tunnel is let go of, or the next start of this name is answered by this runner, gone
pkill -INT -f "cloudflared tunnel"; sleep 3
api -X DELETE "https://api.github.com/repos/$REPO/git/refs/heads/$NAME" || :
