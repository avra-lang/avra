L=$HOME/.avra/meta-lane; cd $L; sed 's#meta-lane/t8#meta-lane/tm8#g' spect8.sh > spectm8.sh
F=packages/std-engine/src
one() { mkdir -p tm8; cp -Rc t8/. tm8/; echo "#### $1"; perl -0pi -e "$3" tm8/$2; cmp -s tm8/$2 t8/$2 && echo NOT_CHANGED; for s in $SP; do SPECS=src/tests/${s}_spec.av sh spectm8.sh 2>&1 | grep -E '^error|FAIL|got =|failed,' | cut -c1-330; done; cp -c t8/$2 tm8/$2.n; mv tm8/$2.n tm8/$2; }
echo "#### 08 as it stands"; for s in compaction store; do SPECS=src/tests/${s}_spec.av sh spect8.sh 2>&1 | grep -E '^error|FAIL|got =|failed,' | cut -c1-330; done
SP=compaction
one "lease" $F/frontier.av 's/let _ = self\.store\.begun_from\(held\)/let _ = held/'
SP=store
one "bound" $F/c/std_engine_store.c 's/live <= s->copy_most\) &&/live <= ((int64_t)1 << 40)) &&/'
find $L/tm8 -delete
