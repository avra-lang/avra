cd ~/.avra/meta-lane; S=wt5/packages/std-engine/src
r() { SPECS=$1 timeout 100 sh ~/.avra/xk/light.sh 90 sh spec5.sh 2>&1 | grep -v '^avra2: [0-9]' | grep -E 'got|want|passed|FAIL|error|-->|LIGHT' | cut -c1-260; }
r src/tests/compaction_spec.av; r src/tests/laid_spec.av
sed -i '' 's/keeper\.kept_ms > BOOT_CLOCK_END && //' $S/frontier.av; echo "-- without"; r src/tests/compaction_spec.av; cp f06.av $S/frontier.av
G=~/projects/tristanMatthias/avra; P=$G/.lead/patches-20261210/meta
: > 06.p; for f in frontier.av tests/compaction_spec.av; do b=$([ $f = frontier.av ] && echo f05.av || echo base5/packages/std-engine/src/$f); diff -u $b $S/$f | sed "1s#.*#--- a/packages/std-engine/src/$f#;2s#.*#+++ b/packages/std-engine/src/$f#" >> 06.p; done; mv 06.p $P/06-a-frontiers-age-by-the-wall-clock.patch
