# held.sh, sourced: `hold <store>` keeps the store's `job` lock, so no clean-up starts beside a build there, until `let_go`
hold() { let_go; mkdir -p $1; perl -e 'use Fcntl ":flock"; open(F,">>",$ARGV[0]) or die; flock(F,LOCK_EX) or die; sleep 900' $1/job & HOLDER=$!
  for i in $(seq 50); do lockf -k -s -t 0 $1/job true 2>/dev/null || { echo "job held"; return; }; sleep 0.1; done; echo "STOPPED: the job lock is not held"; exit 1; }
let_go() { [ -n "$HOLDER" ] && { kill $HOLDER; wait $HOLDER; } 2>/dev/null; HOLDER=; }
