# The tier of what came late, written by the sweep before its generation is current.
use strict;
sub slurp { open my $h, '<', $_[0] or die $_[0]; local $/; <$h> }
sub put { open my $h, '>', $_[0] or die; print $h $_[1] }
sub cut { my ($t, $a, $e, $new) = @_; my $i = index($$t, $a); $i >= 0 or die "no <<$a>>"; my $j = index($$t, $e, $i); $j > $i or die "no end <<$e>>"; substr($$t, $i, $j - $i) = $new }
my $w = slurp('gen_sweep.c');
cut(\$w, "/* What came to stand in this generation since the sweep began", "    DIR* d = opendir(s->blobs_dir);\n    struct dirent* e;\n    int64_t high, low;\n    while (d", <<'X');
/* `covers` and `t` made a tier of generation `next`: 0, or -1. */
static int tier_carried(Store* s, int64_t next, const Cover* covers, int64_t count, const Table* t) {
    char own[1024];
    snprintf(own, sizeof own, "%s", s->tiers_dir);
    below(s, next, "tiers", s->tiers_dir, sizeof s->tiers_dir);
    int refused = tier_written(s, covers, count, t) != 0 || tier_placed(s) != 0;
    snprintf(s->tiers_dir, sizeof s->tiers_dir, "%s", own);
    return refused ? -1 : 0;
}

/* What came to stand in this generation since the sweep began linked in `next`: every segment and blob made since, and
   every blob a segment still written as it began records; and a tier of those segments as far as they are written, so
   no open reads them. 0, or -1. */
static int late_carried(Store* s, int64_t next) {
    int refused = 0;
    taken_in(s);
    Table t = { 0 };
    table_grow(&t);
    Cover* covers = calloc((size_t)s->count + 1, sizeof(Cover));
    int64_t count = 0;
    for (int64_t i = 0; covers && i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->closed) continue;
        refused |= linked(s, s->generation, next, "segments", g->name);
        int dead = g->settled || flock(segment_fd(g), LOCK_EX | LOCK_NB) == 0;
        segment_mapped(g);
        int64_t at = 0;
        for (int64_t start = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
            char name[40];
            if (kind == SLOTS) continue;
            Slot v = record_slot(g, count, start, kind);
            table_put(&t, v);
            if (kind != OWN_FILE) continue;
            snprintf(name, sizeof name, "%016llx%016llx", (unsigned long long)v.high, (unsigned long long)v.low);
            refused |= linked(s, s->generation, next, "blobs", name);
        }
        segment_fd_closed(g);
        covers[count] = (Cover){ .from = 0, .to = at, .settled = dead && at == g->length && at };
        snprintf(covers[count++].name, NAME, "%s", g->name);
    }
    refused |= !covers || (count && tier_carried(s, next, covers, count, &t) != 0);
    free(covers);
    free(t.slots);
X
$w =~ s/    char own\[1024\];\n    snprintf\(own, sizeof own, "%s", s->tiers_dir\);\n    below\(s, n, "tiers".*?\n    if \(!refused\) refused = tier_written\(s, covers, count, &s->kept\).*?\n    snprintf\(s->tiers_dir.*?\n/    if (!refused) refused = tier_carried(s, n, covers, count, &s->kept) != 0;\n/s or die;
# tier_carried before its first reader
my $i = index($w, "/* `covers` and `t` made a tier of generation"); my $j = index($w, "/* What came to stand in this generation since"); my $p = substr($w, $i, $j - $i, '');
my $k = index($w, "/* Every segment carried into generation"); $k > 0 or die; substr($w, $k, 0) = $p;
put('gen_sweep.c', $w);
