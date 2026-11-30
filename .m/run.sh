set -u
hashes() {
    for p in std-avrac cli; do
        rm -rf .avra-cache packages/$p/.avra-cache
        AVRA_QTRACE=1 AVRA_SUITE_ALL=1 build/avra-try test --suite-only packages/$p 2> /tmp/q.$1.$p > /tmp/o.$1.$p; echo "$1 $p exit $?"
        grep -P '^Q\tcode\t' /tmp/q.$1.$p | sort -u > /tmp/h.$1.$p; echo "$1 $p $(wc -l < /tmp/h.$1.$p) code-hash lines"
    done
}
echo "== 6d (004a2ca8) + probe"
make try > /tmp/try1.log 2>&1 || { tail -20 /tmp/try1.log; exit 70; }
hashes d6
echo "== program (be80fcec) + probe"
git apply -R .m/probe.patch && git apply .m/to-program.patch && git apply .m/probe.patch || { echo "patches failed"; exit 1; }
make try > /tmp/try2.log 2>&1 || { tail -20 /tmp/try2.log; exit 70; }
hashes pg
for p in std-avrac cli; do
    echo "== $p"
    join -t "$(printf '\t')" -j 1 <(cut -f3,4 /tmp/h.d6.$p | sort) <(cut -f3,4 /tmp/h.pg.$p | sort) > /tmp/j.$p
    echo "targets 6d $(wc -l < /tmp/h.d6.$p) program $(wc -l < /tmp/h.pg.$p) in-both $(wc -l < /tmp/j.$p) same-hash $(awk -F'\t' '$2==$3' /tmp/j.$p | wc -l)"
    awk -F'\t' '$2==$3' /tmp/j.$p | cut -f1 | head -5
    awk -F'\t' '$2!=$3' /tmp/j.$p | cut -f1 | head -5
done
tar -czf /tmp/hashes.tgz /tmp/h.* /tmp/j.* 2>/dev/null
for f in /tmp/h.d6.std-avrac /tmp/h.pg.std-avrac; do head -3 $f; done
