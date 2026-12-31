# t5 keeps two programs; the sweep lets go of the files only one reached, then every file of the store goes; each time t5
# builds both again, and each with a line edited, beside the same edit over the store whole
L=$HOME/.avra/meta-lane; B=${B:-$HOME/.avra/warm-lane/t5.bin}; R=$L/rides/fg; S=$R/st/engine3
mkdir -p $R/st; find $R -mindepth 1 -delete; mkdir -p $R/st; for p in small packed; do cp -Rc $L/rides/$p $R/$p; find $R/$p/build $R/$p/.avra-cache -delete 2>/dev/null; done
. $L/alone/held.sh; trap let_go EXIT
export LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_CXX_RUNTIME=c++ AVRA_WORK_AHEAD_CORES=1 AVRA_HOT_LEAVES=1 TMPDIR=/tmp
aside() { for i in $(seq 50); do lsof $S/standing >/dev/null 2>&1 || return; sleep 0.2; done; echo "still held"; }
b() { cd $R/$1; find $R/$1/build -delete 2>/dev/null; AVRA_MACHINE_STORE_DIR=$R/st AVRA_STD=$HOME/.avra/train/packages $B $PWD --time > $R/$2.log 2>&1; rc=$?; x=$(find $R/$1/build -type f -perm +111 | head -1); echo "$1 $2: rc $rc, binary $(cksum < $x | cut -d' ' -f1), says $($x 2>&1 | cksum | cut -d' ' -f1); $(grep -E "the whole" "$R/$2.log" | cut -c1-120)"; aside; }
src() { find $R/$1/src -name main.av | head -1; }
edit() { for p in small packed; do echo "println(\"more ${p} \${4 + 37}\")" >> $(src $p); b $p "edited, $1"; done; }
back() { let_go; find $R/st $R/small $R/packed -delete; cp -Rc $R/z/st $R/st; cp -Rc $R/z/small $R/small; cp -Rc $R/z/packed $R/packed; hold $S; }
hold $S; b packed first; b small first; mkdir $R/z; cp -Rc $R/st $R/small $R/packed $R/z
edit whole; back
mv $R/packed $R/away; LOOK=1 FILES=go TOOLS=0 GOING=$R/going SAID=$R/said SPARE=0 COPY=0 sh $L/alone/run.sh x $S; grep -E '^(RECORDS|FILES|WENT|MARKED)' $R/said; mv $R/away $R/packed
edit swept; b packed "unmoved, swept"; back
echo "every file of its own let go: $(ls $S/blobs | wc -l)"; find $S/blobs -type f -delete
b packed "unmoved, no file"; edit "no file"; find $R -delete
