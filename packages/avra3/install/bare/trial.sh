set -u; export LC_ALL=C; W=${W:-/w/own/s55}; say() { echo "== [$SECONDS] $*"; }; q() { grep --line-buffered -av "^Unable\|Pull\|Digest\|Status: \|Download"; }
sudo -n find $W -delete 2>/dev/null; mkdir -p $W/k $W/t; cp -r packages runtime bootstrap tools conjure avra.toml $W/t/; find $W/t -name build -type d -prune -exec find {} -delete \;
timeout 2400 sudo docker run --rm -v $W/t:/t -v $W/k:/k ubuntu:22.04 bash /t/packages/avra3/install/bare/in22.sh make 2>&1 | q; say "the compiler on 22.04"
timeout 2400 sudo docker run --rm -v $W/t:/t -v $W/k:/k ubuntu:22.04 bash /t/packages/avra3/install/bare/in28.sh make 2>&1 | q; say "the release"
[ -f $W/k/out/install.sh ] || { echo "NO RELEASE"; exit 1; }
perl packages/avra3/install/bare/app62.pl $W/wares 2; find $W/wares -name "*.av" | xargs perl -pi -e "s/Item/Ware/g; s/item/ware/g; s/Tally/Count/g; s/tallied/tocount/g; s/shown/said/g"; sed -i 's/"app"/"wares"/' $W/wares/avra.toml
for n in hi cut_short trap_cleanups; do mkdir -p $W/progs/$n/src; printf '[package]\nname = "%s"\nversion = "0.0.1"\n\n[bin]\nname = "%s"\npath = "src/main.av"\n' $n $n > $W/progs/$n/avra.toml; done
echo 'println("hi")' > $W/progs/hi/src/main.av; for d in tasks/tests/cut_short defers/tests/trap_cleanups; do n=${d##*/}; cp packages/std-avra/src/features/$d/$n.av $W/progs/$n/src/main.av; cp packages/std-avra/src/features/$d/$n.expected $W/progs/; done; cp -r $W/wares $W/progs/
sed -i "s#@std.avra/src/features/defers/tests/trap_cleanups/trap_cleanups.av#trap_cleanups/src/main.av#" $W/progs/trap_cleanups.expected
ls -l $W/k/out/first/; for i in ubuntu:22.04 ubuntu:26.04 fedora:45; do timeout 600 sudo docker run --rm -v $W/t/packages/avra3/install/bare:/p:ro -v $W/progs:/progs:ro -v $W/k/out:/served:ro $i bash /p/bare.sh 2>&1 | q; done | tee $W/bare.log; sh packages/avra3/install/bare/judge.sh $W/bare.log
