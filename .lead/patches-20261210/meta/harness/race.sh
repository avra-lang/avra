# the many-process races, inside the heavy lock: five small programs at most at once, all that they hold told
W=/Users/tristan/projects/tristanMatthias/avra-lane-meta; L=$HOME/.avra/meta-lane
export AVRA_STD=$W/packages AVRA_MACHINE_STORE_DIR=$L/store NO_COLOR=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib
cd $L/open && timeout 60 ./att stress a 4 4
cd $L/race && timeout 200 $W/build/avra2 build 2>&1 | tail -15
D=$L/race/stand; mkdir -p $D; find $D -mindepth 1 -delete
for p in a b c; do timeout 60 ./program build $D $p 30 & pids="$pids $!"; done
timeout 60 ./program sweep $D 30 & pids="$pids $!"
peak=0; for i in 1 2 3 4 5 6 7 8 9 10; do sleep 2.5; m=$(ps -Ao rss=,command= | awk '/\.\/program (build|sweep)/{s+=$1} END{print int(s/1024)}'); [ "$m" -gt "$peak" ] && peak=$m; [ "$m" -gt 500 ] && { echo "OVER 500 MB: $m"; kill $pids; break; }; done
wait; echo "peak of all $peak MB"; echo RACE DONE
