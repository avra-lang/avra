# run.sh <tree> <store>: the tool, a program of the shared builder's, told in SAID
export STORE=${2:?} SAID=${SAID:?} SPARE=${SPARE:?} COPY=${COPY:?}
/usr/bin/time -l ${ALONE:-$HOME/.avra/meta-lane/alone/prog/build/alone} 2> $SAID.time; rc=$?
grep -vE '^ +[0-9]+  [a-z]' $SAID.time; awk '/peak memory footprint/{print "HELD " int($1/1e6) " MB"} /maximum resident/{print "RESIDENT, mapped files too " int($1/1e6) " MB"} / real /{print "TOOK " $1 " s"}' $SAID.time; exit $rc
