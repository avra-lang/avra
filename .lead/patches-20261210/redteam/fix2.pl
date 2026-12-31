undef $/; $_=<STDIN>;
# every table keeps one slot for each segment a hash stands in; a lookup takes the newest, and one not doomed over one that is
s/(if \(at->high != v\.high \|\| at->low != v\.low\) continue;\n)/$1        if (v.written == at->written && slot_segment(v) != slot_segment(*at)) continue;\n/ or die 2;
s/\/\* Where \(high, low\) lies in a segment that stands.*?\n\}\n/static int found(Store* s, int64_t high, int64_t low, Slot* out) {
    int met = 0;
    for (int64_t k = s->tier_count; k >= 0; k--) {
        const Tier* t = k < s->tier_count ? &s->tiers[k] : NULL;
        const Slot* all = !t ? s->fresh.slots : t->map ? tier_slots(t) : NULL;
        if (!all) continue;
        for (int64_t mask = (t ? t->head.capacity : s->fresh.capacity) - 1, i = low & mask; !empty(&all[i]); i = (i + 1) & mask) {
            Slot v = all[i];
            if (v.high != high || v.low != low || (t && !tier_slot(s, t, &all[i], &v)) || s->segments[slot_segment(v)].gone) continue;
            if (met && (v.written < out->written || (v.written == out->written && !s->segments[slot_segment(*out)].doomed))) continue;
            *out = v;
            met = 1;
        }
        if (met && !out->written && !s->segments[slot_segment(*out)].doomed) return 1;
    }
    return met;
}
/s or die 4;
print;
