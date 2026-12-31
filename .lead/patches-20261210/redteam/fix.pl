undef $/; $_=<STDIN>;
# a merge keeps one slot for each segment a blob stands in; a lookup passes over those whose segment is gone
s/static void table_put\(Table\* t, Slot v\) \{\n/static int keep_each;\nstatic void table_put(Table* t, Slot v) {\n/ or die 1;
s/(if \(at->high != v\.high \|\| at->low != v\.low\) continue;\n)/$1        if (keep_each && v.written == at->written && slot_segment(v) != slot_segment(*at)) continue;\n/ or die 2;
s/static const Cover\* tier_covers/static int tier_slot(Store* s, const Tier* t, const Slot* at, Slot* out);\nstatic const Cover* tier_covers/ or die 3;
s/if \(!t->map \|\| !\(at = probe\(tier_slots\(t\), t->head\.capacity, high, low\)\)\) continue;\n\s*if \(!tier_slot\(s, t, at, &other\) \|\| \(met && other\.written <= out->written\)\) continue;\n\s*\*out = other;\n\s*met = 1;/if (!t->map) continue;\n        const Slot* all = tier_slots(t);\n        for (int64_t mask = t->head.capacity - 1, i = low & mask; !empty(&all[i]); i = (i + 1) & mask) {\n            if (all[i].high != high || all[i].low != low || !tier_slot(s, t, &all[i], &other) || (met && other.written <= out->written)) continue;\n            *out = other;\n            met = 1;\n        }/ or die 4;
s/(static int64_t tier_merged\(Store\* s, int whole\) \{\n)/$1    keep_each = 1;\n/ or die 5;
s/(    s->merge_steps = t\.steps;\n)/    keep_each = 0;\n$1/ or die 6;
print;
