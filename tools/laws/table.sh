#!/bin/sh
# THE LEDGER'S TABLES, MADE OF THE SWEEP'S ROWS: `.lead/LAWS.md` from "## Each law" down. A case in two files of rows is
# judged by the last file that names it, so a narrow rerun stands over the sweep it mends. A law owed is told with the task that
# holds it, tools/laws/owed.tsv, or with `nobody`.
#   sh tools/laws/table.sh <rows.tsv>...
set -eu
here=$(cd "$(dirname "$0")" && pwd)
awk -F'\t' -v laws="$here/laws.tsv" -v drops="$here/drop.tsv" -v rulings="$here/ruled.tsv" -v owing="$here/owed.tsv" '
    function cell(s) { gsub(/\|/, "\\|", s); return s }
    function verdict(checked, built, owes, words, law) {
        if (owes == "lacks") return "not run"
        if (law != "resolve.not_a_dependency" && words ~ /no package `@(std|x)\./) return "not run"
        if (built == 124) return "times out"
        if (built > 1) return "crashes"
        return built == 0 && checked == 0 ? "passes" : "refused"
    }
    BEGIN {
        while ((getline text < laws) > 0) { split(text, f, "\t"); says[f[1]] = f[2]; order[f[1]] = 1 }
        while ((getline text < drops) > 0) { split(text, f, "\t"); why[f[1]] = f[2] }
        while ((getline text < owing) > 0) { split(text, f, "\t"); holds[f[1]] = f[2] }
        while ((getline text < rulings) > 0) { split(text, f, "\t"); ruled[f[1]] = f[2]; law_said[f[1]] = f[3]; because[f[1]] = f[4] }
    }
    { row[$1] = $0 }
    END {
        for (c in row) {
            split(row[c], f, "\t")
            if (c ~ /^open:/ || c ~ /^wit:x\./) continue
            if (ruled[c] == "dropped") continue
            if (ruled[c] == "refuses") { if (f[7] == 1) right[c] = because[c]; else { wrong[c] = "it is taken, and " because[c]; bad++ } continue }
            if (f[2] == "prints" || f[2] == "traps") {
                if (f[3] != "-") { order[f[3]] = 1; freed[f[3]] = because[c] }
                prints++; if (f[9] != "same") { wrong[c] = f[9] == "-" ? (f[7] == 124 ? "times out" : f[11]) : "builds, and its print is " f[9] ": " f[11]; bad++ } continue }
            law = f[3]; order[law] = 1; v = verdict(f[5], f[7], f[2], f[11], law)
            if (f[2] == "warns" && v == "passes" && index("," f[6] ",", "," (c in law_said ? law_said[c] : law) ",")) v = "warned"
            n[law, v]++; total[law]++
            if (v != "refused" && v != "warned" && (!(law in shows) || c < shows[law])) shows[law] = c
        }
        split("crashes,not run,passes,refused,times out,warned", kinds, ",")
        sorted = "sort"
        for (law in order) {
            held = total[law] > 0 && n[law, "refused"] + n[law, "warned"] == total[law]
            if (!total[law] && law in freed && !(law in why)) why[law] = freed[law]
            v = law in why ? "DROP" : held ? "HAS" : "PORT"; count[v]++
            s = ""; for (i = 1; i <= 6; i++) if (n[law, kinds[i]]) s = s (s == "" ? "" : ", ") n[law, kinds[i]] " " kinds[i]
            line[law] = "| `" law "` | " v " | " (s == "" ? "no case" : s) " | " (v == "DROP" ? why[law] : v == "PORT" && law in shows ? "`" shows[law] "`, " (law in holds ? holds[law] : "nobody") : "") " | " cell(says[law]) " |"
        }
        print "## Each law\n\nDROP " count["DROP"] + 0 " HAS " count["HAS"] + 0 " PORT " count["PORT"] + 0 "; false " bad + 0 " of " prints + 0 "\n"
        print "| Law | Verdict | Cases | One that shows it, or why | What it says |\n|---|---|---|---|---|"
        fflush(); for (law in line) print line[law] | sorted; close(sorted)
        print "\n## What it refuses and should build\n"
        print "| Case | What avra3 does |\n|---|---|"
        fflush(); for (c in wrong) print "| `" c "` | " cell(substr(wrong[c], 1, 200)) " |" | sorted; close(sorted)
        print "\n## What it rightly refuses, though the old compiler built it\n\n| Case | Why |\n|---|---|"
        fflush(); for (c in right) print "| `" c "` | " cell(right[c]) " |" | sorted; close(sorted)
    }' "$@"
