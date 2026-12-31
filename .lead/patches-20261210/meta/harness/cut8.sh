# 08, as `t8` stands over the train's head: every file of std-engine and avra3 that differs
cd ~/.avra/meta-lane; T=$HOME/.avra/train; O=$HOME/projects/tristanMatthias/avra/.lead/patches-20261210/meta/${1:-08-a-compaction-beside-builds.patch}
for f in $(cd t8; find packages/std-engine/src packages/avra3/src -type f ! -name '*.orig' ! -name '*.n' ! -name '.DS_Store'); do [ -f $T/$f ] || { diff -u --label /dev/null --label b/$f /dev/null t8/$f; continue; }; cmp -s t8/$f $T/$f || diff -u --label a/$f --label b/$f $T/$f t8/$f; done > $O; grep -c '^+++' $O
