#!/bin/sh
# said.sh <log>: how many errors a log holds, then the first two of every kind, so a cause is never cut off by what follows from it
awk '/^(error|FAIL)/ { n++; k=$1; if (++seen[k] <= 2) line[++m]=substr($0,1,240) } END { if (n) print n " errors, the first two of each kind:"; for (i=1;i<=m;i++) print line[i] }' "${1:?}"
