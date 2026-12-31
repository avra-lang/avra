use strict; sub slurp{ open my $h,'<',$_[0] or die $_[0]; local $/; <$h> } sub put{ open my $h,'>',$_[0] or die; print $h $_[1] }
sub cut { my($t,$a,$e,$new)=@_; my $i=index($$t,$a); $i>=0 or die "no <<$a>>"; my $j=$e eq '' ? length $$t : index($$t,$e,$i); $j>$i or die "no end <<$e>>"; substr($$t,$i,$j-$i)=$new }
my $b=slurp('gen_base.c'); my $w=slurp('gen_sweep.c');
cut(\$b,"    for (int64_t in[2]","/* The hash a blob",<<'X');
    for (int64_t was = s->generation, after = 0, now, next;; was = now, after = next) {
        next = generation_named(s, "next");
        now = current(s);
        if (now == was && next == after) return 0;
        if (now != s->generation && linked(s, s->generation, now, kind, name) != 0) return -1;
        if (next && linked(s, s->generation, next, kind, name) != 0) return -1;
    }
}

X
cut(\$w,"/* How much room a disk keeps","/* How many segments and files the last sweep",<<'X');
/* What came to stand in this generation since the sweep began linked in `next`: every segment and blob made since, and
   every blob a segment still written as it began records. 0, or -1. */
static int late_carried(Store* s, int64_t next) {
    int refused = 0;
    taken_in(s);
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->closed) continue;
        refused |= linked(s, s->generation, next, "segments", g->name);
        segment_mapped(g);
        for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
            char name[40];
            if (kind != OWN_FILE) continue;
            snprintf(name, sizeof name, "%016llx%016llx", (unsigned long long)word(g->map + start + 16), (unsigned long long)word(g->map + start + 24));
            refused |= linked(s, s->generation, next, "blobs", name);
        }
    }
    DIR* d = opendir(s->blobs_dir);
    struct dirent* e;
    int64_t high, low;
    while (d && (e = readdir(d))) {
        char file[1300];
        struct stat st;
        snprintf(file, sizeof file, "%s/%s", s->blobs_dir, e->d_name);
        if (named_hash(e->d_name, &high, &low) && stat(file, &st) == 0 && !before(changed_at(&st), s->began))
            refused |= linked(s, s->generation, next, "blobs", e->d_name);
    }
    if (d) closedir(d);
    return refused;
}

/* This store's generation held by it alone, `how` it is left once asked: 0, or -1 where another stands in it. */
static int alone(Store* s, int how) {
    int r = s->standing < 0 ? -1 : flock(s->standing, LOCK_EX | LOCK_NB);
    if (s->standing >= 0 && (r != 0 || how != LOCK_EX)) flock(s->standing, how);
    return r;
}

/* The next generation made current, writers told of it before what came late is linked, so whatever they make is made in
   both or found: at no time is one current that lacks what stood. A store from before generations has writers that
   cannot be told, and waits until none stands in it. */
static int64_t swapped(Store* s, int64_t next) {
    char from[1100], to[1100];
    if (!s->generation && alone(s, LOCK_EX) != 0) return STANDS;
    snprintf(from, sizeof from, "%s/next", s->dir);
    snprintf(to, sizeof to, "%s/current", s->dir);
    if (generation_told(s, "next", next) == 0 && late_carried(s, next) == 0 && rename(from, to) == 0) return SWEPT;
    unlink(from);
    return REFUSED;
}

/* THE SWEEP ENDED: SWEPT once the next generation is current, no store having waited; MOVED where others wrote since this
   store last took them in — taken in now, to be marked; STANDS where no sweep is this store's, where one from before
   generations stands open, or where a segment cannot be read, since what it records is not known; REFUSED where the disk
   has no room for the next, or refused it: the store stands as it did. */
int64_t avra_engine_store_swept(void* p) {
    Store* s = p;
    if (s->sweep < 0 || s->holder != getpid() || (!s->generation && alone(s, LOCK_SH) != 0)) return STANDS;
    if (taken_in(s) > 0 && s->moves++ < MOVES_MOST) return MOVED;
    int64_t again = (s->kept.capacity + 1024) * (int64_t)sizeof(Slot);
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        char file[1300];
        segment_path(g, file, sizeof file);
        if (g->gone && access(file, F_OK) == 0) return STANDS;
        if (carried_how(g) == WRITTEN_AGAIN) again += g->kept;
    }
    struct statvfs disk;
    int64_t next = s->generation + 1, came = REFUSED, blobs = -1, segments = -1;
    if (statvfs(s->dir, &disk) != 0 || (int64_t)disk.f_bavail * (int64_t)disk.f_frsize >= again + ROOM_LEFT) {
        generation_made(s, next);
        blobs = blobs_carried(s, next);
        segments = blobs < 0 ? -1 : segments_carried(s, next);
        if (segments >= 0) came = swapped(s, next);
        if (came != SWEPT) generation_removed(s, next);
    } else errno = ENOSPC;
    if (came == REFUSED) fprintf(stderr, "the store at %s is not swept, and stands as it did: %s\n", s->dir, strerror(errno));
    if (came != SWEPT) return came;
    s->went = blobs + segments;
    generation_left(s);
    generation_entered(s);
    generations_gone(s);
    close(s->sweep);
    s->sweep = -1;
    return SWEPT;
}

X
$w =~ s/(\/\* ── A sweep ── \*\/\n\n)/$1\/* How much room a disk keeps past what a sweep writes, and how many times one marks again what moved as it marked before\n   it goes on: what comes after is carried as it is. *\/\nstatic const int64_t ROOM_LEFT = (int64_t)1 << 30;\nenum { MOVES_MOST = 4 };\n\nenum { SWEPT = 0, STANDS = 2, MOVED = 3, REFUSED = -1 };\n\n/ or die;
$w =~ s/        char from\[1300\], to\[1300\], what\[200\];\n        segment_path\(g, from, sizeof from\);\n.*?        refused \|= link\(from, to\).*?\n/        refused |= linked(s, s->generation, n, "segments", g->name);\n/s or die;
$w =~ s/        char from\[1300\], to\[1300\], what\[200\];\n(        snprintf\(from.*?\n).*?(        if \(probe\(s->kept.slots, s->kept.capacity, high, low\)\)) refused.*?\n/        char from[1300];\n$1$2 refused |= linked(s, s->generation, n, "blobs", e->d_name);\n/s or die;
put('gen_base.c',$b); put('gen_sweep.c',$w);
