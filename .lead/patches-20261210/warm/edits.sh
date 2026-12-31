#!/bin/sh
# edits.sh <compiler>: each kind of warm edit, made, built, taken back and built again, over one store: time, peak memory, and
# the questions that took the most time of their own. Two small programs first, then the compiler itself (ROWS="" for none).
# One heavy run at a time: it holds the machine's lock whole. ROWS names some rows alone, S the store, CAP a warm build's seconds.
if [ -z "$AVRA_HEAVY_HELD" ]; then export AVRA_HEAVY_HELD=1; exec lockf -k -t 3600 "$HOME/.avra/heavy.lock" sh "$0" "$@"; fi
H=$HOME/.avra; export LLVM_PREFIX=${LLVM_PREFIX:-/opt/homebrew/opt/llvm}
T=${TREE:-$PWD}; C=${1:?the compiler}; S=${S:-$H/warm-lane/store}; CAP=${CAP:-120}; COLD=${COLD:-2400}
ROWS=${ROWS-nothing comment body sig libcomment libbody libsig field}
W=$H/warm-logs/edits-$(date +%H%M%S); mkdir -p "$W" "$S"; n=$(date +%s)
case $C in /*) ;; *) C=$T/$C ;; esac
# one build, in a process group of its own, let go whole past its bound: its words to $W/log
b() { label=$1; cap=$2; trace=$3
  [ "$(df -Pm "$S" | awk 'NR==2{print $4}')" -gt 3000 ] || { echo "STOP: under 3 GB of disk"; exit 1; }
  ( cd "$D" && CAP_S=$cap AVRA_ENGINE_TRACE=$trace AVRA_MEM_POOL_WAIT_MS=600000 AVRA_MACHINE_STORE_DIR=$S AVRA_WORK_AHEAD_CORES=${CORES:-4} \
    AVRA_STD=$T/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=${SYS:-/opt/homebrew/lib} AVRA_HOT_LEAVES=1 \
    perl -MTime::HiRes=time -e 'my $t=time; my $p=fork; if(!$p){setpgrp; exec "/usr/bin/time","-l",@ARGV; exit 127} $SIG{ALRM}=sub{kill "TERM",-$p; print STDERR "CAPPED\n"}; alarm $ENV{CAP_S}; waitpid $p,0; my $s=$?; printf STDERR "WALL %.0f RC %d\n",1000*(time-$t),$s>>8||$s&127' \
    "$C" "$D" ) > "$W/log" 2>&1
  awk -v k="$label" '/^WALL/{w=$2;rc=$4} /peak memory/{p=$1/1048576} /maximum resident/{if(!p)p=$1/1048576} /^Q worked/{q++} END{printf "%-26s %8d ms %6d MB %6d worked  rc %s\n",k,w,p,q,rc}' "$W/log"
  grep -q '^WALL .* RC 0$' "$W/log" || grep -v '^Q ' "$W/log" | head -5 | cut -c1-300
  [ "$trace" = 1 ] && awk '/^Q worked/{n[$3]++; o[$3]+=$6; if($6>m[$3])m[$3]=$6; b[$3]+=$5} END{for(k in o)printf "%9.1f ms %6d x  max %8.1f ms %7d KB  %s\n",o[k]/1000,n[k],m[k]/1000,b[k]/1024,k}' "$W/log" | sort -rn | head -${TOP:-8} | sed 's/^/      /'
}
# one edit of the file $3: $4 put above it, below it, or in the place of its first $5
e() { case " $ROWS " in *" $1 "*) ;; *) return ;; esac
  f=$B/$3; cp -p "$f" "$W/keep"
  N=$n HOW=$4 PUT=$5 OF=$6 perl -0pi -e 'my($p,$o)=@ENV{"PUT","OF"}; s/\@/$ENV{N}/g, s/\\n/\n/g for $p,$o; if($ENV{HOW} eq "above"){$_=$p.$_}elsif($ENV{HOW} eq "below"){$_.=$p}else{my $i=index($_,$o); $i<0 and die "absent: $o"; substr($_,$i,length $o)=$p}' "$f"
  cmp -s "$f" "$W/keep" && { echo "$2: NOT EDITED, not measured"; return; }
  b "$2" $CAP 1; cp "$W/log" "$W/$1.log"; cp "$W/keep" "$f"; b "  taken back" $CAP 0; }
echo "compiler $(shasum "$C" | cut -c1-12)  $(uname -m)  load$(uptime | sed 's/.*averages*://')"
# a small program: nothing changed three times, then one edit of its body
B=$H/warm-lane; R=$ROWS
for p in ${SMALL-three small}; do
  D=$B/$p; echo "-- $p"; ROWS=body
  b first 600 0; b nothing $CAP 0; b nothing $CAP 0; b nothing $CAP 1
  case $p in three) e body "one edit" three/src/main.av swap "n + 6@" "n + 6" ;; small) e body "one edit" small/src/main.av swap "mbp push |@" "mbp push |" ;; esac
done
ROWS=$R; [ -n "$ROWS" ] || { echo DONE; exit 0; }
D=$T/packages/avra3; B=$T/packages; echo "-- the compiler"
b first $COLD ${FIRST_TRACE:-0}; b nothing $CAP 0; b nothing $CAP 1
M=avra3/src/main.av; L=std-path/src/path.av
e comment    "comment, leaf end"      $M below '// @\n'
e body       "text, leaf body"        $M swap "no compaction is owed (@):" "no compaction is owed:"
e sig        "signature, leaf"        $M swap "said: bool, words: string, _w@: int = 0)" "said: bool, words: string)"
e libcomment "comment, above library" std-text/src/text.av above '// @\n'
e libbody    "body, library"          $L swap '|| is_absolute(name) || name == "@" {' '|| is_absolute(name) {'
e libsig     "signature, library"     $L swap '(dir: string, name: string, _w@: int = 0) -> string {\n    if' '(dir: string, name: string) -> string {\n    if'
e field      "field, IR type"         std-avra/src/lowers.av swap 'AvraPackageFile> = [], w@: int = 0 }' 'AvraPackageFile> = [] }'
# one fn added: at the end of a file, and above every other, which moves where each stands
e addentry    "fn added, entry"        $M below "\nfn added_@() -> int { @ }\n"
e addlib      "fn added, library"      $L below "\nfn added_@() -> int { @ }\n"
e addlibabove "fn above, library"      $L swap "fn added_@() -> int { @ }\n\n/// The last segment" "/// The last segment"
e addprelude  "fn added, prelude"      std-prelude/src/prelude.av below "\nfn added_@() -> int { @ }\n"
b "nothing, after" $CAP 1
echo DONE
