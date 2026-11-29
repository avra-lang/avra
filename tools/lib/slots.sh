# PROCESSES BOUNDED BY MEMORY SLOTS, THEIR WORDS IN ORDER. Sourced by a tool whose items are independent:
# each item runs as a process of its own, as many at once as the machine has cores and the memory holds
# slots of `per_mb`, its words kept apart and said in the items' order whatever order they end in.
#
#   slots_of <per_mb>                     how many items run at once: the cores, fewer where the memory
#                                         available holds fewer slots of `per_mb`, never fewer than one
#   slots_run <dir> <per_mb> <command>    each line of stdin an item, run as `<command> <item>` with its
#                                         words in <dir>/<n>.log; then every log said in order, and the
#                                         status the first failing item answered, else 0
slots_of() {
    cores=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 1)
    free_mb=$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2>/dev/null)
    [ -n "$free_mb" ] || free_mb=$(( $1 * cores ))
    held=$(( free_mb / $1 ))
    [ "$held" -lt "$cores" ] && cores=$held
    [ "$cores" -lt 1 ] && cores=1
    echo "$cores"
}
slots_run() {
    dir=$1; per=$2; shift 2
    mkdir -p "$dir"
    awk '{ print NR "\t" $0 }' >"$dir/items"
    # each item: its words to <n>.log and its status to <n>.status, `$@` the command it runs
    cut -f1 "$dir/items" | xargs -P "$(slots_of "$per")" -I{} sh -c '
        dir=$1; n=$2; shift 2
        item=$(awk -F"\t" -v n="$n" "\$1 == n { print \$2; exit }" "$dir/items")
        "$@" "$item" >"$dir/$n.log" 2>&1
        echo $? >"$dir/$n.status"' slot "$dir" {} "$@"
    said=0
    for n in $(cut -f1 "$dir/items"); do
        cat "$dir/$n.log"
        st=$(cat "$dir/$n.status" 2>/dev/null || echo 1)
        [ "$said" = 0 ] && [ "$st" != 0 ] && said=$st
    done
    return "$said"
}
