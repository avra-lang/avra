[ ! -f /w/env ] || . /w/env; unset LC_ALL
    # the compilers the disk holds, behind the ones this tree built there
    export PATH="${AVRA_STD%/packages}/build:/w/avra/build:/w/avra/packages/avra3/build:$PATH"#!/bin/bash
# What `wisp2 remote` asks of a runner, a verb each. Nothing that touches /w is done before its disk is laid.
#   up                          0 unless this runner is ending, when the next command belongs to another
#   level <tree> <id>           `same` where the tree there is the one the client calls <id>, else what stands there, as
#                               lines `<hash> <path>`
#   take <tree> <id>            a tar on stdin, its first member `.warm-change`: lines `-<hash> <path>` and `+<hash> <path>`;
#                               the tree is then the one called <id>
#   run <run> <dir> <line>      the line, in base64, run there as the run <run>: its status
#   ended <run>                 `running`, the status it ended by, or nothing where it never began
#   stop                        the runner ends, once its save is made
#   save                        /w put by for later starts, what that takes said
W=$HOME/warm; export LC_ALL=C
laid() { while [ ! -f "$W/ready" ]; do sleep 0.02; done; }
# A take cut short leaves files that may be neither the old nor the new: they are struck from the list, so are sent again.
mended() {
  [ ! -f .warm-was ] || { { [ -f .warm-change ] && cut -c2- .warm-change | cut -d' ' -f2- || :; } | sort -u > .warm-paths
    awk 'FILENAME == ARGV[1] { d[$0]; next } { p = $0; sub(/^[^ ]* /, "", p) } !(p in d)' .warm-paths .warm-was > .warm-list && find . -maxdepth 1 -name .warm-was -delete; }
}
case $1 in
  up) [ ! -e "$W/ending" ] ;;
  level) [ ! -e "$W/ending" ] || exit 255; laid; d=$2
    # a tree new here starts as a copy of the one the saved disk holds
    [ -d "$d" ] || { mkdir -p "$d"; [ ! -f /w/avra/.warm-list ] || { (cd /w/avra && cut -d' ' -f2- .warm-list | tar cf - -T - 2>/dev/null) | tar xf - -C "$d"; cp /w/avra/.warm-list "$d/"; }; }
    cd "$d" && mended && touch .warm-list
    if [ "$(cat .warm-id 2>/dev/null)" = "$3" ]; then echo same; else cat .warm-list; fi ;;
  take) laid; cd "$2" && find . -maxdepth 1 \( -name .warm-id -o -name .warm-change \) -delete && mv .warm-list .warm-was && tar xf - || exit 1
    grep '^-' .warm-change | cut -c2- | sort > .warm-gone; grep '^+' .warm-change | cut -c2- | sort > .warm-new
    comm -23 <(cut -d' ' -f2- .warm-gone | sort) <(cut -d' ' -f2- .warm-new | sort) | tr '\n' '\0' | xargs -0 -r -I{} find ./{} -maxdepth 0 -delete
    { sort .warm-was | comm -23 - .warm-gone; cat .warm-new; } > .warm-next && mv .warm-next .warm-list && echo "$3" > .warm-id && find . -maxdepth 1 -name .warm-was -delete ;;
  run) [ ! -e "$W/ending" ] || exit 255
    mkdir -p "$W/live" "$W/ended"; l=$W/live/$2; : > "$l"; laid
    trap 'echo $? > "$W/ended/$(basename "$l")"; mv "$l" "$W/last"; touch "$W/used"' EXIT
    mkdir -p "$3" && cd "$3" || exit 2
    AVRA_STD=$(echo "$3" | cut -d/ -f1-3)/packages; export AVRA_STD; [ ! -f /w/env ] || . /w/env; unset LC_ALL
    echo "$4" | base64 -d > "$W/line.$$"; bash "$W/line.$$" ;;
  ended) if [ -f "$W/ended/$2" ]; then cat "$W/ended/$2"; elif [ -f "$W/live/$2" ]; then echo running; fi ;;
  stop) touch "$W/ending" "$W/down" ;;
  save) laid; touch "$W/asked"; sleep 0.01; touch "$W/save"; tail -n 0 -f "$W/boot.log" & while [ -f "$W/save" ]; do sleep 0.2; done; kill $!; [ "$W/saved" -nt "$W/asked" ] ;;
esac
