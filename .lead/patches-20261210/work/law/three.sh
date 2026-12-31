# three.sh <avra3>: the 3-line, the 140-line and the generated program built first, again, after an edit; each over a fresh store
A=${1:?}; W=$HOME/.avra/work-lane; O=$W/three; mkdir -p $O
export AVRA_STD=$W/tree/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_WORK_AHEAD_CORES=1
for p in if small gen; do
  d=$O/$p; mkdir -p $d/store $d/p/src; export AVRA_MACHINE_STORE_DIR=$d/store
  case $p in if) s=$HOME/.avra/lead-if;; small) s=$HOME/.avra/small;; gen) s=;; esac
  [ -n "$s" ] && { cp $s/avra.toml $d/p/; cp $s/src/*.av $d/p/src/; } || sh $W/generate.sh $d/p 200
  case $p in if) f=$d/p/src/main.av; e='s/let n = 3/let n = 4/';; small) f=$d/p/src/main.av; e='s/"127"/"126"/; s/Exit\.Code\(127\)/Exit.Code(126)/';; gen) f=$d/p/src/group0/part3.av; e='s/side: 3,/side: 33,/';; esac
  for k in cold nothing edit; do
    [ $k = edit ] && perl -pi -e "$e" $f
    /usr/bin/time -l "$A" $d/p --why-work --time > $d/$k.out 2> $d/$k.err; echo "$p $k rc $? $(grep -o '[0-9.]* real' $d/$k.err) $(grep -o '[0-9]*  instructions' $d/$k.err) record $(wc -c < $d/p/build/last-build.work) octets"
    cp $d/p/build/last-build.work $d/$k.work
  done
done
