# boot.sh: what a held runner does, every part beside the others; each part's time goes to ~/warm/boot.log
W=$HOME/warm; mkdir -p "$W"; T0=$(date +%s%N)
said() { echo "$(( ($(date +%s%N) - T0) / 1000000 )) ms $*" | tee -a "$W/boot.log"; }
api() { curl -fsS --retry 3 -H "Authorization: Bearer $GH_TOKEN" -H "Accept: application/vnd.github+json" "$@"; }
told() { api "https://api.github.com/repos/$REPO/statuses/$SHA" -d "{\"state\":\"$1\",\"context\":\"$NAME\",\"target_url\":\"$2\",\"description\":\"$3\"}" >/dev/null; }
said "start, $(nproc) cores, $(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo) MB, $(df -Pm / | awk 'NR==2{print $4}') MB of disk free"

sshd_up() {
  mkdir -p ~/.ssh && echo "$PUB" > "$W/authorized" && chmod 600 "$W/authorized"
  ssh-keygen -q -t ed25519 -N '' -f "$W/host"
  printf '%s\n' "Port 2222" "ListenAddress 127.0.0.1" "HostKey $W/host" "AuthorizedKeysFile $W/authorized" "PidFile $W/sshd.pid" \
    "PasswordAuthentication no" "KbdInteractiveAuthentication no" "UsePAM no" "StrictModes no" "MaxSessions 64" \
    "AcceptEnv AVRA_*" "Subsystem sftp internal-sftp" > "$W/sshd.conf"
  command -v /usr/sbin/sshd >/dev/null || sudo apt-get install -y -qq openssh-server >/dev/null
  sudo mkdir -p /run/sshd; /usr/sbin/sshd -f "$W/sshd.conf" -E "$W/sshd.log"; said sshd
}
tunnel_up() {
  curl -fsSL --retry 3 https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm64 -o "$W/cloudflared" && chmod +x "$W/cloudflared"
  said "cloudflared here"
  # asked again where Cloudflare gives no tunnel in 6 s
  for n in 1 2 3 4 5; do
    "$W/cloudflared" tunnel --no-autoupdate --url ssh://127.0.0.1:2222 > "$W/tunnel.log" 2>&1 & c=$!
    for i in $(seq 120); do
      h=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$W/tunnel.log" | grep -v //api | head -1)
      [ -n "$h" ] && grep -q 'Registered tunnel connection' "$W/tunnel.log" && break 2; sleep 0.05
    done
    said "no tunnel yet, asked again: $(tail -1 "$W/tunnel.log")"; kill $c; h=
  done
  echo "$h" > "$W/url"; said "tunnel $h"
}
pack_laid() {
  sudo mkdir -p /w /pack && sudo chown "$(id -un)" /w /pack
  a=$(api "https://api.github.com/repos/$REPO/releases/tags/warm-pack" 2>/dev/null | jq -r '.assets[] | select(.name | startswith("pack.")) | .browser_download_url' | sort)
  [ -n "$a" ] || { said "no pack"; return 0; }
  n=0; for u in $a; do curl -fsSL --retry 3 "$u" -o "/pack/part.$n" & n=$((n + 1)); done; wait; said "pack here, $n parts"
  for i in $(seq 0 $((n - 1))); do cat "/pack/part.$i"; done | openssl enc -d -aes-256-ctr -pbkdf2 -iter 1000 -pass env:WARM_PACK_KEY > /pack/pack.sqfs
  mkdir -p /pack/lower /pack/upper /pack/work
  sudo mount -t squashfs -o loop,ro /pack/pack.sqfs /pack/lower && sudo mount -t overlay overlay -o lowerdir=/pack/lower,upperdir=/pack/upper,workdir=/pack/work /w &&
    sudo chown "$(id -un)" /w && touch /w/.packed
  said "pack laid"
}
# held.sh <dir> <line in base64>: one command; while it runs a file in live/ names it, so the idle clock waits
cat > "$W/held.sh" <<'H'
W=$HOME/warm; l=$W/live/$$; mkdir -p "$W/live" "$1"; : > "$l"
trap 'mv "$l" "$W/last"; touch "$W/used"' EXIT
[ ! -f /w/env ] || . /w/env
cd "$1" && echo "$2" | base64 -d > "$W/line.$$" && bash "$W/line.$$"
H
sshd_up & s=$!; tunnel_up & t=$!; pack_laid & p=$!
wait $s $t $p
told success "$(cat "$W/url")" "$(cut -d' ' -f1,2 "$W/host.pub")"; said "told"
touch "$W/used"
# held while a command runs or one ran within IDLE seconds
while :; do
  sleep 10
  [ -f "$W/down" ] && { said "ended: asked"; break; }
  [ -n "$(ls "$W"/live 2>/dev/null)" ] && touch "$W/used"
  [ $(( $(date +%s) - $(stat -c %Y "$W/used") )) -gt "$IDLE" ] && { said "ended: idle"; break; }
done
told error "$(cat "$W/url")" ended
api -X DELETE "https://api.github.com/repos/$REPO/git/refs/heads/$NAME" || :
