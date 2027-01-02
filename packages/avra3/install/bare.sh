#!/bin/sh
# A finished release tried on bare systems, each in a container with no compiler: installed as a user installs it, then asked
# to build and run. It makes no release.
#
#   sh bare.sh <what release.sh left> [<image>...]
#
# Each check says one line, `ok` or `WRONG`; the last line says how many systems were tried whole and how many checks went
# wrong. On a Mac the one system is the machine itself, nobody's own, whose compilers were moved away before. DOCKER names what runs a container, `docker` where it is not said; SERVED the address a release is served at, where
# another holds this one's own. The pages built there are run by the node of the machine that tries. A store that is not whole
# is kept in the folder beside the release whose name is the release's and `.stores`.
set -u

# image | what the installer says there
SYSTEMS='
ubuntu:22.04 | is installed
ubuntu:24.04 | is installed
ubuntu:26.04 | is installed
fedora:45    | is installed
almalinux:9  | is installed
ubuntu:20.04 | or later, and this Linux has 2.31
almalinux:8  | or later, and this Linux has 2.28
'

# a program of one file, what it should print beside it | where it stands
PROGRAMS='
cut_short  | packages/std-avra/features/tasks/tests/cut_short
trap_lists | packages/std-avra/features/defers/tests/trap_lists
crud_board | packages/std-crud/tests/crud_board
'

SERVED=${SERVED:-127.0.0.1:8099}
# the ports the app is visited at, and the tool's server stands on
VISITED=8311
ASKED=8312
# how many ms the first page of a new web app may take, where nothing was ever built
FIRST_PAGE_MOST=5000
# how many ms the first check of a whole web app may take, where nothing was ever checked, and its first build after an update, on $CORES_HELD cores or more; on
# fewer both are only told
FIRST_CHECK_MOST=2400 FIRST_CHECK_GOAL="goal 2,000, avra-35ol.214.10"
FIRST_BUILD_MOST=5000
CORES_HELD=4

rows() { printf '%s\n' "$1" | sed -e '/^$/d' -e 's/ *| */|/'; }

mac() { [ "$(uname -s)" = Darwin ]; }
cores() { if mac; then sysctl -n hw.ncpu; else nproc; fi; }
# What a Mac has not, by the perl it comes with.
if mac; then
    timeout() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; }
    ms() { perl -MTime::HiRes=time -e 'printf "%d", time * 1000'; }
else
    ms() { echo $(($(date +%s%N) / 1000000)); }
fi

. "$(dirname "$0")/first_page.sh"

# ---- on the machine that tries

# The systems of the table, or those of them that `$@` names.
asked() {
    if mac; then echo 'this Mac|is installed'; return; fi
    rows "$SYSTEMS" | while IFS='|' read -r image must; do
        case " ${*:-$image} " in *" $image "*) echo "$image|$must" ;; esac
    done
}

# Whether what is served is the release in `$1`, and no other's that had the address first.
serves() {
    for l in "$1"/newest/*.list; do
        [ "$(curl -fsS --retry 5 --retry-delay 1 --retry-connrefused "http://$SERVED/newest/${l##*/}")" = "$(cat "$l")" ] || return 1
    done
}

tried() {
    made=$(cd "$1" && pwd) tree=$(cd "$(dirname "$0")/../../.." && pwd) docker=${DOCKER:-docker} stores=$made.stores
    shift
    ls "$made"/newest/*.list >/dev/null 2>&1 || { echo "no finished release stands in $made" >&2; exit 2; }
    mkdir -p "$stores"
    said=$(mktemp) pages=$(mktemp -d)
    if mac; then
        node "$tree/packages/avra3/install/serve.mjs" "$made" "$SERVED" &
        server=$! ends=kill
    else
        server=$($docker run -d --rm --network host -v "$made:/served:ro" busybox httpd -f -p "$SERVED" -h /served) || exit 2
        ends="$docker kill"
    fi
    trap '$ends "$server" >/dev/null; rm -rf "$said" "$pages"' EXIT
    serves "$made" || { echo "$SERVED does not serve what stands in $made: another server stands there" >&2; exit 2; }
    asked "$@" | while IFS='|' read -r image must; do
        if mac; then
            timeout 1200 env -i "PATH=/usr/bin:/bin:/usr/sbin:/sbin" "HOME=$(mktemp -d)" "TREE=$tree" "STORES=$stores" "PAGES=$pages" "NEAR=${NEAR:-}" "SERVED=$SERVED" \
                sh "$0" inside "$must" 2>&1 </dev/null
        else
            timeout 600 $docker run --rm --network host -e "SERVED=$SERVED" -v "$tree:/tree:ro" -v "$stores:/stores" -v "$pages:/pages" "$image" \
                sh /tree/packages/avra3/install/bare.sh inside "$must" 2>&1 </dev/null
        fi
        paged
    done | tee "$said"
    find "$stores" -maxdepth 0 -empty -delete
    all=$(asked "$@" | wc -l) whole=$(grep -c '^ended' "$said") wrong=$(grep -c '^WRONG' "$said")
    echo "$whole systems of $((all)) tried whole, $wrong checks went wrong"
    [ "$all" -gt 0 ] && [ "$whole" -eq "$all" ] && [ "$wrong" = 0 ]
}

# Each page the system before left in `$pages` run by node, beside it what it should print; the next system's stand in its place.
paged() {
    for page in "$pages"/*.wasm; do
        [ -f "$page" ] || continue
        way= name=$(basename "$page" .wasm)
        case $name in *.asyncify) way=--asyncify ;; esac
        ran=$(cd "$tree" && node --no-warnings --experimental-wasm-jspi tools/wasm-node.mjs $way "$page" 2>&1 </dev/null)
        if [ "$ran" = "$(cat "$pages/${name%%.*}.expected")" ]; then echo "ok    page $name prints what it should"; else
            echo "WRONG page $name prints another thing"
            echo "$ran" | head -5
        fi
        mv "$page" "$page.ran"
    done
}

# ---- inside one of them

# where what it is handed stands
TREE=${TREE:-/tree} STORES=${STORES:-/stores} PAGES=${PAGES:-/pages}

ok() { echo "ok    $1"; }
# `$1` went wrong, and what was said of it.
wrong() {
    echo "WRONG $1"
    head -12 /tmp/said | cut -c1-320 | sed 's/^/        /'
}
# /tmp/said held to the file `$1`: `$2` where it is that, else `$3`, and each line one of them has and the other lacks.
says() {
    if [ "$(cat /tmp/said)" = "$(cat "$1")" ]; then ok "$2"; return; fi
    {
        grep -vxFf "$1" /tmp/said | sed "s/^/said:   /"
        grep -vxFf /tmp/said "$1" | sed "s/^/should: /"
    } >/tmp/apart
    [ ! -s /tmp/apart ] || cp /tmp/apart /tmp/said
    wrong "$3"
}
# `$1` is ok where the rest, run, ends well.
well() {
    what=$1
    shift
    if "$@" >/tmp/said 2>&1; then ok "$what"; else wrong "$what"; fi
}

# What the installer asks for, and nothing beside it.
needed() {
    if command -v apt-get; then
        apt-get update -qq && apt-get install -y -qq --no-install-recommends curl openssl zstd ca-certificates libc6-dev
    else
        dnf install -y -q --setopt=install_weak_deps=False --allowerasing curl openssl tar zstd glibc-devel
    fi
}

no_compiler() {
    if mac; then
        # a Mac with no tool of Apple's has these names still, and each asks for the tools and does nothing
        for t in clang cc ld swiftc xcrun; do ! "/usr/bin/$t" --version || echo "/usr/bin/$t compiles"; done >/tmp/said 2>/dev/null
        for t in brew gcc-14 ld.lld ld64.lld; do command -v $t; done >>/tmp/said
        ! xcode-select -p >>/tmp/said 2>/dev/null || echo "Apple's tools stand there" >>/tmp/said
        if [ -s /tmp/said ]; then wrong "a compiler stands here"; else ok "no compiler and none of Apple's tools stand here"; fi
        return
    fi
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

# The installer inside the release knows the key by what stands beside it, and where that is gone it lays nothing.
again() {
    set -- "$HOME"/.avra/versions/*/install.sh
    AVRA_FROM=http://$SERVED sh "$1" >/tmp/said 2>&1
    if grep -qF "is installed" /tmp/said; then ok "the installer it laid runs by the key beside it"; else wrong "the installer it laid does not run"; fi
    key=$(dirname "$1")/key
    mv "$key" "$key.aside"
    if ! AVRA_FROM=http://$SERVED sh "$1" >/tmp/said 2>&1 && grep -qF "key, which stood in" /tmp/said; then ok "and lays nothing where that key is gone"; else wrong "it lays without its key"; fi
    mv "$key.aside" "$key"
}

# A package `$1` whose program is the file `$2`.
package() {
    mkdir -p "/tmp/$1"
    printf '[package]\nname = "%s"\nversion = "0.0.1"\n\n[bin]\nname = "%s"\npath = "main.av"\n' "$1" "$1" >"/tmp/$1/avra.toml"
    cp "$2" "/tmp/$1/main.av"
}

# The package `$1` built, the way `$3` where one is said, and run: it prints what the file `$2` holds, or this fails.
prints() {
    what="$1${3:+ $3}" began=$(ms)
    "$AVRA" build "/tmp/$1" ${3:-} >/tmp/built 2>/tmp/said || { wrong "$what does not build"; return 1; }
    took=$(($(ms) - began))
    ! grep -q "did not ship" /tmp/said || wrong "$what asks for what did not ship"
    # as `$(...)` reads each, without the lines that end it
    ran=$(cd "/tmp/$1" && timeout 60 "$(tail -1 /tmp/built)" 2>/tmp/said)
    if [ "$ran" = "$(cat "$2")" ]; then ok "$what: built in $took ms, prints what it should"; else
        echo "$ran" >>/tmp/said
        wrong "$what prints another thing"
        return 1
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
        package "$name" "$TREE/$from/$name.av"
        prints "$name" "$TREE/$from/$name.expected"
        prints "$name" "$TREE/$from/$name.expected" link=whole
    done
}

# A package whose program is a server, its page saying `$1`.
site() {
    mkdir -p /tmp/site
    printf '[package]\nname = "site"\nversion = "0.0.1"\n' >/tmp/site/avra.toml
    cat >/tmp/site/main.av <<END
use @std.http.http.{Response, header_pair, text}
use @std.http.route.{get}
use @std.http.server.{server}
use @std.process.{Exit, exit}

fn page() -> Response {
    text(200, "<html><body><h1>$1</h1></body></html>") with { headers: [header_pair("content-type", "text/html")] }
}

server app {
    get "/" { _req -> page() }
}

let ran = app.run()
if ran is .Err(e) {
    eprintln(e.describe().message)
    exit(Exit.Code(1))
}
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
    echo "fn broken( {" >>/tmp/site/main.av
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

# The library asked to $1 by one who never asked this release anything, its stores under $STORED: in $2 ms at most, $3 said beside them.
first_asked() {
    cp -R "$TREE/packages/avra3/install/library" "/tmp/first_$1"
    began=$(ms)
    if ! AVRA_MACHINE_STORE_DIR=$STORED "$AVRA" "$1" "/tmp/first_$1" >/tmp/said 2>&1; then
        wrong "the library's first $1"
        return
    fi
    took=$(($(ms) - began)) most="$2 are the most on $CORES_HELD cores${3:+, $3}"
    if [ $took -le "$2" ]; then ok "the library's first $1 in $took ms: $most"
    elif [ "$(cores)" -lt $CORES_HELD ]; then ok "the library's first $1 in $took ms, told and not held on $(cores) cores: $most"
    else wrong "the library's first $1 in $took ms: $most"; fi
}

# What this release left under $STORED, once no job of its own runs there, named as another release's would be, so what is asked next is
# asked as after an update.
updated() {
    AVRA_MACHINE_STORE_DIR=$STORED "$AVRA" --collect >/tmp/said 2>&1 || wrong "its store comes to rest"
    for root in "$STORED"/engine3/noted-*-*; do
        mv "$root" "${root%-*}-another" && ok "a release keeps its answers in a store of its own" && return
    done
    wrong "a release keeps its answers in a store of its own"
}

# How many questions the library's first build over the stores under $1 worked out for the first time, and in $2 how many of each query. On one
# core: where several share the work, a question two of them meet counts twice.
worked_first() {
    cp -R "$TREE/packages/avra3/install/library" "$2.app"
    AVRA_WORK_AHEAD_CORES=1 AVRA_MACHINE_STORE_DIR=$1 "$AVRA" build "$2.app" --time >/tmp/said 2>&1
    awk '/ worked +found +again +query$/ { on = 1; next } on && !NF { exit } on { print $6, $3 - $5 }' /tmp/said >"$2"
    sed -n 's/.* questions worked out: \([0-9]*\) for the first time.*/\1/p' /tmp/said
}

# A first build over the stores under $1, which another release left, works out no question that one over stores of nobody's does not; where it
# does, it names the queries, those with the most first.
update_held() {
    updated=$(worked_first "$1" /tmp/updated)
    [ -n "$updated" ] || { wrong "the library's first build after an update tells what it worked out"; return; }
    fresh=$(worked_first "$(mktemp -d)" /tmp/fresh)
    [ -n "$fresh" ] || { wrong "the library's first build after an install tells what it worked out"; return; }
    if [ "$updated" -le "$fresh" ]; then ok "a first build works out $updated questions after an update, $fresh after an install"; return; fi
    awk 'FNR == NR { had[$1] = $2; next } $2 > had[$1] { print $2 - had[$1], "more of", $1 }' /tmp/fresh /tmp/updated | sort -rn >/tmp/said
    wrong "a first build works out $updated questions after an update, and $fresh after an install"
}

# A web app as a user writes one — a login, two linked records in SQLite, forms, a JSON API, tests of its own — tested, built as
# one file, visited, and told to stop.
library() {
    STORED=$(mktemp -d)
    first_asked check $FIRST_CHECK_MOST "$FIRST_CHECK_GOAL"
    updated
    cp -R "$STORED" "$STORED.left"
    first_asked build $FIRST_BUILD_MOST "over the store another release left"
    update_held "$STORED.left"
    cp -R "$TREE/packages/avra3/install/library" /tmp/library
    well "the library's own tests" "$AVRA" test /tmp/library
    if ! "$AVRA" build /tmp/library link=whole >/tmp/built 2>/tmp/said; then
        wrong "the library does not build"
        return
    fi
    LIBRARY_DB=/tmp/library.db PORT=$VISITED "$(tail -1 /tmp/built)" >/tmp/served 2>&1 &
    app=$!
    curl -sS --retry 20 --retry-delay 1 --retry-connrefused -o /dev/null "http://127.0.0.1:$VISITED/login" 2>/dev/null
    sh /tmp/library/visit.sh "$VISITED" >/tmp/said 2>&1
    says /tmp/library/visit.said "the library answers a visit" "the library answers a visit otherwise"
    kill -TERM $app
    wait $app
    if curl -sS "http://127.0.0.1:$VISITED/login" >/tmp/said 2>&1; then wrong "the library answers after it was told to stop"; else ok "the library stops when it is told to"; fi
}

# A command-line tool as a user writes one: it reads JSON and asks an https address, built as one file.
ledger() {
    cp -R "$TREE/packages/avra3/install/ledger" /tmp/ledger
    if ! "$AVRA" build /tmp/ledger link=whole >/tmp/built 2>/tmp/said; then
        wrong "the ledger does not build"
        return
    fi
    sh /tmp/ledger/use.sh "$(tail -1 /tmp/built)" "$ASKED" >/tmp/said 2>&1
    says /tmp/ledger/use.expected "the ledger says what it should" "the ledger says another thing"
}

# The fns of its own C that the std package `$1`, laid, calls by name.
c_called() {
    grep -rhoE '^(export )?extern fn [A-Za-z_0-9]+' "$1" | awk '{ print $NF }' | sort -u >/tmp/called
    # a fn C defines begins its line by a type, and the line does not end the declaration
    find "$1" -name '*.c' -exec cat {} + | sed -nE -e '/;[[:space:]]*$/d' -e 's/^[A-Za-z_][A-Za-z_0-9 *]*[ *]([A-Za-z_0-9]+)\(.*/\1/p' | sort -u | comm -12 /tmp/called -
}
# What the manifest `$1` links by that whoever builds has to name: a hole with more of a word beside it. One that is a word whole may go unset.
c_wants() {
    sed -n -e '/^ *#/d' -e '/^\[link\]/,/^\[/p' "$1" | grep -oE '[^"][$][{][A-Z_]+[}]|[$][{][A-Z_]+[}][^"]' | sed 's/.*{\(.*\)}.*/\1/' | sort -u
}
# The program test of the std package `$1` that uses it: the one of the package's own name, else the longest.
c_program() {
    of=$TREE/packages/$1 own=$TREE/packages/$1/tests/${1#std-}/${1#std-}
    if [ -f "$own.expected" ]; then echo "$own"; return; fi
    find "$of" -path '*/tests/*' -name '*.expected' | sed 's/[.]expected$//' | sort | while read -r t; do
        ! grep -q "^use @std[.]${1#std-}[.]" "$t.av" || echo "$(($(wc -l <"$t.av"))) $t"
    done | sort -n | tail -1 | cut -d' ' -f2-
}

# Each std package laid here that has C of its own: a program test of the package's own built both ways and run, and how many of the fns of
# that C which the package calls stand in the whole image, since a program that only imports a package links none of it. What a package's C
# wants that no release brings is told by name, and the package is not counted.
with_c() {
    cd "$(dirname "$(readlink -f "$AVRA")")/../packages" || { : >/tmp/said; wrong "no std package is laid beside the compiler"; return; }
    all=0 linked=0
    for p in std-*; do
        [ -n "$(find "$p" -name '*.c' | head -1)" ] || continue
        grep -q '^\[lib\]' "$p/avra.toml" || { echo "none  $p's C is not tried: the package has no library to use"; continue; }
        wants=$(c_wants "$p/avra.toml" | paste -sd ' ' -)
        case " $wants " in
            "  ") ;;
            *" LLVM_PREFIX "*) echo "none  $p's C is not tried: it takes a C compiler and LLVM with its headers, in the folder LLVM_PREFIX names, and this system has neither"; continue ;;
            *) echo "none  $p's C is not tried: it takes a C compiler and what $wants names, and this system has neither"; continue ;;
        esac
        all=$((all + 1)) test=$(c_program "$p")
        [ -n "$test" ] || { : >/tmp/said; wrong "no program test of $p uses it"; continue; }
        name=$p-$(basename "$test")
        package "$name" "$test.av"
        prints "$name" "$test.expected" && prints "$name" "$test.expected" link=whole || continue
        c_called "$p" >/tmp/own
        # a Mac's names begin with a line
        held=$(($(tr '\0' '\n' <"$(tail -1 /tmp/built)" | grep -aE '^[A-Za-z_][A-Za-z_0-9]*$' | sed 's/^_//' | sort -u | comm -12 - /tmp/own | wc -l)))
        if [ "$held" -gt 0 ]; then
            linked=$((linked + 1))
            ok "$name link=whole holds $held of the $(($(wc -l </tmp/own))) fns of its C that $p calls"
        else
            cp /tmp/own /tmp/said
            wrong "$name link=whole holds no fn of $p's C"
        fi
    done
    cd /
    if [ $all -gt 0 ] && [ $linked -eq $all ]; then ok "$linked std packages of C: a program of each builds, runs and holds C of it"; else
        : >/tmp/said
        wrong "of $all std packages of C, $linked have a program that builds, runs and holds C of it"
    fi
}

# The page of the package `$1` built, as it is between edits and as it is given out, and left for the machine that tries to run: it prints
# what the file `$2` holds.
page() {
    cp "$2" "$PAGES/$1.expected"
    for way in developed --release; do
        began=$(ms) word=$way
        [ $way != developed ] || word=
        "$AVRA" build "/tmp/$1" --target wasm $word >/tmp/built 2>/tmp/said || { wrong "$1's page, $way, does not build"; continue; }
        took=$(($(ms) - began)) made=$(tail -1 /tmp/built)
        if grep -q "did not ship" /tmp/said; then wrong "$1's page, $way, asks for what did not ship"; else
            ok "$1's page, $way: built in $took ms, $(wc -c <"$made") octets"
        fi
        for m in "$made" "${made%.wasm}.asyncify.wasm"; do
            [ ! -f "$m" ] || cp "$m" "$PAGES/$1.$way.$(basename "$m" | cut -d. -f2-)"
        done
    done
}
paged_programs() {
    # what a user who begins with a page waits for: a store that holds nothing yet
    began=$(ms)
    if AVRA_MACHINE_STORE_DIR=$(mktemp -d) "$AVRA" build /tmp/hello --target wasm >/tmp/built 2>/tmp/said; then
        ok "a first page over an empty store: built in $(($(ms) - began)) ms"
    else
        wrong "a first page over an empty store does not build"
    fi
    page hello /tmp/hello.expected
    printf 'let t = spawn { 41 + 1 }\nprintln("${t.await}")\n' >/tmp/waits.av
    echo 42 >/tmp/waits.expected
    package waits /tmp/waits.av
    page waits /tmp/waits.expected
}

# A program over a library of a user's own, laid where `$NEAR` says, which stands on another that has a name the system has too: each name is
# the one its own library gives. One that no library has is refused by its name, however the program is built.
over_libraries() {
    printf 'extern fn near() -> i32\nextern fn getpagesize() -> i32\n\nprintln("${near()} ${getpagesize() > 4095}")\n' >/tmp/over.av
    echo "2 true" >/tmp/over.expected
    package over /tmp/over.av
    printf '\n[link]\nsearch = ["%s"]\nlibs = ["near"]\n' "$NEAR" >>/tmp/over/avra.toml
    prints over /tmp/over.expected
    prints over /tmp/over.expected link=whole
    echo 'println("${near()} ${getpagesize() > 4095} ${nowhere_at_all()}")' | cat /tmp/over/main.av - >/tmp/nowhere.av
    sed -i '' -e '1s/^/extern fn nowhere_at_all() -> i32\n/' /tmp/nowhere.av
    cp /tmp/nowhere.av /tmp/over/main.av
    for way in '' link=whole; do
        if ! "$AVRA" build /tmp/over $way >/tmp/said 2>&1 && grep -q nowhere_at_all /tmp/said; then ok "a name no library has is refused${way:+, $way}"; else
            wrong "a name no library has is not refused${way:+, $way}"
        fi
    done
}

# `$1` is ok where the rest, run in the project `$PROJECT`, ends well: in how many ms.
taken() {
    what=$1 began=$(ms)
    shift
    if (cd "/tmp/$PROJECT" && "$@") >/tmp/said 2>&1; then ok "$PROJECT: $what in $(($(ms) - began)) ms"; else wrong "$PROJECT: $what"; fi
}

# A folder `avra new` makes, `$@` its words, taken by each command as it stands: the first of them over a store no program was built in.
begun() {
    PROJECT=$1 began=$(ms)
    if (cd /tmp && "$AVRA" new "$@") >/tmp/said 2>&1; then ok "new $* in $(($(ms) - began)) ms"; else wrong "new $*"; fi
}

projects() {
    begun books
    taken "its first run" "$AVRA" run .
    if grep -qx "Hello, world!" /tmp/said; then ok "books greets"; else wrong "books does not greet"; fi
    each_command
    if (cd /tmp && "$AVRA" new books) >/tmp/said 2>&1 || ! grep -q "stands already" /tmp/said; then wrong "new writes over a folder"; else ok "new writes over no folder"; fi
    begun shop --web
    began=$(ms)
    (cd /tmp/shop && exec "$AVRA" dev --port 8123 .) >/tmp/dev 2>&1 &
    serving=$!
    if page_holds "Edit site.av"; then
        took=$(($(ms) - began))
        if [ $took -le $FIRST_PAGE_MOST ]; then ok "shop: dev serves it first after $took ms"; else wrong "shop: dev serves it first after $took ms, and $FIRST_PAGE_MOST are the most"; fi
        written_after /tmp/shop $began
        machine_told
    else wrong "shop: dev does not serve it"; fi
    answers "a hole of a route" 200 /count/7
    answers "a hole filled by no number" 404 /count/x
    answers "a route that is none" 404 /nowhere
    began=$(ms)
    sed 's/Edit site.av to change this page/My shop/' /tmp/shop/site.av >/tmp/edited && cp /tmp/edited /tmp/shop/site.av
    if page_holds "<h1>My shop</h1>"; then ok "shop: the first edit shows after $(($(ms) - began)) ms"; else wrong "shop: the first edit does not show"; fi
    kill $serving
    wait $serving
    began=$(ms)
    (cd /tmp/shop && PORT=8123 exec "$AVRA" run .) >/tmp/dev 2>&1 &
    serving=$!
    if page_holds "<h1>My shop</h1>"; then ok "shop: run serves it after $(($(ms) - began)) ms"; else wrong "shop: run does not serve it"; fi
    kill $serving
    wait $serving
    each_command
}

# The web app served answers $1 by the status $2, asked for $3.
answers() {
    got=$(curl -s -m 5 -o /tmp/said -w '%{http_code}' "http://127.0.0.1:8123$3")
    if [ "$got" = "$2" ]; then ok "$PROJECT: $1 is answered $2"; else wrong "$PROJECT: $1 is answered $got, not $2"; fi
}

each_command() {
    taken check "$AVRA" check .
    taken test "$AVRA" test .
    taken build "$AVRA" build .
    taken "fmt --check" "$AVRA" fmt --check .
}

# C of a package's own takes a C compiler, and is refused by its file's name where none stands.
c_refused() {
    printf 'extern fn own_n() -> int\n\nprintln("${own_n()}")\n' >/tmp/with_c.av
    package with_c /tmp/with_c.av
    mkdir -p /tmp/with_c/c
    echo 'long own_n(void) { return 7; }' >/tmp/with_c/c/own.c
    if ! "$AVRA" build /tmp/with_c >/tmp/said 2>&1 && grep -q "own\.c.* is C and no C compiler stands here" /tmp/said; then
        ok "C of a package's own is refused by name"
    else
        wrong "C of a package's own is not refused by name"
    fi
}

# The store looked over, once, whatever a build left running does to it meanwhile. One that is not whole is kept as it lies.
store_whole() {
    if "$AVRA" --verify >/tmp/said 2>&1; then ok "its store is whole"; return; fi
    wrong "its store is whole"
    cp -R "$HOME/.avra/shared-store" "$STORES/$ID-$VERSION_ID" && echo "        it is kept as $ID-$VERSION_ID"
}

inside() {
    if mac; then
        ID=macos VERSION_ID=$(sw_vers -productVersion)
        PRETTY_NAME="macOS $VERSION_ID"
    else
        . /etc/os-release
        export HOME=/root DEBIAN_FRONTEND=noninteractive
    fi
    echo "=== $PRETTY_NAME, $(uname -m)"
    export LC_ALL=C
    AVRA=$HOME/.avra/bin/avra
    mac || well "what the installer asks for" needed
    no_compiler
    installed "$1"
    if [ -x "$AVRA" ]; then
        again
        projects
        ! mac || first_page_steps
        hello first
        hello edited
        hello whole link=whole
        programs
        dev
        with_c
        library
        ledger
        paged_programs
        c_refused
        [ -z "${NEAR:-}" ] || over_libraries
        store_whole
    fi
    echo "ended $PRETTY_NAME"
}

case ${1:-} in
    '') sed -n '2,10s/^# \{0,1\}//p' "$0"; exit 2 ;;
    inside) inside "$2" ;;
    asks) shift; ask_timed "$@" ;;
    *) tried "$@" ;;
esac
