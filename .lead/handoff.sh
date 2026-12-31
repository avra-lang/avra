#!/bin/sh
# handoff.sh: where the work stands, made from the tasks db, the queue and git, never written by hand.
# Every agent runs it at start. It also audits the tracker: a task closed on a sha the trunk does not hold, a
# task in progress nobody touched for 3 hours, an in-progress task with no NEXT. Answers 1 when the audit finds any.
cd "$(dirname "$0")/.." || exit 9
export TASKS_DB=$PWD/.tasks/avra.db
H=$HOME/.avra
echo "== HANDOFF $(date '+%m-%d %H:%M') · trunk $(git rev-parse --abbrev-ref HEAD) $(git rev-parse --short=10 HEAD) · builder $(shasum "$H/shared-builder" 2>/dev/null | cut -c1-12)"
sh .lead/agents_md.sh --check >/dev/null || echo "!! AGENTS.md is stale: sh .lead/agents_md.sh"
echo; echo "== IN PROGRESS (oldest update first)"
tasks list --status in_progress --json | perl -CS -MJSON::PP -MTime::Local -e '
  local $/; my $t = JSON::PP->new->utf8(0)->decode(<STDIN>); my $now = time; my $bad = 0;
  sub age { my ($y,$m,$d,$H,$M,$S) = $_[0] =~ /(\d+)-(\d+)-(\d+)T(\d+):(\d+):(\d+)/ or return 0; ($now - timegm($S,$M,$H,$d,$m-1,$y)) / 3600 }
  for my $x (sort { age($b->{updated_at}) <=> age($a->{updated_at}) } @$t) {
    my @c = @{ $x->{comments} // [] }; my $last = @c ? $c[-1]{text} : ($x->{description} // "");
    $last =~ s/\s+/ /g; my $h = age($x->{updated_at});
    my $flag = $h > 3 ? " !! STALE" : ""; $flag .= " !! NO NEXT" unless join(" ", map { $_->{text} } @c) =~ /NEXT/;
    $bad++ if $flag;
    printf "%-16s %-12s %5.1fh %s%s\n    %s\n", $x->{id}, $x->{assignee} // "-", $h, substr($x->{title},0,90), $flag, substr($last,0,220) }
  exit($bad ? 1 : 0)' ; a=$?
echo; echo "== CLOSED IN 7 DAYS ON A SHA THE TRUNK DOES NOT HOLD"
b=0
for line in $(tasks list --status closed --json -n 2000 | perl -MJSON::PP -e '
  local $/; for my $x (@{ decode_json(<STDIN>) }) { next unless ($x->{closed_at} // "") ge "2026-12-06";
    my $r = $x->{close_reason} // ""; print "$x->{id}=$_\n" for $r =~ /\b([0-9a-f]{10,40})\b/g }'); do
  id=${line%%=*}; sha=${line#*=}
  git cat-file -e "$sha^{commit}" 2>/dev/null || continue
  git merge-base --is-ancestor "$sha" HEAD || { echo "$id cites $sha: not in the trunk"; b=1; continue; }
  r=$(git log --format=%H HEAD --grep="This reverts commit $(git rev-parse $sha)" | head -1)
  [ -n "$r" ] && ! git log --format=%H HEAD --grep="This reverts commit $r" | grep -q . && { echo "$id cites $sha: reverted since, never reapplied"; b=1; }
done
echo; echo "== QUEUE"
q=$(ls "$H"/front/*.sh 2>/dev/null | wc -l | tr -d " "); [ "$q" -gt 0 ] && ! pgrep -qf "sh $H/xk/front.sh" && { echo "!! $q queued and no queue runner: sh ~/.avra/xk/front-run.sh"; a=1; }
ls "$H"/front/*.sh 2>/dev/null | sed 's|.*/||' | head -20 || true
tail -3 "$H/front/done/log" 2>/dev/null
echo; echo "== UNCOMMITTED IN THE TRUNK'S TREE (tracked files)"
git status --short | grep -v '^??' | head -15
[ $a = 0 ] && [ $b = 0 ] && exit 0
echo; echo "!! the audit found something above: mend it, on its task, before new work"; exit 1
