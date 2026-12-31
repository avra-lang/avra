P=/Users/tristan/projects/tristanMatthias/avra/.lead/patches-20261210
cd ~/.avra/check-lane/t-next || exit 1
for g in $P/par/08-nothing-for-nobody.patch $P/warm/next-slice.patch $P/warm/next-slice-names-and-recorder.patch $P/check/01-*.patch $P/check/02-*.patch $P/check/03-*.patch $P/check/03b*.patch $P/check/04-*.patch $P/check/05-*.patch $P/check/06-*.patch $P/check/07-*.patch; do
 if git apply -p1 --exclude='tools/*' $g 2>/dev/null; then echo "ok $(basename $g)"; else echo "== $(basename $g)"; patch -p1 -N --no-backup-if-mismatch < $g 2>&1 | grep -iE 'fail|rej|^patching' | grep -B1 -iE 'fail|rej'; fi
 git add -A; git commit -qm "$(basename $g)"
done; find . -name '*.rej'
