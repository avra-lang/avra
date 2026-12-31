#!/bin/sh
awk '/^pick/&&/# spec$/{sub(/^pick/,"fixup")} /^(pick|fixup)/' "$1" > "$1.n"; mv "$1.n" "$1"
