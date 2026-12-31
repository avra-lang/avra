#!/bin/sh
# HOW MANY PROGRAMS THE COMPILER JUDGES RIGHT, COUNTED FROM THE SWEEP'S ROWS: the one count a figure is told from. What a case owes
# is what the sweep wrote beside it, the rulings of tools/laws/ruled.tsv among them. The figures, then the names under each, with the task
# that holds it: an open case is named by its task, any other is held by the task tools/laws/owed.tsv gives its law.
#   sh tools/laws/count.sh <rows.tsv>
#   sh tools/laws/count.sh <rows.tsv> each    each case, how it is not right, and what was said of it, a tab between; the word `right` where it is
set -eu
holding=$(cd "$(dirname "$0")" && pwd)/owed.tsv
awk -F'\t' -v each="${2:-}" -v owing="$holding" '
    # the task that holds the case: its own name says it, or its law does
    function held(name) {
        if (name !~ /^open:/) return ($3 in holds) ? holds[$3] : "nobody"
        sub(/^open:/, "", name); sub(/\.[^.]*$/, "", name); return name
    }
    # a refusal told in a file of tests/, which no build of the program reads: a check alone owes it
    BEGIN { in_tests = "^[^:]*/tests/[^:]*:[0-9]+:"; while ((getline text < owing) > 0) { split(text, f, "\t"); holds[f[1]] = f[2] } }
    function told(kind) { wrong[$1] = 1; if (each != "") print $1 "\t" kind "\t" $11; list[kind] = list[kind] "\n  " $1 "  " held($1) (kind == "good" ? "  " $11 : "  " $3); n[kind]++ }
    { owed[$2]++; at[NR] = $1 }
    $13 == "failed" { told("failed") }
    $2 == "lacks" { told("lacks"); next }
    $5 == 124 || $7 == 124 { told("late"); next }
    $2 == "refuses" { if ($7 == 0 && $5 == 0) told("through"); else { if ($12 == "other") told("else"); else if ($12 == "astray") told("astray"); else refused++; if ($5 == 0) told("built"); if ($7 == 0 && !($12 == "own" && $11 ~ in_tests)) told("taken") } next }
    $2 == "build" { if ($7 != 0) byBuild++; else told("unbuilt"); next }
    $2 == "warns" { if ($5 != 0 || $7 != 0) told("stopped"); else if ($6 $8 != "") warned++; else told("unsaid"); next }
    $9 == "same" { right++; next }
    { told("good") }
    END {
        if (each != "") { for (i = 1; i <= NR; i++) if (!wrong[at[i]]) print at[i] "\tright\t"; exit }
        printf "%d cases\n", NR
        printf "good programs: %d of %d right\n", right, owed["prints"] + owed["traps"]
        printf "programs with a mistake: %d of %d refused by their own law where they stand, %d by it at another line, %d for something else, %d let through\n", refused, owed["refuses"], n["astray"], n["else"], n["through"]
        printf "mistakes a check says nothing of, and a build refuses or dies at: %d\n", n["built"]
        printf "mistakes a check refuses, and a build takes: %d\n", n["taken"]
        printf "mistakes only a build can see: %d of %d refused by it\n", byBuild, owed["build"]
        printf "programs a warning is owed: %d of %d say one, %d are refused, %d say nothing\n", warned, owed["warns"], n["stopped"], n["unsaid"]
        printf "programs the compiler says it failed at, whatever they owe: %d\n", n["failed"]
        printf "out of time: %d; not whole: %d\n", n["late"], n["lacks"]
        print "\n== GOOD PROGRAMS NOT RIGHT" list["good"] "\n\n== REFUSED AT ANOTHER LINE" list["astray"] "\n\n== REFUSED FOR SOMETHING ELSE" list["else"] "\n\n== LET THROUGH" list["through"] "\n\n== REFUSED BY A BUILD ALONE" list["built"] "\n\n== REFUSED BY A CHECK ALONE" list["taken"] "\n\n== OWED BY A BUILD, AND LET THROUGH" list["unbuilt"]
        print "\n== THE COMPILER SAYS IT FAILED" list["failed"]
        print "\n== A WARNING OWED AND NOT SAID" list["unsaid"] "\n\n== A WARNING OWED AND THE PROGRAM REFUSED" list["stopped"] "\n\n== OUT OF TIME" list["late"] "\n\n== NOT WHOLE" list["lacks"]
    }' "${1:?the rows of a sweep}"
