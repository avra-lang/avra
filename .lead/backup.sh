#!/bin/sh
# backup.sh [stamp]: every branch and every worktree's uncommitted files, and .lead and .tasks, copied to the MBP. Run at each
# landing. A stamp given is a snapshot already taken. A worktree that could not be kept fails the run after the rest is safe.
cd "$HOME/projects/tristanMatthias/avra" || exit 1; m=tristan@100.81.15.12; b=$HOME/.avra/backup; mkdir -p "$b"; failed=0
said() { echo "$*"; echo "$*" > "$b/last"; } # what it came to, which every landing says until the next
stamp=${1:-$(date +%Y%m%d%H%M)}
[ -n "$1" ] || { sh .lead/snap.sh "$stamp" > "$b/snap.log" 2>&1 || { said "WORKTREES NOT KEPT $stamp: $(grep -c FAILED "$b/snap.log")"; grep FAILED "$b/snap.log"; failed=1; }; }
kept=$(git for-each-ref "refs/backup/$stamp" | wc -l | tr -d ' '); [ "$kept" -gt 0 ] || { said "NOTHING KEPT under $stamp"; exit 1; }
git bundle create "$b/avra.bundle" --branches --glob="refs/backup/$stamp/*" --not --remotes 2>/dev/null && tar czf "$b/lead.tgz" .lead .tasks || { said "NOT BUNDLED $stamp"; exit 1; }
ssh -o BatchMode=yes $m "mkdir -p ~/avra-backup/$stamp" && scp -q "$b/avra.bundle" "$b/lead.tgz" "${m}:avra-backup/$stamp/" || { said "NOT COPIED $stamp"; exit 1; }
k=avra3-arm64-$(shasum "$HOME/.avra/shared-builder" | cut -c1-12).gz; ssh -o BatchMode=yes $m "test -s avra-runs/builders/$k" || { gzip -c "$HOME/.avra/shared-builder" > "$b/builder.gz" && scp -q "$b/builder.gz" "${m}:avra-runs/builders/$k"; } || { said "BUILDER NOT COPIED"; failed=1; } # no older compiler builds this source
here=$(cd "$b" && shasum avra.bundle lead.tgz); there=$(ssh -o BatchMode=yes $m "cd ~/avra-backup/$stamp && shasum avra.bundle lead.tgz")
[ "$here" = "$there" ] || { said "BACKUP DIFFERS $stamp"; exit 1; }
[ $failed = 1 ] && echo "backed up in part $stamp" || said "backed up $stamp: $kept worktrees, $(git rev-parse --short pipeline-rebuild)"
[ $failed = 1 ] || date +%s > "$b/whole" # when the last whole one ended, which every landing says
exit $failed
