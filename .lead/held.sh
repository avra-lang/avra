#!/bin/sh
# held.sh: what stands on hold in .lead/README.md, the oldest first with its age; fails on a held job of ~/.avra/front that no row names.
R="$(dirname "$0")/README.md"
perl -MTime::Local -ne 'BEGIN{@n=localtime} $in=/^## On hold/ if /^## /; next unless $in && /^\| (\d+)-(\d+) (\d+):(\d+) \| ([^|]{1,110})/; $t=timelocal(0,$4,$3,$2,$1-1,$n[5]); push @r,[$t,$5]; END{ printf "%5.1f h  %s\n",(time-$$_[0])/3600,$$_[1] for sort {$$a[0]<=>$$b[0]} @r; print scalar(@r)," on hold\n" }' "$R"
bad=0; for f in $(find "$HOME/.avra/front" -maxdepth 1 -name '*.sh_held'); do grep -q "$(basename "$f")" "$R" || { echo "NO ROW: $(basename "$f")"; bad=1; }; done; exit $bad
