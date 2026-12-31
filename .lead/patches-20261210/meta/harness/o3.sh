sh mut8b.sh
sed -n 1,9p mut8b.sh >/dev/null
SPECS=src/tests/store_spec.av sh spect8.sh 2>&1 | tail -3
