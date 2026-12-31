C=/private/tmp/claude-502/s/605612139231/scratchpad/check-lane; i=0
while [ $i -lt 40 ]; do i=$((i+1)); sh $C/mt.sh 7000 $C/t7.log $C/t7.sh; grep -q 'under 3000 MB' $C/t7.log || break; sleep 240; done
echo "tries $i"; cut -c1-400 $C/t7.log | head -260
