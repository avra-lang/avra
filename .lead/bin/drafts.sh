#!/bin/sh
# drafts.sh: the shared store's half-written files whose writer is gone, deleted. A draft names its writer's pid; a
# published file is never one.
for d in "$HOME"/.avra/shared-store/*.draft; do
  [ -f "$d" ] || continue
  p=$(echo "${d##*/}" | sed -E 's/.*\.0*([0-9]+)-[0-9]+\.draft$/\1/')
  case "$p" in ''|*[!0-9]*) continue ;; esac
  kill -0 "$p" 2>/dev/null || { echo "draft of $p gone: $(($(stat -f %z "$d") / 1000000)) MB"; find "$d" -delete; }
done
# An index an older compiler was laying when it ended, beside the one that stands.
for d in "$HOME"/.avra/shared-store/engine3/index.[0-9]*; do
  [ -f "$d" ] || continue
  p=${d##*.}
  kill -0 "$p" 2>/dev/null || { echo "index of $p gone: $(($(stat -f %z "$d") / 1000000)) MB"; find "$d" -delete; }
done
# What a compaction or a merge was laying when it ended: named by its writer, and no store opens it.
for d in "$HOME"/.avra/shared-store/engine3/segments/*.staged "$HOME"/.avra/shared-store/engine3/tiers/*.staged; do
  [ -f "$d" ] || continue
  p=${d##*/}; p=${p%%-*}
  case "$p" in ""|*[!0-9]*) continue ;; esac
  kill -0 "$p" 2>/dev/null || { echo "staged by $p gone: $(($(stat -f %z "$d") / 1000000)) MB"; find "$d" -delete; }
done
