# each change to 08 undone alone: the cases that fail
L=$HOME/.avra/meta-lane; cd $L; sed 's#meta-lane/t8#meta-lane/tm8#g' spect8.sh > spectm8.sh
F=packages/std-engine/src
one() { mkdir -p tm8; cp -Rc t8/. tm8/; echo "#### $1"; perl -0pi -e "$3" tm8/$2; cmp -s tm8/$2 t8/$2 && echo NOT_CHANGED; for s in compaction store; do SPECS=src/tests/${s}_spec.av sh spectm8.sh 2>&1 | grep -E '^error|FAIL|got =|failed,' | cut -c1-230; done; cp -c t8/$2 tm8/$2.n; mv tm8/$2.n tm8/$2; }
one "the frontier taken up not held" $F/frontier.av 's/let _ = self\.store\.begun_from\(held\)/let _ = held/'
one "what is found in a leaving segment not copied" $F/c/std_engine_store.c 's/if \(!g->left \|\| s->sweeping\) return 1;/return 1;/'
one "a file not taken up again" $F/c/std_engine_store.c 's/if \(!s->sweeping\) file_taken_up\(s, high, low\);//; s/if \(!s->sweeping && at && at->written & 1\) return 0;//'
one "numbers not waited for" $F/c/std_engine_store.c 's/!number_held\(s, all\[i\]\); i\+\+/1; i++/'
