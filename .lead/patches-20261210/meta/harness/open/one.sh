#!/bin/sh
# one harness process, in the foreground, only where 40% of memory is free
f=$(memory_pressure -Q | awk '/free percentage/{print int($NF)}'); [ "$f" -ge 40 ] || { echo "REFUSED: $f% free"; exit 75; }
exec timeout 20 "$@"
