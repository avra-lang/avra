# user.sh: a user's own time on a bare system, once: from the first word typed to hello running. /served what release.sh left, /key its key
export HOME=/root DEBIAN_FRONTEND=noninteractive; . /etc/os-release; T0=$(date +%s%N); at() { echo "   $((($(date +%s%N) - T0) / 1000000)) ms  $*"; }; echo "=== $PRETTY_NAME $(uname -m)"
apt-get update -qq > /dev/null 2>&1; apt-get install -y -qq --no-install-recommends curl ca-certificates openssl zstd libc6-dev > /tmp/i 2>&1; at "the tools the installer names are there ($?)"
# the archive's size fetched from a public server, the line's own time; ours is given out nowhere yet, so it comes from this machine
n=$(sed -n 's/^size //p' /served/newest/*.list); s=$(curl -sSL -r 0-$((n - 1)) -o /tmp/line -w '%{size_download} octets in %{time_total} s from %{url_effective}' "$BIG" 2>&1); at "the line: $s"
apt-get install -y -qq --no-install-recommends busybox > /dev/null 2>&1; busybox httpd -p 127.0.0.1:8099 -h /served; at "(the server stands)"
B=$(date +%s%N); AVRA_FROM=http://127.0.0.1:8099 sh /served/install.sh > /tmp/said 2>&1; e=$?; at "installed ($e), $((($(date +%s%N) - B) / 1000000)) ms of it: $(tail -2 /tmp/said | tr '\n' ' ')"
mkdir -p /root/hello/src; printf '[package]\nname = "hello"\nversion = "0.0.1"\n' > /root/hello/avra.toml; echo 'println("hello")' > /root/hello/src/main.av
C=$(date +%s%N); o=$(/root/.avra/bin/avra run /root/hello 2>&1); e=$?; at "hello ran ($e) in $((($(date +%s%N) - C) / 1000000)) ms and said [$o]; a compiler here: [$(command -v clang gcc cc)]"; sed -n '/^glibc/p' /served/newest/*.list
