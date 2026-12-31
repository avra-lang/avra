# worked.sh <compiler> <name> <program>: a cold build of a small program on one core: instructions, seconds, memory of the compiler
W=$HOME/.avra/work-lane; d=$W/obj/w_$2_$3; mkdir -p $d/store $d/p/src; s=$W/$3; [ -d $s ] || s=$HOME/.avra/$3; cp $s/avra.toml $d/p/; cp $s/src/main.av $d/p/src/
export AVRA_STD=$W/comp9/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_MACHINE_STORE_DIR=$d/store AVRA_WORK_AHEAD_CORES=1
for r in 1 2; do find $d/store $d/p/build -type f -delete 2>/dev/null; /usr/bin/time -l "$1" $d/p > $d/said 2>&1 || { echo "WRONG $2 $3: not built"; exit 1; }; echo "$2 $3 rc $? $(awk '/ real /{print $1" s"} /instructions retired/{print $1/1e9" G instr"} /maximum resident/{print $1/1048576" MB"}' $d/said | tr '\n' ' ') $(shasum $d/p/build/* 2>/dev/null | head -1 | cut -c1-12)"; done
find $d -type f -delete
