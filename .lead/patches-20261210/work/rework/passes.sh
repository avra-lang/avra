# passes.sh <where> <program> [args]: a counted program run in three passes, each telling apart only what the last still suspects
at=$1; shift; find $(dirname $at) -name "$(basename $at).*" -delete
pass() { n=$1; s=$2; of=$3; shift 3; [ -n "$BEFORE" ] && sh -c "$BEFORE"; AVRA_REWORK=$at.raw AVRA_REWORK_STEPS=$s AVRA_REWORK_OF=$of AVRA_REWORK_FOR=${FOR:-120} "$@" || exit 1; big=$(ls -S $at.raw.* | head -1); mv $big $at.$n; find $(dirname $at) -name "$(basename $at).raw.*" -delete; }
pass 1 0 "" "$@" > /dev/null; pass 2 16 $at.1 "$@" > /dev/null; pass 3 -1 $at.2 "$@"
