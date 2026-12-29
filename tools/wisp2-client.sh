#!/bin/sh
# A MAC'S PROGRAMS, WHICH IT BUILDS NONE OF: wisp2's client, and the compiler of a landing. A runner compiles one, the Mac compiles the C it
# calls and links the two. That writes 4 to 27 MB where a build leaves a gigabyte of answers in the store.
#
#   sh tools/wisp2-client.sh laid <store> <folder> <path ...>  # on the Mac, from a tree's root: the client of the sources at the
#                                                              # paths, asked of a runner by the client used last, into the folder
#   sh tools/wisp2-client.sh compiler <store> <folder> <commit> <path ...>  # the same for the compiler of the landed commit, as avra3
#   sh tools/wisp2-client.sh parts <arch> [<commit> ...]       # on the runner: its objects and how they are linked; with a commit,
#                                                              # those of the compiler, made by itself where its proof held, as it was
#                                                              # left here for that commit or for one after it of the same sources
#
# IT ASKS UNDER A NAME OF ITS OWN: from one folder of the store that holds those sources and reads the tree's own commits, so the
# asking waits for no run of the lane's, only for another of its kind on its way: a client never waits for a compiler. Who asked first is served
# first, a landing or a row (WISP2_ASKS_FOR=landing) before anyone else.
PARTS=client-parts.tar.gz TASK=avra-35ol.343.3
# How many seconds the runners have to answer at all, and one of them to take the asking up, which may await the trunk's compiler. An asking
# before this one has as long, and what it is made in.
ANSWERS_S=${WISP2_ANSWERS_S:-12} TAKEN_UP_S=${WISP2_TAKEN_UP_S:-150}
TURN_S=$((TAKEN_UP_S + 750))
# It ends by 75 where none was made, and by UNTAKEN where that is for want of a runner alone, so asking again later is worth it.
UNTAKEN=69 ends=75
# Where a runner keeps the compiler each landing left, by its commit, and how many seconds one may still be on its way there.
trunks=/w/trunk LEFT_S=60

refused() {
    if [ -n "$commit" ]; then printf 'no compiler was made for this Mac: %s\n' "$1" >&2; exit "$ends"; fi
    printf 'wisp2: no client stands for these sources, and a Mac builds none: %s. Ask again, or build it here by WISP2_BUILD_HERE=1, which takes about 1 GB.\n' "$1" >&2
    exit "$ends"
}

# What the file $1 says last.
last_of() { grep -v '^ *$' "$1" 2>/dev/null | tail -n 1 | cut -c1-300; }

# Why the runner's part of it failed: its own last word, or what the asking said where no run began.
why_not() {
    own_word=$(for f in "$maker"/build/remote/runs/*/err; do last_of "$f"; done)
    [ -n "$own_word" ] && printf '%s\n' "$own_word" || last_of "$own/said"
}

# The client used last of those kept in the store $1 that starts.
asker() {
    ls -t "$1"/wisp2-build/*/used 2>/dev/null | head -n 5 | while IFS= read -r used; do
        client=${used%/used}/wisp2
        if [ -x "$client" ] && "$client" help >/dev/null 2>&1 </dev/null; then printf '%s\n' "$client"; break; fi
    done
}

laid() { # <store> <folder> <path ...>
    commit= named=wisp2 what='its client is' from=wisp2-maker
    asked "$@"
    printf 'used\n' >"$2/used"
}

compiler() { # <store> <folder> <commit> <path ...>
    store=$1 out=$2 commit=$3 named=avra3 what="the Mac's compiler is" from=avra3-maker
    shift 3
    asked "$store" "$out" "$@"
}

# The program made, linked into the folder.
asked() { # <store> <folder> <path ...>
    store=$1 out=$2 maker=$1/$from
    shift 2
    ask=$(asker "$store")
    [ -n "$ask" ] || refused "none is kept here to ask a runner by"
    . tools/lib/turn.sh
    [ "${WISP2_ASKS_FOR:-}" = landing ] && rank=0 || rank=1
    turn_in_order "$maker.lock" "$TURN_S" "$rank" || refused "another has been on its way for $((TURN_S / 60)) minutes"
    asking=
    trap 'let_go; cleared; turn_over "$maker.lock"' EXIT
    trap 'exit 130' INT TERM
    printf 'wisp2: %s asked of a runner, about a minute\n' "$what" >&2
    sent "$@" || refused "its sources could not be laid in $maker"
    own=$maker/.git
    said_by "$ANSWERS_S" '' remote list >"$own/said" 2>&1
    grep -q 'GB memory' "$own/said" || { ends=$UNTAKEN; refused "no runner answers"; }
    said_by "$TAKEN_UP_S" "$maker/build/remote/runs" remote run "$TASK" "sh tools/wisp2-client.sh parts $(uname -m)${commit:+ $commit ${WISP2_SAME_AS:-}}" >"$own/said" 2>&1 && [ -f "$maker/$PARTS" ] || { [ "$ended" != "$UNTAKEN" ] || ends=$UNTAKEN; refused "no runner made it ($(why_not))"; }
    mkdir "$own/parts" && tar xzf "$maker/$PARTS" -C "$own/parts" || refused "what the runner made could not be read"
    sh "$own/parts/link.sh" "$maker" "$own/parts" "$out/$named" >"$own/said" 2>&1 || refused "it did not link ($(last_of "$own/said"))"
    "$out/$named" help >/dev/null 2>&1 </dev/null || refused "the one made does not start"
    cp "$own/parts/made-by" "$out/"
}

# The command after it in a group of its own, that whole group told to end once the process that began this is gone: a killed one tells
# its children nothing.
BESIDE='
    use POSIX ":sys_wait_h";
    setpgrp;
    my $by = getppid;
    my $child = fork;
    if (!$child) { exec @ARGV; exit 127 }
    $SIG{TERM} = "IGNORE";
    my $told = 0;
    until (waitpid $child, WNOHANG) {
        $told ||= kill TERM => -$$ if getppid != $by;
        select undef, undef, undef, 0.2;
    }
    exit($? & 127 ? 128 + ($? & 127) : $? >> 8);
'

# A command of the client that asks, from the folder that asks and beside this one: let go of where it neither ended in time nor made
# the folder named, which a run does once a runner took it up.
said_by() { # <seconds> <folder, or none> <word ...>
    left=$1 made=$2
    shift 2
    (cd "$maker" && exec perl -e "$BESIDE" env -u CLAUDE_SOCK_NAME "$ask" "$@") </dev/null &
    asking=$!
    while ! { [ -n "$made" ] && [ -d "$made" ]; } && kill -0 "$asking" 2>/dev/null; do
        [ "$left" -gt 0 ] || { let_go; ends=$UNTAKEN; echo "none took it up in time"; return 1; }
        left=$((left - 1))
        sleep 1
    done
    wait "$asking"
    ended=$? asking=
    return $ended
}

let_go() { [ -z "$asking" ] || { kill -- "-$asking"; wait "$asking"; asking=; } 2>/dev/null; }

# The folder that asks holds nothing between two askings.
cleared() { rm -rf "${maker:?}"; }

# The sources at the paths laid in the folder that asks, as a tree of this one's commit.
sent() { # <path ...>
    common=$(git rev-parse --path-format=absolute --git-common-dir) && head=$(git rev-parse HEAD) || return 1
    cleared
    mkdir -p "$maker/.git/refs" && printf '%s\n' "$head" >"$maker/.git/HEAD" && printf '%s\n' "$common" >"$maker/.git/commondir" || return 1
    stand=$(for p in .gitignore tools/wisp2-client.sh "$@"; do [ ! -e "$p" ] || printf '%s\n' "$p"; done)
    sh tools/compiler-sources.sh files $stand | tar cf - -T - | tar xf - -C "$maker" && git -C "$maker" read-tree HEAD
}

parts() { # <arch> [<commit> ...]
    arch=$1
    shift
    made=packages/wisp2
    by=$(command -v avra3) && by=$(realpath "$by") && to=$(mktemp -d) && mkdir "$to/text" "$to/parts" "$to/parts/objects" || exit 1
    export AVRA_STD="$PWD/packages"
    trunk=$(readlink -f /w/trunk/current)
    if [ $# -gt 0 ]; then
        trunk=$(left_for "$@") || { echo "this runner has not the compiler of $1 yet" >&2; exit "$UNTAKEN"; }
        made=packages/avra3 by=$trunk/avra3
        itself "$1" || exit 1
    fi
    "$by" emit $made "$to/text" >"$to/said" 2>&1 || { cat "$to/said" >&2; exit 1; }
    clang=$(command -v clang || ls /usr/lib/llvm-*/bin/clang | tail -n 1)
    ls "$to/text"/*.ll | xargs -P "$(nproc)" -I{} sh -c '"$1" -w -O2 -fPIC --target="$2-apple-macosx14.0" -x ir -c "$3" -o "$4/$(basename "$3" .ll).o"' _ "$clang" "$arch" {} "$to/parts/objects" || exit 1
    "$by" c --json $made >"$to/c.json" && linking <"$to/c.json" >"$to/parts/link.sh" || exit 1
    cmp -s "$by" "$trunk/avra3" && trunk="the trunk's of ${trunk##*/}" || trunk="another than the trunk's"
    printf 'made by the avra3 %s, %s\n' "$(sha256sum <"$by" | cut -c1-64)" "$trunk" >"$to/parts/made-by"
    tar czf "$PARTS" -C "$to/parts" . && cat "$to/parts/made-by"
}

# The folder of the compiler left here for the first of the commits that has one, waited for that long.
left_for() { # <commit ...>
    waited=0
    while :; do
        for c in "$@"; do
            if [ -x "$trunks/$c/avra3" ]; then printf '%s\n' "$trunks/$c"; return; fi
        done
        [ "$waited" -lt "$LEFT_S" ] || return 1
        waited=$((waited + 1))
        sleep 1
    done
}

# Whether the compiler a landing left makes itself again, octet for octet, of these sources, the commit's: so it is the one the commit's
# own proof came to, whichever landing left it here, and the text it writes of them is its own.
itself() { # <commit>
    "$by" $made link=whole >"$to/said" 2>&1 || { cat "$to/said" >&2; return 1; }
    cmp -s "$by" $made/build/avra3 || { echo "the compiler of ${trunk##*/} does not make itself again of what $1 holds" >&2; return 1; }
}

# The script that compiles the C told on stdin, four at a time, and links it with the objects beside it. What the C is told of the
# runner's LLVM is told of the Mac's, and what is written as bitcode comes before the C that holds it.
linking() {
    perl -MJSON::PP -e '
        my $root = $ENV{PWD}; my $n = 0;
        local $/; my @rows = @{decode_json(<STDIN>)}; my %is;
        for my $c (@rows) { for (@{$c->{words}}) { $is{$1} = $2 if /^-D(AVRA_LLVM_PREFIX|AVRA_HOT_LEAVES)="(.*)"$/ } }
        my @for = ([$root, "tree"], [$is{AVRA_HOT_LEAVES}, "leaves"], [$is{AVRA_LLVM_PREFIX}, "llvm"]);
        my $told = sub {
            my $w = shift; $w =~ s/\x27/\x27\\\x27\x27/g; $w = "\x27$w\x27";
            for my $f (@for) { my ($from, $to) = @$f; $w =~ s/\Q$from\E/\x27"\$$to"\x27/g if $from }
            $w
        };
        print "tree=\$1 parts=\$2 out=\$3 begun=0 leaves=\$2/leaves.bc llvm=\${LLVM_PREFIX:-/opt/homebrew/opt/llvm}\n";
        print "c() { at=\$1; shift; (cd \"\$at\" && clang -w -c \"\$@\") & begun=\$((begun + 1)); [ \$((begun % 4)) != 0 ] || wait; }\n";
        for my $c (grep { $_->{makes} eq "bitcode" } @rows) {
            print join(" ", "(cd", $told->($c->{at}), "&& \"\$llvm/bin/clang\" -w -c", (map { $told->($_) } @{$c->{words}}), "-o \"\$leaves\"", $told->($c->{file})), ") || exit 1\n";
        }
        for my $c (grep { $_->{makes} ne "bitcode" } @rows) {
            die "a $c->{makes} of $c->{file} is not known here\n" if $c->{makes} ne "object";
            print join(" ", "c", $told->($c->{at}), (map { $told->($_) } @{$c->{words}}), "-o", "\"\$parts/objects/c$n.o\"", $told->($c->{file})), "\n"; $n++;
        }
        print "wait\n[ \"\$(ls \"\$parts\"/objects/c*.o | wc -l)\" -eq $n ] || exit 1\n";
        my $libs = $is{AVRA_LLVM_PREFIX} ? "-L\"\$llvm/lib\" -Wl,-rpath,\"\$llvm/lib\" " : "";
        print "clang -rdynamic \"\$parts\"/objects/*.o $libs-lpthread -lm -o \"\$out\"\n";
    '
}

case ${1:-} in
    laid|compiler|parts) "$@" ;;
    *) sed -n '5,10s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
