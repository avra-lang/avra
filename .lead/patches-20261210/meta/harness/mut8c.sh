# each change to 08 undone alone: the cases that fail
L=$HOME/.avra/meta-lane; cd $L; sed 's#meta-lane/t8#meta-lane/tm8#g' spect8.sh > spectm8.sh
F=packages/std-engine/src
one() { mkdir -p tm8; cp -Rc t8/. tm8/; echo "#### $1"; perl -0pi -e "$3" tm8/$2; cmp -s tm8/$2 t8/$2 && echo NOT_CHANGED; for s in store; do SPECS=src/tests/${s}_spec.av sh spectm8.sh 2>&1 | grep -E '^error|FAIL|got =|failed,' | cut -c1-230; done; cp -c t8/$2 tm8/$2.n; mv tm8/$2.n tm8/$2; }
one "half dead before it goes" $F/c/std_engine_store.c 's/DEAD_SHARE = 4/DEAD_SHARE = 2/'
one "any dead goes" $F/c/std_engine_store.c 's/DEAD_SHARE = 4/DEAD_SHARE = 1000/'
one "index never made small" $F/c/std_engine_store.c 's/    tiers_anew\(s\);\n    s->sweeping = 0/    s->sweeping = 0/'
one "index never read again" $F/c/std_engine_store.c 's/        index_read_again\(s\);\n//'
