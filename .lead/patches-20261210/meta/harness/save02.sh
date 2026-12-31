cd /Users/tristan/projects/tristanMatthias/avra-lane-meta
out=../avra/.lead/patches-20261210/meta/02-index-in-tiers.patch
t=$HOME/.avra/meta-lane/d; mkdir -p $t/a/packages/std-engine $t/b/packages/std-engine
find $t/a/packages/std-engine/src $t/b/packages/std-engine/src -delete 2>/dev/null
cp -R $HOME/.avra/meta-lane/base/std-engine-src $t/a/packages/std-engine/src; cp -R packages/std-engine/src $t/b/packages/std-engine/src
(cd $t; git diff --no-index --no-prefix a b) | sed -E 's#^diff --git a/a/#diff --git a/#' > $out; grep -E "^(diff|---|\+\+\+)" $out; wc -l $out
