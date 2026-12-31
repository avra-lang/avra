export AVRA_CWD=$W; n=$(basename $W); df -m ~ | tail -1 | cut -c1-60
s=$(date +%s); timeout 2700 $R/shared-builder $W/packages/avra3 --time > $R/chk-$n.log 2>&1; r=$?; echo "build $r $(($(date +%s)-s)) s"
[ $r = 0 ] && cksum $W/packages/avra3/build/avra3
grep -vE '^\[|^Q ' $R/chk-$n.log | head -150 | cut -c1-400; df -m ~ | tail -1 | cut -c1-60
