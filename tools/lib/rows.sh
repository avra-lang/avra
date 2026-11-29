# ROWS BESIDE ONE ANOTHER: a list of commands run as processes at once, as many as memory holds, each
# its words whole in its own log and its verdict judged in the order the rows were named. The caller
# sets `out` (the directory every log and the `rows` file land in), `ROW_SECS` (each row's bound),
# `root` (the tree), `beside` (how many slots, `rows_slots`) and `rows_solo` (` <row> … `, the rows that
# run alone: they read a clock or write what others read), and keeps the counts `rows`, `failed` and
# `failures` these write. tools/gate.sh and tools/gate_changed.sh run their rows through it; a run
# that ends, by a signal or its bound, ends every row it launched (tools/lib/scratch.sh's exit).
. "$(dirname "$0")/lib/scratch.sh"

# the names after `$1` (a prefix), those `rows_solo` names last, each list in its own order: a solo row
# drains every slot, so the rows that share run beside one another before it and none waits behind it
solo_last() {
    p=$1; shift
    for n in "$@"; do case ${rows_solo:-} in *" $p$n "*) ;; *) echo "$n" ;; esac; done
    for n in "$@"; do case ${rows_solo:-} in *" $p$n "*) echo "$n" ;; esac; done
}

# how many AVRA_SLOT_MB slots the memory this machine has available holds, at least one
rows_slots() {
    avail=$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2>/dev/null)
    n=$(( ${avail:-0} / ${AVRA_SLOT_MB:-3500} ))
    [ "$n" -ge 1 ] || n=1
    echo "$n"
}

# the rows that run alone among the keepers, each name prefixed by `$1`, as ` <row> … `: the keeper
# registry's `solo` set, those that read a clock or write what others read
rows_solo_of() {
    ./wisp keepers --sets 2>/dev/null | awk -v p="$1" '$1 == "KEEPERS_SOLO" { for (i = 3; i <= NF; i++) printf " %s%s", p, $i } END { print " " }'
}

# the slots the row `$1` holds while it runs beside others: every one for a row `rows_solo` names, else
# its measured peak (tools/gate/row.peaks, `measured`) in AVRA_SLOT_MB slots, at least one and at most `beside`
row_weight() {
    case ${rows_solo:-} in *" $1 "*) echo "$beside"; return ;; esac
    r_slot=${AVRA_SLOT_MB:-3500}
    r_peak=$(awk -v n="$1" '$1 == n { print $2; exit }' "$root/tools/gate/row.peaks" 2>/dev/null)
    r_w=$(( (${r_peak:-0} + r_slot - 1) / r_slot ))
    [ "$r_w" -ge 1 ] || r_w=1
    [ "$r_w" -le "$beside" ] || r_w=$beside
    echo "$r_w"
}

# the resident megabytes of the process `$1` and every process under it, now
tree_mb() {
    ps -A -o pid= -o ppid= -o rss= 2>/dev/null | awk -v root="$1" '
        { up[$1] = $2; kb[$1] = $3 }
        END {
            inside[root] = 1
            do { grew = 0; for (p in up) if (!(p in inside) && (up[p] in inside)) { inside[p] = 1; grew = 1 } } while (grew)
            for (p in inside) sum += kb[p]
            print int(sum / 1024)
        }'
}

# the process `$1` and every process under it, one a line
tree_pids() {
    ps -A -o pid= -o ppid= 2>/dev/null | awk -v root="$1" '
        { up[$1] = $2 }
        END {
            inside[root] = 1
            do { grew = 0; for (p in up) if (!(p in inside) && (up[p] in inside)) { inside[p] = 1; grew = 1 } } while (grew)
            for (p in inside) print p
        }'
}

# EVERY ROW STILL RUNNING WHEN THE RUN ENDS ENDS WITH IT, its whole tree: a run a signal or its bound
# ends would otherwise leave the rows it launched running on, unjudged
rows_abandoned() {
    for r_pf in "$out"/.beside/*.pid; do
        [ -f "$r_pf" ] || continue
        r_tree=$(tree_pids "$(cat "$r_pf")")
        [ -z "$r_tree" ] || kill -TERM $r_tree 2>/dev/null
    done
    return 0
}

# a row's command, bounded, its words to `$1`, its peak in MB — the most its process tree held at
# once, sampled each second beside it — written to `$2`: its status
measured() {
    m_log=$1; m_peak=$2; shift 2
    sh tools/bounded.sh "$ROW_SECS" "$@" >"$m_log" 2>&1 9>&- &
    m_cmd=$!
    ( m_most=0
      while kill -0 "$m_cmd" 2>/dev/null; do
          m_now=$(tree_mb "$m_cmd")
          [ "${m_now:-0}" -le "$m_most" ] || { m_most=$m_now; echo "$m_most" >"$m_peak"; }
          sleep 1
      done ) 9>&- &
    m_sampler=$!
    wait "$m_cmd"
    m_st=$?
    kill "$m_sampler" 2>/dev/null
    wait "$m_sampler" 2>/dev/null
    return "$m_st"
}

# a row launched beside the others once its slots are free (`row_weight`): its words whole in its own
# log, its verdict and peak kept for `rows_joined` under its place in the order the rows were named.
# The slots are tokens in a pipe (fd 9) — a row takes its slots to start and gives them back when it
# ends — so a row waits on a read, never on a clock. Only this shell takes tokens, one row at a time,
# so a row waiting for several never holds some while another waits.
row_beside() {
    name=$1; shift
    rows=$((rows + 1))
    if [ -z "${slots:-}" ]; then
        [ -n "${rows_armed:-}" ] || { scratch_also rows_abandoned; rows_armed=1; }
        mkdir -p "$out/.beside"
        slots=$out/.beside/slots
        mkfifo "$slots"
        exec 9<>"$slots"
        r_i=0
        while [ "$r_i" -lt "$beside" ]; do echo >&9; r_i=$((r_i + 1)); done
    fi
    r_w=$(row_weight "$name")
    r_i=0
    while [ "$r_i" -lt "$r_w" ]; do read -r _ <&9; r_i=$((r_i + 1)); done
    beside_n=$(( ${beside_n:-0} + 1 ))
    r_id=$(printf '%05d' "$beside_n")
    echo "$name" >>"$out/.running"
    (
        t0=$(date +%s)
        if measured "$out/$name.log" "$out/.beside/$r_id.peak" "$@"; then r_v=pass; else r_v=FAIL; fi
        echo "$name $r_v $(( $(date +%s) - t0 )) $(cat "$out/.beside/$r_id.peak" 2>/dev/null || echo 0)" >"$out/.beside/$r_id.done"
        r_i=0
        while [ "$r_i" -lt "$r_w" ]; do echo >&9; r_i=$((r_i + 1)); done
    ) </dev/null &
    echo "$!" >"$out/.beside/$r_id.pid"
}

# every row launched beside the others waited out, each judged in the order it was named
rows_joined() {
    wait
    for r_d in "$out"/.beside/*.done; do
        [ -f "$r_d" ] || continue
        read -r r_n r_v r_s r_p <"$r_d"
        echo "row $r_n $r_v ${r_s}s" >>"$out/rows"
        [ "${r_p:-0}" = 0 ] || echo "fact peak $r_n $r_p" >>"$out/rows"
        [ "$r_v" = pass ] || { failed=$((failed + 1)); failures="$failures $r_n"; }
    done
    if [ -n "${slots:-}" ]; then exec 9>&-; slots=; fi
    [ ! -d "$out/.beside" ] || find "$out/.beside" -delete
    : >"$out/.running"
    beside=1
}

