undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('RECORDS_AT_ONCE = 900000','RECORDS_AT_ONCE = 400000');
r('    int64_t swept, holds, hold_most;','    char (*aside)[1200];          /* what the hold under way put aside, to be let go once it ends */
    int64_t aside_count;
    struct timespec listed;       /* when the directory of segments last changed as this store last took it in */
    int64_t swept, holds, hold_most;');
# tiers: what one took in goes after it is placed
r('    for (int64_t k = 0; k < s->tier_count; k++) {
        Tier* t = &s->tiers[k];
        if (!t->taken || !t->stands) continue;
        char old[1200];
        snprintf(old, sizeof old, "%s/%s", s->tiers_dir, t->name);
        unlink(old);
        t->stands = 0;
    }
    s->tiers = realloc','    s->tiers = realloc');
r('/* The tier staged put among the others, and what it took in gone: this store reads on through the maps it has, which
   hold all the new one does. */','/* The files of the tiers the last one placed took in, gone: this store reads on through the maps it has, which hold all
   the new one does. */
static void taken_removed(Store* s) {
    for (int64_t k = 0; k < s->tier_count; k++) {
        Tier* t = &s->tiers[k];
        if (!t->taken || !t->stands) continue;
        char old[1200];
        snprintf(old, sizeof old, "%s/%s", s->tiers_dir, t->name);
        unlink(old);
        t->stands = 0;
    }
}

/* The tier staged put among the others. */');
r('int64_t avra_engine_store_merged(void* p) { return tier_merged(p, 1) == 0 ? tier_placed(p) : -1; }','int64_t avra_engine_store_merged(void* p) { return tier_merged(p, 1) == 0 ? tier_kept(p) : -1; }');
r('/* Every tier merged into one of all','static int64_t tier_kept(Store* s) {
    if (tier_placed(s) != 0) return -1;
    taken_removed(s);
    return 0;
}

/* Every tier merged into one of all');
r('if (turn >= 0 && tier_merged(s, 0) == 0) tier_placed(s);','if (turn >= 0 && tier_merged(s, 0) == 0) tier_kept(s);');
r('(tier_merged(s, 0) != 0 || tier_placed(s) != 0)','(tier_merged(s, 0) != 0 || tier_kept(s) != 0)');
# taken in
r('/* What other writers appended since this store opened taken in: new segments, and what known ones grew by — one whose
   writer is gone only where `all` are looked at. A segment listed that could not be opened before is tried again. */
static int64_t taken_in(Store* s, int all) {
','/* When the directory of segments last changed: a segment made in it, renamed or let go changes it. */
static struct timespec segments_changed(Store* s) {
    struct stat st;
    if (stat(s->segments_dir, &st) != 0) return (struct timespec){ 0 };
#ifdef __APPLE__
    return st.st_mtimespec;
#else
    return st.st_mtim;
#endif
}

/* What other writers appended since this store opened taken in: new segments, and what known ones grew by — one whose
   writer is gone grows no more. A segment listed that could not be opened before is tried again. */
static int64_t taken_in(Store* s) {
    s->listed = segments_changed(s);
');
r('        Segment* g = &s->segments[i];
        if (g->settled && !all) continue;
        if (g->settled && segment_size(g) == g->scanned) g->seen = g->scanned; else segment_scanned(s, i, 0);
','        if (!s->segments[i].settled) segment_scanned(s, i, 0);
');
r('return taken_in(p, 0); }','return taken_in(p); }');
$_ =~ s/taken_in\(s, 1\);/taken_in(s);/g;
my $a=index($_,"/* How many segments stand in the directory"); my $b=index($_,"/* Whether no other store stands open here now"); substr($_,$a,$b-$a)=<<'X';
/* Whether every segment standing is one this store read, and as long as when it did: none was made, and none whose
   writer lived grew, so what this takes is told by the directory and the few still written, never by how many stand. */
static int unmoved(Store* s) {
    struct timespec now = segments_changed(s);
    if (now.tv_sec != s->listed.tv_sec || now.tv_nsec != s->listed.tv_nsec) return 0;
    for (int64_t i = 0; i < s->count; i++) {
        const Segment* g = &s->segments[i];
        if (g->gone == UNREAD) return 0;
        if (!g->gone && !g->staged && !g->own && !g->settled && segment_size(g) != g->seen) return 0;
    }
    return 1;
}

X
r('    int fd, own, gone;            /* gone: let go, or not to be opened */','    int fd, own;
    int gone;                     /* whether it was let go, or UNREAD: it stands and cannot be opened */');
r('typedef struct {
    const char* in;','enum { UNREAD = 2 };

typedef struct {
    const char* in;');
r('if (fd < 0) { g->gone = 1; return; }','if (fd < 0) { g->gone = UNREAD; return; }');
r('/* Every file left staged in `dir` by a process that is gone, gone too: each is named by the process that wrote it. */
static void staged_removed(const char* dir) {','/* Every file left in `dir` by a process that is gone, gone too: one staged, named by the process that wrote it, and one a
   sweep put aside — one process sweeps at a time, so none is another living one\'s. */
static void left_removed(const char* dir) {');
r('        if (!ends_in(e->d_name, ".staged") || (by > 0 && (kill(by, 0) == 0 || errno != ESRCH))) continue;','        int staged = ends_in(e->d_name, ".staged") && (by <= 0 || (kill(by, 0) != 0 && errno == ESRCH));
        if (!staged && !ends_in(e->d_name, ".aside")) continue;');
r('    staged_removed(s->segments_dir);
    staged_removed(s->tiers_dir);
','    left_removed(s->segments_dir);
    left_removed(s->tiers_dir);
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    left_removed(blobs);
');
r('/* The most a hold lets go of: segments and files alike. */
enum { HOLD_MOST = 16 };
','/* The most a hold lets go of, segments and files alike, and how many microseconds in it begins to let go of another. */
enum { HOLD_MOST = 16, HOLD_MICROS = 1000 };

static int64_t micros(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (int64_t)now.tv_sec * 1000000 + now.tv_nsec / 1000;
}

/* `file` put aside under a name nothing reads, to be let go once the hold ends: a file is renamed in the same time
   however long it is. */
static int put_aside(Store* s, const char* file) {
    if (!s->aside && !(s->aside = malloc(HOLD_MOST * sizeof *s->aside))) return -1;
    char* to = s->aside[s->aside_count];
    snprintf(to, sizeof *s->aside, "%s.aside", file);
    if (rename(file, to) != 0) return -1;
    s->aside_count++;
    return 0;
}
');
r('/* Up to `HOLD_MOST` doomed segments, then files, let go: how many. A segment a writer locks stands. */
static int64_t some_let_go(Store* s) {
    int64_t gone = 0;
    for (int64_t i = doomed_after(s, 0); i >= 0 && gone < HOLD_MOST; i = doomed_after(s, i + 1)) {','/* Up to `HOLD_MOST` doomed segments, then files, put aside in a hold that began at `began`: how many. A segment a
   writer locks stands. */
static int64_t some_let_go(Store* s, int64_t began) {
    int64_t gone = 0;
    for (int64_t i = doomed_after(s, 0); i >= 0 && gone < HOLD_MOST && micros() < began + HOLD_MICROS; i = doomed_after(s, i + 1)) {');
r('|| unlink(file) != 0) { g->doomed = 0; continue; }','|| put_aside(s, file) != 0) { g->doomed = 0; continue; }');
r('    for (; gone < HOLD_MOST && s->going_at < s->going_count; s->going_at++, gone++) {','    for (; gone < HOLD_MOST && s->going_at < s->going_count && (!gone || micros() < began + HOLD_MICROS); s->going_at++) {');
r('        snprintf(file, sizeof file, "%s/blobs/%s", s->dir, s->going[s->going_at]);
        unlink(file);
','        snprintf(file, sizeof file, "%s/blobs/%s", s->dir, s->going[s->going_at]);
        gone += put_aside(s, file) == 0;
');
r('    return gone;
}

static int64_t micros(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (int64_t)now.tv_sec * 1000000 + now.tv_nsec / 1000;
}
','    return gone;
}
');
r('    int64_t began = micros(), gone = 0;','    int64_t began = micros(), gone = 0;
    s->aside_count = 0;');
r('    else if (still) gone = some_let_go(s);
    stood(s, LOCK_SH);
    int64_t took = micros() - began;','    else if (still) gone = some_let_go(s, began);
    /* What changed the directory here was this store alone: no other stood open. */
    if (still) s->listed = segments_changed(s);
    stood(s, LOCK_SH);
    int64_t took = micros() - began;
    for (int64_t i = 0; i < s->aside_count; i++) unlink(s->aside[i]);
    if (still) taken_removed(s);');
r('    free(s->going);','    free(s->going);
    free(s->aside);');
print;
