# Frees disk until `want` MB stand free by evicting what was LEAST RECENTLY READ, never a
# store a build is reading: a warm build reads its working set, so what it needs is what
# eviction keeps. A unit is one content-addressed blob of a shared store; one store directory
# of a tree's or a package's .avra-cache (tapes, tapes-build, each generator tool); or a whole machine store of the new compilers (its segments and index go together
# or not at all). Units unread for 3 days go first, then 1 day, 6 h, 2 h, 30 min. Every build/ stays — it holds
# the lanes' builders — and so does the old compiler's tapes store. Prints what it freed; answers 0 once `want`
# is free, 1 otherwise.
want="${1:-${AVRA_DISK_FLOOR_MB:-2048}}"
here=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
free_mb() { df -Pm . | awk 'NR==2 {print $4}'; }
enough() { [ "$(free_mb)" -ge "$want" ]; }
trees=$(git -C "$here" worktree list --porcelain 2>/dev/null | awk '/^worktree / {print $2}')
units() {
    for t in ${trees:-$here}; do
        for c in "$t/.avra-cache" "$t/packages/.avra-cache" "$t"/packages/*/.avra-cache; do
            [ -d "$c" ] || continue
            for u in "$c"/*; do
                case "$u" in */tool) for v in "$u"/*; do [ -d "$v" ] && echo "$v"; done ;; *) [ -d "$u" ] && echo "$u" ;; esac
            done
        done
    done
    for s in engine3 engine; do [ -d "$HOME/.avra/cache/$s" ] && echo "$HOME/.avra/cache/$s"; done
}
unread() { [ -z "$(find "$1" -type f -amin -"$2" -print -quit 2>/dev/null)" ]; }

before=$(free_mb)
for age in 4320 1440 360 120 30; do
    enough && break
    for s in "$HOME/.avra/cache/cas" "$HOME/.cache/avra"; do
        [ -d "$s" ] && find "$s" -type f -amin +"$age" -delete 2>/dev/null
    done
    for u in $(units); do enough && break; unread "$u" "$age" && find "$u" -mindepth 1 -depth -delete 2>/dev/null; done
done
echo "free_disk: ${before} MB -> $(free_mb) MB free (wanted ${want})" >&2
enough
