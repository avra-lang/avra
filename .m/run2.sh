set -u
hashes() {
    : > /tmp/h.$1
    while read -r d; do
        rm -rf "$d/.avra-cache"
        AVRA_QTRACE=1 timeout 60 build/avra-try build "$d" 2> /tmp/q > /dev/null
        grep -P '^Q\tcode\t' /tmp/q | cut -f3,4 | sort -u | sed "s|^|$d\t|" >> /tmp/h.$1
    done < .m/sample.txt
    echo "$1: $(cut -f1 /tmp/h.$1 | sort -u | wc -l) tests hashed, $(wc -l < /tmp/h.$1) target lines"
}
echo "== 6d (004a2ca8) + probe"; make try > /tmp/t1 2>&1 || { tail -20 /tmp/t1; exit 70; }; hashes d6
git apply -R .m/probe.patch && git apply .m/to-program.patch && git apply .m/probe.patch || { echo "patches failed"; exit 1; }
echo "== program (be80fcec) + probe"; make try > /tmp/t2 2>&1 || { tail -20 /tmp/t2; exit 70; }; hashes pg
echo "== per test: unchanged = every target's hash equal in both"
awk -F'\t' 'FNR==NR { a[$1"\t"$2]=$3; t[$1]=1; next } { k=$1"\t"$2; u[$1]=1; if (!(k in a) || a[k]!=$3) diff[$1]=1 } END { for (x in a) { split(x,p,"\t"); } n=0; s=0; for (d in u) if (d in t) { n++; if (!(d in diff)) s++ } print "tests in both", n, "unchanged", s }' /tmp/h.d6 /tmp/h.pg
awk -F'\t' 'FNR==NR { a[$1"\t"$2]=$3; next } { k=$1"\t"$2; if (k in a) { n++; if (a[k]==$3) s++ } } END { print "targets in both", n, "same hash", s }' /tmp/h.d6 /tmp/h.pg
awk -F'\t' 'FNR==NR { a[$1"\t"$2]=$3; next } { k=$1"\t"$2; if (k in a && a[k]!=$3) c[$2]++ } END { for (x in c) print c[x], x }' /tmp/h.d6 /tmp/h.pg | sort -nr | head -15
