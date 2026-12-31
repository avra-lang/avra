cd ~/.avra/meta-lane/fm; git init -q .; git -C $G archive HEAD packages/std-engine/src packages/std-native/src packages/std-engine/avra.toml packages/std-native/avra.toml | tar -x; git add -A
for n in 04-raw-pointers-ride 05-found-as-it-was-moved-nothing 06-a-frontiers-age-by-the-wall-clock; do
  git apply $P/$n.patch || { echo "no $n"; break; }
  git add -N .; $B fmt --write $(git diff --name-only) 2>&1 | tail -1; git diff > ../$n.new; git diff --stat | tail -1; git add -A
done
