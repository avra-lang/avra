# WORK SIDE BY SIDE, AS WIDE AS THE MACHINE ALLOWS, said in the order it was asked. Sourced by a tool
# that runs independent jobs (`. "$(dirname "$0")/lib/slots.sh"`).
#
#   slots <mb>               how many jobs of <mb> each run at once: every core, never past the memory
#                            available now; at least one
#   slotted <width> <cmd…>   <cmd> started in the background once fewer than <width> slotted jobs run
#   slotted_wait             every slotted job ended
#
# A job writes its own output and status where it was told, so what the tool says after `slotted_wait`
# is read in the order the jobs were asked, never the order they ended.

if [ -z "${slots_loaded:-}" ]; then
    slots_loaded=1
    slotted_pids=
fi

# The cores this machine has.
slots_cores() {
    if command -v nproc >/dev/null 2>&1; then nproc; else sysctl -n hw.ncpu 2>/dev/null || echo 1; fi
}

# The memory available now, in MB: Linux's MemAvailable, else half of what the machine has.
slots_memory() {
    if [ -r /proc/meminfo ]; then
        awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo
    else
        echo $(( $(sysctl -n hw.memsize 2>/dev/null || echo 2147483648) / 2097152 ))
    fi
}

slots() {
    cores=$(slots_cores)
    room=$(( $(slots_memory) / $1 ))
    width=$cores
    [ "$room" -ge "$width" ] || width=$room
    [ "$width" -ge 1 ] || width=1
    echo "$width"
}

# The slotted jobs still running, their pids kept.
slots_running() {
    still=
    for p in $slotted_pids; do
        if kill -0 "$p" 2>/dev/null; then still="$still $p"; fi
    done
    slotted_pids=$still
    set -- $still
    echo $#
}

slotted() {
    width=$1
    shift
    while [ "$(slots_running)" -ge "$width" ]; do sleep 1; done
    "$@" &
    slotted_pids="$slotted_pids $!"
}

slotted_wait() {
    for p in $slotted_pids; do wait "$p" 2>/dev/null || :; done
    slotted_pids=
}
