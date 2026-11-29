#!/bin/sh
set -u
make try >/dev/null 2>&1 || { echo "TRY failed"; exit 1; }
./avra-try test packages/std-avrac > /tmp/suite-tp.log 2>&1; echo "TP2 suite rc=$?"
grep -nE "tests passed|STOPPED|✗|text_pattern|template_gaps" /tmp/suite-tp.log | tail -15
grep -n "STOPPED" -B12 /tmp/suite-tp.log | head -30
