#!/bin/sh
# law.sh <avra3> <out dir> <n>: the program of n and of 2n definitions built cold, then after each kind of edit, each over a
# store of its own on one core; the engine's record of each build kept as <out>/<n>/<kind>.work
A=${1:?}; O=${2:?}; N=${3:?}; W=$HOME/.avra/work-lane
export AVRA_STD=$W/tree/packages AVRA_CXX_RUNTIME=c++ AVRA_SYS_SEARCH=/opt/homebrew/lib AVRA_HOT_LEAVES=1 LLVM_PREFIX=/opt/homebrew/opt/llvm AVRA_WORK_AHEAD_CORES=1
for n in $N $((2*N)); do
  d=$O/$n; mkdir -p $d/store; sh $W/generate.sh $d/p $n; export AVRA_MACHINE_STORE_DIR=$d/store
  f=$d/p/src/group0/part3.av; cp $f $d/part3
  built() { "$A" $d/p 2> $d/$1.err > $d/$1.out; r=$?; cp $d/p/build/last-build.work $d/$1.work; [ $r = 0 ] || { echo "$n $1 DID NOT BUILD"; grep -v '^Q ' $d/$1.err | head -5; }; find $d -name "$1.err" -size +200k -delete; }
  edit() { perl -0pe "$2" $d/part3 > $f; cmp -s $f $d/part3 && echo "$1 edits nothing"; built $1; cp $d/part3 $f; built $1-back; }
  built cold; built nothing
  edit comment 's{\z}{// a note\n}'
  edit leaf-body 's{side: 3,}{side: 33,}'
  edit called-body 's{(fn f35.*?)\.length \+}{$1.length + 1 +}'
  edit signature 's{(fn f35<T>\(xs: List<T>)\)}{$1, more: int = 0)}'
  edit fn-at-end 's{\z}{\nfn extra() -> int { 5 }\n}'
  edit fn-in-middle 's{(fn f35)}{fn extra() -> int { 5 }\n\n$1}'
  edit field 's{name: string \}\n}{name: string, more: int = 0 \}\n}'
done
$W/judge/build/judge $O $N
