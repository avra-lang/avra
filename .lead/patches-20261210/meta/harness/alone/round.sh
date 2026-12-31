# a builder keeps a store, 08 compacts it, the same builder builds the same again, then an edit, beside the edit over the store uncompacted
L=$HOME/.avra/meta-lane; B=${B:-$HOME/.avra/warm-lane/t5.bin}; R=$L/rides/round; S=$R/st/engine3
mkdir -p $R; find $R -mindepth 1 -delete; for p in small packed; do cp -Rc $L/rides/$p $R/$p; find $R/$p/build $R/$p/.avra-cache -delete 2>/dev/null; done
. $L/alone/held.sh; trap let_go EXIT
export LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_CXX_RUNTIME=c++ AVRA_WORK_AHEAD_CORES=1 AVRA_HOT_LEAVES=1
b() { cd $R/$1; find $R/$1/build -delete 2>/dev/null; AVRA_MACHINE_STORE_DIR=$R/st AVRA_STD=$HOME/.avra/train/packages $B $PWD --time > $R/$2.log 2>&1; rc=$?; x=$(find $R/$1/build -type f -perm +111 | head -1); echo "$1 $2: rc $rc, binary $(cksum < $x | cut -d' ' -f1); $(grep -E 'the whole|worked out' $R/$2.log | cut -c1-120 | tr '\n' ' ')"; }
edit() { echo "println(\"more \${4 + 37}\")" >> $R/small/src/main.av; b small "$1"; }
echo "builder ${B##*/}"; hold $S; b packed packed; b small first; mv $R/packed $R/away; mkdir $R/z; cp -Rc $R/st $R/small $R/z
for look in 1 0 1; do LOOK=$look TOOLS=0 SAID=$R/said SPARE=600000000 COPY=5000000 sh $L/alone/run.sh x $S >/dev/null 2>&1; grep -E '^(MARKED|PLAN|CAME|NOT)' $R/said | cut -c1-230; find $R/said -delete; done
b small after; edit edited
let_go; find $R/st $R/small -delete; cp -Rc $R/z/st $R/st; cp -Rc $R/z/small $R/small; hold $S; edit "edited, uncompacted"
let_go; trap - EXIT; find $R -delete
