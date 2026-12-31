# the harness, its parts and its logs copied beside the patches
H=~/projects/tristanMatthias/avra/.lead/patches-20261210/meta/harness; cd ~/.avra/meta-lane || exit 1
for f in *.sh *.pl *.log gen_*.c; do cp $f $H/; done
for f in open/*.c open/*.sh open/*.pl open/*.log; do [ -f $f ] && cp $f $H/open/; done
cp race/src/main.av $H/race/; for p in min/*/; do n=$(basename $p); cp $p/src/main.av $H/min/$n.av; done
mkdir -p $H/03b-first; cp 03b-first/* $H/03b-first/; du -sm $H
