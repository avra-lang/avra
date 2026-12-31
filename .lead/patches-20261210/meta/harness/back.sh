# on a small store: two tools' frontiers let go of by hand, one tree gone; the tool takes back the one whose tree stands
L=$HOME/.avra/meta-lane; find $L/rides/stc -delete 2>/dev/null; cp -Rc $L/rides/st $L/rides/stc; S=$L/rides/stc/engine3; B=$L/alone/prog/build/alone
export LISTED=$L/rides/listed GOING=$L/rides/going SPARE=0 COPY=0 LOOK=1 STORE=$S SAID=$L/rides/back.said
for step in "1 say" "back say" "0 say"; do set -- $step; ls $S/blobs > $LISTED; find $SAID -delete 2>/dev/null; TOOLS=$1 FILES=$2 $B; echo "== TOOLS=$1"; grep -E '^(TOOLS|roots|FILES|NOT)' $SAID; grep -c '^FRONTIER.*/tool/' $SAID; done
