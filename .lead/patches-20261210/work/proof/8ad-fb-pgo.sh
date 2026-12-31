# the compiler by its own profile: the modules the push mend's proof grabbed, made plain, counting and by what one cold build of small counted; with and without its fns in the order they are first called. Memory expected: 2 GB here, 4 GB in the two cold builds
H=$HOME/.avra; W=$H/work-lane/obj; L=/opt/homebrew/opt/llvm; cd $W
[ -z "$AVRA_HEAVY_HELD" ] && { AVRA_HEAVY_HELD=1 exec lockf -k -t 14400 $H/heavy.lock sh "$0"; }
d=$W/pg; stop() { echo "WRONG: $1"; find $d -type f -delete; exit 1; }; mkdir -p $d/prof; find $d -type f -delete; [ -s line ] && [ -s avra3.objects ] && [ "$(ls whole/*.bc | wc -l)" -gt 8000 ] || stop "the modules or the link line were not grabbed"
made() { mkdir -p $d/$1; for i in 0 1 2; do ./pgo whole $1 ${2:--} $i 3 $d/$1 > $d/$1.$i & done; wait; cat $d/$1.0 $d/$1.1 $d/$1.2; [ "$(ls $d/$1/*.o | wc -l)" = "$(ls whole/*.bc | wc -l)" ] || stop "$1 made fewer objects than modules"; }
linked() { # <name> <objects of> [words]
  sed "s|^|\"$d/$2/|; s|\$|\"|" $d/map > $d/$1.list; perl -pe 's|@\S+\.objects\S*|\@'$d/$1.list'|; s|-o \S+|-o '$d/$1.bin' '$W/extra.o' '"$3"'|' line > $d/$1.sh; sh $d/$1.sh 2>&1 | grep -v "^ld: warn" | head -5; [ -s $d/$1.bin ] || stop "$1 does not link"; ls -l $d/$1.bin | awk '{print "'$1' octets", $5}'; }
made plain; perl named.pl $d/plain kept avra3.objects > $d/map; echo "$(wc -l < $d/map) of $(wc -l < avra3.objects) objects known by their module"
linked plain plain; made count; linked count count $L/lib/clang/23/lib/darwin/libclang_rt.profile_osx.a; find $d/count -type f -delete
export LLVM_PROFILE_FILE=$d/prof/%p.profraw; sh worked.sh $d/count.bin count small || stop "the counting compiler does not build small"; unset LLVM_PROFILE_FILE
$L/bin/llvm-profdata merge $d/prof/*.profraw -o $d/p.profdata || stop "no profile"; $L/bin/llvm-profdata order $d/p.profdata | grep -v "^#" | sed 's/^/_/' > $d/order; echo "$(wc -l < $d/order) fns in order"; $L/bin/llvm-profdata show $d/p.profdata | tail -5
linked ordered plain "-Wl,-order_file,$d/order"; made use $d/p.profdata; linked use use; linked both use "-Wl,-order_file,$d/order"; find $d/use $d/plain -type f -delete
for r in 1 2; do for v in plain ordered use both; do sh worked.sh $d/$v.bin $v small || stop "$v does not build small"; done; done
E=$H/empty7; trap 'find $E $d -type f -delete' EXIT; export TREE=$H/work-lane/comp9 CORES=3
for v in plain both; do find $E -type f -delete; sh $H/xk/run.sh $d/$v.bin $E $d/$v.log 1500 $TREE/packages/avra3 --time; echo "$v, the compiler cold: $(tail -1 $d/$v.log)"; tail -1 $d/$v.log | grep -q "^RC 0" || stop "$v does not build the compiler"; cp $TREE/packages/avra3/build/avra3 $d/$v.made; done
sh same.sh "what both make and plain" $d/both.made $d/plain.made; echo "PGO DONE"
