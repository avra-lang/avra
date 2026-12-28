# judge.sh <log>: green only where each of the three bare systems says it stood and built, ran and refused all it was asked
awk '
function told() { if (n == "") return; ok = built == 8 && same == 4 && hi == 2 && wares == 2 && again && refused && whole == 2 && bare && !wrong
  printf "%s %s: built %d of 8, as expected %d of 4, hi %d of 2, wares %d of 2, edited %d, C refused %d, stores whole %d of 2, no compiler there %d, wrong %d\n", ok ? "GREEN" : "RED", n, built, same, hi, wares, again, refused, whole, bare, wrong; good += ok; n = "" }
/^=== / { told(); n = $0; sub(/^=== /, "", n); built = same = hi = wares = again = refused = whole = bare = wrong = 0; stood++ }
/^   installed 0; .*here: \[\]/ { bare = 1 }
/: built in / { built++ } /^   [a-z_]+ (dev|whole): built .*, as expected: / { same++ }
/^   hi (dev|whole): built .* ran 0: hi / { hi++ } /^   wares (dev|whole): built .* ran 0: ./ { wares++ }
/^   hi edited: 0 again/ { again = 1 } /^   a package with C: [1-9].*n.c. of .hi. is C and no C compiler stands here/ { refused = 1 }
/ 0 kept blobs are not what they are named by; 0 records kept frontiers reach lie nowhere/ { whole++ }
/NOT AS EXPECTED|: BUILD |did not ship/ { wrong++ }
END { told(); printf "%d systems stood of 3, %d green\n", stood, good; exit !(stood == 3 && good == 3) }' "${1:?a log}"
