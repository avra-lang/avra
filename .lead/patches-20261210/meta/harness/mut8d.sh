# each change to 08 undone alone: the cases that fail
L=$HOME/.avra/meta-lane; cd $L; sed 's#meta-lane/t8#meta-lane/tm8#g' spect8.sh > spectm8.sh
F=packages/std-engine/src
one() { mkdir -p tm8; cp -Rc t8/. tm8/; echo "#### $1"; perl -0pi -e "$3" tm8/$2; cmp -s tm8/$2 t8/$2 && echo NOT_CHANGED; for s in $SP; do SPECS=src/tests/${s}_spec.av sh spectm8.sh 2>&1 | grep -E '^error|FAIL|got =|failed,' | cut -c1-330; done; cp -c t8/$2 tm8/$2.n; mv tm8/$2.n tm8/$2; }
SP=beside
one "lease" $F/frontier.av 's/let _ = self\.store\.begun_from\(held\)/let _ = held/'
one "copy on reading" $F/c/std_engine_store.c 's/if \(!g->left \|\| s->sweeping\) return 1;/return 1;/'
one "file taken up" $F/c/std_engine_store.c 's/if \(!s->sweeping\) file_taken_up\(s, high, low\);//g; s/if \(!s->sweeping && at && at->written & 1\) return 0;//'
one "numbers" $F/c/std_engine_store.c 's/!number_held\(s, all\[i\]\); i\+\+/1; i++/'
SP=store
one "let go as it copies" $F/c/std_engine_store.c 's{paid = s->unpaid < s->copy_most \* COPIES_UNPAID}{paid = 1}'
one "small together" $F/c/std_engine_store.c 's/int few = small > SEGMENTS_MOST && segment_size\(g\) < SMALL;/int few = 0;/'
one "deadest first" $F/c/std_engine_store.c 's/    if \(s->leaves_count\) qsort[^\n]*\n//'
one "bound" $F/c/std_engine_store.c 's/live <= s->copy_most\) &&/live <= ((int64_t)1 << 40)) &&/'
SP=compaction
one "older layout" $F/frontier.av 's/= \[LAYOUT, "laid frontier "\]/= [LAYOUT]/'
one "strange rows" $F/frontier.av 's/if strange != null \{ self\.strange\.set/if false { self.strange.set/'
one "unread frontier" $F/frontier.av 's/\{ null \} else \{ 0 \}\n/{ 0 } else { 0 }\n/'
one "far less" $F/frontier.av 's/now \* FAR_LESS < before/false/'
