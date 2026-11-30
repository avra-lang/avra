#!/bin/sh
# THE GATE, IN SLICES: every receipt a landing is held to, cut into slices that each run alone in a
# tree of their own, so N machines run N slices at once and the gate takes as long as its longest
# slice. A slice builds the compiler of HEAD itself when build/avra was built from anything else,
# runs every row on the program layer, the net off but where a row's claim is the net, empties the
# stores a cold row reads, bounds every command, keeps each row's words under build/gate/<slice>/, and
# ends with ONE line:
#   GATE <slice> <sha8> PASS|FAIL|OVER rows=<n> failed=<n> <seconds>s
# exiting 0 on PASS, 1 on FAIL or OVER. A SLICE HAS A WALL BUDGET (GATE_SLICE_SECS, 900 s; 1500 s for keepers-heavy-1), its
# compiler build included: one past it is stopped, its rows say `row <slice> OVER`, its verdict OVER.
#
#   sh tools/gate.sh list               each slice, one a line, with what it holds
#   sh tools/gate.sh jobs               the runner jobs: each job, then the slices it runs, dealt by seconds
#   sh tools/gate.sh pkgs-suites [<base>]   the suites the pkgs family runs over the diff from <base> (every one, with none)
#   sh tools/gate.sh seconds <log…>     each suite row's measured seconds (`fact path <path> <n>`) kept in
#                                       tools/gate/path.seconds, which the cli's shares are dealt by
#   sh tools/gate.sh <slice> [arg]      one slice; the idioms slices take the base sha their diff starts at
#   sh tools/gate.sh seed               build/gate/compiler-<sha8>.tar.gz: HEAD's compiler of generation 2,
#                                       built here first where none of HEAD's stands, and every object a
#                                       tree links with; `pack` is its other name. Run it once; every slice
#                                       then starts from `unpack` and builds no compiler but a cost slice's
#                                       census compiler.
#   sh tools/gate.sh unpack <file>      seeds this tree from a pack, and holds its stamp to HEAD's: a
#                                       seeded slice builds no compiler
#   sh tools/gate.sh suites [<pkg>]     build/gate/suites-<pkg>-<sha8>.tar.gz: std-avrac's and the cli's whole suites, made
#                                       once; a part that finds it runs its share of each and makes none
#   sh tools/gate.sh peaks <file…>      one kind of the parts' .path-<kind> files folded, each path at the most any
#                                       says: what a landing keeps beside the builder for the next gate's
#                                       suites to carry
#   sh tools/gate.sh census             build/gate/census-<sha8>.tar.gz: the census compiler, built by the
#                                       seed's compiler of generation 2, with its record. Run once after
#                                       the seed; a cost slice that holds it builds no census compiler.
#
# A test row runs every suite (AVRA_SUITE_ALL=1), so it names every failing case, never only the first.
#
. "$(dirname "$0")/lib/scratch.sh"
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root" || exit 1
unset AVRA_PROGRAM AVRA_PROGRAM_MODE
export AVRA_SUITE_ALL=1
# the flag a test row runs a share of a package's whole suite under, set by `suites_laid` where the gate made
# that suite once; empty, a row makes the suite of its own paths
suite_share=""
# wisp is built once, by HEAD's compiler, the one this gate seeds: ./wisp would otherwise
# take main's published compiler on a Linux runner, a stranger to this tree's laws
./wisp --compiler "$root/build/avra" --path >/dev/null || :

# the bound of one row, and of a compiler build
ROW_SECS=${GATE_ROW_SECS:-2400}
# every `test` row's failing NAMES are held to tools/gate/<package>.names, the cases a sandbox fails
# the packages whose tests the doors slices run
DOORS_A="std-json std-task std-validate std-text std-sql std-queue std-time"
DOORS_B="std-ui std-http"

every_slice() {
    cat <<'EOF'
build-cli  the cli built cold, then warm over the store the cold build left
idioms-avrac  check --baseline tools/idioms.baseline on std-avrac, as tools/gate_changed.sh checks a lane's
idioms-cli    the same on cli
fmt        fmt --check on every .av the diff from <base> changes (`avra fmt --check --base`, the hook's own check); <base> is the program landed last, never a batch's own base
sound      AVRA_SOUND_CHECK=1 check packages/cli, the memory pass's proof run over the program, 0 defects; AVRA_VERIFY_LLVM=1 build packages/cli, every emitted fn verified
cost-proofs make cost, COST_PART=proofs: what one literal of the cli edited and built warm proves, as keyed rows (proofs)
cost-answers the snapshot's std answers, made once by this tree's compiler of generation 2 at plain speed (cost.sh --uncounted, COST_PART=answers) for every slice that lays them — the census compiler's print is generation 2's, so a census run lays them as they stand
cost-rows-agree COST_PART=agree: the matrix's cold cell by the census compiler and by generation 2, every pass row alike — what lets the matrix run uncounted
cost-cold-a make cost, COST_PART=cold-a: the census compiler (built here by this tree's of generation 2) over the record under cost/'s snapshot — build-cli; every count within 0.05% of its row
cost-cold-b make cost, COST_PART=cold-b: check-program, and the cli's check over an empty store, the store's fill
cost-laid  make cost, COST_PART=laid: the cli's cold check over the std answers the census compiler makes of the snapshot's std, laid into an empty store
cost-warm  make cost, COST_PART=warm: the cli's cold check, counted, and the noop check over the store it left
cost-matrix-check-bare cost.sh --uncounted, COST_PART=matrix-check-bare: the warm-edit matrix — every kind of edit and its taking back, met by a warm check of the cli, no std answers laid; each pass's asks per cell a row, each wall said; run by generation 2, which prints them as the census does (cost-rows-agree)
doors-a    test std-json std-task std-validate std-text std-sql std-queue std-time; graph: its suite, its build, the native smoke over the built binary, the unrelated consumer
ui-board   the UI board: its wasm claims over the page glue (tools/ui_board.sh), its native binary's symbols and bytes (tools/ui_board_native.sh), and `avra dev` serving it (witness_board_dev.sh)
ui-browser the UI board's pages in headless Firefox (tools/ui_board_browser.sh), over the dev server the gate built once
storyboard test std-ui_gallery: every view std-ui declares told by a story, every case's semantic snapshot on each target held to its golden; then every case under every dial judged in headless Firefox (tools/storyboard_browser.sh)
findings-a tapes --findings on std-avrac and cli, 0 refusals
findings-b the same on a third of every other package, dealt in turn
findings-c the next third
findings-d the last third
warnings-a witness_program_warnings — the cli built cold and again with no change
warnings-b witness_program_warnings — the cases under tools/program-warnings/, against their frozen warnings
warnings-c witness_program_warnings — the cli edited, built warm on the program layer
edit       witness_program_edit whole — the packages of their own, the fixture's numbered edits, its rename and its modes — the frontier walk checked
keepers-a1 every keeper of KEEPERS_A1 no other slice runs, a row each
keepers-wasm the same of KEEPERS_WASM, the browser's libraries beside it
keepers-clock clock-holds, the keeper that reads a stopwatch, alone on its runner
keepers-heavy-1 witness_place_kill, a tools witness too long to share (892 s on train35), alone, its budget 1500 s
keepers-heavy-2 witness_machine_store, a tools witness too long to share (412-712 s), alone
keepers-seat-mutants seat-mutants, a share of the program tests' `let`s each given a type its value is not and refused by check, the share moving with HEAD, a worker a core
keepers-work-moved work-moved, store_fuzz's model edits each warm over the one before, held to what its step reached, alone
EOF
    splits | while IFS='|' read -r family parts what; do
        n=1
        while [ "$n" -le "$parts" ]; do
            printf '%-10s %s — part %d of %d\n' "$family-$n" "$what" "$n" "$parts"
            n=$((n + 1))
        done
    done
}

# WHAT THE COST RECORD MEASURES: the compiler's source, the record itself and the tools that run and judge it.
# A tree that moved none of them since program measures what program's record already holds, so its gate
# runs no cost slice; with no program to diff from, every one runs. A package's tests/ are never the
# compiler's source (tools/compiler_paths.sh), so a change there moves no count and no judge
cost_moved() {
    base=$(git -C "$root" merge-base origin/program HEAD 2>/dev/null) || return 0
    ! git -C "$root" diff --quiet "$base" HEAD -- $(sh "$root/tools/compiler_paths.sh" "$root") cost tools/cost.sh tools/cost.candidates \
        tools/census_compiler.sh tools/gate.sh packages/wisp ':(exclude,glob)**/tests/**'
}

# A COST PART'S MEASURING KEY: what its counts are a function of — the census compiler's source, the
# snapshot every workload runs over, the tools that measure (wisp holds the edit table), and the part and
# its share of the edits. The record and the candidates are left out: they judge a count and move none
measure_key() {
    {
        sh "$root/tools/compiler_paths.sh" --key "$root"
        cat "$root/cost/SNAPSHOT"
        git -C "$root" ls-files -s -- tools/cost.sh tools/std_answers.sh tools/memcap.sh tools/census_compiler.sh tools/gate.sh packages/wisp
        echo "part $1 edits ${2:-}"
    } | sha256sum | cut -d' ' -f1
}

# kept_run <key>: the slice's run the last landing measured under <key> laid at build/cost (gate.yml lays
# the release's runs at build/gate/cost-kept), said; fails where none was measured under it
kept_run() {
    kept_t="$root/build/gate/cost-kept/$slice.tar.gz"
    [ -f "$kept_t" ] || return 1
    tar -tzf "$kept_t" | awk '$0 !~ /^cost(\/|$)/ || $0 ~ /(^|\/)\.\.(\/|$)/ { bad = 1 } END { exit bad }' || return 1
    [ "$(tar -xzOf "$kept_t" cost/measure.key 2>/dev/null)" = "$1" ] || return 1
    rm -rf "$root/build/cost" && tar -xzf "$kept_t" -C "$root/build" || return 1
    echo "fact cost-kept $slice measured at landing under key $(printf '%.12s' "$1") — judged, not run" >>"$out/rows"
}

# a cost part `$1` (with its edits' share `$2`) measured by `$3…`, or the landing's run under the same key
# judged in its place; a measured run carries its key, so a landing publishes what it was measured under
measured_or_kept() {
    mk_part=$1 mk_share=$2
    shift 2
    mk_key=$(measure_key "$mk_part" "$mk_share")
    if kept_run "$mk_key"; then
        row "cost-$mk_part" sh "$root/wisp" cost judge build/cost
        return
    fi
    "$@"
    st=$?
    [ ! -f build/cost/snapshot ] || echo "$mk_key" > build/cost/measure.key
    return $st
}

# generation 2 held where it differs from generation 1: its fixed point, its emit of the cli against generation
# 1's, and its pack
# no package's kept answers: a guard leg that reads a kept build or a kept emit compares nothing, and two
# generations of one source carry one stamp
caches_gone() { find packages -depth -path '*/.avra-cache*' -delete; }
gen2_held() {
    cp build/avra "$out/avra-gen2"
    cap=$(awk '/^MemTotal:/ { print int($2 / 1024) - 1200 }' /proc/meminfo)
    for g in gen2 gen1; do
        cp "$out/avra-$g" build/avra
        caches_gone
        row "emit-$g" sh -c "AVRA_CAP_MB=$cap ./avra emit packages/cli > '$out/emit-$g.ll'"
    done
    cp "$out/avra-gen2" build/avra
    cmp -s "$out/emit-gen1.ll" "$out/emit-gen2.ll"
    judged gen2-emits-as-gen1 $?
    find "$out/emit-gen1.ll" "$out/emit-gen2.ll" -delete
    caches_gone
    row compiler-gen3 env AVRA_PROGRAM_NET=0 AVRA_STD_ANSWERS=0 make avra
    cmp -s build/avra "$out/avra-gen2" || echo "fact gen3-differs $(differs_at "$out/avra-gen2" build/avra)" >>"$out/rows"
    cmp -s build/avra "$out/avra-gen2"
    judged gen3-is-gen2 $?
    cp "$out/avra-gen2" build/avra
    row gen2-pack tar -czf "build/gate/compiler-gen2-$sha8.tar.gz" $(packed)
    find "$out/avra-gen2" -delete
}

# THE SLICES THIS TREE'S GATE RUNS: every slice, the cost slices only where what they measure moved
slices() {
    if cost_moved; then every_slice; else every_slice | grep -v '^cost-'; fi
}

# THE SPLITS: a slice too long for one runner is the parts of its own list, dealt in turn — its family,
# how many parts, what the list holds. `list` names each part (the workflow's matrix is that list) and a
# part runs its share; a row, a case or a path added joins its family's list, never one part's.
splits() {
    cat <<'EOF'
avrac|30|test packages/std-avrac — every test-holding dir and file of src/ (avrac_units), dealt by what their spec files cost in the suite pack's last landing (dealt_by_costs)
avrac-heavy|4|test packages/std-avrac's program tests that import the whole compiler (heavy_programs), one a part, alone on a runner's memory
cli|10|test packages/cli, a row a test, dealt by their measured seconds (tools/gate/path.seconds), failing names held to tools/gate/cli.names
pkgs-dev|5|test packages/dev, a row a test, the dev server built first in each part, dealt by their measured seconds (tools/gate/path.seconds), failing names held to tools/gate/dev.names — where the diff from <base> reaches dev, as the pkgs family would run it, else said
program|6|the rows of program_rows — std-program, std-relation, rt-header and each runtime test (runtime/tests/*.c) — dealt in turn
refusal|17|witness_program_refusal over its cases, dealt in turn
needs|9|witness_program_needs over every package, dealt in turn (a refusal witness's needs verdict rides its build in `refusal`)
witness-b|7|the witnesses and attacks of witness_b_rows, dealt in turn
idioms|4|check --baseline tools/idioms.baseline on every package root the manifests name but std-avrac and cli, dealt in turn; a root tools/gate/checks.owed names is judged by its line
pkgs|2|test every package's suite no slice above names, of the packages the diff from <base> reaches (tools/affected_packages.sh; every one where there is no <base>), dealt by their measured seconds; an owed one (tools/gate/suites.owed) judged by its line
cost-warm-edits|2|make cost, COST_PART=warm-edits: the warm edits dealt in turn, each part over the warm store the gate made once (`cost-store`, COST_PART=warm-store), each edit meeting the store the one before it in its part left
cost-matrix-build-bare|3|cost.sh --uncounted, COST_PART=matrix-build-bare: the warm-edit matrix met by a warm build — each part the cold build, then its edits dealt in turn, each over the store the one before it left
cost-matrix-check-laid|1|cost.sh --uncounted, COST_PART=matrix-check-laid: the warm-edit matrix met by a warm check, the snapshot's std answers (cost-answers) laid beside it — the cold check once, then every edit
cost-matrix-build-laid|3|cost.sh --uncounted, COST_PART=matrix-build-laid: the same met by a warm build, generation 2's std answers laid — each part the cold build, then its edits dealt in turn
keepers-b|6|every keeper of KEEPERS_B no other slice runs, a row each, a planted one first in each part and the rest dealt by their measured seconds (tools/gate/keeper.seconds), the browser's libraries beside it
keepers-tw|7|tool-witnesses, its witnesses dealt by their measured seconds (tools/gate/path.seconds), every witness its seconds
store-fuzz|3|the store fuzzer over build/avra, its seeds 1-8 of 12 edits dealt in ranges (warm == cold, the store clean, the walk held, nothing worked where nothing moved); the model self-test and the regression patches in the first
doors-b|2|test std-ui (with make ui-host-test and ui-host) and std-http, a door a part
keepers-a2|2|the keepers of KEEPERS_A2, dealt in turn; the planted traps keeper in the first
keepers-determinism|5|determinism, the cli checked cold and warm as legs that must agree to the line: the first leg and a block of the rest (`--part`), alone
keepers-alone|8|KEEPERS_ALONE, held to a clock and alone on its runner: runtime-mutations' part (MUTATION_SHARD); the runtime tests are program's rows
keepers-warm-cold|4|warm-cold, the cost harness's warm edits dealt in turn, each share over a cold check of its own, its warm checks held to the cold ones and to what each edit reached
EOF
}

# whether build/avra was built from this tree's compiler source: the stamp's hash of that source, the
# commit it stood at aside — a commit that moves no compiler source moves no compiler
compiler_stands() {
    [ -x build/avra ] && [ "$(cut -d' ' -f1 build/.avra-built-from 2>/dev/null)" = "$(sh tools/work built-from . | cut -d' ' -f1)" ]
}

# what a built tree holds that a fresh one needs to stand as built: the compiler, its hot leaves, its
# stamp, and every object, archive, library, content stamp and dependency list build/ keeps at its top
packed() {
    for f in build/avra build/avra_hot.bc build/avra_hot.inc build/avra_hot_census.bc build/avra_hot_census.inc build/.avra-built-from; do [ ! -f "$f" ] || echo "$f"; done
    # the tree's instruments, built once by this compiler: every keeper and the verdict's ledger read them
    find build/wisp -maxdepth 2 -type f -name wisp 2>/dev/null | sort
    find build -maxdepth 1 -type f \( -name '*.o' -o -name '*.a' -o -name '*.so' -o -name '*.sha' -o -name '*.d' \) | sort
}

# a tree seeded from the pack `$1`, or left as it was: a pack is proved whole first — gzip's own check,
# a listing to its end, the compiler and its stamp in it — and refused when its stamp is not this
# tree's compiler source; then laid down in a staging directory and moved into build/ only once every
# file is out, so a truncated pack never seeds half a tree. Every file moved is touched to one instant,
# so make finds no object older than its own stamp — the content stamps decide what moved.
unpacked() {
    [ -f "${1:-}" ] || { echo "gate: unpack names a pack — sh tools/gate.sh unpack <file>" >&2; exit 2; }
    pack=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
    refused() { echo "gate: $(basename "$pack") $1 — not seeded" >&2; exit 1; }
    gzip -t "$pack" 2>/dev/null || refused "is not whole (gzip -t)"
    list=$(tar -tzf "$pack" 2>/dev/null) || refused "does not list to its end"
    for f in build/avra build/.avra-built-from; do printf '%s\n' "$list" | grep -qx "$f" || refused "holds no $f"; done
    packed_hash=$(tar -xzOf "$pack" build/.avra-built-from | cut -d' ' -f1)
    tree_hash=$(sh tools/work built-from . | cut -d' ' -f1)
    [ "$packed_hash" = "$tree_hash" ] || refused "was built from compiler source $packed_hash, this tree's is $tree_hash"
    stage=build/gate/unpacking
    mkdir -p build/gate
    [ ! -e "$stage" ] || find "$stage" -delete
    mkdir -p "$stage"
    if ! tar -xzf "$pack" -C "$stage"; then find "$stage" -delete; refused "did not extract"; fi
    touch build/gate/.unpacked
    printf '%s\n' "$list" | while IFS= read -r f; do
        [ -f "$stage/$f" ] || continue
        touch -r build/gate/.unpacked "$stage/$f"
        mkdir -p "$(dirname "$f")"
        mv -f "$stage/$f" "$f"
    done
    find "$stage" -delete
    compiler_stands || { echo "gate: build/avra does not stand as HEAD's compiler after the unpack" >&2; exit 1; }
    echo "gate: seeded from $(basename "$pack") — build/avra stands as HEAD's compiler"
    exit 0
}

# A SLICE THAT STANDS COLD lays no std answers: a cost slice counts its own (the census compiler's, the
# snapshot's), the idioms family asks every package root's own laws — std's among them — cold, and the gate's
# cold sample runs one slice again with none (`cold_sample`)
stands_cold() { case $1 in cost-* | idioms-* | *@cold) return 0 ;; esac; return 1; }

# THE STD ANSWERS IN PARTS: the std packages tools/std_answers.sh judges for a checkout, dealt into `$1`
# parts, one a line — the heaviest package a part of its own, every other one, heaviest first, to the
# lightest part of the rest; a package weighs its sources' bytes, so every runner deals alike
answers_parts() {
    for p in "$root"/packages/std-*; do
        [ -f "$p/avra.toml" ] || continue
        case " std-http-fuzz std-http-soak std-ui_gallery " in *" $(basename "$p") "*) continue ;; esac
        echo "$(find "$p/src" -type f -name '*.av' -exec cat {} + 2> /dev/null | wc -c | tr -d ' ') $(basename "$p")"
    done | LC_ALL=C sort -k1,1rn -k2,2 | awk -v n="$1" '
        n < 2 { part[1] = part[1] " " $2; next }
        NR == 1 { part[1] = $2; next }
        { b = 2; for (i = 3; i <= n; i++) if (load[i] < load[b]) b = i; load[b] += $1; part[b] = part[b] " " $2 }
        END { for (i = 1; i <= (n < 2 ? 1 : n); i++) { sub(/^ /, "", part[i]); print part[i] } }'
}

# THE UNITS std-avrac's parts deal: each dir of src/compiler/tests, each other dir of src/compiler,
# each dir of src/features, src/features' own files, and each dir of src/ but compiler and features —
# a unit holding a heavy program opened to its entries, so the heavy program is avrac-heavy's alone
avrac_units() {
    {
        find packages/std-avrac/src/compiler/tests packages/std-avrac/src/features -mindepth 1 -maxdepth 1 ! -name '.*'
        find packages/std-avrac/src/compiler -mindepth 1 -maxdepth 1 ! -name tests ! -name '.*'
        find packages/std-avrac/src -mindepth 1 -maxdepth 1 ! -name compiler ! -name features ! -name '.*'
    } | LC_ALL=C sort | heavy_apart
}
# std-avrac's program tests that import the whole compiler: each a program of the compiler's size, whose
# child holds a runner's share of memory
heavy_programs() {
    printf '%s\n' \
        packages/std-avrac/src/compiler/memory/tests/borrow_across_quiet_call \
        packages/std-avrac/src/compiler/memory/tests/borrowed_cell_read \
        packages/std-avrac/src/features/quote/tests/open_shape \
        packages/std-avrac/src/features/quote/tests/whole_binder
}
# the paths on stdin with every heavy program left out: a path holding one stands as its entries instead
heavy_apart() {
    while read -r u; do
        if heavy_programs | grep -qxF "$u"; then
            :
        elif heavy_programs | grep -qF "$u/"; then
            find "$u" -mindepth 1 -maxdepth 1 ! -name '.*' | LC_ALL=C sort | heavy_apart
        else
            echo "$u"
        fi
    done
}

# WHAT A GATE BUILDS BEFORE ANY SHARE RUNS, one unit a line, `<weight> <package> suite|programs <path>`: every
# package's suite binary, and its program tests' objects — std-avrac's by its units (avrac_units, each heavy
# program a unit of its own), so no part holds them all. A unit weighs the seconds the last landing measured it
# at (tools/gate/built.seconds, `<mode> <path> <seconds>`), else a second a test file, a suite a second a spec file
built_units() {
    built_counted | awk -v kept="$root/tools/gate/built.seconds" '
        BEGIN { while ((getline l < kept) > 0) { split(l, f, " "); if (l !~ /^#/ && f[3] != "") secs[f[1] " " f[2]] = f[3] } }
        { k = $3 " " $4; print ((k in secs) ? secs[k] : $1), $2, $3, $4 }'
}
built_counted() {
    for d in "$root"/packages/*; do
        p=$(basename "$d")
        [ -f "$d/avra.toml" ] && [ -d "$d/src" ] || continue
        case " std-http-fuzz std-http-soak " in *" $p "*) continue ;; esac
        specs=$(find "$d/src" -path '*/tests/*' -name '*.av' | wc -l | tr -d ' ')
        [ "$specs" -gt 0 ] || continue
        echo "$specs $p suite packages/$p"
        [ "$p" != std-avrac ] || continue
        progs=$(find "$d/src" -name '*.expected' | wc -l | tr -d ' ')
        [ "$progs" -eq 0 ] || echo "$progs $p programs packages/$p"
    done
    { (cd "$root" && avrac_units); (cd "$root" && heavy_programs); } | while read -r u; do
        progs=$(find "$root/$u" -name '*.expected' 2> /dev/null | wc -l | tr -d ' ')
        [ "$progs" -eq 0 ] || echo "$progs std-avrac programs $u"
    done
}
# THE BUILD'S PARTS: built_units dealt into $BUILT_PARTS, said `<part> <package> suite|programs <path>` a line,
# in two pools — std-avrac's units on parts of their own, which its slices wait for, and every other
# package's on the rest — each pool taking its share of the parts by its share of the seconds. A unit at
# least its pool's part length holds a part alone (dev's suite, std-relation's); the others go heaviest
# first to the lightest open part
BUILT_PARTS=10
built_parts() {
    built_units | LC_ALL=C sort -k1,1rn -k4,4 | awk -v n="$BUILT_PARTS" '
        { w[NR] = $1; line[NR] = $2 " " $3 " " $4; q[NR] = ($2 == "std-avrac") ? 1 : 2; sum[q[NR]] += $1 }
        END {
            k[1] = int(n * sum[1] / (sum[1] + sum[2]) + 0.5); if (k[1] < 1) k[1] = 1; if (k[1] > n - 1) k[1] = n - 1
            k[2] = n - k[1]; lo[1] = 1; lo[2] = k[1] + 1
            for (p = 1; p <= 2; p++) target[p] = sum[p] / k[p]
            for (i = 1; i <= NR; i++) {
                p = q[i]; b = 0
                if (w[i] >= target[p]) {
                    for (j = lo[p]; j < lo[p] + k[p]; j++) if (load[j] == 0) { b = j; break }
                }
                if (b == 0) for (j = lo[p]; j < lo[p] + k[p]; j++) if (!closed[j] && (b == 0 || load[j] < load[b])) b = j
                if (b == 0) for (j = lo[p]; j < lo[p] + k[p]; j++) if (b == 0 || load[j] < load[b]) b = j
                if (w[i] >= target[p] && load[b] == 0) closed[b] = 1
                load[b] += w[i]; print b, line[i]
            }
        }'
}
# the build's parts, kept for this tree once dealt: every slice's needs read them
built_dealt() {
    f="$root/build/gate/built-parts-$(git -C "$root" rev-parse --short=8 HEAD)"
    [ -s "$f" ] || { mkdir -p "$root/build/gate" && built_parts > "$f.$$" && mv "$f.$$" "$f"; }
    cat "$f"
}
# the inputs the build makes, one a part
built_inputs() { i=1; while [ "$i" -le "$BUILT_PARTS" ]; do printf 'built-%s ' "$i"; i=$((i + 1)); done; }
# the build's parts holding a unit of any package named, said `built-<k>` a line
built_of() { built_dealt | awk -v want=" $* " 'index(want, " " $2 " ") { print "built-" $1 }' | LC_ALL=C sort -u; }
# every package a `pkgs` part may test: the suites no named slice holds
built_rest() { built_dealt | awk '$2 != "std-avrac" && $2 != "cli" && $2 != "dev" { print $2 }' | LC_ALL=C sort -u | tr '\n' ' '; }
# A PART OF THE BUILD (`build-<k>of<n>`): its units, each package checked cold once; a suite packed as the
# suites makers pack one, and the program tests' objects this machine store took, one pack. A unit that does
# not build is said, with its last words, and never fails the part: what it would have made is absent, so its
# slices build it themselves and fail there, and every other unit's making stands
built_part() {
    k=$1
    built_parts | awk -v k="$k" '$1 == k { print $2, $3, $4 }' > "$out/units"
    seen=" " made=0
    while read -r p mode path; do
        case "$seen" in *" $p "*) ;; *) cold "$p"; seen="$seen$p " ;; esac
        t0=$(date +%s) log="$out/$mode-$(echo "$path" | tr '/' '+').log" st=0
        case $mode in
            suite) build/avra test --suite-only "packages/$p" > "$log" 2>&1 || st=$? ;;
            programs) build/avra test --programs-only "$path" > "$log" 2>&1 || st=$? ;;
        esac
        if [ "$mode" = suite ] && [ "$st" = 0 ]; then
            if [ -d "packages/$p/$SUITES_KEPT" ]; then
                suite_packed "$p" built-suites && made=$((made + 1)) || st=packing
            else
                st="kept no suite"
            fi
        fi
        echo "fact built $mode $path $st $(( $(date +%s) - t0 ))s" >> "$out/rows"
        if [ "$st" != 0 ]; then
            echo "gate: built $mode $path did not build ($st), its last words:"
            tail -15 "$log" | sed 's/^/gate:   /'
        fi
    done < "$out/units"
    if [ -d "$AVRA_CACHE_DIR/objects" ]; then
        tar -czf "build/gate/built-objects-$k-$sha8.tar.gz" -C "$AVRA_CACHE_DIR" objects && made=$((made + 1))
    fi
    echo "fact built part $k packs $made" >> "$out/rows"
    judged built-made "$([ "$made" -gt 0 ] && echo 0 || echo 1)"
}

# THE STD ANSWERS' PARTS AS ONE, at `$1`: every part's packs and kept files, the verdicts each made of its own
# packages joined, and the vouch written again over them all by the compiler that made them
answers_merged() {
    dest=$1; shift
    rm -rf "$dest"; mkdir -p "$dest"
    scratch_dir am
    for t in "$@"; do
        find "$am" -mindepth 1 -delete
        tar -xzf "$t" -C "$am" || return 1
        for f in "$am"/answers/*; do
            [ -f "$f" ] || continue
            b=${f##*/}
            case $b in verdict-*) cat "$f" >>"$dest/$b" ;; vouch-* | inputs) ;; *) [ -e "$dest/$b" ] || cp "$f" "$dest/$b" ;; esac
        done
        # each package's keyed answers, so the next gate's parts take what no change moved
        [ ! -d "$am/answers/packages" ] || { mkdir -p "$dest/packages" && cp -R "$am/answers/packages/." "$dest/packages/"; }
    done
    "$root/build/avra" cache vouch "$dest" >/dev/null
}

# WHAT A SLICE MAKES FOR OTHER SLICES, by the input's name: a part of the std answers, a package's suites,
# the dev server
made_by() {
    case $1 in
        std-answers-*of*) echo answers ;;
        build-[0-9]*of[0-9]*) k=${1#build-}; echo "built-${k%of*}" ;;
        make-suites-*) echo "${1#make-}" ;;
        make-dev) echo dev ;;
    esac
}
# WHAT A SLICE WAITS FOR, by name, one a line: the std answers unless it stands cold, the suites a std-avrac or
# cli part lays, the dev server a page is served by and the dev package's suite drives, and from the build
# runner the census compiler a counted cost part counts with, the warm store and the snapshot's answers. A
# maker waits for nothing — the snapshot answers' among them, made by the pack's compiler on the build runner —
# and a slice starts the moment what it names stands
needs_of() {
    case $1 in std-answers-*of* | build-[0-9]*of[0-9]* | make-* | cost-answers) return 0 ;; esac
    stands_cold "$1" || echo answers
    s=${1%@cold}
    case $s in
        avrac-*) built_of std-avrac ;;
        cli-*) built_of cli ;;
        pkgs-dev-*) built_of dev ;;
        doors-*) built_of std-ui std-http ;;
        program-*) built_of std-program std-relation ;;
        pkgs-[0-9]*) built_of $(built_rest) ;;
    esac
    case $s in
        ui-board | ui-browser | storyboard | pkgs-dev-*) echo dev ;;
        cost-matrix-*laid*) echo cost-answers ;;
        cost-matrix-*) ;;
        cost-*laid*) echo census; echo cost-answers ;;
        cost-warm-edits-*) echo census; echo store ;;
        cost-*) echo census ;;
    esac
}
# THE MAKERS, dealt onto the shares on stdin (`share-<k> <slice>…` a line) and said the same way: the std
# answers in parts, at most five, one leading each of the first shares, where any slice lays them and no
# earlier run kept them (`$1` is that run, or empty); the suites a std-avrac or cli part lays and the dev
# server, where a slice wants them, each leading a share of its own from the last back. A maker leads its
# share, so it starts with nothing ahead of it
with_makers() {
    kept=$1
    lines=$(cat)
    n=$(printf '%s\n' "$lines" | grep -c '^share-')
    [ "$n" -gt 0 ] || { printf '%s\n' "$lines"; return 0; }
    slices_of=$(printf '%s\n' "$lines" | cut -d' ' -f2- | tr ' ' '\n')
    wants() { for s in $slices_of; do needs_of "$s"; done | grep -qx "$1"; }
    parts=0
    [ -n "$kept" ] || ! wants answers || parts=$((n < 5 ? n : 5))
    builds=0
    for s in $slices_of; do needs_of "$s"; done | grep -q '^built-' && builds=$BUILT_PARTS
    i=0
    printf '%s\n' "$lines" | while read -r name rest; do
        i=$((i + 1))
        lead=
        [ "$i" -gt "$parts" ] || lead="std-answers-${i}of$parts"
        # the build's parts lead the last shares, one a share, from the last back
        b=$((n - i + 1))
        [ "$b" -gt "$builds" ] || [ "$b" -lt 1 ] || lead="$lead build-${b}of$builds"
        [ "$i" != $((n > builds ? n - builds : 1)) ] || ! wants dev || lead="$lead make-dev"
        echo "$name $lead $rest" | tr -s ' ' | sed 's/ $//'
    done
}

# THE COLD SAMPLE: one slice a gate, by HEAD's sha, run a second time with no std answers beside its compiler,
# its rows' verdicts held to the laid run's — so the answers never change what a slice finds unseen. A slice
# that stands cold, or runs alone, is never the sample
cold_sample() {
    names=$(slices | awk '{ print $1 }' | while read -r s; do stands_cold "$s" || case $s in (keepers-alone* | keepers-clock* | keepers-heavy*) ;; (*) echo "$s" ;; esac; done)
    n=$(printf '%s\n' "$names" | grep -c .)
    [ "$n" -gt 0 ] || return 0
    printf '%s\n' "$names" | sed -n "$(( $(printf '%d' "0x$(git rev-parse --short=7 HEAD)") % n + 1 ))p"
}

# a slice's verdicts, one `<row> <pass|FAIL|OWED>` a line in order of name: what the cold sample holds alike
verdict_rows() { sed -n 's/^row \([^ ]*\) \([A-Za-z]*\).*/\1 \2/p' "$1" 2> /dev/null | sort; }

# THE RUNNER JOBS: the slices dealt into jobs by their measured seconds (tools/gate/slice.seconds; a slice
# it does not name weighs 300), heaviest first, each into the first job it fits under the budget
# (GATE_JOB_SECS, 420 s; a job's setup is about 50 s more) — a slice past the budget is a job alone, and
# so is a cost slice, which holds
# the one measuring directory and the census compiler. One a line: the job, then its slices;
# a job of one slice is named by it, a job of several `jobs-<n>`. Each slice of a job still runs alone,
# in a tree of its own (gate.yml lays the unpacked tree down afresh before each).
jobs() {
    budget=${GATE_JOB_SECS:-420}
    slices | awk '{ print $1 }' | awk -v budget="$budget" '
        NR == FNR { if ($0 !~ /^#/ && NF == 2) secs[$1] = $2; next }
        { n++; name[n] = $1; w[n] = ($1 in secs) ? secs[$1] : 300 }
        END {
            # heaviest first; ties by name, so a tree deals one way
            for (i = 1; i <= n; i++) for (j = i + 1; j <= n; j++)
                if (w[j] > w[i] || (w[j] == w[i] && name[j] < name[i])) { t = w[i]; w[i] = w[j]; w[j] = t; t = name[i]; name[i] = name[j]; name[j] = t }
            bins = 0
            for (i = 1; i <= n; i++) {
                placed = 0
                alone = (w[i] >= budget || name[i] ~ /^cost-/ || name[i] ~ /^keepers-(alone|clock|heavy)/)
                if (!alone) for (b = 1; b <= bins; b++) if (open[b] && load[b] + w[i] <= budget) { load[b] += w[i]; held[b] = held[b] " " name[i]; count[b]++; placed = 1; break }
                if (!placed) { bins++; load[bins] = w[i]; held[bins] = name[i]; count[bins] = 1; open[bins] = !alone }
            }
            k = 0
            for (b = 1; b <= bins; b++) if (count[b] == 1) print held[b], held[b]; else print "jobs-" (++k), held[b]
        }' "$root/tools/gate/slice.seconds" -
}


# WHAT A SHARE'S JOB FETCHES AND UPLOADS for its slices `$2…`, the run's std answers made in `$1` parts (0 for
# none), as `key=value` lines: `make_<input>=1` for what a maker of it makes, `need_<input>=1` for what a slice
# of it waits for that another runner makes (the std answers' parts, all of which the share joins)
holds_said() {
    parts=$1; shift
    [ "$parts" -eq 0 ] || echo "parts=$parts"
    needs=$(for s in "$@"; do needs_of "$s"; done | LC_ALL=C sort -u)
    makes=$(for s in "$@"; do made_by "$s"; done | LC_ALL=C sort -u)
    for x in answers $(built_inputs) dev census store cost-answers; do
        k=$(echo "$x" | tr '-' '_')
        ! printf '%s\n' "$makes" | grep -qx "$x" || echo "make_$k=1"
        printf '%s\n' "$needs" | grep -qx "$x" || continue
        case $x in
            answers) [ "$parts" -gt 0 ] || continue ;;
            *) ! printf '%s\n' "$makes" | grep -qx "$x" || continue ;;
        esac
        echo "need_$k=1"
    done
    for s in "$@"; do case $s in std-answers-*of*) echo "part=${s#std-answers-}" | sed 's/of[0-9]*$//' ;; esac; done
    for s in "$@"; do case $s in build-[0-9]*of[0-9]*) echo "built_part=${s#build-}" | sed 's/of[0-9]*$//' ;; esac; done
}
# AN ARTIFACT OF THIS RUN, waited for by the API: `$1` its name, or with a trailing `*` the names it begins, `$2`
# of them. 0 once they stand; 1 once the maker of the input `$3` said it never will (an artifact
# `gate-never-<$3>-…`), once the build runner ended without it where `$4` is `build`, or past 150 minutes
awaited() {
    api="https://api.github.com/repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
    asked() { curl -fsS --retry 3 -H "Authorization: Bearer $GH_TOKEN" -H "Accept: application/vnd.github+json" "$1"; }
    named() {
        pg=1
        while [ "$pg" -le 10 ]; do
            page=$(asked "$api/artifacts?per_page=100&page=$pg" | jq -r '.artifacts[].name') || return 1
            [ -n "$page" ] || break
            printf '%s\n' "$page"
            pg=$((pg + 1))
        done
    }
    from=$(date +%s)
    while :; do
        all=$(named) || all=
        case $1 in
            *'*') have=$(printf '%s\n' "$all" | grep -c "^${1%\*}") ;;
            *) have=$(printf '%s\n' "$all" | grep -cx "$1") ;;
        esac
        [ "$have" -lt "$2" ] || { echo "wait: $1 made, after $(( $(date +%s) - from )) s"; return 0; }
        ! printf '%s\n' "$all" | grep -q "^gate-never-$3-" || { echo "wait: $3 was never made — its maker said so"; return 1; }
        # `$4` names the job that makes it: once that job ends without it, it is never made
        if [ -n "${4:-}" ]; then
            state=$(asked "$api/jobs?per_page=100" | jq -r --arg j "$4" '[.jobs[] | select(.name == $j)][0].status // "none"') || state=
            [ "$state" != completed ] || { all=$(named) || all=; printf '%s\n' "$all" | grep -qx "${1%\*}" || { echo "wait: the $4 job ended without making $1"; return 1; }; }
        fi
        [ $(( $(date +%s) - from )) -lt 9000 ] || { echo "wait: $1 not made in 150 min"; return 1; }
        sleep 10
    done
}
# WHAT THIS SHARE'S MAKER OF THE INPUT `$1` MADE, waited for: 0 once it stands in gate-kept/made, 1 once it
# failed or the share ended without it
made_waited() {
    from=$(date +%s)
    while :; do
        [ ! -e "gate-kept/made/$1.done" ] || { echo "made: $1, after $(( $(date +%s) - from )) s"; return 0; }
        [ ! -e "gate-kept/made/$1.failed" ] || { echo "made: $1 failed — its slice's verdict says why"; return 1; }
        [ ! -e gate-kept/share.status ] || { echo "made: the share ended without $1"; return 1; }
        kill -0 "$(cat gate-kept/share.pid 2> /dev/null)" 2> /dev/null || [ -e gate-kept/share.status ] || { echo "made: the share's runner is gone without $1"; return 1; }
        sleep 5
    done
}

# THE SHARES: the slices dealt into `$1` runner jobs that each run their slices side by side (`share`). A
# slice weighs its measured seconds (tools/gate/slice.seconds; 300 where unnamed) times its cores
# (tools/gate/slice.demand; 1 where unnamed). What one slice makes, another lays once its share ended:
# cost-answers with every slice that lays its answers, the matrix's laid parts among them. A slice of the
# LANE holds the measuring directory one run at a time (tools/cost.sh): `core0`, a counted part that lays
# or makes what another lays, or a matrix part that lays the answers, at /tmp/avra-cost and on core 0. A
# share's lane runs one slice after another, dealt by its seconds; every other slice — a cold counted part,
# which takes any free place of cost.sh's four on that place's core, and a bare matrix part among them — by its cpu-s
# across the share's cores. Each group goes, heaviest first, to the share it finishes soonest in. One a
# line: `share-<k>`, then its slices.
lane_of() {
    case $1 in
        cost-matrix-*laid*) echo core0 ;;
        cost-matrix-*) ;;
        cost-cold-a | cost-cold-b | cost-warm | cost-proofs | cost-rows-agree) ;;
        cost-*) echo core0 ;;
    esac
}
# WHETHER A SLICE WAITS for what the gate makes beside the slices: the suites a std-avrac or cli part lays, the
# dev server a page is served by and the dev package's suite drives, and the census compiler a counted cost
# part counts with. Every other slice starts once the seed is packed.
waits() {
    case $1 in
        avrac-* | cli-*) return 0 ;;
        ui-board | ui-browser | storyboard | pkgs-*) return 0 ;;
        cost-matrix-*) return 1 ;;
        cost-*) return 0 ;;
    esac
    return 1
}
# WHETHER A SLICE LAYS THE WARM STORE, which the gate's cost-store job makes once the census is
stores() { case $1 in cost-warm-edits-*) return 0 ;; esac; return 1; }
# whether any of the slices named waits
any_waits() { for s in "$@"; do ! waits "$s" || return 0; done; return 1; }
# THE SLICES THAT MAKE THE SNAPSHOT'S STD ANSWERS, a share of their own once the census is made, and those
# that lay what they made, which start once it is
answers_maker() { case $1 in cost-answers) return 0 ;; esac; return 1; }
lays_answers() { case $1 in cost-answers) return 1 ;; cost-matrix-*laid* | cost-*laid*) return 0 ;; esac; return 1; }
# WHAT A SHARE WAITS FOR, by the most any of its slices waits: `seed`, `made` (the census and the suites),
# `stored` (the warm store), `answers` (the answers' share) or `answers-made` (it is the answers' share)
tier() {
    t=seed
    for s in "$@"; do
        if answers_maker "$s"; then t=answers-made; break; fi
        if lays_answers "$s"; then t=answers; elif stores "$s" && [ "$t" != answers ]; then t=stored; elif waits "$s" && [ "$t" = seed ]; then t=made; fi
    done
    echo "$t"
}
shares() {
    n=${1:?gate: shares names how many}
    target=${2:-0}
    waiting=$(slices | awk '{ print $1 }' | while read -r s; do ! waits "$s" || printf '%s ' "$s"; done)
    laying=$(slices | awk '{ print $1 }' | while read -r s; do ! lays_answers "$s" || printf '%s ' "$s"; done)
    storing=$(slices | awk '{ print $1 }' | while read -r s; do ! stores "$s" || printf '%s ' "$s"; done)
    makers=$(slices | awk '{ print $1 }' | while read -r s; do ! answers_maker "$s" || printf ' %s' "$s"; done)
    # each answers maker on a runner of its own, every core its own: share-0, share-00
    z=0; for m in $makers; do echo "share-$z $m"; z="${z}0"; done
    slices | awk '{ print $1 }' | while read -r s; do answers_maker "$s" || echo "$s"; done | awk -v n="$n" -v target="$target" -v waiting=" $waiting" -v laying=" $laying" -v storing=" $storing" '
        FILENAME == ARGV[1] { if ($0 !~ /^#/ && NF == 2) secs[$1] = $2; next }
        FILENAME == ARGV[2] { if ($0 !~ /^#/ && NF == 3) cores[$1] = $2; next }
        {
            s = $1; w = (s in secs) ? secs[s] : 300; c = (s in cores) ? cores[s] : 1
            g = s
            if (!(g in gcpu)) { ng++; gname[ng] = g }
            if (index(laying, " " s " ")) last[g] = 1
            else if (index(storing, " " s " ")) stored[g] = 1
            else if (index(waiting, " " s " ")) late[g] = 1
            members[g] = members[g] " " s
            lane = (s ~ /^cost-matrix-.*laid/) ? "core0" : (s ~ /^cost-matrix-/) ? "" : (s ~ /^cost-(cold-a|cold-b|warm|proofs|rows-agree)$/) ? "" : (s ~ /^cost-/) ? "core0" : ""
            # a slice over half the cores of a runner has nothing beside it (`share` admits by cores), so its
            # seconds add whole to the share holding it
            if (lane == "core0") gzero[g] += w; else if (lane == "gen2") ggen[g] += w; else if (c * 2 > 4) galone[g] += w; else gcpu[g] += w * c
            if (!(g in gcpu)) gcpu[g] += 0
        }
        END {
            # TWO POOLS: the cost slices, which wait for the census and the snapshot answers, on shares of
            # their own, so every other share starts once the std answers and the suites stand; each
            # pool takes its part of the shares by its part of the work, at least one
            for (i = 1; i <= ng; i++) {
                g = gname[i]; weight[i] = gzero[g] + ggen[g] + galone[g] + gcpu[g] / 4
                pool[g] = (g ~ /^cost-/) ? 2 : 1; pw[pool[g]] += weight[i]; groups[pool[g]]++
            }
            # THE TARGET LENGTH (`$2`, seconds; 0 for none) is the dial: each pool takes the shares its work
            # needs at that length, and the count `$1` caps the runners; a cap that leaves a share past the
            # target says so, and deals its runners as if no target were set
            all = pw[1] + pw[2] + pw[3] + pw[4]; used = 0
            if (target > 0) {
                for (q = 1; q <= 4; q++) { k[q] = (pw[q] > 0) ? int((pw[q] + target - 1) / target) : 0; if (q == 3) k[q] = groups[3]; used += k[q] }
                if (k[1] < 1) { k[1] = 1; used++ }
            }
            # two pools and no target: the split whose slower pool finishes soonest
            pooled2 = 0
            if (target <= 0 && pw[1] > 0 && pw[2] > 0 && n > 1) {
                best = -1
                for (t = 1; t < n; t++) { a = pw[1] / (n - t); b = pw[2] / t; m = (a > b) ? a : b; if (best < 0 || m < best) { best = m; k[2] = t } }
                k[1] = n - k[2]; k[3] = 0; k[4] = 0; pooled2 = 1
            }
            if (!pooled2 && (target <= 0 || used > n)) {
                if (target > 0) printf "gate: %d s of work at %d s a share wants %d shares, past the %d runners — some run longer\n", all, target, used, n > "/dev/stderr"
                left = n
                for (q = 4; q >= 2; q--) {
                    k[q] = (all > 0) ? int(n * pw[q] / all + 0.5) : 0
                    if (pw[q] > 0 && k[q] < 1) k[q] = 1
                    # what lays the answers starts last, so each runs on a share of its own
                    if (q == 3) k[q] = groups[3]
                    if (k[q] > left - 1) k[q] = left - 1
                    left -= k[q]
                }
                k[1] = left
            }
            n = k[1] + k[2] + k[3] + k[4]
            first[3] = 1; first[4] = k[3] + 1; first[2] = k[3] + k[4] + 1; first[1] = k[3] + k[4] + k[2] + 1
            for (i = 1; i <= ng; i++) for (j = i + 1; j <= ng; j++)
                if (weight[j] > weight[i] || (weight[j] == weight[i] && gname[j] < gname[i])) { t = weight[i]; weight[i] = weight[j]; weight[j] = t; t = gname[i]; gname[i] = gname[j]; gname[j] = t }
            for (i = 1; i <= ng; i++) {
                g = gname[i]; best = 0
                lo = first[pool[g]]; hi = first[pool[g]] + k[pool[g]] - 1
                for (b = lo; b <= hi; b++) {
                    z = zero[b] + gzero[g]; y = gen[b] + ggen[g]; u = (cpu[b] + gcpu[g]) / 4
                    t = (z > u) ? z : u; if (y > t) t = y; t += alone[b] + galone[g]
                    if (best == 0 || t < bt) { best = b; bt = t }
                }
                zero[best] += gzero[g]; gen[best] += ggen[g]; alone[best] += galone[g]; cpu[best] += gcpu[g]; held[best] = held[best] members[g]
            }
            for (b = 1; b <= n; b++) print "share-" b held[b]
        }' "$root/tools/gate/slice.seconds" "$root/tools/gate/slice.demand" -
}


# A SHARE RUN: the share named `$1` and its slices after it, as the seed dealt them (`shares`), side by
# side on this runner, each in a copy of the
# tree as it stands — the pack unpacked and every artifact laid — so each still runs alone in a tree of its
# own. A slice starts once its cores and its anonymous peak (tools/gate/slice.demand) fit beside the running
# ones in the runner's (4 cores, 14000 MB — the kernel's own count of a runner's 16 GB, less a margin),
# once what it lays is made (cost-answers' answers), and alone in its lane where it has one
# (`lane_of`: a measuring directory one run holds at a time); a slice that must stand alone (keepers-alone, -clock, -heavy) starts with nothing
# beside it and has nothing started beside it. Each slice's words are said when it ends, whole, and what it
# keeps is kept into gate-kept/ as a job of one slice keeps it (`kept_slice`). Exit 0 where every slice
# passed.
share() {
    name=${1:?gate: share names itself and its slices}; shift
    members=" $*"
    [ $# -gt 0 ] || { echo "gate: $name holds no slice"; exit 0; }
    work=$(pwd)
    sd=${RUNNER_TEMP:-/tmp}/gate-share
    find "$sd" -mindepth 1 -delete 2> /dev/null || :
    mkdir -p "$sd" gate-kept/verdict gate-kept/failed
    cp -a . "$sd/pristine"
    t0=$(date +%s)
    # WHAT THE SLICES WAIT FOR (`needs_of`), laid into the tree every slice copies as each stands: what a maker of
    # this share made (gate-kept/made/<input>, which gate.yml uploads), or what the job's steps fetched from the
    # share or the build runner that made it (build/gate/in/<input>, said `.done`, or `.never` where it was not
    # made). Once the steps fetched all they will (build/gate/in/.all), an input not laid is never made
    in="$work/build/gate/in" made_dir="$work/gate-kept/made"
    mkdir -p "$in" "$made_dir"
    laid=" " never=" "
    # THE STD ANSWERS: an earlier run's of their key, laid at once; else the parts the shares make, joined as
    # they all stand; else none, and every slice stands cold. A slice that stands cold has them taken out of its own
    answers=$(ls build/gate/std-answers-*.tar.gz 2> /dev/null | head -1)
    if [ -n "$answers" ]; then
        rm -rf "$sd/pristine/build/answers"
        tar -xzf "$answers" -C "$sd/pristine/build"
        echo "gate: $name lays the std answers ($answers) beside its slices' compiler"
        laid=" answers "
    elif [ -e "$in/answers.parts" ]; then
        answers=parts
        echo "gate: $name joins the std answers' parts as the shares make them"
    else
        echo "gate: $name holds no std answers (build/gate/std-answers-*.tar.gz): every slice stands cold"
        laid=" answers "
    fi
    # the cold sample, where this share holds it: its twin runs beside it, cold
    sample=$(cold_sample)
    case "$members " in *" $sample "*) [ -z "$answers" ] || members="$members $sample@cold" ;; esac
    # an input that stands, laid where the slices copy it from: 1 where it holds nothing to lay
    lay() {
        from="$in/$1"; [ -e "$from.done" ] || from="$made_dir/$1"
        case $1 in
            # the joined answers packed for the next run of their key, beside the slices, never before them
            answers) answers_merged "$sd/pristine/build/answers" "$from"/*.tar.gz &&
                { tar -czf "$work/build/gate/std-answers-$(git rev-parse --short=8 HEAD).tar.gz" -C "$sd/pristine/build" answers & } ;;
            # every part's suites where a slice's suites_laid reads them, and its objects where each slice's
            # machine store takes them (`built-machine`)
            built-*)
                mkdir -p "$sd/pristine/build/gate/built-machine" || return 1
                for f in "$from"/*.tar.gz; do
                    case ${f##*/} in
                        built-suites-*) cp "$f" "$sd/pristine/build/gate/${f##*/built-}" || return 1 ;;
                        built-objects-*) tar -xzf "$f" -C "$sd/pristine/build/gate/built-machine" || return 1 ;;
                    esac
                done ;;
            suites-* | dev) mkdir -p "$sd/pristine/build/gate" && cp "$from"/*.tar.gz "$sd/pristine/build/gate/" ;;
            census) tar -xzf "$from"/census-*.tar.gz -C "$sd/pristine" ;;
            store) cp "$from"/cost-store.tar.gz "$sd/pristine/build/" ;;
            cost-answers) tar -tzf "$from"/cost-answers.tar.gz | awk '$0 !~ /^cost-answers(\/|$)/ { bad = 1 } END { exit bad }' &&
                rm -rf "$sd/pristine/build/cost-answers" && tar -xzf "$from"/cost-answers.tar.gz -C "$sd/pristine/build" ;;
        esac
    }
    arrive() {
        for x in answers $(built_inputs) dev census store cost-answers; do
            case "$laid$never" in *" $x "*) continue ;; esac
            # the std answers stand once every part does, which the job's steps fetch whole, this share's own among them
            if [ -e "$in/$x.done" ] || { [ "$x" != answers ] && [ -e "$made_dir/$x.done" ]; }; then
                if lay "$x"; then laid="$laid$x "; echo "gate: $name — $x laid, $(( $(date +%s) - t0 ))s in"; continue; fi
                echo "gate: $name — $x stands and could not be laid"
            elif [ ! -e "$in/$x.never" ] && [ ! -e "$made_dir/$x.failed" ] && [ ! -e "$in/.all" ]; then
                continue
            fi
            # a build part never made leaves its units to the slices that run them, which build them as without a build
            case $x in built-*) laid="$laid$x "; echo "gate: $name — $x was never made, $(( $(date +%s) - t0 ))s in: its units' slices build them"; continue ;; esac
            never="$never$x "
            echo "gate: $name — $x was never made, $(( $(date +%s) - t0 ))s in: every slice waiting for it fails"
        done
    }
    cores_max=4 mb_max=14000
    demand() { awk -v s="$(echo "${1%@cold}" | sed 's/^std-answers-[0-9]*of[0-9]*$/std-answers-part/; s/^build-[0-9]*of[0-9]*$/build-part/')" -v f="$2" '$1 == s { print (f == 1 ? $2 : $3); found = 1 } END { if (!found) print (f == 1 ? 1 : 4000) }' "$work/tools/gate/slice.demand"; }
    alone_slice() { case $1 in keepers-alone* | keepers-clock* | keepers-heavy*) return 0 ;; esac; return 1; }
    echo "gate: $name —$members"
    pending=$members running= failed_any=0
    while [ -n "$pending$running" ]; do
        # what ended: said whole, kept, its room given back
        for s in $running; do
            [ -f "$sd/$s.status" ] || continue
            running=$(echo " $running " | sed "s/ $s / /" | tr -s ' ')
            running=${running# }; running=${running% }
            echo "::group::gate: $s"
            cat "$sd/$s/gate.out"
            echo "::endgroup::"
            line=$(grep '^GATE ' "$sd/$s/gate.out" | tail -1)
            [ -n "$line" ] || line="GATE $s $(git rev-parse --short=8 HEAD) FAIL rows=0 failed=0 0s (no GATE line, exit $(cat "$sd/$s.status"))"
            echo "$line"
            cp "$sd/$s/build/gate/${s%@cold}/rows" "$sd/$s.rows" 2> /dev/null || :
            case $s in
                *@cold) ;;
                *)
                (cd "$sd/$s" && kept_slice "$s" "$work/gate-kept" "$(cat "$sd/$s.status")")
            echo "$line" > "$work/gate-kept/verdict/$s"
                ;;
            esac
            [ "$(cat "$sd/$s.status")" = 0 ] || failed_any=1
            # what a maker made, kept for the job's upload and for this share's own slices
            x=$(made_by "$s")
            if [ -n "$x" ]; then
                case $x in answers) pat='std-answers-part-*' ;; built-*) pat='built-*' ;; *) pat="$x-*" ;; esac
                mkdir -p "$made_dir/$x"
                for f in "$sd/$s"/build/gate/$pat.tar.gz; do [ ! -f "$f" ] || cp "$f" "$made_dir/$x/"; done
                if [ "$(cat "$sd/$s.status")" = 0 ] && ls "$made_dir/$x"/*.tar.gz > /dev/null 2>&1; then touch "$made_dir/$x.done"; else touch "$made_dir/$x.failed"; fi
            fi
            find "$sd/$s" -delete
            done_list="${done_list:-} $s"
        done
        # what can start: the first pending slice, in dealt order, whose room and whose makings stand
        used_c=0 used_m=0 lanes= alone=0
        for s in $running; do
            used_c=$((used_c + $(demand "$s" 1))); used_m=$((used_m + $(demand "$s" 2)))
            l=$(lane_of "$s"); [ -z "$l" ] || lanes="$lanes $l"
            ! alone_slice "$s" || alone=1
        done
        for s in $pending; do
            [ "$alone" = 0 ] || break
            unmade=
            for need in $(needs_of "$s"); do case "$laid" in *" $need "*) ;; *) unmade=1 ;; esac; done
            [ -z "$unmade" ] || continue
            c=$(demand "$s" 1) m=$(demand "$s" 2)
            l=$(lane_of "$s"); if [ -n "$l" ]; then case " $lanes " in *" $l "*) continue ;; esac; fi
            if alone_slice "$s"; then [ -z "$running" ] || continue; fi
            # nothing running takes any slice, however large, so every slice runs
            if [ -n "$running" ] && { [ $((used_c + c)) -gt "$cores_max" ] || [ $((used_m + m)) -gt "$mb_max" ]; }; then continue; fi
            pending=$(echo " $pending " | sed "s/ $s / /" | tr -s ' '); pending=${pending# }; pending=${pending% }
            running="$running $s"; running=${running# }
            used_c=$((used_c + c)); used_m=$((used_m + m))
            l=$(lane_of "$s"); [ -z "$l" ] || lanes="$lanes $l"
            ! alone_slice "$s" || alone=1
            cp -a "$sd/pristine" "$sd/$s"
            ! stands_cold "$s" || rm -rf "$sd/$s/build/answers"
            (
                cd "$sd/$s"
                base=
                case $s in fmt | keepers-alone-*)
                    git fetch -q --unshallow origin 2> /dev/null || :
                    git fetch -q origin program:refs/remotes/origin/program
                    base=$(git merge-base origin/program HEAD) ;;
                esac
                # the cold sample's twin reads no machine store its siblings laid the answers into: a store of its own
                case $s in *@cold) export AVRA_CACHE_DIR="$sd/$s/build/cold-cache" ;; esac
                st=0
                # the share admits its slices by their demand, so the machine pool admits nothing twice, and a
                # slice works ahead across the cores it was admitted with, never every core the runner has
                AVRA_MEM_POOL_MB=0 AVRA_WORK_AHEAD_CORES="$c" sh tools/gate.sh "${s%@cold}" $base > gate.out 2>&1 || st=$?
                echo "$st" > "$sd/$s.status"
            ) &
            echo "gate: $s started $(( $(date +%s) - t0 ))s in ($c core(s), $m MB; beside it:$(echo " $running " | sed "s/ $s / /" | sed "s/^ *\$/ nothing/"))"
        done
        [ -n "$running$pending" ] || break
        arrive
        # a slice waiting for what was never made is judged failed, and never starts
        for s in $pending; do
            for need in $(needs_of "$s"); do
                case "$never" in *" $need "*) ;; *) continue ;; esac
                pending=$(echo " $pending " | sed "s/ $s / /" | tr -s ' '); pending=${pending# }; pending=${pending% }
                case $s in *@cold) ;; *) echo "GATE $s $(git rev-parse --short=8 HEAD) FAIL rows=0 failed=1 0s (it waits for $need, which was never made)" | tee "$work/gate-kept/verdict/$s" ;; esac
                failed_any=1
                break
            done
        done
        sleep 5
    done
    wait
    # THE COLD SAMPLE'S VERDICTS, held to the laid run's: the answers change what a slice costs, never what it finds
    if [ -f "$sd/$sample@cold.status" ]; then
        verdict_rows "$sd/$sample.rows" > "$sd/$sample.laid-verdicts"
        verdict_rows "$sd/$sample@cold.rows" > "$sd/$sample.cold-verdicts"
        if [ -s "$sd/$sample.laid-verdicts" ] && cmp -s "$sd/$sample.laid-verdicts" "$sd/$sample.cold-verdicts"; then
            echo "gate: cold sample $sample — its $(grep -c . "$sd/$sample.cold-verdicts") row verdicts alike with the std answers and without"
        else
            echo "gate: cold sample $sample — its verdicts differ with the std answers and without (laid <, cold >):"
            diff "$sd/$sample.laid-verdicts" "$sd/$sample.cold-verdicts" | head -20
            echo "GATE $sample $(git rev-parse --short=8 HEAD) FAIL (cold sample: verdicts differ without the std answers)" > "$work/gate-kept/verdict/$sample"
            failed_any=1
        fi
    fi
    exit "$failed_any"
}

# kept_slice <slice> <kept dir> <status>: what a slice keeps beside its verdict, read from the tree it ran
# in — its builder stores, a cost slice's words, rows, candidates and run, a ledger's tables and rows, and
# where it failed, the words it left
kept_slice() {
    s=$1 kd=$2
    [ "$s" != build ] || [ ! -f build/gate/builder-store.tar.gz ] || cp build/gate/builder-store.tar.gz "$kd/builder-store.tar.gz"
    case "$s" in cost-*)
        cat build/gate/"$s"/cost-*.log 2> /dev/null | grep '^cost: ' > "$kd/verdict/$s.cost" || :
        [ ! -f build/cost/snapshot ] || ./wisp cost rows build/cost > "$kd/verdict/$s.rows" || :
        [ ! -f build/cost/candidates.txt ] || cp build/cost/candidates.txt "$kd/verdict/$s.candidates"
        [ ! -f build/cost/snapshot ] || { mkdir -p "$kd/costrun" && tar -czf "$kd/costrun/$s.tar.gz" -C build cost; } ;;
    esac
    case "$s" in cost-*) [ ! -f build/cost/ledger.md ] || cp build/cost/ledger.md "$kd/verdict/$s.md" ;; esac
    for r in build/ledger/*/rows; do [ ! -f "$r" ] || cp "$r" "$kd/verdict/$s.$(basename "$(dirname "$r")").rows"; done
    for f in seed.ll.gz seed.sources; do [ ! -f "build/gate/$s/$f" ] || cp "build/gate/$s/$f" "$kd/verdict/$f"; done
    # its costs and peaks by spec file (`peaks_left`), named by the slice so no two parts' collide, for the
    # verdict to fold
    for b in build/gate/"$s"/*.path-costs build/gate/"$s"/*.path-peaks; do
        [ ! -f "$b" ] || { mkdir -p "$kd/by-file" && cp "$b" "$kd/by-file/$s--$(basename "$b")"; }
    done
    if [ "$3" != 0 ]; then [ ! -d "build/gate/$s" ] || cp -a "build/gate/$s" "$kd/failed/$s"; fi
    # THE VERDICTS ITS TESTS KEPT, by package, for the next gate to lay (a landing publishes them beside the builder)
    find packages -path '*/.avra-cache/verdicts' -type d -prune | while read -r v; do
        mkdir -p "$kd/verdicts-kept/$v" && cp -Rn "$v/." "$kd/verdicts-kept/$v/"
    done
}

# held <package> <log> <status>: whether a suite run of `package` that exited `status` holds as a gate's
# row holds it — `wisp test`, the one judgement of a row and the one reader of its pin files
# (packages/wisp/src/commands/test_row.av). Each pinned failure is said with its debt, and each case that
# does not hold is said.
held() {
    scratch_dir d
    ./wisp test --judge="$2" --status="$3" --package="$1" >"$d/said"
    st=$?
    grep -v '^verdict\|^empty$' "$d/said"
    return "$st"
}

# THE SUITES A SLICE NAMES: every other package's suite is the pkgs family's
named_suites() { printf '%s\n' std-avrac cli dev std-program std-relation std-ui_gallery $DOORS_A $DOORS_B; }

# THE PKGS FAMILY'S SUITES, as package paths into `$2`: of `wisp suites`, those the diff from `$1` reaches
# (every one where `$1` is empty), less the ones a slice names; 1 where the suites could not be listed
pkgs_suites() {
    ./wisp suites | sort -u >"$2.all" || return 1
    [ -s "$2.all" ] || return 1
    if [ -n "$1" ]; then
        sh tools/affected_packages.sh "$1" HEAD . 2>"$2.affected.log" | sed 's|^|packages/|' | sort -u >"$2.reached"
    else
        cp "$2.all" "$2.reached"
    fi
    named_suites | sed 's|^|packages/|' | sort -u >"$2.named"
    comm -12 "$2.all" "$2.reached" | comm -23 - "$2.named" >"$2"
}

[ $# -ge 1 ] || { echo "gate: name a slice, or \`list\`" >&2; exit 2; }
slice=$1
shift
# THE STD ANSWERS' KEY: what they are a function of — the pack compiler's queries (`avra cache print`, so a
# gate whose compiler moved by bytes alone reuses them), their writer, and every std
# package's sources (tests aside). An earlier run's answers of the same key are these answers, and gate.yml's
# seed lays those in place of making them again
if [ "$slice" = std-answers-key ]; then
    [ -x build/avra ] || { echo "gate: std-answers-key wants build/avra" >&2; exit 1; }
    { build/avra cache print 2> /dev/null || sha256sum build/avra | cut -d' ' -f1; git ls-files -s -- tools/std_answers.sh 'packages/std-*' ':(exclude,glob)packages/**/tests/**'; } | sha256sum | cut -c1-16
    exit 0
fi
# THE STD ANSWERS, made once a gate (gate.yml's std-answers job) by the pack's own compiler: every std package
# checked cold and its answers kept (tools/std_answers.sh, as `make avra` makes a checkout's), packed for every
# share to lay beside its slices' compiler. A std package its compiler refuses fails it, so std's own laws are
# asked of every std file here, cold, once a gate.
if [ "$slice" = std-answers ]; then
    [ -x build/avra ] || { echo "gate: std-answers wants build/avra — unpack the pack first"; exit 1; }
    rm -rf build/answers
    t0=$(date +%s)
    STD_ANSWERS_COMPILER=1 sh tools/std_answers.sh "$root/build/avra" "$root/packages" "$root/build/answers" ||
        { echo "gate: std-answers: a std package its compiler refuses, or no answers made"; exit 1; }
    mkdir -p build/gate
    tar -czf "build/gate/std-answers-$(git rev-parse --short=8 HEAD).tar.gz" -C build answers
    echo "gate: std-answers made in $(( $(date +%s) - t0 ))s"
    exit 0
fi
if [ "$slice" = list ]; then slices; exit 0; fi
# EVERY COST SLICE but the snapshot answers' maker, whatever moved: what a snapshot's record is measured by
if [ "$slice" = cost-slices ]; then every_slice | awk '$1 ~ /^cost-/ && $1 != "cost-answers" { print $1 }'; exit 0; fi
if [ "$slice" = jobs ]; then jobs; exit 0; fi
if [ "$slice" = shares ]; then shares "$@"; exit 0; fi
if [ "$slice" = built-parts ]; then built_parts; exit 0; fi
if [ "$slice" = with-makers ]; then with_makers "${1:-}"; exit 0; fi
if [ "$slice" = holds ]; then holds_said "$@"; exit 0; fi
if [ "$slice" = awaited ]; then awaited "$@"; exit $?; fi
if [ "$slice" = made-waited ]; then made_waited "$@"; exit $?; fi
if [ "$slice" = answers-parts ]; then answers_parts "${1:?gate: answers-parts names how many}"; exit 0; fi
if [ "$slice" = waits ]; then any_waits "$@"; exit $?; fi
if [ "$slice" = tier ]; then tier "$@"; exit 0; fi
if [ "$slice" = share ]; then share "$@"; fi
if [ "$slice" = held ]; then held "$@"; exit $?; fi
if [ "$slice" = pkgs-suites ]; then
    scratch_dir out
    pkgs_suites "${1:-}" "$out/pkgs" && cat "$out/pkgs"
    st=$?
    find "$out" -delete
    exit "$st"
fi
# WHAT A LANDING KEEPS BY SPEC FILE: each path one kind of the parts' .path-<kind> files name, at the most
# any says, on stdout. A part carries what it was laid beside, so a number never falls here: a file that
# grew less keeps its old peak, and admission errs toward running fewer at once
if [ "$slice" = peaks ]; then
    [ $# -ge 1 ] || { echo "gate: peaks names the parts' .path-<kind> files it folds, all of one kind" >&2; exit 2; }
    awk '{ n = $NF; $NF = ""; sub(/ $/, ""); if (!($0 in most) || n + 0 > most[$0] + 0) most[$0] = n } END { for (p in most) print p, most[p] }' "$@" | LC_ALL=C sort
    exit 0
fi
if [ "$slice" = seconds ]; then
    [ $# -ge 1 ] || { echo "gate: seconds names the gate logs it reads" >&2; exit 2; }
    kept="$root/tools/gate/path.seconds"
    { grep '^#' "$kept"; { grep -v '^#' "$kept"; cat "$@" | sed -n 's/.*gate: fact path \([^ ]*\) \([0-9][0-9]*\)$/\1 \2/p'; } |
        awk '{ w[$1] = $2 } END { for (p in w) print p, w[p] }' | LC_ALL=C sort; } > "$kept.new"
    mv "$kept.new" "$kept"
    echo "gate: $(grep -vc '^#' "$kept") path(s) in tools/gate/path.seconds"
    exit 0
fi
# A TREE'S KEY: what every verdict but cost's is a function of — HEAD's tree with the cost record left out,
# so a cost-only commit, an amend and an empty commit on top all answer the key their tree was gated under
if [ "$slice" = tree-key ]; then
    git -C "$root" ls-tree -r HEAD | awk -F'\t' '$2 !~ /^cost\// && $2 != "tools/cost.candidates"' | sha256sum | cut -d' ' -f1
    exit 0
fi
if [ "$slice" = unpack ]; then unpacked "$@"; fi
# the seed keeps the rungs it climbs where `--ladder-cache <dir>` says, and takes up what is kept there
ladder_cache=
if [ "$slice" = seed ] && [ "${1:-}" = --ladder-cache ]; then ladder_cache=$(cd "${2:?gate: --ladder-cache names a directory}" && pwd); shift 2; fi
[ "$slice" = seed ] && slice=pack
[ -n "$(made_by "$slice")" ] || [ "$slice" = pack ] || [ "$slice" = census ] || [ "$slice" = census-twin ] || [ "$slice" = suites ] || [ "$slice" = gen2 ] || [ "$slice" = dev ] || [ "$slice" = cost-store ] || every_slice | awk '{ print $1 }' | grep -qx "$slice" || { echo "gate: no slice \`$slice\` — \`sh tools/gate.sh list\` names them" >&2; exit 2; }

sha8=$(git rev-parse --short=8 HEAD)
# THE WALL BUDGET: the slice runs again inside it, under tools/bounded.sh; past it, the slice is named.
# Every process the slice starts carries its budget's token in its environment, so a row's own bound
# (another `timeout`, another process group) is stopped with it, not left running past the verdict.
# A whole- or layered-mode edit part makes three cli builds, two of them cold, one alone in a process:
# 640-780 s on the fastest runner, past 900 s on a slower one with nothing failing, so its budget is
# its own.
case $slice in keepers-heavy-1) slice_budget=1500 ;; *) slice_budget=900 ;; esac
SLICE_SECS=${GATE_SLICE_SECS:-$slice_budget}
if [ -z "${GATE_IN_BUDGET:-}" ] && [ "$slice" != pack ]; then
    started=$(date +%s)
    token="$slice-$$"
    GATE_IN_BUDGET=$token sh "$root/tools/bounded.sh" "$SLICE_SECS" sh "$root/tools/gate.sh" "$slice" "$@"
    st=$?
    case $st in
        124 | 137)
            for p in /proc/[0-9]*; do
                tr '\0' '\n' < "$p/environ" 2> /dev/null | grep -qx "GATE_IN_BUDGET=$token" && kill -9 "${p#/proc/}" 2> /dev/null
            done
            mkdir -p "$root/build/gate/$slice"
            echo "row $slice OVER ${SLICE_SECS}s" >> "$root/build/gate/$slice/rows"
            echo "gate: $slice ran past its ${SLICE_SECS} s wall budget — stopped"
            # what it finished, and the row it was in when stopped: the row an OVER is planned by
            sed 's/^/gate: /' "$root/build/gate/$slice/rows"
            [ ! -s "$root/build/gate/$slice/.running" ] || echo "gate: row $(cat "$root/build/gate/$slice/.running") was running"
            echo "GATE $slice $sha8 OVER rows=$(grep -c '^row ' "$root/build/gate/$slice/rows") failed=1 $(( $(date +%s) - started ))s"
            exit 1
            ;;
    esac
    exit "$st"
fi
out="$root/build/gate/$slice"
mkdir -p "$out"
find "$out" -mindepth 1 -delete
# A SLICE WRITES NO CORE: the rows crash children on purpose (a fault, an overflow, a trap), and a
# process of this runtime reserves its address space up front (~128 GB), which a core then holds
# whole; a runner's host reads each through its core handler for minutes, a verdict the wait status
# already says
ulimit -c 0
export AVRA_CACHE_DIR="$out/machine"
# A SLICE IS ALREADY ITS RUNNER'S ACCOUNTED WORK: the share admits it by its cores and memory, so the watchdog's
# machine-wide lock is held for it, and a watched command inside it runs at once beside its siblings
export AVRA_WATCH_HELD=1
# a slice copies, counts and empties stores between builds, so each build saves its own before it
# answers; the build slice's timing rows alone leave the save to an heir, as a user's build does
export AVRA_STORE_KEPT_HERE=1
mkdir -p "$AVRA_CACHE_DIR"
# THE BUILD'S OBJECTS, laid by `share` beside the tree: every program test's, into this slice's machine store
[ ! -d build/gate/built-machine ] || cp -Rl build/gate/built-machine/. "$AVRA_CACHE_DIR/" 2> /dev/null || cp -R build/gate/built-machine/. "$AVRA_CACHE_DIR/"
# A SLICE'S SCRATCH STANDS BESIDE ITS TREE: on its volume, so a store a row makes there takes the std
# answers' packs by a second name where across volumes it copies them, and outside it, so nothing a
# fixture copies there is judged by what the tree holds above it (a manifest, a baseline, a git checkout)
export TMPDIR="$(dirname "$root")/.gate-tmp-$(basename "$root")-$slice"
mkdir -p "$TMPDIR"
find "$TMPDIR" -mindepth 1 -delete
# THE SEED'S GENERATION 1 READS THE BUILDER'S MACHINE STORE where the landing kept it (gate.yml lays it at
# build/gate/builder-store), into this run's; never the cli's own store, whose kept build can answer for a
# tree whose std-avrac moved, so generation 1 is built from what this tree holds
if [ "$slice" = pack ] && [ -d build/gate/builder-store ]; then
    laid=$(find build/gate/builder-store -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')
    for d in build/gate/builder-store/build/gate/*/machine; do [ ! -d "$d" ] || cp -R "$d/." "$AVRA_CACHE_DIR/"; done
    echo "fact builder-store laid ($laid part(s))" >>"$out/rows"
fi
# THE CONTAINER'S OWN ACCOUNTING: cgroup_cpu, its CPU-seconds used so far; anon_watched <file>, the
# container's anonymous memory sampled every 2 s while this shell lives, its largest MB kept in the file
# (the kernel keeps a peak of all memory, page cache included, and none of the anonymous alone); measured
# <slice> <began> <cpu-began>, a slice's wall and CPU-seconds, the container's peak MB so far and the
# slice's anonymous peak, `-` where the machine keeps no such count — what a slice's measured cost is
# read from.
cgroup_cpu() {
    awk '$1 == "usage_usec" { print int($2 / 1000000) }' /sys/fs/cgroup/cpu.stat 2> /dev/null
}
anon_watched() {
    [ -r /sys/fs/cgroup/memory.stat ] || return 0
    aw_shell=$$
    (
        aw_most=0
        while kill -0 "$aw_shell" 2> /dev/null; do
            aw_now=$(awk '$1 == "anon" { print int($2 / 1048576) }' /sys/fs/cgroup/memory.stat 2> /dev/null)
            if [ "${aw_now:-0}" -gt "$aw_most" ]; then aw_most=$aw_now; echo "$aw_most" > "$1"; fi
            sleep 2
        done
    ) > /dev/null 2>&1 &
}
measured() {
    m_now=$(cgroup_cpu)
    m_cpu=-; [ -z "$3" ] || [ -z "$m_now" ] || m_cpu=$((m_now - $3))
    m_peak=$(awk '{ print int($1 / 1048576) }' /sys/fs/cgroup/memory.peak 2> /dev/null)
    m_anon=$(cat "$out/anon.peak" 2> /dev/null)
    echo "gate: measured $1 wall=$(( $(date +%s) - $2 )) cpu=$m_cpu peak=${m_peak:--} anon=${m_anon:--}"
}
began=$(date +%s)
cpu_began=$(cgroup_cpu)
mkdir -p "$out"
anon_watched "$out/anon.peak"
rows=0
failed=0
failures=""

# one row: `$1` its name, the rest its command, bounded; its words at $out/<name>.log. A row
# tools/gate/rows.owed names is owed: it runs as any row, its words kept, and red is its line's debt; green
# is told, never failed — a row owed for a timing bound can pass on a fast runner and prove no fix — and its
# owner strikes the line with the fix. A line with no owner or reason fails as it stands
row() {
    name=$1; shift
    rows=$((rows + 1))
    t0=$(date +%s)
    echo "$name" >"$out/.running"
    owed=$(awk -v r="$name" '!/^#/ && $1 == r { print; exit }' "$root/tools/gate/rows.owed" 2>/dev/null)
    if [ -n "$owed" ] && [ "$(echo "$owed" | wc -w)" -lt 3 ]; then
        failed=$((failed + 1))
        failures="$failures $name"
        echo "row $name FAIL 0s (its tools/gate/rows.owed line names no owner or no reason)" >>"$out/rows"
        return 1
    fi
    # an owed row never ends its slice: it is bounded by what the slice's budget has left, less a minute to say
    # the verdict, so a hang it owes reads OWED and the slice's other rows keep theirs
    bound=$ROW_SECS
    if [ -n "$owed" ]; then
        left=$((SLICE_SECS - ($(date +%s) - began) - 60))
        [ "$left" -ge "$bound" ] || bound=$((left > 1 ? left : 1))
    fi
    if sh tools/bounded.sh "$bound" "$@" >"$out/$name.log" 2>&1; then
        if [ -n "$owed" ]; then
            echo "row $name pass $(( $(date +%s) - t0 ))s (owed by tools/gate/rows.owed: ${owed#* } — its owner strikes the line with the fix)" >>"$out/rows"
            return 0
        fi
        echo "row $name pass $(( $(date +%s) - t0 ))s" >>"$out/rows"
        return 0
    fi
    if [ -n "$owed" ]; then
        echo "row $name OWED $(( $(date +%s) - t0 ))s (${owed#* })" >>"$out/rows"
        return 0
    fi
    failed=$((failed + 1))
    failures="$failures $name"
    echo "row $name FAIL $(( $(date +%s) - t0 ))s" >>"$out/rows"
    return 1
}

# a row that judges what an earlier row left: `$1` its name, `$2` the verdict (0 holds)
judged() {
    rows=$((rows + 1))
    # a suite's seconds, where `tested` timed it; the row's alone, never the next judged row's
    secs=${took:+ $took}
    took=
    if [ "$2" = 0 ]; then echo "row $1 pass$secs" >>"$out/rows"; return 0; fi
    failed=$((failed + 1))
    failures="$failures $1"
    echo "row $1 FAIL$secs" >>"$out/rows"
    return 1
}

# a row that compares against the old path: run only while the old path stands

# every store under the packages named emptied — a nested package's and a program test's too — so the
# rows after read them cold
# A package stands cold with its kept verdicts: each is keyed by the objects its test's program is built from,
# so it stands only while they do, and a cold store asks them again
cold() {
    for p in "$@"; do
        for c in $(find "packages/$p" -name .avra-cache -type d -prune); do
            [ ! -d "$c/verdicts" ] || mv "$c/verdicts" "$c.verdicts-kept"
            find "$c" -delete
            [ ! -d "$c.verdicts-kept" ] || { mkdir -p "$c" && mv "$c.verdicts-kept" "$c/verdicts"; }
        done
    done
    return 0
}

# build/avra as HEAD's compiler: kept when it was built from this tree's compiler source, else made in
# ONE generation — from the committed seed's link where no compiler stands, else from the one that does
# — with the package libraries beside it, built without building the compiler again. A gate's
# two-generation fixed point is the build slice's.
compiler() {
    if compiler_stands; then return 0; fi
    if [ ! -x build/avra ]; then row compiler-recover make recover || return 1; fi
    rungs_read
    if [ -n "$rungs" ]; then
        # A RUNG IS A TREE THE STANDING COMPILER CANNOT READ: each is built by the product of the one
        # before (`make compiler`, `./wisp ladder`), as a pull request's check builds it, and HEAD's
        # generation 1 by the last
        echo "fact rungs $(echo $rungs | wc -w) over $(printf '%.8s' "$rung_base"): $rungs" >>"$out/rows"
        row compiler-ladder env AVRA_STD_ANSWERS=0 make -s compiler RUNGS="$rungs" LADDER_BASE="$rung_base" LADDER_BOUND=1800 LADDER_CACHE="$ladder_cache" GENS=1 || return 1
    else
        row compiler-gen1 env AVRA_STD_ANSWERS=0 make avra || return 1
    fi
    row compiler-libs make -o avra libs
}

# THE RUNGS THIS BRANCH CARRIES over the program it lands on (tools/rungs.sh), oldest first, into
# `rungs`, and that program's commit into `rung_base`; none where the program cannot be told. A gate's
# checkout is shallow, and a rung is found in the history between them.
rungs_read() {
    rungs=""
    [ "$(git rev-parse --is-shallow-repository 2>/dev/null)" != true ] || git fetch -q --unshallow origin 2>/dev/null || :
    git fetch -q origin program:refs/remotes/origin/program 2>/dev/null || :
    rung_base=$(git merge-base origin/program HEAD 2>/dev/null) || return 0
    rungs=$(sh tools/rungs.sh "$rung_base" HEAD | tr '\n' ' ')
}

# what the cold build of packages/cli took, in seconds, and the warm one after it
cli_built() {
    cold cli
    find "$AVRA_CACHE_DIR" -mindepth 1 -delete
    c0=$(date +%s)
    row cli-build-cold env -u AVRA_STORE_KEPT_HERE build/avra build packages/cli || return 1
    c1=$(date +%s)
    row cli-build-warm env -u AVRA_STORE_KEPT_HERE build/avra build packages/cli || return 1
    echo "cli build: cold $((c1 - c0))s, warm $(( $(date +%s) - c1 ))s" >>"$out/seconds"
    # the warm build's heir waited out, before a row after empties the store it saves
    build/avra build packages/cli >/dev/null 2>&1 || :
}

slice_build() {
    row try make try
    # THE FIXED POINT IS ONE GENERATION'S PRODUCT BUILT AGAIN BY ITSELF: the pack's compiler is this
    # tree's generation 2 and `make try` builds generation 3 with it, as `make avra` does. Where they
    # are one binary the fixed point stands and no generation is built again; where they differ, the
    # tree builds generations 3 and 4 as `make avra` makes them, and they must be one.
    if cmp -s build/avra build/avra-try; then
        echo "fact gen3-is-gen2 yes" >>"$out/rows"
        judged fixed-point 0
        builder_stores
    else
        echo "fact gen3-is-gen2 no $(differs_at build/avra build/avra-try)" >>"$out/rows"
        row avra-a env AVRA_STD_ANSWERS=0 make avra && cp build/avra "$out/avra-a"
        builder_stores
        cold cli
        row avra-b env AVRA_STD_ANSWERS=0 make avra && { cmp -s build/avra "$out/avra-a"; judged fixed-point $?; }
    fi
}

# THE NEXT GATE'S GENERATION 1 STARTS WARM: this gate's compiler of generation 2 is what landing makes
# the next gate's builder, and the cli's stores it has just filled building the cli are the ones that
# builder reads first (a store answers only the compiler whose print it holds); the landing keeps them
# beside the builder as builder-store.tar.gz
builder_stores() {
    { find packages/cli -name .avra-cache -type d -prune; echo "${AVRA_CACHE_DIR#"$root"/}"; } > "$out/stores"
    row builder-store tar -czf build/gate/builder-store.tar.gz -T "$out/stores" &&
        echo "fact builder-store $(du -k build/gate/builder-store.tar.gz | cut -f1) KB" >>"$out/rows"
}

# THE SUITES A GATE MAKES ONCE: each package's whole suite, made by `sh tools/gate.sh suites` before the
# parts start and packed as build/gate/suites-<package>-<sha8>.tar.gz, is laid under the package `$1` after its
# cold wipe, and its test rows then run their share of it. With no pack, a row makes the suite of its
# own paths. Its suite is kept by its key, so a pack this tree does not match costs the part a make,
# which the part's log says
suites_laid() {
    suite_share=""
    pack="build/gate/suites-$1-$sha8.tar.gz"
    [ -f "$pack" ] || { echo "fact suites-laid $1 none" >>"$out/rows"; return 0; }
    if tar -xzf "$pack" "packages/$1/$SUITES_KEPT" 2>/dev/null; then
        suite_share=--whole-suite
        echo "fact suites-laid $1 $(find "packages/$1/$SUITES_KEPT" -type f | wc -l | tr -d ' ') kept" >>"$out/rows"
    else
        echo "fact suites-laid $1 absent from the pack" >>"$out/rows"
    fi
    for kind in $BY_FILE; do
        if tar -xzf "$pack" "packages/$1/$BY_FILE_DIR/path-$kind" 2>/dev/null; then
            echo "fact $kind-laid $1 $(grep -c . "packages/$1/$BY_FILE_DIR/path-$kind") file(s)" >>"$out/rows"
        else
            echo "fact $kind-laid $1 none" >>"$out/rows"
        fi
    done
}

# where `avra test` keeps a package's made suites, under the package's root
SUITES_KEPT=.avra-cache/tapes-build/suite
# WHAT `avra test` KEEPS OF A SUITE'S LAST RUN BY SPEC FILE, under the package's root, as `path-<kind>`: how
# long each file's cases took (the order its shards take them in) and the memory each grew a shard by (what
# they admit each unit against)
BY_FILE_DIR=.avra-cache/tapes-build
BY_FILE="costs peaks"

# WHAT A PART LEAVES OF ITS SUITE'S RUN: the package's costs and peaks as its rows left them, at
# $out/<package>.path-<kind>, for the landing to fold (`sh tools/gate.sh peaks`) and the next gate's suites
# to carry
peaks_left() {
    for kind in $BY_FILE; do
        [ ! -f "packages/$1/$BY_FILE_DIR/path-$kind" ] || cp "packages/$1/$BY_FILE_DIR/path-$kind" "$out/$1.path-$kind"
    done
}

# A PART OF THE STD ANSWERS (`<k>of<n>`, `answers_parts`), made as the whole are, by the pack's own compiler
# over its packages, and packed for every share to join with the rest (`answers_merged`)
answers_part() {
    k=${1%of*} n=${1#*of}
    named=$(answers_parts "$n" | sed -n "${k}p")
    echo "fact std-answers part $k of $n: ${named:-no package}" >>"$out/rows"
    [ -n "$named" ] || return 0
    rm -rf build/answers
    # THE ANSWERS AN EARLIER GATE JOINED, laid where this part's are made: each package whose key stands is taken
    # as it was (tools/std_answers.sh), and only what a change moved is worked out
    prior=$(ls build/gate/prior-answers/std-answers-*.tar.gz 2> /dev/null | head -1)
    if [ -n "$prior" ] && tar -xzf "$prior" -C build; then echo "fact std-answers laid over $(basename "$prior")" >>"$out/rows"; fi
    # shellcheck disable=SC2086
    row std-answers-part env STD_ANSWERS_COMPILER=1 STD_ANSWERS_JOBS=3 sh tools/std_answers.sh "$root/build/avra" "$root/packages" "$root/build/answers" $named || return 1
    grep '^std_answers: [^ ]* took [0-9]*s$' "$out/std-answers-part.log" | sed 's/^std_answers: /fact std-answers-took /' >>"$out/rows"
    row std-answers-pack tar -czf "build/gate/std-answers-part-$k-$sha8.tar.gz" -C build answers
}

# THE SUITES SLICE: std-avrac's and the cli's whole suites, or the one package named, made once from cold and
# packed for every part, a pack a package,
# each beside the costs and peaks the last landing kept for it (build/gate/by-file/<package>.path-<kind>,
# where laid)
slice_suites() {
    for p in ${1:-std-avrac cli}; do
        cold "$p"
        row "suite-$p" build/avra test --suite-only "packages/$p" || return 1
        suite_packed "$p" suites
    done
}
# a package's suite as it stands after `test --suite-only`, with the costs and peaks the landing kept by spec
# file, packed at build/gate/<$2>-<package>-<sha8>.tar.gz
suite_packed() {
    for kind in $BY_FILE; do
        [ ! -f "build/gate/by-file/$1.path-$kind" ] ||
            { mkdir -p "packages/$1/$BY_FILE_DIR" && cp "build/gate/by-file/$1.path-$kind" "packages/$1/$BY_FILE_DIR/path-$kind"; }
    done
    tar -czf "build/gate/$2-$1-$sha8.tar.gz" "packages/$1/$SUITES_KEPT" \
        $(for kind in $BY_FILE; do [ ! -f "packages/$1/$BY_FILE_DIR/path-$kind" ] || echo "packages/$1/$BY_FILE_DIR/path-$kind"; done) &&
        echo "fact suites-pack $1 $(du -k "build/gate/$2-$1-$sha8.tar.gz" | cut -f1) KB" >>"$out/rows"
}

# the std-avrac suite over `$@`, its paths under the package: one row for every path of std-avrac's
# own, and a row each for a path that is a package of its own nested in it, which `test` proves apart
avrac() {
    cold std-avrac
    suites_laid std-avrac
    own=""
    for p in "$@"; do
        if [ -f "$p/avra.toml" ]; then nested_tested "$p"; else own="$own $p"; fi
    done
    [ -z "$own" ] || tested std-avrac $own
    peaks_left std-avrac
}
# a package nested in std-avrac, proved apart by the suite of its own paths, which no pack holds
nested_tested() {
    whole_held=$suite_share
    suite_share=""
    tested "std-avrac-$(basename "$1")" "$1"
    suite_share=$whole_held
}
# the words on its lines that `dealt k n` keeps: every n-th, starting at the k-th (from 0), so a
# list's parts share its weight in turn
dealt() { awk -v k="$1" -v n="$2" '(NR - 1) % n == k'; }

# the `$1`-th (from 0) of `$2` shares of std-avrac's units on stdin, dealt by what their spec files cost
# (the path-costs the suite pack carries from the last landing, each unit the sum of the files under it; a
# dir it names nothing under weighs the median of those it does, or 1, and such a file nothing): heaviest
# first, each into the lightest share so far, ties by path, so every part of one tree deals one way
dealt_by_costs() {
    units=$(while read -r u; do if [ -d "$u" ]; then echo "$u"; else echo "$u ."; fi; done)
    { tar -xzOf "build/gate/suites-std-avrac-$sha8.tar.gz" "packages/std-avrac/$BY_FILE_DIR/path-costs" 2>/dev/null || :; } |
        awk -v k="$1" -v n="$2" -v units="$units" '
        { cost["packages/std-avrac/" $1] = $2 }
        END {
            c = split(units, p, "\n")
            for (i = 1; i <= c; i++) { file[i] = sub(/ \.$/, "", p[i]); for (f in cost) if (f == p[i] || index(f, p[i] "/") == 1) w[i] += cost[f] }
            m = 0; for (i = 1; i <= c; i++) if (w[i] > 0) known[++m] = w[i]
            for (i = 1; i <= m; i++) for (j = i + 1; j <= m; j++) if (known[j] < known[i]) { t = known[i]; known[i] = known[j]; known[j] = t }
            dflt = m ? known[int((m + 1) / 2)] : 1
            for (i = 1; i <= c; i++) if (!(w[i] > 0)) w[i] = file[i] ? 0 : dflt
            for (i = 1; i <= c; i++) for (j = i + 1; j <= c; j++)
                if (w[j] > w[i] || (w[j] == w[i] && p[j] < p[i])) { t = w[i]; w[i] = w[j]; w[j] = t; t = p[i]; p[i] = p[j]; p[j] = t }
            for (b = 0; b < n; b++) load[b] = 0
            for (i = 1; i <= c; i++) {
                best = 0
                for (b = 1; b < n; b++) if (load[b] < load[best]) best = b
                load[best] += w[i]
                if (best == k) print p[i]
            }
        }'
}

# the `$1`-th (from 0) of `$2` shares of the paths on stdin, dealt by their measured seconds
# (`$3`, else tools/gate/path.seconds; a path it does not name weighs the median of those it does, or 60):
# a line `<path> <part>` stands in that part first, its weight that part's; then the rest heaviest first,
# each into the lightest share so far, ties by path, so a tree deals one way
dealt_by_seconds() {
    awk -v k="$1" -v n="$2" '
        NR == FNR { if ($0 !~ /^#/ && NF == 2) { secs[$1] = $2; known[++m] = $2 } next }
        NF { p[++c] = $1; pin[c] = (NF >= 2) ? $2 : -1 }
        END {
            for (i = 1; i <= m; i++) for (j = i + 1; j <= m; j++) if (known[j] < known[i]) { t = known[i]; known[i] = known[j]; known[j] = t }
            dflt = m ? known[int((m + 1) / 2)] : 60
            for (i = 1; i <= c; i++) w[i] = (p[i] in secs) ? secs[p[i]] : dflt
            for (i = 1; i <= c; i++) for (j = i + 1; j <= c; j++)
                if (w[j] > w[i] || (w[j] == w[i] && p[j] < p[i])) {
                    t = w[i]; w[i] = w[j]; w[j] = t; t = p[i]; p[i] = p[j]; p[j] = t; t = pin[i]; pin[i] = pin[j]; pin[j] = t
                }
            for (b = 0; b < n; b++) load[b] = 0
            for (i = 1; i <= c; i++) if (pin[i] >= 0) { load[pin[i]] += w[i]; if (pin[i] == k) print p[i] }
            for (i = 1; i <= c; i++) {
                if (pin[i] >= 0) continue
                best = 0
                for (b = 1; b < n; b++) if (load[b] < load[best]) best = b
                load[best] += w[i]
                if (best == k) print p[i]
            }
        }' "${3:-$root/tools/gate/path.seconds}" -
}

# `test` over `$2…` as the row `$1`, judged by the NAMES that fail: each must be one
# tools/gate/<package>.names pins (a case a sandbox's environment fails — root writes any directory, no
# terminal, no network), never a count. With no pin file, every failure fails the row.
# A CASE THAT ENDS THE SUITE'S PROCESS (`avra: while running <case>`) fails no case by name and leaves
# every case after it unrun, so it is never passed over: each must be one tools/gate/<package>.traps
# lists, by the first line the runner says it under.
tested() {
    name=$1; shift
    pkg=$(echo "$1" | cut -d/ -f2)
    t0=$(date +%s)
    echo "$name" >"$out/.running"
    # a whole package whose suite the build made runs that suite
    shape=$suite_share
    if [ -z "$shape" ] && [ $# = 1 ] && [ "$1" = "packages/$pkg" ] && [ -f "build/gate/suites-$pkg-$sha8.tar.gz" ] &&
        tar -xzf "build/gate/suites-$pkg-$sha8.tar.gz" "packages/$pkg/$SUITES_KEPT" 2> /dev/null; then
        shape=--whole-suite
        echo "fact suites-laid $pkg" >>"$out/rows"
    fi
    # every suite of the scope runs on past a red one, so each pin is judged by a run of its file
    sh tools/bounded.sh "$ROW_SECS" env AVRA_SUITE_ALL=1 build/avra test $shape "$@" >"$out/$name.log" 2>&1
    ran=$?
    took="$(( $(date +%s) - t0 ))s"
    # THE ROW'S JUDGEMENT IS `wisp test`'s, the one reader of the pin files: it writes the row's files here
    # (failed, known, unpinned, trapped, traps, untrapped, programs, proved, unproved, pins, and pinned and
    # unproved-words where tools/gate/<package>.unproved stands) and says the row's verdicts
    ./wisp test --judge="$out/$name.log" --status="$ran" --out="$out" --name="$name" \
        $(if [ -n "${EMPTY_SCOPE_PASSES:-}" ]; then echo --empty_passes=1; fi) "$@" >"$out/$name.judged" 2>&1
    # its words in the job's own log: each pinned failure with its debt, each case that does not hold
    grep -v '^verdict\|^empty$' "$out/$name.judged" | sed "s|^|gate: $name: |"
    sed "s|^|fact unproved $pkg |" "$out/$name.unproved" >>"$out/rows" 2>/dev/null
    if [ -f "tools/gate/$pkg.unproved" ]; then
        # the suite's seconds are the row's below, never this judgement's
        kept_took=$took
        took=
        judged "$name-unproved" "$(verdict_of "$out/$name.judged" verdict-unproved)"
        took=$kept_took
        sed 's/^/fact /' "$out/$name.unproved-words" >>"$out/rows"
    fi
    if [ -s "$out/$name.pins" ]; then
        kept_took=$took
        took=
        judged "$name-pins" "$(wc -l <"$out/$name.pins" | tr -d ' ')"
        took=$kept_took
        sed 's/^/fact /' "$out/$name.pins" >>"$out/rows"
    fi
    judged "$name" "$(verdict_of "$out/$name.judged" verdict)"
}

# the count a `wisp test` judgement says as `<word> <n>`; 1 where it says none, so a judgement that did
# not run fails its row
verdict_of() {
    v=$(sed -n "s/^$2 \([0-9][0-9]*\)\$/\1/p" "$1" | head -n 1)
    echo "${v:-1}"
}


# one row of a suite share: `tested`, an empty scope counted as no proof here rather than a failure, and
# the row's seconds said beside its path (`fact path <path> <n>`), which tools/gate/path.seconds keeps
share_row() {
    rows_held=$((rows_held + 1))
    t0=$(date +%s)
    EMPTY_SCOPE_PASSES=1
    tested "$@"
    EMPTY_SCOPE_PASSES=
    [ ! -f "$out/$1.empty" ] || rows_empty=$((rows_empty + 1))
    [ "$#" != 2 ] || echo "fact path $2 $(( $(date +%s) - t0 ))" >>"$out/rows"
}

# THE DEV SERVER'S SUITE, a row a test: its tests run `avra dev`, the dev server's own binary beside the
# compiler, so a part builds it first. It runs where the diff from `$1` reaches dev (every part, with no
# base), as the pkgs family ran it; a part the diff does not reach, or dealt no test, says so.
slice_dev() {
    dev_base=$1
    shift
    if [ -n "$dev_base" ] && ! sh tools/affected_packages.sh "$dev_base" HEAD . 2>/dev/null | grep -qx dev; then
        echo "fact dev: the diff from $dev_base reaches no dev" >>"$out/rows"
        return 0
    fi
    if [ "$#" = 0 ]; then
        echo "fact dev: no test of dev is dealt to this part" >>"$out/rows"
        return 0
    fi
    cold dev
    dev_built || return 1
    rows_held=0
    rows_empty=0
    for p in "$@"; do share_row "dev@$(echo "${p#packages/dev/src/}" | tr '/' '+')" "$p"; done
    [ "$rows_held" -gt "$rows_empty" ] || judged dev-held-no-proof 1
}

# THE CLI'S SUITE: the one suite that runs the compiler as a child; every other test row holds what it
# runs in-process.
slice_cli() {
    cold cli
    suites_laid cli
    find "$out/children" -delete 2>/dev/null || :
    # THE KEEPER OF EVERY CHILD PROVES ITSELF FIRST: a wait that spun would hold a core through every case
    row child-kept bash tools/gate/child_kept.sh --self-test
    rows_held=0
    rows_empty=0
    # a row each of the share's tests, its children kept apart (children/<row>/), each row its seconds
    for p in "${@:-packages/cli}"; do
        name="cli@$(echo "${p#packages/cli/src/}" | tr '/' '+')"
        children_kept "$name" share_row "$name" "$p"
        children_of_failed "$name"
    done
    [ "$rows_held" -gt "$rows_empty" ] || judged cli-held-no-proof 1
    peaks_left cli
    ci_captured
    export AVRA_PROGRAM_NET=0
}

# WHAT A RED CLI SLICE STOOD ON, kept under $out/capture for its artifact: for each failed case whose
# child checked an embedding package (embed_law_test), that package's own store and the machine's
# (`$AVRA_CACHE_DIR`) as they were, this machine's cores, its AVRA_ environment and the compiler's
# print; then that one check run again under the suite's own environment with the query and trap
# traces on, its stderr held to 20 MB. A green slice keeps nothing.
ci_captured() {
    grep -q '^row cli-suite FAIL' "$out/rows" 2>/dev/null || return 0
    cap="$out/capture"
    mkdir -p "$cap"
    { echo "nproc: $(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null)"; "$root/build/avra" --version 2>&1 | head -3; env | grep '^AVRA' | sort; } > "$cap/facts.txt"
    n=0
    for d in "$out"/children/*/; do
        grep -q 'embed_law_test' "$d/case" 2>/dev/null || continue
        for a in "$d"*.args; do
            [ "$(head -1 "$a")" = check ] || continue
            pkg=$(sed -n 2p "$a")
            [ -d "$pkg" ] || continue
            n=$((n + 1))
            mkdir -p "$cap/$n"
            cp "$d/case" "$a" "$cap/$n/"
            [ -d "$pkg/.avra-cache" ] && cp -R "$pkg/.avra-cache" "$cap/$n/pkg-avra-cache"
            [ -n "${AVRA_CACHE_DIR:-}" ] && [ -d "$AVRA_CACHE_DIR" ] && cp -R "$AVRA_CACHE_DIR" "$cap/$n/machine-cache"
            AVRA_QTRACE=1 AVRA_TRAP_TRACE=1 "$root/build/avra" check "$pkg" > "$cap/$n/rerun.out" 2> "$cap/$n/rerun.err.full"
            echo "exit $?" >> "$cap/$n/rerun.out"
            head -c 20971520 "$cap/$n/rerun.err.full" > "$cap/$n/rerun.err"
            find "$cap/$n/rerun.err.full" -delete
            break
        done
    done
    echo "captured: $n embed check(s)" >> "$cap/facts.txt"
}

# A SUITE WHOSE CASES RUN THE COMPILER AS A CHILD KEEPS WHAT EACH CHILD DID: the row `$1` run as `$2…`, every child
# `<tree>/avra` filed under $out/children/<row>/<case> by tools/gate/child_kept.sh — its arguments, its
# streams and its exit — so a red row has the words its children said.
children_kept() {
    kept="$out/children/$1"
    shift
    export AVRA_BIN="$root/tools/gate/child_kept.sh" AVRA_CHILD_BIN="$root/build/avra" AVRA_CHILDREN="$kept"
    "$@"
    unset AVRA_BIN AVRA_CHILD_BIN AVRA_CHILDREN
}

# the children of the cases row `$1` failed, kept; every other case's dropped
children_of_failed() {
    for d in "$out/children/$1"/*/; do
        [ -f "$d/case" ] || continue
        grep -qxF "$(sed 's/ @ .*//' "$d/case")" "$out/$1.failed" || find "$d" -delete
    done
}

# THE ROWS' CLAIMS among them, generated from rt_sigs(): the C header and the typed methods. A row added
# without its regeneration is refused here, never left for the next lane to find.
program_rows() {
    cat <<'EOF'
tested std-program packages/std-program
tested std-relation packages/std-relation
row rt-header make rt-header
EOF
    # every runtime test a row of its own, so a part holds a share of them and a slow one is named
    for t in runtime/tests/*.c; do t=${t##*/}; echo "row runtime-${t%.c} make -s runtime-test-${t%.c}"; done
}

# each package the diff from the base sha `$1` touches, whose name the pattern `$3` matches (`$2` keep)
# or doesn't (`$2` drop), checked against the baseline
idioms_on() {
    cold "$1"
    row "idioms-$1" build/avra check "packages/$1" --baseline tools/idioms.baseline
}

# EVERY PACKAGE ROOT THE MANIFESTS NAME, one a line: a tracked `avra.toml` beside a `src/`, not under a `tests/`
# or `fixtures/` directory and not inside another root — a package compiles in the gate whatever the diff
package_roots() {
    git ls-files '*avra.toml' | sed -n 's|/avra.toml$||p' | while read -r d; do
        [ -d "$d/src" ] || continue
        case "/$d/" in */tests/* | */fixtures/*) continue ;; esac
        echo "$d"
    done | sort | awk '{ for (i = 1; i <= n; i++) if (index($0, r[i] "/") == 1) next; r[++n] = $0; print }'
}

# the line of tools/gate/checks.owed that covers root `$1` — itself, or a prefix ending `/` above it
owed_line() {
    awk -v d="$1" '!/^#/ && NF > 0 { k = $1; if (k == d || (k ~ /\/$/ && index(d "/", k) == 1)) { print; exit } }' "$root/tools/gate/checks.owed"
}

# the `$1`-th of `$2` shares of every package root but std-avrac and cli, each checked against the baseline;
# a root tools/gate/checks.owed names is checked too, its failure its line's debt and its pass the line's end;
# a root under an owed prefix is its owner's to run, and said
idioms_part() {
    judged checks-owed-lines "$(awk '!/^#/ && NF > 0 && NF < 3' "$root/tools/gate/checks.owed" | wc -l | tr -d ' ')"
    roots=$(package_roots)
    judged checks-owed-covering "$(awk '!/^#/ && NF > 0 { print $1 }' "$root/tools/gate/checks.owed" | while read -r k; do
        printf '%s\n' "$roots" | awk -v k="$k" 'k ~ /\/$/ { if (index($0 "/", k) == 1) f = 1; next } $0 == k { f = 1 } END { exit !f }' || echo "$k"; done | tee "$out/owed-uncovering" | wc -l | tr -d ' ')"
    for d in $(printf '%s\n' "$roots" | grep -vxE 'packages/(std-avrac|cli)' | dealt "$(($1 - 1))" "$2"); do
        line=$(owed_line "$d")
        name=$(printf '%s' "$d" | tr / +)
        if [ -z "$line" ]; then
            find "$d" -name .avra-cache -prune -exec find {} -delete \;
            row "idioms-$name" build/avra check "$d" --baseline tools/idioms.baseline
            continue
        fi
        # A PREFIX'S ROOTS ARE ITS OWNER'S TO RUN (a witness's fixtures, many refusing on purpose): said, never checked
        case $(printf '%s' "$line" | cut -d' ' -f1) in */) echo "$d" >>"$out/owed-prefixed"; continue ;; esac
        rows=$((rows + 1))
        t0=$(date +%s)
        if sh tools/bounded.sh "$ROW_SECS" build/avra check "$d" --baseline tools/idioms.baseline >"$out/idioms-$name.log" 2>&1; then
            failed=$((failed + 1))
            failures="$failures idioms-$name"
            echo "row idioms-$name FAIL $(( $(date +%s) - t0 ))s (checks clean, and tools/gate/checks.owed still owes it — strike its line: $line)" >>"$out/rows"
        else
            echo "row idioms-$name OWED $(( $(date +%s) - t0 ))s ($line)" >>"$out/rows"
        fi
    done
    [ ! -s "$out/owed-prefixed" ] || echo "fact idioms-$1: $(wc -l <"$out/owed-prefixed" | tr -d ' ') root(s) under an owed prefix left to its owner (tools/gate/checks.owed)" >>"$out/rows"
}

# every `.av` the diff from the base sha `$1` changes, canonical as the tree's own compiler prints it.
# The base is the program landed last: a batch gated against its own base would hold none of what
# its lanes wrote to the printer's word
fmt_on() {
    [ -n "${1:-}" ] || { echo "gate: $slice needs the base sha its diff starts at — the program landed last" >&2; exit 2; }
    row fmt-changed build/avra fmt --check --base "$1"
}

# THE STORE FUZZED BY A MODEL, on a bounded budget: a failing seed is shrunk and said as a line that
# replays it. Each store bug it exists for is found by it with its fix taken back
# (`make store-fuzz-regressions`, a compiler built a bug, too long for a slice) — and every such
# patch still lays on the tree, or the regression it holds examines nothing.

slice_sound() {
    row sound-check-run env AVRA_SOUND_CHECK=1 build/avra check packages/cli
    cold cli
    row llvm-verified-build env AVRA_VERIFY_LLVM=1 build/avra build packages/cli
    judged sound-check-defects "$(grep -c 'language.defect' "$out/sound-check-run.log")"
}

# a cost part `$1` (with its edits' share `$2`), counted by the census compiler this slice builds from
# the seed's compiler of generation 2 (tools/cost.sh refuses one less), or the one it already holds
slice_cost() {
    measured_or_kept "$1" "${2:-}" slice_cost_measured "$1" "${2:-}"
}
slice_cost_measured() {
    census_stands || census_made || return 1
    row "cost-$1" env COST_PART="$1" COST_EDITS="${2:-}" COST_COMPILER=build/avra.census make -s -o avra cost
    st=$?
    # each workload's seconds and the std answers', as cost.sh says them: what a cost split is dealt by
    grep -E '^cost: [^ ]+ [0-9]+ s$|^cost: the snapshot.s std answers [0-9]+ s$' "$out/cost-$1.log" | sed 's/^cost: /fact cost /' >>"$out/rows"
    return $st
}

# a matrix part `$1` (with its edits' share `$2`), run uncounted by this tree's compiler of generation 2:
# its rows are pass rows, which every compiler prints alike (cost-rows-agree)
slice_uncounted() {
    measured_or_kept "$1" "${2:-}" slice_uncounted_measured "$1" "${2:-}"
}
slice_uncounted_measured() {
    gen2_made
    row "cost-$1" env COST_PART="$1" COST_EDITS="${2:-}" sh tools/cost.sh judge --uncounted
}

# build/avra of generation 2, this tree's compiler built by this tree's compiler — as it stands where it
# is already: a seed unpacked from the release of a tree of the same compiler source takes it as it is
gen2_made() {
    read -r _h _a gen _ < build/.avra-built-from 2> /dev/null || gen=1
    [ "${gen:-1}" -ge 2 ] || row compiler-gen2 env AVRA_PROGRAM_NET=0 AVRA_STD_ANSWERS=0 make avra
}
# the census compiler, built by this tree's compiler of generation 2
census_made() {
    gen2_made || return 1
    census_stands || row census-compiler env CENSUS_BUILDER=build/avra sh tools/census_compiler.sh build/avra.census
}

# whether build/avra.census is this tree's: built by a compiler of this compiler source, of generation
# 2, by this tools/census_compiler.sh
census_stands() {
    [ -x build/avra.census ] || return 1
    read -r c_hash _c_at c_gen c_script < build/.avra.census-built-from 2> /dev/null || return 1
    [ "$c_hash" = "$(sh tools/work built-from . | cut -d' ' -f1)" ] && [ "${c_gen:-1}" -ge 2 ] &&
        [ "$c_script" = "$(sha256sum tools/census_compiler.sh | cut -d' ' -f1)" ]
}

doors() { for p in "$@"; do cold "$p"; tested "test-$p" "packages/$p"; done; }
slice_doors_a() {
    doors $DOORS_A
    graph_rows
}

# GRAPH, BUILT AND DRIVEN, beside the doors it stands on (std-json, std-validate, std-sql): it lives outside
# packages/, so no affected set reaches it, and a package nothing builds is a check that examines nothing.
# Its suite, its binary, the native smoke driving that binary over the CLI and HTTP, and the unrelated
# library consumer against its expected line.
graph_rows() {
    row test-graph env AVRA_SUITE_ALL=1 build/avra test graph
    row graph-build build/avra build graph || return
    row graph-smoke-build build/avra build graph/tests/smoke || return
    row graph-smoke graph/tests/smoke/src/main graph/src/main
    row graph-unrelated sh -c 'build/avra build graph/tests/unrelated/src/main.av && graph/tests/unrelated/src/main | cmp -s - graph/tests/unrelated/src/main.expected'
}

# part `$1` of `$2` of the pkgs family over the diff from `$3`: each suite dealt here, a row each; an owed
# one (tools/gate/suites.owed) runs as any, its red the line's debt, its green a line to strike
pkgs_part() {
    judged suites-owed-lines "$(awk '!/^#/ && NF > 0 && NF < 3' "$root/tools/gate/suites.owed" | wc -l | tr -d ' ')"
    pkgs_suites "$3" "$out/pkgs" || { judged pkgs-suites-listed 1; return; }
    suites=$(dealt_by_seconds "$(($1 - 1))" "$2" <"$out/pkgs")
    if [ -z "$suites" ]; then
        echo "fact pkgs-$1: no suite the diff reaches is dealt to this part" >>"$out/rows"
        return 0
    fi
    for path in $suites; do
        p=${path#packages/}
        cold "$p"
        suite_wants "$p"
        owner=$(awk -v p="$p" '$1 == p { print $2; exit }' "$root/tools/gate/suites.owed")
        if [ -z "$owner" ]; then
            tested "test-$p" "$path"
            continue
        fi
        rows=$((rows + 1))
        t0=$(date +%s)
        if sh tools/bounded.sh "$ROW_SECS" build/avra test "$path" >"$out/test-$p.log" 2>&1; then
            failed=$((failed + 1))
            failures="$failures test-$p"
            echo "row test-$p FAIL $(( $(date +%s) - t0 ))s (passes, and tools/gate/suites.owed still owes it — strike its line)" >>"$out/rows"
        else
            echo "row test-$p OWED $(( $(date +%s) - t0 ))s ($owner: $(awk -v p="$p" '$1 == p { $1 = ""; $2 = ""; sub(/^  /, ""); print; exit }' "$root/tools/gate/suites.owed"))" >>"$out/rows"
        fi
    done
}

# THE UI BOARD WHERE A BROWSER RUNS: its wasm claims over the real page glue, then its claims in
# headless Firefox, which no machine but a runner holds for every lane. First, what the run stood on,
# in its own row's log: node, the browser, the wasm linker and the libc it links (a libc without
# setjmp cannot link the board). A board that SKIPPED ran no claim, and is no pass.
slice_ui_board() {
    row ui-machine sh -c 'node --version && firefox --version && wasm-ld-22 --version 2>/dev/null | head -1; for d in /usr/lib/wasm32-wasi /usr/lib/wasm32-wasip1 "${WASI_SYSROOT:-/nonexistent}/lib/wasm32-wasip1"; do [ ! -d "$d" ] || echo "libc $d: setjmp $(ls "$d"/libsetjmp.a 2>/dev/null || echo absent)"; done'
    row ui-board sh tools/ui_board.sh
    row ui-board-native sh tools/ui_board_native.sh
    judged ui-board-ran "$(grep -c 'SKIPPED' "$out/ui-board.log")"
    dev_built
    row board-dev env CI=true sh tools/witness_board_dev.sh build/avra
}
slice_ui_pages() {
    dev_built
    row ui-browser env CI=true sh tools/ui_board_browser.sh
}

# THE STORYBOARD (docs/2026_11_24_STORYBOARD.md): every view the View derive made, each told by a
# story, and what every case says on the web, headless and in a terminal, held line by line to the
# golden its program test prints. A row of its own, so a red one names the storyboard.
slice_storyboard() {
    cold std-ui_gallery
    tested test-std-ui_gallery packages/std-ui_gallery
    dev_built
    row storyboard-browser env CI=true sh tools/storyboard_browser.sh
}

# each package named: tapes --findings with no refusal
findings_on() {
    for p in "$@"; do
        cold "$p"
        row "findings-$p" build/avra tapes "$root/packages/$p" --findings
        judged "refusals-$p" "$(grep -c '^error\[' "$out/findings-$p.log")"
    done
}
HEAVY_FINDINGS="std-avrac cli"
slice_findings_a() { findings_on $HEAVY_FINDINGS; }
# a third of every other package, the `$1`-th (from 0)
findings_third() {
    findings_on $(for d in packages/*/src; do basename "$(dirname "$d")"; done | grep -vxE "$(echo $HEAVY_FINDINGS | tr ' ' '|')" | dealt "$1" 3)
}


witness_b_rows() {
    cat <<'EOF'
row runs-witness sh tools/witness_program_runs.sh build/avra
row page-closure-witness sh tools/witness_page_closure.sh build/avra
row board-native-witness sh tools/witness_board_native.sh build/avra
row store-broken-edit-witness sh tools/witness_store_broken_edit.sh build/avra
row waits-witness sh tools/witness_program_waits.sh build/avra
row flow-trace make -s -o avra flow-trace
row compiler-key sh tools/witness_compiler_key.sh build/avra
row docs-cache-attack sh tools/docs_cache_attack.sh
row obj-gone-attack sh tools/obj_gone_attack.sh
row chunk-owed-attack sh tools/chunk_owed_attack.sh
row frame-place-attack sh tools/frame_place_attack.sh
row wrapper-marks-attack sh tools/wrapper_marks_attack.sh
row moved-tree-attack sh tools/moved_tree_attack.sh
row layer-sites-attack sh tools/layer_sites_attack.sh
row closure-gather-attack sh tools/closure_gather_attack.sh
row store-bound-attack sh tools/store_bound_attack.sh
row path-leak-attack sh tools/path_leak_attack.sh
row case-leftover-attack sh tools/case_leftover_attack.sh
row fixes-witness sh tools/witness_program_fixes.sh build/avra
row root-listing-attack sh tools/root_listing_attack.sh
row two-compilers-attack sh tools/two_compilers_attack.sh
row flow-trace-swap-attack sh tools/flow_trace_swap_attack.sh
row queue-witness build/avra run tools/queue-witness
row std-answers-attack sh tools/std_answers_attack.sh build/avra
row std-answers-checkout-witness sh tools/std_answers_checkout_witness.sh build/avra
row carried-store-attack env CARRIED_ATTACK_AVRA="$root/build/avra" sh tools/carried_store_attack.sh
row derive-members-witness sh tools/derive_members_witness.sh build/avra
row ledger-witness sh tools/witness_program_ledger.sh build/avra
row suites-witness sh tools/witness_program_suites.sh build/avra
EOF
    # the doors witness a row for each of its cases, so a part holds a share of the doors
    sh tools/witness_program_doors.sh --cases | while read -r c; do echo "row doors-witness-$c sh tools/witness_program_doors.sh build/avra $c"; done
}

# THE PART `$2` OF `$3` OF A LIST OF ROWS `$1` NAMES, each line a row as the script would write it: read
# from a file, in this shell, so every row is counted, and handed no input of the list's
rows_dealt() {
    "$1" | dealt "$(($2 - 1))" "$3" > "$out/dealt"
    while IFS= read -r line; do eval "$line" < /dev/null; done < "$out/dealt"
}

# std-avrac's feature dirs whose names match `$1`, sorted

# THE KEEPERS ON THE GATE: every keeper the registry's KEEPERS names, each a row `keeper-<name>` run as
# checks.yml runs it (`make -s -o avra <name>`), in the slice of its own list. Those another slice
# already runs, as the same target over the same tree, are its rows and are not run twice; speed-ratchet
# is the one keeper no slice runs, which keepers-clock says every gate.
KEEPERS_RUN_ELSEWHERE="speed-ratchet cost flow-trace rt-header ui-host ui-host-test ui-board"
# the keepers the registry's set `$1` names (`./wisp keepers --sets`), those run elsewhere left out, one a line
keepers_of() {
    ./wisp keepers --sets | awk -v v="$1" '$1 == v && $2 == "=" { $1 = ""; $2 = ""; print; exit }' | tr ' ' '\n' | grep . |
        grep -vxF "$(printf '%s\n' $KEEPERS_RUN_ELSEWHERE)"
}
# what a keeper's checks.yml job sets beside it, one `NAME=value` a word: speed-ratchet's budgets are
# keyed to the one stable host name, and its warm store stands at .avra-cache (speed_measure warms it)
keeper_env() {
    case $1 in
        speed-ratchet) mkdir -p .avra-cache && echo SPEED_HOST=ci-warm ;;
    esac
}
# what a keeper wants built before it: dev-server serves a page, so the wasm runtime and packages
# stand first; the tools' witnesses build with build/avra-try, the generation after the builder, which
# the seed's generation-2 compiler already is
keeper_wants() {
    case $1 in
        dev-server) make -s -o avra wasm-runtime wasm-packages dev >"$out/keeper-$1.wants.log" 2>&1 ;;
        tool-witnesses) [ -x build/avra-try ] || cp build/avra build/avra-try ;;
    esac
}
# the dev server beside the compiler, its own row: what drives `avra dev` then waits on serving, never
# on the first use's build. The gate's dev job built it once; laid here with the print it was built
# from, the hand-off finds it standing and builds again only where that print moved, which the fact says
dev_built() {
    laid="build/gate/dev-$sha8.tar.gz"
    [ ! -f "$laid" ] || tar -xzf "$laid" || laid=
    touch "$out/dev-asked"
    row dev-built make -s -o avra dev || return 1
    if [ ! -f "$laid" ]; then echo "fact dev-built here: no dev server laid" >>"$out/rows"
    elif [ build/avra-dev -nt "$out/dev-asked" ]; then echo "fact dev-built here: the laid server's print moved" >>"$out/rows"
    else echo "fact dev-built laid: the gate's dev job built it" >>"$out/rows"; fi
}
# what a package's suite wants built before it: the dev server's tests run `avra dev`, which is the
# dev server's own binary beside the compiler
suite_wants() {
    case $1 in
        dev) dev_built ;;
    esac
}
# each keeper named, a row, under the words `keeper_via` names before its `wisp keepers` run; an owed one (tools/gate/keepers.owed) is judged by its line: owed only where it fails for the reason its line says
. "$root/tools/gate/owed.sh"
keepers_run() {
    for k in "$@"; do
        keeper_wants "$k" || { judged "keeper-$k-wants" 1; continue; }
        # A RUNG TRAIN'S SEED IS OWED BY THE NEXT ONE: no seed reads a rung, so seed-check stands down, said,
        # and the train's own compiler emits the seed (`make seed`) for the landing to commit as the next train
        if [ "$k" = seed-check ]; then
            rungs_read
            if [ -n "$rungs" ]; then
                echo "fact keeper seed-check SKIPPED: this train carries $(echo $rungs | wc -w) rung(s) ($rungs) — no seed reads a rung; its seed is emitted beside the verdict (seed.ll.gz), and the next train commits it" >>"$out/rows"
                # the cli's whole IR is the largest thing a compiler is asked for (about 8 GB at its peak),
                # past the shim's default cap: the emit is let take the runner, less a margin, as the Mac's seed is
                row keeper-seed-emitted env AVRA_CAP_MB="$(awk '/^MemTotal:/ { print int($2 / 1024) - 1200 }' /proc/meminfo)" make -s -o avra seed &&
                    cp bootstrap/seed.ll.gz bootstrap/seed.sources "$out/" &&
                    git checkout -q -- bootstrap/seed.ll.gz bootstrap/seed.sources
                continue
            fi
        fi
        # SEED-CHECK READS THE SEED AND THE COMPILER SOURCE ALONE, and both lie under the compiler's paths:
        # where this tree holds program's head's, the landing already compiled HEAD with that seed, so its
        # verdict stands and the third compiler build is not made again, said
        if [ "$k" = seed-check ] && git -C "$root" fetch -q --depth=1 origin program 2>/dev/null &&
            git -C "$root" diff --quiet FETCH_HEAD HEAD -- $(sh "$root/tools/compiler_paths.sh" "$root") ':(exclude,glob)**/tests/**'; then
            rows=$((rows + 1))
            echo "row keeper-seed-check pass 0s (seed-check: key unmoved since $(git -C "$root" rev-parse --short=8 FETCH_HEAD))" >>"$out/rows"
            continue
        fi
        owed=$(awk -v k="$k" '$1 == k { print $2; exit }' "$root/tools/gate/keepers.owed")
        if [ -z "$owed" ]; then
            row "keeper-$k" env AVRA_NO_SUPERVISOR_TESTS=1 UI_BROWSER_ENGINES="firefox webkit webkit-iphone" $(keeper_env "$k") ${keeper_make:-} ${keeper_via:-} ./wisp keepers "$k"
            continue
        fi
        # OWED: run as any keeper, its words kept; red is the owner's debt, green means strike the line
        rows=$((rows + 1))
        t0=$(date +%s)
        if sh tools/bounded.sh "$ROW_SECS" env AVRA_NO_SUPERVISOR_TESTS=1 UI_BROWSER_ENGINES="firefox webkit webkit-iphone" $(keeper_env "$k") ${keeper_via:-} ./wisp keepers "$k" >"$out/keeper-$k.log" 2>&1; then
            # a share of an owed keeper that passes owes nothing here: its line is struck when every share passes
            if [ -n "${keeper_share:-}" ]; then
                echo "row keeper-$k OWED $(( $(date +%s) - t0 ))s (share $keeper_share passes; $owed owes the others)" >>"$out/rows"
                continue
            fi
            failed=$((failed + 1))
            failures="$failures keeper-$k"
            echo "row keeper-$k FAIL $(( $(date +%s) - t0 ))s (passes, and tools/gate/keepers.owed still owes it — strike its line)" >>"$out/rows"
        else
            line=$(awk -v k="$k" '$1 == k { $1 = ""; $2 = ""; sub(/^  /, ""); print; exit }' "$root/tools/gate/keepers.owed")
            defect=$(owed_defect "$out/keeper-$k.log" "$line")
            if [ -n "$defect" ]; then
                failed=$((failed + 1))
                failures="$failures keeper-$k"
                echo "row keeper-$k FAIL $(( $(date +%s) - t0 ))s ($defect)" >>"$out/rows"
            else
                echo "row keeper-$k OWED $(( $(date +%s) - t0 ))s ($owed: $line)" >>"$out/rows"
            fi
        fi
    done
}
# a keeper list that names nothing fails: a renamed set keeps nothing silently
keepers_list() {
    judged keepers-owed-lines "$(awk '!/^#/ && NF > 0 && NF < 3' "$root/tools/gate/keepers.owed" | wc -l | tr -d ' ')"
    # AN OWED LINE NAMES A KEEPER, or it owes nothing and never runs: one the registry's sets do not name fails, by name
    unnamed=$(awk '!/^#/ && NF > 0 { print $1 }' "$root/tools/gate/keepers.owed" |
        grep -vxF "$(./wisp keepers --sets | awk '$2 == "=" { for (i = 3; i <= NF; i++) print $i }')" || :)
    for k in $unnamed; do echo "fact tools/gate/keepers.owed: \`$k\` names no keeper the sets hold — fix the line or strike it" >>"$out/rows"; done
    judged keepers-owed-named "$(printf '%s\n' $unnamed | grep -c . || :)"
    names=$(keepers_of "$1")
    [ -n "$names" ] || { judged "keepers-$1-named" 1; return; }
    keepers_run $names
}

# A KEEPER SLICE ENDS ON A PLANTED FAULT its keeper must refuse, naming it (tools/keeper_planted.sh):
# a slice whose keepers examined nothing is no slice that passes. `$1` is the plant; a part that
# names no keeper with a plant fails rather than passing unproved.
# THE KEEPERS ON STDIN, those with a plant first: dealt in turn, the first n go one to each of n parts, so
# every part holds a plant whatever keeper the set gains
planted_first() {
    all=$(cat)
    plants=$(sh tools/keeper_planted.sh --list)
    printf '%s\n' $all | grep -xF "$(printf '%s\n' $plants)" || :
    printf '%s\n' $all | grep -vxF "$(printf '%s\n' $plants)" || :
}

# whether the set `$1`, dealt into `$2` parts, holds a planted keeper for each: a set with fewer plants
# than parts fails by that name, never a part's planted row
planted_enough() {
    held=$(keepers_of "$1" | grep -vx tool-witnesses | planted_first | head -n "$2" | grep -cxF "$(sh tools/keeper_planted.sh --list)" || :)
    [ "$held" -ge "$2" ] && return 0
    echo "fact keepers-planted: $1 holds $held planted keeper(s) for its $2 parts — give the set another plant (tools/keeper_planted.sh)" >>"$out/rows"
    judged "keepers-planted-enough" 1
    return 1
}

planted_row() {
    [ -n "$1" ] || { judged "$slice-planted" 1; return; }
    row "planted-$1" sh tools/keeper_planted.sh "$1"
}

# the part `$2` of `$3` of the split family `$1`; a family `splits` doesn't name, or a part past its
# count, fails rather than passing on no rows
part_of() {
    case $2 in '' | *[!0-9]*) judged "part-$slice" 1; return ;; esac
    [ -n "$3" ] && [ "$2" -ge 1 ] && [ "$2" -le "$3" ] || { judged "part-$slice" 1; return; }
    case $1 in
        idioms) idioms_part "$2" "$3" ;;
        avrac) avrac $(avrac_units | dealt_by_costs "$(($2 - 1))" "$3") ;;
        avrac-heavy) avrac $(heavy_programs | dealt "$(($2 - 1))" "$3") ;;
        pkgs) pkgs_part "$2" "$3" "${4:-}" ;;
        cli) slice_cli $(find packages/cli/src/tests packages/cli/src/commands/tests -mindepth 1 -maxdepth 1 ! -name '.*' | sort | dealt_by_seconds "$(($2 - 1))" "$3") ;;
        pkgs-dev) slice_dev "${4:-}" $(find $(find packages/dev/src -type d -name tests) -mindepth 1 -maxdepth 1 ! -name '.*' | sort | dealt_by_seconds "$(($2 - 1))" "$3") ;;
        program)
            cold std-program std-relation
            rows_dealt program_rows "$2" "$3"
            ;;
        refusal) row refusal-witness sh tools/witness_program_refusal.sh build/avra $(sh tools/witness_program_refusal.sh --cases | dealt "$(($2 - 1))" "$3") ;;
        needs) row needs-witness sh tools/witness_program_needs.sh build/avra $(sh tools/witness_program_needs.sh --cases | dealt "$(($2 - 1))" "$3") ;;
        witness-b) rows_dealt witness_b_rows "$2" "$3" ;;
        cost-warm-edits) slice_cost warm-edits "$2/$3" ;;
        cost-matrix-build-bare | cost-matrix-build-laid | cost-matrix-check-laid) slice_uncounted "${1#cost-}" "$2/$3" ;;
        keepers-warm-cold) keeper_make="PART=$2/$3" keepers_run warm-cold ;;
        keepers-b)
            planted_enough KEEPERS_B "$3" || return
            # A PART HOLDS ONE PLANTED KEEPER FIRST, pinned (the first `$3` of planted_first), and the rest are dealt by
            # their measured seconds (tools/gate/keeper.seconds), never in turn: two heavy keepers dealt into one part
            # made it the gate's longest slice
            names=$(keepers_of KEEPERS_B | grep -vx tool-witnesses | planted_first | awk -v n="$3" 'NR <= n { print $0, NR - 1; next } { print }' |
                dealt_by_seconds "$(($2 - 1))" "$3" "$root/tools/gate/keeper.seconds")
            [ -n "$names" ] || { judged "keepers-b-named" 1; return; }
            keepers_run $names
            planted_row "$(sh tools/keeper_planted.sh --pick $names)"
            ;;
        keepers-tw)
            # the witnesses this gate runs by rows of its own (the edit witness: edit)
            elsewhere="witness_compiler_key.sh witness_program_doors.sh witness_program_fixes.sh witness_program_ledger.sh witness_program_needs.sh witness_program_refusal.sh witness_program_runs.sh witness_program_suites.sh witness_program_waits.sh witness_program_warnings.sh witness_program_edit.sh witness_place_kill.sh witness_machine_store.sh"
            # THE WITNESSES ARE DEALT BY THEIR MEASURED SECONDS (tools/gate/path.seconds), never every n-th: two
            # heavy ones dealt into one share made it the gate's longest slice. This part runs its own; every
            # other part's are named elsewhere, so the keeper runs each witness in exactly one part
            witnesses=$(sh tools/tool_witnesses.sh list | awk -v e=" $elsewhere " '$3 == "here" && index(e, " " $1 " ") == 0 { print "tools/" $1 }')
            mine=$(printf '%s\n' "$witnesses" | dealt_by_seconds "$(($2 - 1))" "$3")
            others=$(printf '%s\n' "$witnesses" | awk -v m=" $(echo $mine) " 'NF && index(m, " " $1 " ") == 0 { sub(/^tools\//, ""); print }')
            export TOOL_WITNESS_SHARD=0/1
            export TOOL_WITNESS_ELSEWHERE="$elsewhere $(echo $others)"
            keeper_share="$(($2 - 1))/$3" keepers_run tool-witnesses
            # the plant proves the keeper, one program in every part: the first part plants it
            [ "$2" != 1 ] || planted_row tool-witnesses
            ;;
        keepers-alone)
            names=$(keepers_of KEEPERS_ALONE)
            [ -n "$names" ] || { judged "keepers-alone-named" 1; return; }
            # THE MUTATIONS RUN WHERE WHAT THEY READ MOVED, as the one table of what a check reads says
            # (`wisp ci_path_gate`): a diff from the program landed last (`$4`) that touches none of
            # it would kill the same breaks again; said every gate
            if [ -n "${4:-}" ] && [ "$(git diff --name-only "$4" HEAD | ./wisp ci_path_gate runtime-mutations --event pull_request)" = 0 ]; then
                names=$(printf '%s\n' $names | grep -vx runtime-mutations || :)
                echo "fact keeper runtime-mutations not run: nothing it reads moved since $(git rev-parse --short=8 "$4")" >>"$out/rows"
            fi
            [ -n "$names" ] || return 0
            export MUTATION_SHARD="$(($2 - 1))/$3"
            keeper_share=$MUTATION_SHARD keeper_via="sh tools/memcap.sh 6000" keepers_run $names
            # the plant proves the keeper, one program in every part: the first part plants it
            [ "$2" != 1 ] || planted_row runtime-mutations
            ;;
        keepers-determinism) keeper_make="PART=$2/$3" keepers_run determinism ;;
        store-fuzz)
            per=$(( (8 + $3 - 1) / $3 )) lo=$(( ($2 - 1) * per + 1 )) hi=$(( $2 * per ))
            [ "$hi" -le 8 ] || hi=8
            [ "$2" != 1 ] || row store-fuzz-model build/avra test packages/wisp/src/store_fuzz/tests/model_test.av
            [ "$lo" -gt "$hi" ] || row store-fuzz ./wisp store_fuzz --compiler build/avra --seeds "$lo-$hi" --steps 12
            [ "$2" != 1 ] || row store-fuzz-laid sh tools/store_fuzz_regressions.sh --laid
            ;;
        doors-b)
            set -- "$1" "$2" "$3" $DOORS_B
            door=$(eval echo "\${$(( $2 + 3 ))}")
            doors "$door"
            [ "$door" != std-ui ] || { row ui-host-test make -s -o avra ui-host-test; row ui-host make -s -o avra ui-host; }
            ;;
        keepers-a2)
            names=$(keepers_of KEEPERS_A2 | dealt "$(($2 - 1))" "$3")
            [ -z "$names" ] || keepers_run $names
            [ "$2" != 1 ] || planted_row traps
            ;;
        # a family `splits` names with no arm here would run nothing and pass
        *) judged "part-$slice" 1 ;;
    esac
}

# the warnings witness's part `$1`
warnings_part() { row warnings-witness env WITNESS_ONLY="$1" sh tools/witness_program_warnings.sh build/avra; }

# the edit witness's edits `$1`
# THE WALK IS CHECKED WHERE IT IS WRITTEN: every warm build an edit witness makes checks a frontier
# write's walk from where reads were cut against the whole walk from the roots, and says a mismatch in
# the row's trips file — a save that traps after its process answered fails no build, so the trips
# are judged apart: none holds.
edit_part() {
    trips="$out/walk-check.trips"
    : >"$trips"
    row edit-witness env WITNESS_ONLY="$1" AVRA_FRONTIER_WALK_CHECK="$trips" sh tools/witness_program_edit.sh build/avra
    judged edit-walk-check "$([ -s "$trips" ] && echo 1 || echo 0)"
}

# where two binaries differ: `<bytes differing> first=<offset> in <section>`, the sections by readelf
differs_at() {
    n=$(cmp -l "$1" "$2" 2>/dev/null | wc -l | tr -d ' ')
    first=$(cmp "$1" "$2" 2>/dev/null | awk '{ sub(/,$/, "", $5); print $5 - 1 }')
    sect=$(readelf -S -W "$2" 2>/dev/null | awk -v at="${first:-0}" '
        function hex(s,   i, n) { n = 0; for (i = 1; i <= length(s); i++) n = n * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; return n }
        # a section row: `[ n] name type address offset size …`, the bracket stripped first
        sub(/^[ \t]*\[[ \t]*[0-9]+\][ \t]+/, "") && NF >= 5 { lo = hex($4); if (lo <= at && at < lo + hex($5)) { print $1; exit } }')
    echo "$n first=${first:-?} in ${sect:-?}"
}

# WHAT THIS MACHINE IS, the first line of the slice's rows: its cores as a process may use them and as
# the machine has them, its cgroup's cpu and memory bounds, its load, the memory pool's slot files,
# and what one process costs to start — a plain one, and the compiler asked its version, a program
# of this runtime. A slice slower than its rows' own work says why here first.
facts() {
    t0=$(date +%s%N)
    for _ in 1 2 3 4 5 6 7 8 9 10; do /bin/true; done
    t1=$(date +%s%N)
    for _ in 1 2 3 4 5 6 7 8 9 10; do build/avra --version >/dev/null 2>&1; done
    t2=$(date +%s%N)
    echo "facts cpu=$(awk -F': ' '/^model name/ { gsub(/ +/, "_", $2); print $2; exit }' /proc/cpuinfo 2>/dev/null) cores=$(nproc) of $(nproc --all) cpu.max=$(cat /sys/fs/cgroup/cpu.max 2>/dev/null || echo -)" \
        "memory.max=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo -) load=$(cut -d' ' -f1-3 /proc/loadavg)" \
        "pool-slots=$(find "/tmp/avra-$(id -u)/avra-pool" -name 'slot-*' 2>/dev/null | wc -l)" \
        "start=$(( (t1 - t0) / 10000000 ))ms avra-version=$(( (t2 - t1) / 10000000 ))ms" >>"$out/rows"
}
[ ! -x build/avra ] || facts

if compiler; then
    case $slice in
        pack)
            # THE SEED ENDS AT GENERATION 1, AND EVERY SLICE RUNS IT: its stamp is held to generation 2 —
            # the `gen2` slice builds that generation beside the slices and passes only where its bytes are
            # generation 1's, so a verdict that stands judged the very binary the fixed point is. The census
            # compiler and the suites are their own jobs, beside the slices, never before them
            read -r s_hash s_at seed_gen _ < build/.avra-built-from 2> /dev/null || seed_gen=1
            [ "${seed_gen:-1}" -ge 2 ] || echo "$s_hash $s_at 2 held" > build/.avra-built-from
            # the package libraries as this tree's sources make them: nothing rebuilt where none moved
            row compiler-libs env AVRA_PROGRAM_NET=0 make -o avra libs
            row wisp ./wisp --path
            tarball="build/gate/compiler-$sha8.tar.gz"
            packed >"$out/files"
            row pack tar -czf "$tarball" -T "$out/files" && echo "pack: $tarball, $(wc -l <"$out/files" | tr -d ' ') files, $(du -k "$tarball" | cut -f1) KB" >>"$out/rows"
            ;;
        suites) slice_suites "$@" ;;
        std-answers-*of*) answers_part "${slice#std-answers-}" ;;
        make-suites-*) slice_suites "${slice#make-suites-}" ;;
        gen2)
            # GENERATION 2 IS GENERATION 1'S BYTES, or no verdict of this gate stands: the slices ran the
            # seed's generation 1 under a stamp held to generation 2, and this row is what holds it
            read -r _h _a _g held < build/.avra-built-from 2> /dev/null || held=
            if [ "$held" != held ]; then
                echo "fact gen2-is-gen1 - (the seed stood at generation 2)" >>"$out/rows"
            else
                cp build/avra "$out/avra-gen1"
                cp build/avra build/avra-census-builder
                cp build/.avra-built-from build/.avra-census-builder-built-from
                row compiler-gen2 env AVRA_PROGRAM_NET=0 AVRA_STD_ANSWERS=0 make avra
                # THE STORES THAT BUILD FILLED, the cli's and the machine's, for the next builder to lay
                builder_stores
                if cmp -s build/avra "$out/avra-gen1"; then same=yes; else same=no; fi
                echo "fact gen2-is-gen1 $same $(wc -c < "$out/avra-gen1" | tr -d ' ') $(wc -c < build/avra | tr -d ' ')" >>"$out/rows"
                # WHERE THEY DIFFER: how many bytes, the first, and the ELF section it falls in — a stamp or one
                # constant reads otherwise than a lowering that moved
                [ "$same" = yes ] || echo "fact gen2-differs $(differs_at "$out/avra-gen1" build/avra)" >>"$out/rows"
                # WHERE THE CODEGEN MOVED, generation 1 is still this tree's source, so every program the slices
                # compiled went through the new codegen; what generation 2 adds is the compiler's own code
                # compiled by it. Two rows hold that: generation 3 is generation 2's bytes (the fixed point), and
                # generation 2 emits the cli exactly as generation 1 does. Generation 2's pack is then the one
                # the landing ships (compiler-gen2-<sha8>.tar.gz)
                [ "$same" = yes ] || gen2_held
                # generation 1 stays beside build/avra for the census twin (`census-twin`), which the gen2 job runs
                # once this row's verdict is said
                find "$out/avra-gen1" -delete
            fi
            ;;
        census-twin)
            # THE CENSUS IS GENERATION 1'S SECOND CODEGEN of the lowering the gen2 row made: the same compiler
            # over the same machine store, so only its census objects are emitted and linked (a compiler
            # resolves @std from its own directory, so its copy stands beside build/avra)
            [ -x build/avra-census-builder ] || { echo "GATE $slice $sha8 FAIL rows=0 failed=1 0s (the gen2 row kept no generation 1)"; exit 1; }
            AVRA_CACHE_DIR="$root/build/gate/gen2/machine"
            row census-compiler env CENSUS_BUILDER=build/avra-census-builder sh tools/census_compiler.sh build/avra.census &&
                row census-pack tar -czf "build/gate/census-$sha8.tar.gz" build/avra.census build/.avra.census-built-from
            find build/avra-census-builder build/.avra-census-builder-built-from -delete
            ;;
        census)
            # THE CENSUS COMPILER IS ONE BUILD A GATE: every cost slice counts with the same binary, so
            # it is made here once and each cost slice unpacks it, held by census_stands as a built one is
            census_made || { echo "GATE $slice $sha8 FAIL rows=$rows failed=$failed $(( $(date +%s) - began ))s"; exit 1; }
            row census-pack tar -czf "build/gate/census-$sha8.tar.gz" build/avra.census build/.avra.census-built-from
            ;;
        dev | make-dev)
            # THE DEV SERVER IS ONE BUILD A GATE: every slice that serves a page lays the one this job made
            row dev-build make -s -o avra dev || { echo "GATE $slice $sha8 FAIL rows=$rows failed=$failed $(( $(date +%s) - began ))s"; exit 1; }
            # with the print it was built from, which a share's hand-off holds it to, and the server's package
            # store, so a share whose print moved builds it from answers kept
            row dev-pack tar -czf "build/gate/dev-$sha8.tar.gz" build/avra-dev $(find build -maxdepth 1 -name avra-dev.source) $(find packages/dev -maxdepth 1 -name .avra-cache)
            ;;
        build) slice_build ;;
        build-[0-9]*of[0-9]*) n=${slice#build-}; built_part "${n%of*}" ;;
        build-cli) cli_built ;;
        idioms-avrac) idioms_on std-avrac ;;
        idioms-cli) idioms_on cli ;;
        fmt) fmt_on "${1:-}" ;;
        sound) slice_sound ;;
        doors-a) slice_doors_a ;;
        ui-board) slice_ui_board ;;
        ui-browser) slice_ui_pages ;;
        storyboard) slice_storyboard ;;
        findings-a) slice_findings_a ;;
        findings-b) findings_third 0 ;;
        findings-c) findings_third 1 ;;
        findings-d) findings_third 2 ;;
        warnings-a) warnings_part cold ;;
        warnings-b) warnings_part cases ;;
        warnings-c) warnings_part edit ;;
        edit) edit_part "" ;;
        keepers-a1) keepers_list KEEPERS_A1; planted_row fmt-lossless ;;
        keepers-wasm) keepers_list KEEPERS_WASM; planted_row wasm-refuses ;;
        keepers-heavy-1) [ -x build/avra-try ] || cp build/avra build/avra-try; row witness-place-kill env AVRA_NO_SUPERVISOR_TESTS=1 sh tools/witness_place_kill.sh; planted_row witness-place-kill ;;
        keepers-heavy-2) [ -x build/avra-try ] || cp build/avra build/avra-try; row witness-machine-store env AVRA_NO_SUPERVISOR_TESTS=1 sh tools/witness_machine_store.sh; planted_row witness-machine-store ;;
        keepers-seat-mutants) keepers_run seat-mutants ;;
        keepers-work-moved) keepers_run work-moved ;;
        keepers-clock)
            keepers_run clock-holds
            planted_row clock-holds
            # SPEED-RATCHET GATES NOTHING YET: the ledger holds no `speed:ci-warm:` row for the phases it
            # measures, so it would spend ~800 s measuring and compare none; said every gate until it has rows
            echo "fact keeper speed-ratchet not run: the record under cost/ holds no speed:ci-warm row for its phases" >>"$out/rows"
            ;;
        cost-cold-a) slice_cost cold-a ;;
        cost-warm) slice_cost warm ;;
        cost-store)
            # THE WARM STORE IS ONE RUN A GATE: the cli's cold check and its settle, made by the census
            # compiler with the census quiet, packed for every warm-edits part to lay
            census_stands || census_made || { echo "GATE $slice $sha8 FAIL rows=$rows failed=$failed $(( $(date +%s) - began ))s"; exit 1; }
            row warm-store env COST_PART=warm-store COST_COMPILER=build/avra.census sh tools/cost.sh
            ;;
        cost-proofs) slice_cost proofs ;;
        cost-cold-b) slice_cost cold-b ;;
        cost-answers)
            gen2_made
            row cost-answers env COST_PART=answers sh tools/cost.sh --uncounted
            grep -E '^cost: the snapshot.s std answers [0-9]+ s$' "$out/cost-answers.log" | sed 's/^cost: /fact cost /' >>"$out/rows"
            ;;
        cost-rows-agree)
            # both compilers check the cli over one setup: the ledger's and the matrix's cold checks lay
            # different inputs, so their tapes never agree
            gen2_made
            if census_stands || census_made; then
                row cost-rows-agree env COST_PART=agree COST_COMPILER=build/avra.census sh tools/cost.sh
            else
                judged census 1
            fi
            ;;
        cost-laid) slice_cost laid ;;
        cost-matrix-check-bare) slice_uncounted "${slice#cost-}" ;;
        *) part_of "${slice%-*}" "${slice##*-}" "$(splits | awk -F'|' -v f="${slice%-*}" '$1 == f { print $2 }')" "${1:-}" ;;
    esac
fi

find "$AVRA_CACHE_DIR" "$TMPDIR" -delete
verdict=PASS
[ "$failed" = 0 ] || verdict=FAIL
[ -z "$failures" ] || echo "gate: failed:$failures — their words under build/gate/$slice/"
# every row and its seconds, in the job's own log: what a split is planned by
sed 's/^/gate: /' "$out/rows"
measured "$slice" "$began" "$cpu_began"
echo "GATE $slice $sha8 $verdict rows=$rows failed=$failed $(( $(date +%s) - began ))s"
[ "$verdict" = PASS ]
