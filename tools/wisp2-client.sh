#!/bin/sh
# WISP2'S CLIENT FOR A MAC, WHICH BUILDS NONE: a runner compiles it, the Mac compiles the C it calls and links the two. That writes
# 4 MB where a build leaves a gigabyte of answers in the store.
#
#   sh tools/wisp2-client.sh laid <store> <folder> <path ...>  # on the Mac, from a tree's root: the client of the sources at the
#                                                              # paths, asked of a runner by the client used last, into the folder
#   sh tools/wisp2-client.sh parts <arch>                      # on the runner: its objects and how they are linked
#
# IT ASKS UNDER A NAME OF ITS OWN: from one folder of the store that holds those sources and reads the tree's own commits, so the
# asking waits for no run of the lane's, only for another client on its way.
PARTS=client-parts.tar.gz TASK=avra-35ol.343.3
# How many seconds the runners have to answer at all, and one of them to take the asking up, which may await the trunk's compiler.
ANSWERS_S=${WISP2_ANSWERS_S:-12} TAKEN_UP_S=${WISP2_TAKEN_UP_S:-150}

refused() {
    printf 'wisp2: no client stands for these sources, and a Mac builds none: %s. Ask again, or build it here by WISP2_BUILD_HERE=1, which takes about 1 GB.\n' "$1" >&2
    exit 75
}

# What the file $1 says last.
last_of() { grep -v '^ *$' "$1" 2>/dev/null | tail -n 1 | cut -c1-300; }

# The client used last of those kept in the store $1 that starts.
asker() {
    ls -t "$1"/wisp2-build/*/used 2>/dev/null | head -n 5 | while IFS= read -r used; do
        client=${used%/used}/wisp2
        if [ -x "$client" ] && "$client" help >/dev/null 2>&1 </dev/null; then printf '%s\n' "$client"; break; fi
    done
}

laid() { # <store> <folder> <path ...>
    store=$1 out=$2 maker=$1/wisp2-maker
    shift 2
    ask=$(asker "$store")
    [ -n "$ask" ] || refused "none is kept here to ask a runner by"
    . tools/lib/turn.sh
    turn_taken "$maker.lock" 900 || refused "another has been on its way for 15 minutes"
    asking=
    trap 'let_go; cleared; turn_over "$maker.lock"' EXIT
    trap 'exit 130' INT TERM
    printf 'wisp2: its client is asked of a runner, about a minute\n' >&2
    sent "$@" || refused "its sources could not be laid in $maker"
    own=$maker/.git
    said_by "$ANSWERS_S" '' remote list >"$own/said" 2>&1
    grep -q 'GB memory' "$own/said" || refused "no runner answers"
    said_by "$TAKEN_UP_S" "$maker/build/remote/runs" remote run "$TASK" "sh tools/wisp2-client.sh parts $(uname -m)" >"$own/said" 2>&1 && [ -f "$maker/$PARTS" ] || refused "no runner made it ($(last_of "$own/said"))"
    mkdir "$own/parts" && tar xzf "$maker/$PARTS" -C "$own/parts" || refused "what the runner made could not be read"
    sh "$own/parts/link.sh" "$maker" "$own/parts" "$out/wisp2" >"$own/said" 2>&1 || refused "it did not link ($(last_of "$own/said"))"
    "$out/wisp2" help >/dev/null 2>&1 </dev/null || refused "the one made does not start"
    cp "$own/parts/made-by" "$out/" && printf 'used\n' >"$out/used"
}

# A command of the client that asks, from the folder that asks and in a group of its own: let go of where it neither ended in time
# nor made the folder named, which a run does once a runner took it up.
said_by() { # <seconds> <folder, or none> <word ...>
    left=$1 made=$2
    shift 2
    (cd "$maker" && exec perl -e 'setpgrp; exec @ARGV' env -u CLAUDE_SOCK_NAME "$ask" "$@") </dev/null &
    asking=$!
    while ! { [ -n "$made" ] && [ -d "$made" ]; } && kill -0 "$asking" 2>/dev/null; do
        [ "$left" -gt 0 ] || { let_go; echo "none took it up in time"; return 1; }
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
    tar cf - --exclude tests --exclude kept --exclude build $stand | tar xf - -C "$maker" && git -C "$maker" read-tree HEAD
}

parts() { # <arch>
    by=$(command -v avra3) && by=$(realpath "$by") && to=$(mktemp -d) && mkdir "$to/text" "$to/parts" "$to/parts/objects" || exit 1
    export AVRA_STD="$PWD/packages"
    "$by" emit packages/wisp2 "$to/text" >"$to/said" 2>&1 || { cat "$to/said" >&2; exit 1; }
    clang=$(command -v clang || ls /usr/lib/llvm-*/bin/clang | tail -n 1)
    ls "$to/text"/*.ll | xargs -P "$(nproc)" -I{} sh -c '"$1" -w -O2 -fPIC --target="$2-apple-macosx14.0" -x ir -c "$3" -o "$4/$(basename "$3" .ll).o"' _ "$clang" "$1" {} "$to/parts/objects" || exit 1
    "$by" c --json packages/wisp2 >"$to/c.json" && linking <"$to/c.json" >"$to/parts/link.sh" || exit 1
    trunk=$(readlink -f /w/trunk/current)
    cmp -s "$by" "$trunk/avra3" && trunk="the trunk's of ${trunk##*/}" || trunk="another than the trunk's"
    printf 'made by the avra3 %s, %s\n' "$(sha256sum <"$by" | cut -c1-64)" "$trunk" >"$to/parts/made-by"
    tar czf "$PARTS" -C "$to/parts" . && cat "$to/parts/made-by"
}

# The script that compiles the C told on stdin, four at a time, and links it with the objects beside it.
linking() {
    perl -MJSON::PP -e '
        my $root = $ENV{PWD}; my $n = 0;
        my $told = sub { my $w = shift; $w =~ s/\x27/\x27\\\x27\x27/g; $w = "\x27$w\x27"; $w =~ s/\Q$root\E/\x27"\$tree"\x27/g; $w };
        print "tree=\$1 parts=\$2 out=\$3 begun=0\n";
        print "c() { at=\$1; shift; (cd \"\$at\" && clang -w -c \"\$@\") & begun=\$((begun + 1)); [ \$((begun % 4)) != 0 ] || wait; }\n";
        local $/; for my $c (@{decode_json(<STDIN>)}) {
            die "a $c->{makes} of $c->{file} is not known here\n" if $c->{makes} ne "object";
            print join(" ", "c", $told->($c->{at}), (map { $told->($_) } @{$c->{words}}), "-o", "\"\$parts/objects/c$n.o\"", $told->($c->{file})), "\n"; $n++;
        }
        print "wait\n[ \"\$(ls \"\$parts\"/objects/c*.o | wc -l)\" -eq $n ] || exit 1\n";
        print "clang -rdynamic \"\$parts\"/objects/*.o -lpthread -lm -o \"\$out\"\n";
    '
}

case ${1:-} in
    laid|parts) "$@" ;;
    *) sed -n '5,8s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
