# tools at each level: the units of the tool that writes Avra's parser grabbed as they are compiled, made again at levels 0, 1 and 2, linked, and the tool run on the asks a build hands it
W=$HOME/.avra/work-lane; O=$W/obj; d=$O/b; cd $O; wrong() { echo "WRONG: $1"; touch $d/asks/stop $d/units/stop; find $d/store -type f -delete; exit 1; }
mkdir -p $d; find $d -type f -delete; mkdir -p $d/store $d/tool/src $d/p/src $d/tmp/avra-units $d/units $d/asks $d/run
c=$W/comp8/packages/avra3/.avra-cache/tool/6c38fc7fa1180554825313c43396f30c; cp $c/avra.toml $d/tool/; cp $c/src/main.av $d/tool/src/
printf '[package]\nname = "p"\nversion = "0.0.1"\n\n[bin]\nname = "p"\npath = "src/main.av"\n' > $d/p/avra.toml; printf 'use @std.avra.avra.{AVRA}\n\nprintln("${AVRA.lexicon.names.length}")\n' > $d/p/src/main.av
export AVRA_STD=$W/comp9/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_WORK_AHEAD_CORES=1 AVRA_MACHINE_STORE_DIR=$d/store B=$HOME/.avra/shared-builder
perl asks.pl $d $d/asks & perl grab.pl $d/tmp/avra-units $d/units 0.0002 &
TMPDIR=$d/tmp AVRA_IN_TOOL=1 AVRA_CWD=$d/tool $B $d/tool > $d/tool.log 2>&1 || { tail -5 $d/tool.log; wrong "the tool does not build"; }
touch $d/units/stop; sleep 0.3; echo "$(wc -l < $d/tool/build/avra-tool.units 2>/dev/null) units, $(ls $d/units/*.bc | wc -l) modules"
TMPDIR=$d/tmp AVRA_CWD=$d/p $B $d/p > $d/p.log 2>&1 || { tail -5 $d/p.log; wrong "the program that asks it does not build"; }
touch $d/asks/stop; ls -la $d/asks | cut -c24-; [ -s $d/asks/line ] || wrong "no link line"
sh $O/levels.sh; find $d/store -type f -delete
