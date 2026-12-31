# go.sh: the program over the trunk's std and over the one with answer_saved split: lines of each own fn's module, and ns
W=$HOME/.avra/work-lane; cd $W/saved1; B=$HOME/.avra/warm-lane/place2.bin
export AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_WORK_AHEAD_CORES=1
for v in $@; do t=$W/comp9; [ $v = after ] && t=$W/saved1/tree; d=$W/saved1/$v; mkdir -p $d/store $d/p/src $d/tmp $d/units; find $d -type f -delete; cp avra.toml $d/p/; cp src/main.av $d/p/src/
 mkdir -p $d/tmp/avra-units; perl $W/obj/grab.pl $d/tmp/avra-units $d/units 0.0002 & g=$!; TMPDIR=$d/tmp AVRA_STD=$t/packages AVRA_MACHINE_STORE_DIR=$d/store perl -MTime::HiRes=time -e '$t=time; $r=system(@ARGV); printf "%.1f s rc %d\n", time-$t, $r>>8' $B $d/p > $d/said 2>&1; touch $d/units/stop; wait $g; find $d/store -type f -delete
 [ -x $d/p/build/saved1 ] || { echo "WRONG $v: not built"; grep -v "^$" $d/said | head -20 | cut -c1-220; exit 1; }; tail -1 $d/said
 ls -l $d/p/build/saved1 | awk '{print "octets", $5}'; for n in answer_saved answer_lying; do perl $W/obj/bodies.pl $n $d/units/*.bc; done; done
for r in 1 2 3; do for v in before after; do echo "-- $v"; $v/p/build/saved1 > $v/out 2> $v/err || echo "WRONG rc"; sort $v/err | awk -F': ' '{split($2,a," "); if(!($1 in m)||a[1]<m[$1])m[$1]=a[1]} END{for(k in m)print k": least "m[k]" ns"}' | sort; done; done
sh $W/obj/same.sh "what both print" before/out after/out
