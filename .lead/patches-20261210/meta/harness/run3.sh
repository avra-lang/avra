cd ~/.avra/meta-lane/rt; clang -O1 -w -o t_mix t_mix.c; for n in 0 4 8 12 16; do ./t_mix $n 2>/dev/null | tail -2; find s -mindepth 1 -delete; done
sh run.sh 2>/dev/null | grep -E '^0 of|bad|found|stand|finds|descr|whole'
