undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('/* What this open gathered so far written as a tier and read from it, and the tiers others wrote meanwhile with it. */
static void gathered_kept(Store* s) {
    if (tier_merged(s, 0) != 0 || tier_placed(s) != 0) return;
    free(s->fresh.slots);
    s->fresh = (Table){ 0 };
    tiers_opened(s);
    segments_covered(s);
}
','/* What this open gathered so far written as a tier and let go, to be read from the tiers that stand now. What none of
   them covers, where one could not be read back, counts as not yet scanned: this store does not find it, and no tier
   says it holds it. */
static void gathered_kept(Store* s) {
    tiers_opened(s);
    segments_covered(s);
    int64_t past = 0;
    for (int64_t i = 0; i < s->count; i++) past += scanned_past(&s->segments[i]);
    if (past && (tier_merged(s, 0) != 0 || tier_placed(s) != 0)) return;
    free(s->fresh.slots);
    s->fresh = (Table){ 0 };
    tiers_opened(s);
    segments_covered(s);
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (!scanned_past(g)) continue;
        g->scanned = g->covered;
        g->settled = 0;
    }
}
');
print;
