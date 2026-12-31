#!/bin/sh
# law.sh <compiler>: one library body edited, with a compaction before it and without, where a library file nothing reaches is refused
W=$HOME/.avra/warm-lane; C=${1:?}; L=$W/law; O=$HOME/.avra/warm-logs/law; mkdir -p $L/bin $O
[ -d $L/packages ] || cp -Rc $W/land/packages $L/packages; [ -d $L/small ] || cp -Rc $W/small $L/small
echo 'export fn ( { ] oops' > $L/packages/std-text/src/broken.av
F=$L/packages/std-text/src/text.av; [ -f $F ] || F=$(grep -l 'is_absolute(name) ||' $L/packages/std-path/src/*.av | head -1); cp -p $W/land/packages/${F#$L/packages/} $F
for arm in without with; do
  find $L/store-$arm -delete 2>/dev/null; mkdir -p $L/store-$arm
  if [ $arm = with ]; then printf '#!/bin/sh\nexec /usr/bin/nice "$@"\n' > $L/bin/nice; else printf '#!/bin/sh\nexit 0\n' > $L/bin/nice; fi; chmod +x $L/bin/nice
  run() { ( cd $L/small && env PATH="$L/bin:$PATH" AVRA_ENGINE_TRACE=1 AVRA_MACHINE_STORE_DIR=$L/store-$arm AVRA_STD=$L/packages AVRA_WORK_AHEAD_CORES=4 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib $C $L/small ) > $O/$arm-$1.log 2>&1; r=$?
    echo "$arm compaction, $1: rc $r, pieces $(grep -c 'Q worked.*AvraPackage.piece ' $O/$arm-$1.log), floor_parts $(grep -c 'Q worked.*floor_parts' $O/$arm-$1.log), all $(grep -c '^Q worked' $O/$arm-$1.log), program_refused $(awk '/Q worked.*program_refused/{print int($4/1000)"ms"}' $O/$arm-$1.log)"; }
  run first; sleep 12; du -sm $L/store-$arm | cut -f1; find $L/store-$arm -name 'job.log' -exec head -3 {} \;
  run nothing; sleep 2
  perl -pi -e 's/return null \}$/return null \}\n    if s == "zz" { return null }/ if $. == 107' $F; run body; cp -p $W/land/packages/${F#$L/packages/} $F
done
