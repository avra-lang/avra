# leaf-edit.sh <compiler> <tree> <rounds>: one fn's text in the compiler's own leaf file edited and built, over the shared store, in a copy of the tree
B=${1:?}; T=$HOME/.avra/leaf-edit; n=${3:-4}; [ -e "$T" ] && find "$T" -delete; mkdir -p "$T"; cp -Rc "${2:?}/packages" "$2/runtime" "$T/" || exit 1
export LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 AVRA_WORK_AHEAD_CORES=4 AVRA_MACHINE_STORE_DIR=$HOME/.avra/shared-store AVRA_STD=$T/packages
s=$(date +%s); for r in $(seq 1 $n); do
  perl -pi -e "s/(stands nowhere)[ \\d]*\"/\$1 $s$r\"/" $T/packages/avra3/src/image.av; grep -q " $s$r\"" $T/packages/avra3/src/image.av || { echo "no edit"; exit 1; }
  sh $HOME/.avra/xk/capped.sh 300 6000 /usr/bin/time -l $B $T/packages/avra3 --time > $T/out 2>&1 || { tail -5 $T/out | cut -c1-200; exit 1; }
  awk -v t="leaf edit $r" '/ image$/{g=$1} / module_object$/{o=$1} / unit_object$/{u=$1} / the whole/{w=$1} /peak memory footprint/{m=$1/1e6} END{printf "%s: %.0f ms, image %.0f, module_object %.0f, unit_object %.0f, %.0f MB\n",t,w,g,o,u,m}' $T/out
done; cp $T/out $HOME/.avra/warm-logs/leaf-edit.last; find "$T" -delete
