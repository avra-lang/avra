# files.sh: the files of their own in this Mac's shared store that no frontier of any layout reaches, told, then let go of.
# No segment is touched. Stops where a frontier cannot be read. SAY=1 tells and deletes nothing.
ulimit -n 65536; export LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_SYS_SEARCH=/opt/homebrew/lib
L=$HOME/.avra/meta-lane/alone; O=${STORE_DIR:-$HOME/.avra/shared-store/engine3}; W=$HOME/.avra/meta-lane/tl
[ -z "$AVRA_LIGHT_HELD" ] && AVRA_LIGHT_HELD=1 exec lockf -k -t 900 $HOME/.avra/light.lock sh "$0"
export LISTED=$L/files.listed AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store COPY=0 SPARE=0 LOOK=1 TOOLS=${TOOLS-0} GOING=$L/files.going
free() { df -Pm "$HOME" | awk 'NR==2{print $4}'; }
stop() { echo "STOPPED: $1; $(free) MB free"; exit 1; }
part() { # say|go
  for try in $(seq ${TRIES:-6}); do
    find $L/files.$1.said $GOING -delete 2>/dev/null; ls $O/blobs > $L/files.listed; FILES=$1 SAID=$L/files.$1.said sh $HOME/.avra/xk/capped.sh 600 6800 sh $L/run.sh $W $O > $L/files.$1.log 2>&1; rc=$?
    grep -hE 'PEAK|CAPPED|^HELD|^RESID|^TOOK' $L/files.$1.log; [ $rc = 0 ] || { grep -v '^$' $L/files.$1.log | head -12 | cut -c1-300; stop "the reader ended $rc"; }
    grep -q 'NOT ALONE' $L/files.$1.said || return 0; sleep 20
  done; stop "another store stands open: $(lsof 2>/dev/null | grep $O/standing | awk '{print $1,$2}' | tr '\n' ' ')"; }
kinds() { cd $O/blobs; perl -ne 'chomp; next unless length; my $z=-s $_; open F,"<",$_ or next; read F,$b,16; $k=unpack("H8",$b); $k=$k eq "cffaedfe"?"objects":$k=~/^(4243c0de|dec0170b)/?"bitcode":$b=~/^!<arch>/?"archives":$z>8e6?"frontiers (over 8 MB)":"answers and traces"; $n{$k}++; $s{$k}+=$z; END{printf "   %-22s %6d files %6d MB\n",$_,$n{$_},$s{$_}/1e6 for sort keys %n}' "$1"; cd /; }
echo "before: store $(du -sm $O | cut -f1) MB, blobs $(du -sm $O/blobs | cut -f1) MB, free $(free) MB"
part say; grep -vE '^(STANDS|HOLDS)' $L/files.say.said; grep -q 'strange: none' $L/files.say.said || stop "a frontier this reader cannot read stands"
grep -q '^FILES' $L/files.say.said || stop "no files told"; [ -s $GOING ] || stop "no file is listed to go"; echo "GOING, by kind:"; kinds $GOING; [ "$SAY" = 1 ] && { echo FILES_SAID; exit 0; }
part go; grep -E '^(FILES|WENT|NOT LOOKED)' $L/files.go.said; grep -q '^WENT' $L/files.go.said || stop "nothing went"
echo "after: store $(du -sm $O | cut -f1) MB, blobs $(du -sm $O/blobs | cut -f1) MB, free $(free) MB"; echo FILES_DONE
