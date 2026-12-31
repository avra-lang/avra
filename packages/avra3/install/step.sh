# What the making of a release says as it goes: read by make.sh.

began=$(date +%s)
say() { echo "[$(($(date +%s) - began))] $*"; }

SAID=${SAID:-/tmp/said} TOLD_S=${TOLD_S:-60}

# `$3...` run, called `$2`, its words shown only where it fails. One that goes on is told each `TOLD_S` with the last it said, and
# after `$1` seconds it is ended and fails: a step that hangs or goes round says nothing of itself.
step() {
    most=$1 what=$2 from=$(date +%s) told=0
    shift 2
    "$@" >"$SAID" 2>&1 &
    work=$!
    while sleep 1 && kill -0 $work 2>/dev/null; do
        gone=$(($(date +%s) - from))
        if [ $gone -ge "$most" ]; then
            kill $work
            failed "it was not done after $most s"
        elif [ $gone -ge $((told + TOLD_S)) ]; then
            told=$gone
            say "$what: at work for $gone s, and said last: $(tail -1 "$SAID" | cut -c1-160)"
        fi
    done
    wait $work || failed "it ended $?"
    say "$what"
}

failed() { tail -30 "$SAID"; say "$what: FAILED, $1"; exit 1; }
