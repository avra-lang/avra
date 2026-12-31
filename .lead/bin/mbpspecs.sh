#!/bin/sh
# mbpspecs.sh <tree> <package/src/tests/spec.av>...: leadspecs.sh's counterpart on the MBP, for specs run by avra2: any tree, a git worktree or not. Its sources alone are laid there,
# OWN=1: over a store kept for the questions this tree declares, for a tree that adds, drops or changes one: the last run before READY (MEANING 174)
# in a directory of the tree's own; each spec is ended past SECS (600) or MB (7000), two run at a time there at most; its words come back to lead-logs/mbp and its status is kept:
# 0 green, 1 a spec is red, 70 no slot or no disk there, 74 the MBP was not reached. Takes no lock of this Mac's. Not for avra3: no build of it may open the store there yet.
T=$(cd "${1:?}" && pwd -P) || exit 9; shift; [ $# -gt 0 ] || { echo "no spec named"; exit 9; }; H=${MBP_HOST:-100.81.15.12}; N=$(basename "$T")-$(printf %s "$T" | shasum | cut -c1-6)
L=$HOME/.avra/lead-logs/mbp/$N; mkdir -p "$L"; for s in "$@"; do [ -f "$T/packages/$s" ] || { echo "no spec $s in $T/packages"; exit 9; }; done
# one at a time a tree: the next would lay other sources under a spec that runs
[ -n "$MBP_TREE_HELD" ] || MBP_TREE_HELD=1 exec lockf -k -t 7200 "$L/lock" sh "$0" "$T" "$@"
S="ssh -o ConnectTimeout=10 -o ServerAliveInterval=15 -o ServerAliveCountMax=8"; D=avra-runs/specs
# a tree not laid yet begins as a clone of the one laid last, so it costs the disk its differences alone; what is equal is found by its octets then
C=; $S $H "cd $D 2>/dev/null || exit 0; [ -d $N/packages ] && exit 0; b=\$(ls -dt *-[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]/packages 2>/dev/null | head -1); [ -n \"\$b\" ] || exit 0; b=\${b%/packages}; mkdir -p $N.laid && cp -Rc \$b/packages \$b/runtime $N.laid/; find $N.laid/packages -mindepth 2 -maxdepth 2 -name build -print | while read d; do find \$d -delete; done; mv $N.laid $N && exit 3"; [ $? = 3 ] && C=-c
$S $H "mkdir -p $D/$N" && rsync -a -e "$S" "$HOME/.avra/mbpspecs.remote.sh" "$HOME/.avra/xk/capped.sh" "$HOME/.avra/xk/said.sh" $H:$D/ &&
  rsync -a $C --delete --exclude '/packages/*/build/' --exclude .avra-cache --exclude .DS_Store --exclude /build --exclude /logs --include '/packages/***' --include '/runtime/***' --include /avra.toml --exclude '/*' -e "$S" "$T/" "$H:$D/$N/" || { echo "MBPSPECS NOT REACHED"; exit 74; }
$S $H "OWN=${OWN:-} caffeinate -i sh $D/mbpspecs.remote.sh $N ${SECS:-600} ${MB:-7000} $*"; r=$?
rsync -a -e "$S" "$H:$D/$N/logs/" "$L/" 2>/dev/null; echo "its logs: $L"; [ $r = 255 ] && { echo "MBPSPECS NOT REACHED"; r=74; }; exit $r
