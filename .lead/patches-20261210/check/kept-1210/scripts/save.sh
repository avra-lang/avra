#!/bin/sh
# save.sh <01|02|03> <file>...: the files as they stand now put into that patch and every later one, and the patches written.
cd /Users/tristan/projects/tristanMatthias/avra-lane-cost || exit 9
C=/private/tmp/claude-502/s/605612139231/scratchpad/check-lane; D=/Users/tristan/projects/tristanMatthias/avra/.lead/patches-20261210/check
at=${1:?}; shift
put() { GIT_INDEX_FILE=$C/idxs; export GIT_INDEX_FILE; git read-tree $(cat $C/$1.tree); n=$1; shift; for f in "$@"; do git update-index --add --cacheinfo 100644,$(git hash-object -w $f),$f; done; git write-tree > $C/$n.tree; unset GIT_INDEX_FILE; }
case $at in 01) put check "$@"; put names "$@"; put read "$@";; 02) put names "$@"; put read "$@";; 03) put read "$@";; *) exit 9;; esac
git diff $(cat $C/warm.tree) $(cat $C/check.tree) > $D/01-check.patch
git diff $(cat $C/check.tree) $(cat $C/names.tree) > $D/02-names-one-at-a-time.patch
git diff $(cat $C/names.tree) $(cat $C/read.tree) > $D/03-a-value-that-must-be-read.patch
wc -l $D/0[123]*.patch; git diff --stat $(cat $C/read.tree) -- packages | tail -3
