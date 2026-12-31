
a=std-avra/src/tests; set -- $a/generated_spec.av $a/package_spec.av $a/cut_spec.av $a/idioms_spec.av $a/items_spec.av $a/types_spec.av $a/code_hash_spec.av $a/declarations_spec.av $a/asks_spec.av $a/specs_spec.av $a/tested_spec.av $a/heads_adversarial_spec.av $a/packages_spec.av $a/coverage_spec.av $a/reached_spec.av $a/returns_spec.av avra3/src/tests/baseline_spec.av avra3/src/tests/generators_spec.av std-syntax/src/tests/patterns_spec.av std-syntax/src/tests/lexicon_adversarial_spec.av
sh $HOME/.avra/check-lane/specs.sh $HOME/.avra/check-lane/t-next "$@"
