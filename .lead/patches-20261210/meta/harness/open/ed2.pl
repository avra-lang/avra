undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('enum { RECORDS_MOST = 512, SEGMENTS_MOST = 32 };
','enum { RECORDS_MOST = 512, SEGMENTS_MOST = 32 };

/* How many records an open gathers before it writes them as a tier and lets them go, and how long a tier grows before
   only a sweep takes it in: so what an open holds and writes at once is bounded, however much it finds to read. */
enum { RECORDS_AT_ONCE = 900000, TIER_MOST = 48 << 20 };
');
r('/* Segment `i` read by its slots where it is sealed:','/* A segment read through a window of its octets that only moves on, for the few words wanted of each of many records: no
   more of it is ever held than the window. */
typedef struct { int fd; uint8_t* octets; int64_t from, length; } Window;
enum { WINDOW = 1 << 20 };

/* The word at `offset`, or 0 where it cannot be read. */
static int64_t window_word(Window* w, int64_t offset) {
    if (!w->octets && !(w->octets = malloc(WINDOW))) return 0;
    if (offset < w->from || offset + 8 > w->from + w->length) {
        ssize_t n = pread(w->fd, w->octets, WINDOW, offset);
        w->from = offset;
        w->length = n > 0 ? n : 0;
    }
    return offset + 8 <= w->from + w->length ? word(w->octets + offset - w->from) : 0;
}

/* Segment `i` read by its slots where it is sealed:');
r('    for (int64_t k = 0; k < count; k++) {
        const uint8_t* slot = g->map + at + HEADER','    Window names = { .fd = segment_fd(g) };
    for (int64_t k = 0; k < count; k++) {
        const uint8_t* slot = g->map + at + HEADER');
r('written = written == NAMED ? written_at(g, offset) : 0;','written = written == NAMED ? window_word(&names, offset + HEADER + 16) : 0;');
r('    g->scanned = g->length;
    s->scanned_octets += count','    free(names.octets);
    g->scanned = g->length;
    s->scanned_octets += count');
r('/* Segment `i` read past what the tiers cover, and whether its writer is gone: one that wrote locks it while it lives.
   A segment','/* Segment `i` read past what the tiers cover, and whether its writer is gone: one that wrote locks it while it lives.
   The map of one whose writer is gone is let go again, nothing in it read yet: it is mapped once something is. A segment');
r('    if (g->settled) segment_fd_closed(g);
}

/* Whether a directory','    if (!g->settled) return;
    segment_fd_closed(g);
    munmap((void*)g->map, (size_t)g->reserved);
    g->map = NULL;
    g->reserved = 0;
}

/* Whether a directory');
r('beginning was met, so they are gone over until none says more. */
static void segments_covered(Store* s) {
','beginning was met, so they are gone over until none says more. */
static void segments_covered(Store* s) {
    for (int64_t i = 0; i < s->count; i++) s->segments[i].covered = s->segments[i].covered_settled = 0;
');
r('                g->covered = g->scanned = c->to;
                g->settled = g->covered_settled = (int)c->settled;
','                g->covered = c->to;
                if (c->to > g->scanned) g->scanned = c->to;
                g->covered_settled = (int)c->settled;
                g->settled |= g->covered_settled;
');
r('(c->settled && !g->settled)','(c->settled && !g->covered_settled)');
r('every one where it is `whole`, else every one not over twice as long as it
   has grown with those before.','every one where it is `whole`, else every one no longer than `TIER_MOST`
   and not over twice as long as it has grown with those before.');
r('(!whole && t->length > grown * 2)','(!whole && (t->length > TIER_MOST || t->length > grown * 2))');
my $a=index($_,"/* What this open read past the tiers written as one"); my $b=index($_,"/* `standing` locked `how`"); substr($_,$a,$b-$a)=<<'X';
/* The lock one process at a time writes a tier under as it opens, taken `how`: its descriptor, or -1. */
static int merging(Store* s, int how) {
    char file[1200];
    snprintf(file, sizeof file, "%s/merging", s->tiers_dir);
    int fd = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644), r = -1;
    if (fd < 0) return -1;
    do r = flock(fd, how); while (r != 0 && errno == EINTR);
    if (r == 0) return fd;
    close(fd);
    return -1;
}

/* What this open read past the tiers written as one, where it was much: none waits for another that does. */
static void scanned_kept(Store* s) {
    int64_t settled = 0;
    for (int64_t i = 0; i < s->count; i++) settled += s->segments[i].settled && !s->segments[i].covered_settled;
    if (s->fresh.used < RECORDS_MOST && settled < SEGMENTS_MOST) return;
    int turn = merging(s, LOCK_EX | LOCK_NB);
    if (turn >= 0 && tier_merged(s, 0) == 0) tier_placed(s);
    if (turn >= 0) close(turn);
}

/* What this open gathered so far written as a tier and read from it, and the tiers others wrote meanwhile with it. */
static void gathered_kept(Store* s) {
    if (tier_merged(s, 0) != 0 || tier_placed(s) != 0) return;
    free(s->fresh.slots);
    s->fresh = (Table){ 0 };
    tiers_opened(s);
    segments_covered(s);
}

/* Every segment the tiers do not cover whole read. Where there is more than is gathered at once, one process reads it
   and the others wait, then read what it wrote: a store that has no tiers yet is gone over by one. */
static void segments_met(Store* s) {
    int turn = -1;
    for (int64_t i = 0; i < s->count; i++) {
        if (s->segments[i].settled) continue;
        segment_met(s, i);
        if (s->fresh.used < RECORDS_AT_ONCE) continue;
        if (turn < 0) turn = merging(s, LOCK_EX);
        gathered_kept(s);
    }
    if (turn >= 0) close(turn);
    scanned_kept(s);
}

X
r('    for (int64_t i = 0; i < s->count; i++) if (!s->segments[i].settled) segment_met(s, i);
    scanned_kept(s);
','    segments_met(s);
');
print;
