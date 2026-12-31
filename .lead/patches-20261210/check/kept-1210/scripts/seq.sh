#!/bin/sh
awk '{l[NR]=$0} /^pick/{ if($0~/01 over the next slice/) f=$0; else if($0~/TRACE let go/) next; else k[++n]=$0 } END{for(i=1;i<=n;i++){print k[i]; if(k[i]~/01-check.patch/){sub(/^pick/,"fixup",f);print f}}}' "$1" > "$1.n"; mv "$1.n" "$1"; cat "$1" >&2
