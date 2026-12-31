#!/bin/sh
# prior.sh <word> [word…]: what was already done, drafted or refused about an idea, in three places:
# the prior-art tables (PRIOR_ART.md, prior/), every patch and message written and not yet landed (.lead/patches-*),
# and every commit subject on any branch. A line is shown when it holds all the words.
[ $# -gt 0 ] || { echo "say the words of the idea" >&2; exit 2; }
cd "$(dirname "$0")" || exit 1
all() { out=$1; shift; for w in "$@"; do out=$(printf '%s\n' "$out" | grep -i -- "$w"); done; printf '%s' "$out"; }
tables=$(for f in PRIOR_ART.md prior/*.md; do [ "$f" = prior/BRIEF.md ] || sed "s|^|$f: |" "$f"; done)
drafts=$(for m in patches-*/*.msg patches-*/*/*.msg patches-*/*/*/*.msg; do [ -f "$m" ] && printf '%s: %s\n' "$m" "$(tr '\n' ' ' < "$m")"; done)
commits=$(git log --all --format='commit %h %s')
t=$(all "$tables" "$@"); d=$(all "$drafts" "$@"); c=$(all "$commits" "$@")
[ -n "$t$d$c" ] || { echo "prior: none (tables, unlanded patches, commits)"; exit 1; }
[ -n "$t" ] && printf '%s\n' "$t" | cut -c1-420
[ -n "$d" ] && printf '%s\n' "$d" | cut -c1-300
[ -n "$c" ] && printf '%s\n' "$c" | head -20
exit 0
