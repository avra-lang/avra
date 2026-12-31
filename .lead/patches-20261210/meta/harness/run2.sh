cd ~/.avra/meta-lane/rt; for n in 0 4 8 12 16; do ./t_mix $n 2>&1 | tail -2; find s -mindepth 1 -delete; done
