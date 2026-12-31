# table.sh <dir> <most>: each leaf file under each rule
cd $HOME/.avra/work-lane/obj
p() { ./policy $1 $2 $3 $4 $5 0 1 | sed -E 's/ \| parse.*leaves/ | leaves/'; }
p $1 $2 hot.bc -1 2; p $1 $2 hot.bc -1 2; p $1 $2 bare.bc -1 2; p $1 $2 small.bc -1 2
for n in 0 20 40; do p $1 $2 hot.bc $n 2; p $1 $2 small.bc $n 2; done
p $1 $2 none -1 2; p $1 $2 small.bc 20 1; p $1 $2 none -1 1
