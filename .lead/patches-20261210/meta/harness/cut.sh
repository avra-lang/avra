# cut.sh <from tree> <to tree> <out>: the patch between them, over std-engine and avra3's source
cd ~/.avra/meta-lane; o=$3; ( for d in packages/std-engine/src packages/avra3/src; do diff -ruN $1/$d $2/$d; done ) | sed -E "s#^--- $1/([^	]*).*#--- a/\1#; s#^\+\+\+ $2/([^	]*).*#+++ b/\1#; /^diff -ruN/d" > $o; grep -c '^[+-]' $o
