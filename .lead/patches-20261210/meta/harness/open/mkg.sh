# g.c made from the store's C and the parts of 03b, then the attack built over it
cd ~/.avra/meta-lane || exit 1
perl gen.pl wt3a/packages/std-engine/src/c/std_engine_store.c open/g.c || exit 1
cd open || exit 1
# the older attack, its tiers looked for in the first generation
perl -0pe 's/#include SRC\n//; s/%s\/tiers"/%s\/g1\/tiers"/g; s/%s\/tiers\//%s\/g1\/tiers\//g; s/ Store\*s=avra_engine_store_open\(D\); avra_engine_store_sweeping\(s\); avra_engine_store_close\(s\); ok\("and a sweep lets it go"[^;]*;//' att.c > attg.c
clang -Wall -Wextra -Wno-unused-function -O2 -DSRC='"g.c"' gena.c -o gena
