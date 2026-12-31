for a in "0 1 1" "0 0 1" "1 1 1" "2 1 1" "3 1 1" "4 1 1" "5 1 1" "6 1 1" "0 1 2" "3 1 2"; do for k in 1 2 3; do ./far $a 2>/dev/null; done | sort | uniq -c; done
