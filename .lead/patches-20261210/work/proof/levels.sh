# levels.sh: what fast.sh grabbed, made at each level and by home, linked and run
W=$HOME/.avra/work-lane; O=$W/obj; d=$O/b; cd $O; say() { echo "WRONG: $1"; exit 1; }
perl homes.pl $W/comp9/packages $d/units/*.bc > $d/homes; awk '{print $1,$2}' $d/homes > $d/list; cat $d/tool/build/*.objects | tr -d '"' > $d/objects; mkdir -p $d/keep
[ -s $d/rest ] || { while read o; do /opt/homebrew/opt/llvm/bin/llvm-nm --defined-only --extern-only "$o" 2>/dev/null | grep -qE " _(av_|main$)" || { cp "$o" $d/keep/; echo "$d/keep/$(basename $o)" >> $d/rest; }; done < $d/objects; }
a=$(ls -S $d/asks/*.asks | head -1); from=$(grep -oE '[^" ]*/run-[0-9]+' $a | head -1); sed "s|$from|$d/run|g" $a > $d/asks.now
for v in "O2 each 2 1 0 0" "O1 each 1 1 0 0" "O1bare each 1 0 1 0" "O0 each 0 0 1 0" "O2home group 2 1 0 0" "O1home group 1 1 0 0" "O0home group 0 0 1 0"; do set -- $v; mkdir -p $d/o; find $d/o -type f -delete
  ./group $d/list $d/o $v | tail -1; ls $d/o/*.o | sed 's/.*/"&"/' > $d/o.list; cat $d/rest >> $d/o.list
  perl -pe 's|@\S+\.objects\S*|\@'$d/o.list'|; s|-o \S+|-o '$d/t.$1'|' $d/asks/line > $d/link.sh; s=$(perl -MTime::HiRes=time -e 'print time'); sh $d/link.sh > $d/link.said 2>&1; [ -x $d/t.$1 ] || { head -5 $d/link.said | cut -c1-300; say "$1 does not link"; }
  perl -MTime::HiRes=time -e 'printf "  link %.2f s, ", time - $ARGV[0]' $s; ls -l $d/t.$1 | awk '{printf "%d octets\n", $5}'
  for r in 1 2 3; do find $d/run -type f -delete; AVRA_TOOL_ASKS=$d/asks.now /usr/bin/time -l $d/t.$1 2> $d/ran || { head -3 $d/ran; say "$1 does not run"; }; awk '/ real /{printf "  run %s s, ", $1} / user/{u=$3} /instructions retired/{printf "%.2f G instr\n", $1/1e9}' $d/ran; done
  cat $(ls $d/run/* | sort) > $d/made.$1; [ $1 = O2 ] || sh same.sh "what $1 makes and O2" $d/made.$1 $d/made.O2; done; echo LEVELS DONE
