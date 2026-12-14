# boot.sh: what a held runner does, every part beside the others; each part's time goes to ~/warm/boot.log
W=$HOME/warm; mkdir -p "$W"; T0=$(date +%s%N)
said() { echo "$(( ($(date +%s%N) - T0) / 1000000 )) ms $*" | tee -a "$W/boot.log"; }
api() { curl -fsS --retry 3 -H "Authorization: Bearer $GH_TOKEN" -H "Accept: application/vnd.github+json" "$@"; }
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
said "all up"
touch "$W/used"
# held while a command runs or one ran within IDLE seconds
while :; do
  sleep 10
  [ -f "$W/down" ] && { said "ended: asked"; break; }
  [ -n "$(ls "$W"/live 2>/dev/null)" ] && touch "$W/used"
  [ $(( $(date +%s) - $(stat -c %Y "$W/used") )) -gt "$IDLE" ] && { said "ended: idle"; break; }
done
api -X DELETE "https://api.github.com/repos/$REPO/git/refs/heads/$NAME" || :
