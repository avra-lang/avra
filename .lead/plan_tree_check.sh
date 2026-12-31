#!/bin/sh
# Holds .lead/plan_tree.html publishable: its script parses, and every node of T is [title, status, note, children].
f="$(dirname "$0")/plan_tree.html"
js="${TMPDIR:-/tmp}/plan_tree_check.$$.js"
awk '/<script>/{s=1;next}/<\/script>/{s=0}s' "$f" > "$js" || exit 1
node --check "$js" || { echo "plan tree: the script does not parse"; exit 1; }
node -e '
const src = require("fs").readFileSync(process.argv[1], "utf8");
const T = new Function(src.replace(/^\{/, "").replace(/\}\s*$/, "").split(/\n(?:function |const tree)/)[0] + "; return T;")();
let n = 0, bad = [];
const walk = (x, path) => {
  n++;
  const ok = Array.isArray(x) && x.length === 4 && typeof x[0] === "string" && "dwtf".includes(x[1]) && x[1].length === 1 && typeof x[2] === "string" && Array.isArray(x[3]);
  if (!ok) { bad.push(path); return; }
  x[3].forEach((c, i) => walk(c, path + "/" + i));
};
walk(T, "T");
if (bad.length) { console.log("plan tree: malformed nodes at " + bad.join(", ")); process.exit(1); }
console.log("plan tree: " + n + " nodes, well formed");
' "$js"
s=$?
find "$js" -delete
exit $s
