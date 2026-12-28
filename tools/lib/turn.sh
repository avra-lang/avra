# ONE AT A TIME ON THIS MACHINE: a turn is a folder holding the pid of whoever took it. One whose holder is gone is cleared.
#
# WHO PUTS THE PID THERE HAS IT, and not who made the folder: the `mkdir` of a runner says to two at once that each made it.

# Take the turn $1, waiting $2 seconds at most for whoever holds it. Answers 1 where the wait is over, and 2 where the program $3,
# which the holder was making, stands.
turn_taken() {
    waited=0
    while ! turn_claimed "$1"; do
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
}

# This process's pid put in the turn $1 where none stands: the shell makes that file or fails.
turn_claimed() { mkdir "$1" 2>/dev/null; (set -C; printf '%s\n' $$ > "$1/pid") 2>/dev/null; }

# The turn $1 let go of by one rename, so nobody takes one whose folder is half gone.
turn_over() { mv "$1" "$1.over.$$" 2>/dev/null || :; rm -rf "$1.over.$$"; }
