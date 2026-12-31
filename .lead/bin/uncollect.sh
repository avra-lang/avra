# uncollect.sh: the shared store as it stood before the collection: what stands beside it as engine3.before put back once nobody stands in the store; what others wrote meanwhile goes with the collected one, and is worked out again when asked
S=$HOME/.avra/shared-store; [ -d $S/engine3.before ] || { echo "nothing stands beside it"; exit 1; }
for p in $(lsof -t $S/engine3/job); do case "$(ps -o command= -p $p)" in "perl -e use Fcntl"*LOCK_EX*engine3/job) kill $p ;; esac; done
i=0; while [ -n "$(lsof -t +d $S/engine3/segments 2>/dev/null)" ]; do i=$((i+1)); [ $i -ge 300 ] && { echo "NOT PUT BACK: a build stood in the store for ten minutes; both stand, and nothing was let go"; exit 1; }; sleep 2; done
mv $S/engine3 $S/engine3.collected && mv $S/engine3.before $S/engine3 && find $S/engine3.collected -delete && echo "the store is as it was"
