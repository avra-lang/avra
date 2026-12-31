#!/bin/sh
# wait-job.sh JOB [MINUTES]: wait for the queue job JOB (a name like q324 or q324-gen-cycle-hop.sh) to END AFTER NOW, never an
# earlier run's line; bounded (default 110 minutes). Prints its "ended" line and the last lines of its output, exits its status,
# or 124 when the bound passed. The one way a lane waits on its job.
J=${1:?job}; M=${2:-110}; L=$HOME/.avra/front/done/log
seen=$(grep -c " ${J}[^ ]*\.sh ended " "$L" 2>/dev/null); seen=${seen:-0}; i=0
while [ "$(grep -c " ${J}[^ ]*\.sh ended " "$L" 2>/dev/null)" -le "$seen" ]; do
  i=$((i+1)); [ $i -gt $((M * 6)) ] && { echo "WAIT-JOB: $J did not end within $M minutes"; exit 124; }
  perl -e 'select undef,undef,undef,10'
done
e=$(grep " ${J}[^ ]*\.sh ended " "$L" | tail -1); echo "$e"; n=$(echo "$e" | awk '{print $2}')
tail -15 "$HOME/.avra/front/done/$n.out" 2>/dev/null | cut -c1-220; exit "$(echo "$e" | awk '{print $NF}')"
