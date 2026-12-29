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

# The same, in the order it was asked for: each asking stands in the line beside the turn, named by its rank $3, the lowest first, then by when it
# came and its pid. One whose process is gone is passed over.
turn_in_order() { # <turn> <seconds> <rank>
    ordered=0 place=$1.line/$3-$(date +%s)-$$ took=1
    while :; do
        # who left the line last took its folder away
        [ -e "$place" ] || { mkdir -p "$1.line"; : > "$place"; } 2>/dev/null
        if [ "$(turn_first "$1.line")" = "${place##*/}" ] && turn_taken "$1" 0; then took=0; break; fi
        [ "$ordered" -lt "$2" ] || break
        ordered=$((ordered + 1))
        sleep 1
    done
    find "$place" -delete 2>/dev/null
    rmdir "$1.line" 2>/dev/null || :
    return $took
}

# The first asking that stands in the line $1, those whose process is gone let go of.
turn_first() {
    for one in $(ls "$1" | sort -t- -k1,1n -k2,2n -k3,3n); do
        if kill -0 "${one##*-}" 2>/dev/null; then printf '%s\n' "$one"; return; fi
        find "$1/$one" -delete 2>/dev/null
    done
}

# This process's pid put in the turn $1 where none stands: the shell makes that file or fails.
turn_claimed() { mkdir "$1" 2>/dev/null; (set -C; printf '%s\n' $$ > "$1/pid") 2>/dev/null; }

# The turn $1 let go of by one rename, so nobody takes one whose folder is half gone.
turn_over() { mv "$1" "$1.over.$$" 2>/dev/null || :; rm -rf "$1.over.$$"; }
