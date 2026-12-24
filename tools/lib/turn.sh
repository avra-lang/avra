# ONE AT A TIME ON THIS MACHINE: a turn is a folder holding the pid of whoever took it. One whose holder is gone is cleared.

# Take the turn $1, waiting $2 seconds at most for whoever holds it. Answers 1 where the wait is over, and 2 where the program $3,
# which the holder was making, stands.
turn_taken() {
    waited=0
    while ! mkdir "$1" 2>/dev/null; do
        [ -n "${3:-}" ] && [ -x "$3" ] && return 2
        holder=$(cat "$1/pid" 2>/dev/null)
        if [ -n "$holder" ]; then
            if ! kill -0 "$holder" 2>/dev/null; then turn_over "$1"; continue; fi
        elif [ "$waited" -ge 5 ]; then
            turn_over "$1"
            continue
        fi
        waited=$((waited + 1))
        [ "$waited" -le "$2" ] || return 1
        sleep 1
    done
    { printf '%s\n' $$ > "$1/pid"; } 2>/dev/null || :
}

turn_over() { rm -rf "$1"; }
