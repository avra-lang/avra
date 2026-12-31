L=$HOME/.avra/lead-logs/std-syntax
while kill -0 4609 2>/dev/null; do sleep 2; done
for s in reparse_spec layout_spec; do grep -q '^0 failed' $L-$s.av.log || { echo "03b NOT QUEUED: $s"; tail -30 $L-$s.av.log | cut -c1-600; exit 1; }; tail -3 $L-$s.av.log; done
a=std-avra/src/tests; set -- $a/cut_spec.av $a/package_spec.av $a/idioms_spec.av $a/items_spec.av $a/types_spec.av $a/generated_spec.av $a/code_hash_spec.av $a/declarations_spec.av $a/asks_spec.av $a/specs_spec.av $a/tested_spec.av $a/heads_adversarial_spec.av $a/packages_spec.av $a/coverage_spec.av $a/reached_spec.av $a/returns_spec.av avra3/src/tests/baseline_spec.av avra3/src/tests/generators_spec.av std-syntax/src/tests/patterns_spec.av std-syntax/src/tests/lexicon_adversarial_spec.av
sh $HOME/.avra/check-lane/specs.sh $HOME/.avra/check-lane/gen "$@"
