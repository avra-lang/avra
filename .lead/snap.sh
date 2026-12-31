#!/bin/sh
# snap.sh <stamp>: every worktree as it stands, kept as a commit under refs/backup/<stamp>/<name>; its index and files
# untouched. What a kept commit holds is checked against the worktree: one that misses a file is a failure, said.
stamp="${1:?}"; repo=$HOME/projects/tristanMatthias/avra; i=$(mktemp /private/tmp/claude-502/snapidx.XXXXXX); failed=0
for w in $(git -C "$repo" worktree list --porcelain | awk '/^worktree /{print $2}'); do
  [ -d "$w" ] || continue
  name=$(basename "$w")
  [ -z "$(git -C "$w" status --porcelain -- packages docs tools runtime | grep -v avra-cache)" ] && continue
  git -C "$w" read-tree --index-output="$i" HEAD 2>/dev/null || { GIT_INDEX_FILE=$i git -C "$w" read-tree HEAD; }
  for p in packages docs tools runtime; do [ -d "$w/$p" ] && GIT_INDEX_FILE=$i git -C "$w" add -A -- "$p" 2>/dev/null; done
  t=$(GIT_INDEX_FILE=$i git -C "$w" write-tree 2>/dev/null)
  if [ -z "$t" ] || [ -n "$(GIT_INDEX_FILE=$i git -C "$w" diff --name-only -- packages docs tools runtime)" ]; then echo "FAILED $name"; failed=1; continue; fi
  h=$(git -C "$w" rev-parse HEAD); [ "$t" = "$(git -C "$w" rev-parse "HEAD^{tree}")" ] && { echo "same $name"; continue; }
  c=$(echo "backup $stamp of $w" | git -C "$w" commit-tree "$t" -p "$h") && git -C "$repo" update-ref "refs/backup/$stamp/$name" "$c" && echo "kept $name $c"
done
find "$i" -delete
exit $failed
