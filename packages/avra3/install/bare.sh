#!/bin/sh
# A finished release tried on bare systems, each in a container with no compiler: installed as a user installs it, then asked
# to build and run. It makes no release.
#
#   sh bare.sh <what release.sh left> [<image>...]
#
# Each check says one line, `ok` or `WRONG`; the last line says how many systems were tried whole and how many checks went
# wrong. DOCKER names what runs a container, `docker` where it is not said.
set -u

# image | what the installer says there
SYSTEMS='
ubuntu:22.04 | is installed
ubuntu:26.04 | is installed
fedora:45    | is installed
almalinux:9  | is installed
ubuntu:20.04 | or later, and this Linux has 2.31
almalinux:8  | or later, and this Linux has 2.28
'

# a program of one file, what it should print beside it | where it stands
PROGRAMS='
cut_short  | packages/std-avra/src/features/tasks/tests/cut_short
trap_lists | packages/std-avra/src/features/defers/tests/trap_lists
crud_board | packages/std-crud/src/tests/crud_board
'

SERVED=127.0.0.1:8099

rows() { printf '%s\n' "$1" | sed -e '/^$/d' -e 's/ *| */|/'; }

# ---- on the machine that tries

# The systems of the table, or those of them that `$@` names.
asked() {
    rows "$SYSTEMS" | while IFS='|' read -r image must; do
        case " ${*:-$image} " in *" $image "*) echo "$image|$must" ;; esac
    done
}

tried() {
    made=$(cd "$1" && pwd) tree=$(cd "$(dirname "$0")/../../.." && pwd) docker=${DOCKER:-docker}
    shift
    ls "$made"/newest/*.list >/dev/null 2>&1 || { echo "no finished release stands in $made" >&2; exit 2; }
    said=$(mktemp)
    server=$($docker run -d --rm --network host -v "$made:/served:ro" busybox httpd -f -p $SERVED -h /served) || exit 2
    trap '$docker kill "$server" >/dev/null; rm -f "$said"' EXIT
    asked "$@" | while IFS='|' read -r image must; do
        timeout 600 $docker run --rm --network host -v "$tree:/tree:ro" "$image" \
            sh /tree/packages/avra3/install/bare.sh inside "$must" 2>&1 </dev/null
    done | tee "$said"
    all=$(asked "$@" | wc -l) whole=$(grep -c '^ended' "$said") wrong=$(grep -c '^WRONG' "$said")
    echo "$whole systems of $((all)) tried whole, $wrong checks went wrong"
    [ "$all" -gt 0 ] && [ "$whole" -eq "$all" ] && [ "$wrong" = 0 ]
}

# ---- inside one of them

ok() { echo "ok    $1"; }
# `$1` went wrong, and what was said of it.
wrong() {
    echo "WRONG $1"
    head -12 /tmp/said | cut -c1-260 | sed 's/^/        /'
}
# `$1` is ok where the rest, run, ends well.
well() {
    what=$1
    shift
    if "$@" >/tmp/said 2>&1; then ok "$what"; else wrong "$what"; fi
}
ms() { echo $(($(date +%s%N) / 1000000)); }

# What the installer asks for, and nothing beside it.
needed() {
    if command -v apt-get; then
        apt-get update -qq && apt-get install -y -qq --no-install-recommends curl openssl zstd ca-certificates libc6-dev
    else
        dnf install -y -q --setopt=install_weak_deps=False --allowerasing curl openssl tar zstd glibc-devel
    fi
}

no_compiler() {
    {
        for t in clang gcc cc ld.lld; do command -v $t; done
        find /usr/lib /usr/lib64 -name 'crtbegin*' -o -name libgcc.a 2>/dev/null
    } >/tmp/said
    if [ -s /tmp/said ]; then wrong "a compiler or a file of one stands here"; else ok "no compiler and no file of one stands here"; fi
}

# The installer run as a user runs it: it says `$1`.
installed() {
    began=$(ms)
    curl -fsS "http://$SERVED/install.sh" 2>/tmp/said | AVRA_FROM=http://$SERVED sh >>/tmp/said 2>&1
    if grep -qF -- "$1" /tmp/said; then ok "in $(($(ms) - began)) ms: $(grep -F -- "$1" /tmp/said)"; else wrong "the installer does not say \`$1\`"; fi
}

# A package `$1` whose program is the file `$2`.
package() {
    mkdir -p "/tmp/$1/src"
    printf '[package]\nname = "%s"\nversion = "0.0.1"\n\n[bin]\nname = "%s"\npath = "src/main.av"\n' "$1" "$1" >"/tmp/$1/avra.toml"
    cp "$2" "/tmp/$1/src/main.av"
}

# The package `$1` built, the way `$3` where one is said, and run: it prints what the file `$2` holds.
prints() {
    what="$1${3:+ $3}" began=$(ms)
    "$AVRA" build "/tmp/$1" ${3:-} >/tmp/built 2>/tmp/said || { wrong "$what does not build"; return; }
    took=$(($(ms) - began))
    ! grep -q "did not ship" /tmp/said || wrong "$what asks for what did not ship"
    # as `$(...)` reads each, without the lines that end it
    ran=$(cd "/tmp/$1" && timeout 60 "$(tail -1 /tmp/built)" 2>/tmp/said)
    if [ "$ran" = "$(cat "$2")" ]; then ok "$what: built in $took ms, prints what it should"; else
        echo "$ran" >>/tmp/said
        wrong "$what prints another thing"
    fi
}

# A program of one line that prints `$1`.
hello() {
    echo "println(\"$1\")" >/tmp/hello.av
    echo "$1" >/tmp/hello.expected
    package hello /tmp/hello.av
    prints hello /tmp/hello.expected "${2:-}"
}

programs() {
    rows "$PROGRAMS" | while IFS='|' read -r name from; do
        package "$name" "/tree/$from/$name.av"
        prints "$name" "/tree/$from/$name.expected"
        prints "$name" "/tree/$from/$name.expected" link=whole
    done
}

# A package whose program is a server, its page saying `$1`.
site() {
    mkdir -p /tmp/site/src
    printf '[package]\nname = "site"\nversion = "0.0.1"\n' >/tmp/site/avra.toml
    cat >/tmp/site/src/main.av <<END
use @std.http.http.{Response, header_pair, text}
use @std.http.route.{get}
use @std.http.server.{server}

fn page() -> Response {
    text(200, "<html><body><h1>$1</h1></body></html>") with { headers: [header_pair("content-type", "text/html")] }
}

server app {
    get "/" { _req -> page() }
}

let ran = app.run()
if ran is .Err(e) { eprintln(e.describe().message) }
END
}

# The page dev serves holds each of `$@` within a minute; else what dev said and the page are left in /tmp/said.
page_holds() {
    end=$(($(ms) + 60000))
    while [ "$(ms)" -lt $end ]; do
        page=$(curl -fsS -m 5 http://127.0.0.1:8123/ 2>&1) lacks=
        for w in "$@"; do case $page in *"$w"*) ;; *) lacks=$w ;; esac; done
        [ -n "$lacks" ] || return 0
        sleep 0.1
    done
    { cat /tmp/dev; echo "$page"; } >/tmp/said
    return 1
}

# dev itself said `$1` within a minute.
dev_says() {
    end=$(($(ms) + 60000))
    until grep -q -- "$1" /tmp/dev; do
        [ "$(ms)" -lt $end ] || { cp /tmp/dev /tmp/said; return 1; }
        sleep 0.1
    done
}

# `avra dev` over a server's folder: its page is served, a save shows, one that does not build is told, and it ends when told to.
dev() {
    site one
    began=$(ms)
    "$AVRA" dev --port 8123 /tmp/site >/tmp/dev 2>&1 &
    serving=$!
    if page_holds "<h1>one</h1>" /@dev/client.js; then ok "dev serves a server's folder, after $(($(ms) - began)) ms"; else wrong "dev does not serve a server's folder"; fi
    began=$(ms)
    site two
    if page_holds "<h1>two</h1>"; then ok "a save shows after $(($(ms) - began)) ms"; else wrong "a save does not show"; fi
    echo "fn broken( {" >>/tmp/site/src/main.av
    if dev_says "did not build" && dev_says expected && page_holds "<h1>two</h1>"; then
        ok "a save that does not build is told, and the one before it serves on"
    else
        wrong "a save that does not build is not told"
    fi
    kill $serving
    wait $serving
    ended=$?
    cp /tmp/dev /tmp/said
    if [ $ended = 0 ] && ! curl -s -m 5 http://127.0.0.1:8123/ >/dev/null; then ok "dev ends when it is told to"; else wrong "dev, told to end, ended $ended"; fi
}

# C of a package's own takes a C compiler, and is refused by its file's name where none stands.
c_refused() {
    printf 'extern fn own_n() -> int\n\nprintln("${own_n()}")\n' >/tmp/with_c.av
    package with_c /tmp/with_c.av
    mkdir -p /tmp/with_c/src/c
    echo 'long own_n(void) { return 7; }' >/tmp/with_c/src/c/own.c
    if ! "$AVRA" build /tmp/with_c >/tmp/said 2>&1 && grep -q "own\.c.* is C and no C compiler stands here" /tmp/said; then
        ok "C of a package's own is refused by name"
    else
        wrong "C of a package's own is not refused by name"
    fi
}

inside() {
    . /etc/os-release
    echo "=== $PRETTY_NAME, $(uname -m)"
    export HOME=/root LC_ALL=C DEBIAN_FRONTEND=noninteractive
    AVRA=$HOME/.avra/bin/avra
    well "what the installer asks for" needed
    no_compiler
    installed "$1"
    if [ -x "$AVRA" ]; then
        hello first
        hello edited
        hello whole link=whole
        programs
        dev
        c_refused
        well "its store is whole" "$AVRA" --verify
    fi
    echo "ended $PRETTY_NAME"
}

case ${1:-} in
    '') sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 2 ;;
    inside) inside "$2" ;;
    *) tried "$@" ;;
esac
