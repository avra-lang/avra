#!/bin/sh
set -u
sh tools/store_fuzz_regressions.sh --laid || exit 1
sh tools/store_fuzz_regressions.sh 3
echo "REGRESS3 rc=$?"
