undef $/; $_=<STDIN>;
sub r { my($a,$b)=@_; my $i=index($_,$a); die "MISSING: ".substr($a,0,90)."\n" if $i<0; substr($_,$i,length $a)=$b; die "TWICE: ".substr($a,0,90)."\n" if index($_,$a,$i+length $b)>=0; }
r('    struct timespec listed;       /* when the directory of segments last changed as this store last took it in */
','');
my $a=index($_,"/* When the directory of segments last changed:"); my $b=index($_,"/* What other writers appended since this store opened"); substr($_,$a,$b-$a)='';
r('    s->listed = segments_changed(s);
    DIR','    DIR');
r('    /* What changed the directory here was this store alone: no other stood open. */
    if (still) s->listed = segments_changed(s);
','');
$a=index($_,"/* Whether every segment standing is one this store read, and as"); $b=index($_,"/* Whether no other store stands open here now"); substr($_,$a,$b-$a)=<<'X';
/* How many segments stand in the directory, whoever made them. */
static int64_t segments_standing(Store* s) {
    DIR* d = opendir(s->segments_dir);
    if (!d) return -1;
    int64_t n = 0;
    struct dirent* e;
    while ((e = readdir(d))) n += ends_in(e->d_name, ".seg");
    closedir(d);
    return n;
}

/* Whether every segment standing is one this store read, and as long as when it did: no other store removes one, so as
   many as it read are those, and one whose writer is gone grows no more. */
static int unmoved(Store* s) {
    int64_t read = 0;
    for (int64_t i = 0; i < s->count; i++) {
        const Segment* g = &s->segments[i];
        if (g->gone || g->staged) continue;
        if (!g->own && !g->settled && segment_size(g) != g->seen) return 0;
        read++;
    }
    return segments_standing(s) == read;
}

X
r('    int fd, own;
    int gone;                     /* whether it was let go, or UNREAD: it stands and cannot be opened */','    int fd, own, gone;            /* gone: let go, or not to be opened */');
r('enum { UNREAD = 2 };

','');
r('g->gone = UNREAD;','g->gone = 1;');
r('HOLD_MICROS = 1000','HOLD_MICROS = 2000');
r('/* Up to `HOLD_MOST` doomed segments, then files, put aside in a hold that began at `began`: how many. A segment a
   writer locks stands. */
static int64_t some_let_go(Store* s, int64_t began) {
    int64_t gone = 0;
','/* Up to `HOLD_MOST` doomed segments, then files, put aside, at least one tried: how many. A segment a writer locks
   stands. */
static int64_t some_let_go(Store* s) {
    int64_t gone = 0, until = micros() + HOLD_MICROS;
');
r('gone < HOLD_MOST && micros() < began + HOLD_MICROS; i =','gone < HOLD_MOST && (!gone || micros() < until); i =');
r('    for (; gone < HOLD_MOST && s->going_at < s->going_count && (!gone || micros() < began + HOLD_MICROS); s->going_at++) {','    for (int64_t from = s->going_at; gone < HOLD_MOST && s->going_at < s->going_count && (s->going_at == from || micros() < until); s->going_at++) {');
r('some_let_go(s, began)','some_let_go(s)');
print;
