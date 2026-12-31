# quiet-for.sh <pid> <job word>: ends the store's compression <pid> once a front job whose name holds <job word> starts.
while ps -o command= -p "$1" | grep -q packed-blobs.sh; do
  tail -1 "$HOME/.avra/front/done/log" | grep "starts" | grep -qE "$2" && { kill "$1"; echo "ended $1 $(date +%T)"; break; }
  perl -e 'select undef,undef,undef,2'
done
