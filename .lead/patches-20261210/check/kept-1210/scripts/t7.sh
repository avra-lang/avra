export AVRA_CWD=$W; df -m ~ | tail -1 | cut -c1-60
export A=$W/packages/avra3/build/avra3 F=$W/packages/std-avra/src/idioms.av
s=$(date +%s); timeout 2700 $R/shared-builder $W/packages/avra3 > $R/t7-build.log 2>&1; r=$?; echo "build $r $(($(date +%s)-s)) s"; [ $r = 0 ] || { grep -vE '^\[|^Q ' $R/t7-build.log | head -120 | cut -c1-400; exit 4; }
c() { /usr/bin/time -l timeout 900 env AVRA_ENGINE_TRACE=1 $A check $W/packages/$2 --time > $R/t7-$1.log 2>&1; echo "== $1: $(grep -E 'files,|left out| real|Q let go' $R/t7-$1.log | tr '\n' ' ' | tr -s ' ') found $(grep -c '^Q found' $R/t7-$1.log) worked $(grep -c '^Q worked' $R/t7-$1.log) generators $(grep -c 'Q worked.*AvraGeneratorAsk.made' $R/t7-$1.log)"; }
top() { grep -E ' ms .* MB ' $R/t7-$1.log | sort -rn | head -16; echo "found first: $(grep -m6 '^Q found' $R/t7-$1.log | sed 's/.*[.:]//' | tr '\n' ' ')"; grep '^Q found' $R/t7-$1.log | sed 's/.*[.:]//' | sort | uniq -c | sort -rn | head -16; }
said() { grep -vE '^Q | ms .* MB |^  help|^\[| real|maximum|shared|unshared|page |swaps|block|messages|signals|switches|instructions|cycles|footprint|files,' $R/t7-$1.log | cut -c1-260 | head -${2:-25}; }
c first std-avra; top first; said first; c same std-avra
cp -p $F $R/t7-idioms.keep
printf '\nfn probe_gold() -> int { 1 }\n' >> $F; c add std-avra; top add
sed -i '' 's/fn probe_gold() -> int { 1 }/fn probe_gold() -> int { 2 }/' $F; c body std-avra; top body; c again std-avra
cp -p $R/t7-idioms.keep $F
for p in std-syntax std-engine std-ir std-cli std-process std-test std-io std-time std-path std-errors std-hash avra3; do c pkg-$p $p; said pkg-$p; done
df -m ~ | tail -1 | cut -c1-60
