# Where the first page of a new web app spends its time, step by step: read by bare.sh, whose names it uses. Each line it says begins
# with `step`, and none of them is a check.

# The files the app in `$1` was given since `$2`, each by when it was made and last written, in ms after that: told of the first page a
# system ever served, which nothing stands beside to watch.
written_after() {
    find "$1/build" -maxdepth 2 | while read -r f; do
        if mac; then stat -f '%FB %Fm %N' "$f"; else stat -c '%.3W %.3Y %n' "$f"; fi
    done | awk -v from="$2" '{ printf "step    made after %6d ms, written after %6d: %s\n", $1 * 1000 - from, $2 * 1000 - from, $3 }' | sort -k4n | head -20
}

# What the machine is, and what else works on it.
machine_told() {
    if mac; then
        echo "step  $(sysctl -n machdep.cpu.brand_string), $(sysctl -n hw.ncpu) cores, $(($(sysctl -n hw.memsize) / 1048576)) MB, load $(sysctl -n vm.loadavg)"
        ps -Aro pcpu=,time=,comm= | head -6 | sed 's/^/step    busy: /'
    else
        echo "step  $(nproc) cores, load $(cat /proc/loadavg)"
    fi
}

# The same work each time, in ms: how fast the machine is now.
yardstick() {
    from=$(ms)
    awk 'BEGIN { for (i = 0; i < 5000000; i++) s += i }'
    echo $(($(ms) - from))
}

# What dev asks of the compiler, asked of it and timed: a line in `$STEPS` with the verb, when it began and ended, and the processor time it took.
ask_timed() {
    from=$(ms) verb=$1
    [ "$verb" != build ] || set -- "$@" ${TIMED:-}
    "$AVRA" "$@" 2>"$STEPS.$verb"
    status=$?
    ended=$(ms)
    # asked in this shell, for one it starts has spent nothing
    times >"$STEPS.times"
    echo "$verb $from $ended $(tail -1 "$STEPS.times")" >>"$STEPS"
    cat "$STEPS.$verb" >&2
    exit $status
}

# What `$1` says of the verb `$2` in `$STEPS`: its column `$3`.
step_of() { awk -v verb="$1" -v at="$2" '$1 == verb { print $at; exit }' "$STEPS"; }

# How long the jobs a build leaves behind are given to end before the next round, in seconds.
SETTLES=4

# One first page over a store that holds nothing yet, as round `$1`: `books` made and run, then `shop` made and served.
page_round() {
    sleep $SETTLES
    at=/tmp/round$1 speed=$(yardstick)
    mkdir "$at" && cd "$at" || return
    export AVRA STEPS="$at/steps" AVRA_MACHINE_STORE_DIR="$at/store" TREE
    : >"$STEPS"
    from=$(ms)
    { "$AVRA" new books && (cd books && "$AVRA" run .) && "$AVRA" new shop --web; } >/tmp/said 2>&1 || { echo "step  round $1 did not begin: $(tail -1 /tmp/said)"; return; }
    books=$(($(ms) - from)) began=$(ms)
    (cd shop && AVRA_COMPILER=/tmp/asks exec "$beside/avra-dev" dev --port 8123 .) >/tmp/dev 2>&1 &
    serving=$!
    if page_holds "Edit src/site.av"; then
        served=$(ms) asked=$(step_of code 2) told=$(step_of code 3) from=$(step_of build 2) built=$(step_of build 3)
        echo "step  round $1$2: $((served - began)) ms: dev begins $((asked - began)), asks what is imported $((told - asked)), makes ready $((from - told)), builds $((built - from)) (processor $(step_of build 4) own, $(step_of build 5) the system's), serves $((served - built)); before it, a store begun and books run $books; the yardstick $speed"
    else
        echo "step  round $1$2 served no page: $(tail -1 /tmp/said)"
    fi
    kill $serving
    wait $serving
    [ -z "${TIMED:-}" ] || sed 's/^/step    /' "$STEPS.build"
}

# A program's first starts, `$1` copied to a new file, in ms.
starts() {
    cat "$1" >/tmp/started && chmod +x /tmp/started
    took=
    for _ in 1 2 3; do
        from=$(ms)
        /tmp/started --help >/dev/null 2>&1
        took="$took $(($(ms) - from))"
    done
    echo "step  $(basename "$1"), $(($(wc -c <"$1"))) octets, copied anew and started three times:$took ms"
}

# The first page again and again on a Mac, each time over a store of its own, and then with the build's own table of where its time went;
# each done as this system says its release, and as the one the release was made for.
first_page_steps() {
    beside=$(dirname "$(readlink -f "$AVRA")") made_for=$(sed -n 's/^MACOS=\([0-9.]*\).*/\1/p' "$TREE/packages/avra3/install/llvm.sh")
    printf '#!/bin/sh\nexec sh "%s/packages/avra3/install/bare.sh" asks "$@"\n' "$TREE" >/tmp/asks && chmod +x /tmp/asks
    for n in 1 2 3 4; do
        [ $n -lt 4 ] || export TIMED=--time
        (page_round $n "${TIMED:+, timed}")
        (export MACOSX_DEPLOYMENT_TARGET="$made_for"; page_round $n-for "${TIMED:+, timed}, as macOS $made_for")
    done
    unset TIMED
    starts "$beside/avra-dev"
    starts "$(readlink -f "$AVRA")"
    machine_told
}
