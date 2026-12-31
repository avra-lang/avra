i=0; while [ $i -lt 600 ]; do ./t_beside $i $((i+50)) 2500 2>&1 | tail -2; i=$((i+50)); done
