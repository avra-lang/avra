# watchcold.sh: looks on at the next cold build of the compiler (z2.bin over empty7): who runs, with how much CPU, twice a
# second; and a second of samples of the asking process and of one of its children, in turn. It starts and stops nothing.
O=$HOME/.avra/work-lane/cold/seen; mkdir -p $O; L=$HOME/.avra/warm-logs/z3.empty.log
root() { ps -Ao pid=,ppid=,command= | grep "warm-lane/z2.bin .*--time" | grep -v "run.sh" | grep -v grep | awk '{up[$1]=$2; p[NR]=$1} END {for (i=1;i<=NR;i++) if (!(up[p[i]] in up)) {print p[i]; exit}}'; }
end=$(($(date +%s) + 3000)); r=
while [ -z "$r" ]; do [ $(date +%s) -gt $end ] && { echo "never came"; exit 1; }; [ -e $L ] && r=$(root); sleep 1; done
echo "root $r from $(date +%T)"; s0=$(perl -MTime::HiRes=time -e 'print time'); n=0
while kill -0 $r 2>/dev/null; do
  t=$(perl -MTime::HiRes=time -e "printf '%.2f', time - $s0")
  ps -Ao pid=,ppid=,time=,rss=,state=,comm= | awk -v root=$r -v t=$t '{p[NR]=$1; up[$1]=$2; l[$1]=$0} END {for (i=1;i<=NR;i++) {q=p[i]; d=0; for (k=0;k<14 && q!=root && q>1;k++) {q=up[q]; d++} if (q==root) print t, d, l[p[i]]}}' >> $O/tree.txt
  n=$((n+1))
  if [ $((n % 12)) -eq 0 ]; then
    if [ $((n % 24)) -eq 0 ]; then w=core; q=$(ps -Ao pid=,ppid=,pcpu= | awk -v r=$r '$2==r {print $3, $1}' | sort -rn | awk 'NR==1{print $2}'); else w=asker; q=$r; fi
    [ -n "$q" ] && sample $q 1 2 -mayDie -file $O/$w.$t.txt > /dev/null 2>&1
  fi
  sleep 0.4
done
echo "ended $(date +%T), $n looks"; ls $O | wc -l; du -sm $O
