#!/bin/sh
# front.sh: what must not wait its turn. Called by whoever has the heavy lock, before its own work: each script of
# ~/.avra/front, by name, is run once under that lock, its words in ~/.avra/front/done, in a session of its own so that
# ending the caller does not end it half done. It has a lock of its own, which the next to take the heavy lock waits for
# first: a caller ended early lets the heavy lock go while the job it began still runs. How it ended is said in
# ~/.avra/front/done/log.
# no compaction starts while an older compiler's frontier reads to a newer one as none (meta/08): the hold outlives a restart
pgrep -qf "avra/hold-jobs.pl" || perl -MPOSIX -e 'exit if fork; POSIX::setsid(); exec @ARGV' perl "$HOME/.avra/hold-jobs.pl" >> "$HOME/.avra/hold-jobs.log" 2>&1 < /dev/null
[ -n "$AVRA_FRONT$AVRA_LIGHT_HELD" ] && exit 0  # a small run says it holds the lock and does not
export AVRA_FRONT=1 AVRA_HEAVY_HELD=1
F=$HOME/.avra/front; D=$F/done
lockf -k -t 14400 "$F/running.lock" true || { echo "REFUSED: a front job has run for four hours" >&2; exit 75; }
# the shared store collected when the proved collector says a compaction is owed (avra-j5o6, wisp-w20f): a queued job,
# never a build aside, at most every two hours. ONE DEFINITION: the collector's own judgement (octets or segments past
# its bound), asked with --collect --owed (status 0 owed, 1 not), never thresholds of front.sh's own.
owed_collection() { o=$D/q000-meta-collect.sh.out
  [ -e "$F/q000-meta-collect.sh" ] || [ -n "$(find "$o" -mmin -120 2>/dev/null)" ] && return 1
  "$HOME/.avra/meta-lane/trunk.bin" --collect --owed >/dev/null 2>&1; }
owed_collection && cp "$HOME/.avra/meta-lane/collect-job.sh" "$F/q000-meta-collect.sh" && echo "$(date +%H:%M:%S) the shared store passed its bound: q000-meta-collect queued" >> "$D/log"
first() { find "$F" -maxdepth 1 -name '*.sh' | LC_ALL=C sort | head -1; }
i=0; while f=$(first) && [ -n "$f" ]; do
  # a job needs up to 2 GB of disk while it runs, or what its own line "# DISK <MB>" says it starts at: one begun without
  # it ends for nothing, and the next after it. Who is first is asked again each time, so one put in front meanwhile is.
  # every job names the task it serves (AGENT_RULES §1): one that names none is set aside, said, and never run
  head -5 "$f" | grep -q 'avra-[0-9a-z]\{4\}' || { mv "$f" "$f"_notask; echo "$(date +%H:%M:%S) ${f##*/} set aside: its header names no task (avra-…)" >> "$D/log"; continue; }
  need=$(sed -n 's/^# DISK \([0-9]*\).*/\1/p' "$f" | head -1)
  if [ "$(df -Pm "$HOME" | awk 'NR==2{print $4}')" -lt "${need:-4000}" ]; then
    i=$((i+1)); have=$(df -Pm "$HOME" | awk 'NR==2{print $4}')
    # room is made, never waited for in silence: at once, then every five minutes, the room tools run and the wait is said
    if [ $((i % 30)) -eq 1 ]; then
      echo "$(date +%H:%M:%S) ${f##*/} waits for room: needs ${need:-4000} MB, $have free; making room" >> "$D/log"
      FLOOR=200 perl -e 'alarm 240; exec @ARGV' sh "$HOME/.avra/xk/packed-blobs.sh" 30 "$HOME/.avra/shared-store/engine3/segments" >/dev/null 2>&1
      perl -e 'alarm 240; exec @ARGV' sh /Users/tristan/projects/tristanMatthias/avra/tools/free_disk.sh $((${need:-4000} + 500)) >/dev/null 2>&1
    fi
    [ $i -ge 360 ] && { echo "$(date +%H:%M:%S) held: too little disk for an hour even after making room ($have MB free)" >> "$D/log"; exit 0; }
    sleep 10; continue
  fi; i=0
  n=${f##*/}; mv "$f" "$D/$n" 2>/dev/null || continue
  echo "$(date +%H:%M:%S) $n starts" >> "$D/log"
  perl -MPOSIX -e 'my $p = fork; if (!$p) { POSIX::setsid(); exec @ARGV } waitpid $p, 0; exit($? >> 8 || $? & 127)' \
    lockf -k "$F/running.lock" sh "$D/$n" > "$D/$n.out" 2>&1 < /dev/null; r=$?
  echo "$(date +%H:%M:%S) $n ended $r" >> "$D/log"
done
exit 0
