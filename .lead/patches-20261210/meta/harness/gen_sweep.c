/* After a fork: the child writes a segment of its own, and leaves the parent's to the parent. */
void avra_engine_store_forked(void* p) { held_here(p); }

/* Which generation this store stands in: 0 for the store's own directory. */
int64_t avra_engine_store_generation(void* p) { return ((Store*)p)->generation; }

/* Every file handed to this store's reader let go of. */
void avra_engine_store_released(void* p) {
    Store* s = p;
    held_here(s);
    for (int k = 0; k < s->left_count; k++) close(s->left[k]);
    s->left_count = 0;
    s->handed = 0;
}

/* What other writers appended to this generation since this store opened taken in: new segments, and what known ones grew
   by — one whose writer is gone grows no more. A segment listed that could not be opened before is tried again. */
static int64_t taken_in(Store* s) {
    DIR* d = opendir(s->segments_dir);
    if (!d) return 0;
    int64_t before = s->fresh.used;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (!ends_in(e->d_name, ".seg")) continue;
        int64_t i = segment_known(s, e->d_name);
        if (i >= 0 && i == s->writer) continue;
        if (i < 0 || s->segments[i].gone) {
            segment_met(s, i < 0 ? segment_added(s, e->d_name) : i);
            continue;
        }
        if (!s->segments[i].settled) segment_scanned(s, i, 0);
    }
    closedir(d);
    return s->fresh.used - before;
}

/* What was written since this store opened taken in, the generation that is current stood in. */
int64_t avra_engine_store_refreshed(void* p) {
    Store* s = p;
    held_here(s);
    if (current(s) == s->generation) return taken_in(s);
    generation_left(s);
    generation_entered(s);
    return s->fresh.used;
}

/* ── A sweep ── */

/* How much room a disk keeps past what a sweep writes, and how many times one marks again what moved as it marked before
   it goes on: what comes after is carried as it is. */
static const int64_t ROOM_LEFT = (int64_t)1 << 30;
enum { MOVES_MOST = 4 };

enum { SWEPT = 0, STANDS = 2, MOVED = 3, REFUSED = -1 };

/* Every generation but the current one gone where nobody stands in it, and what a sweep that died was making. */
static void generations_gone(Store* s) {
    char file[1100];
    snprintf(file, sizeof file, "%s/next", s->dir);
    unlink(file);
    int64_t* all = NULL, count = 0;
    DIR* d = opendir(s->dir);
    struct dirent* e;
    while (d && (e = readdir(d))) {
        int64_t n = e->d_name[0] == 'g' ? strtoll(e->d_name + 1, NULL, 10) : strcmp(e->d_name, "segments") ? -1 : 0;
        if (n < 0 || n == s->generation || (e->d_name[0] == 'g' && n == 0)) continue;
        all = realloc(all, (size_t)(count + 1) * sizeof(int64_t));
        all[count++] = n;
    }
    if (d) closedir(d);
    for (int64_t k = 0; k < count; k++) {
        below(s, all[k], "standing", file, sizeof file);
        int fd = open(file, O_RDWR | O_CLOEXEC);
        if (fd < 0 || flock(fd, LOCK_EX | LOCK_NB) == 0) generation_removed(s, all[k]);
        if (fd >= 0) close(fd);
    }
    free(all);
}

/* Now, as the disk stamps what is made in it: a word written to the lock the sweep holds. */
static Stamp stamped(int fd) {
    struct stat st = { 0 };
    int64_t w = 0;
    if (pwrite(fd, &w, sizeof w, 0) < 0 || fstat(fd, &st) != 0) return (Stamp){ 0, 0 };
    return changed_at(&st);
}

/* A SWEEP BEGUN, beside every store that stands: of the segments whose writers are gone now — this store's own among
   them — it keeps what it is told to, and all of every other. 1; 0 where another process sweeps. */
int64_t avra_engine_store_sweeping(void* p) {
    Store* s = p;
    held_here(s);
    if (s->sweep < 0) {
        char file[1100];
        snprintf(file, sizeof file, "%s/sweep", s->dir);
        s->sweep = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
        if (s->sweep >= 0 && flock(s->sweep, LOCK_EX | LOCK_NB) != 0) {
            close(s->sweep);
            s->sweep = -1;
        }
        if (s->sweep < 0) return 0;
    }
    avra_engine_store_refreshed(s);
    generations_gone(s);
    if (s->writer >= 0) {
        own_sealed(s);
        segment_fd_closed(&s->segments[s->writer]);
        s->writer = -1;
    }
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (!g->gone && !g->settled) segment_met(s, i);
        g->closed = !g->gone && g->settled;
        g->kept = 0;
    }
    free(s->kept.slots);
    s->kept = (Table){ 0 };
    s->moves = 0;
    s->began = stamped(s->sweep);
    return 1;
}

/* The record of (high, low) kept through the sweep. */
int64_t avra_engine_store_kept_anew(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!found(s, high, low, &at)) return -1;
    Segment* g = &s->segments[slot_segment(at)];
    if (!g->closed) return 0;
    const Slot* was = probe(s->kept.slots, s->kept.capacity, high, low);
    if (was && was->at == at.at) return 0;
    if (!record_mapped(g, slot_offset(at))) return -1;
    const uint8_t* record = g->map + slot_offset(at);
    g->kept += HEADER + (word(record + 8) == OWN_FILE ? 0 : padded(word(record)));
    table_put(&s->kept, at);
    return 0;
}

static int by_place(const void* a, const void* b) {
    int64_t x = (*(Slot* const*)a)->at, y = (*(Slot* const*)b)->at;
    return x < y ? -1 : x > y;
}

/* How the next generation holds a segment: not, by a link, or by its kept records written again. */
enum { DROPPED = 0, LINKED = 1, WRITTEN_AGAIN = 2 };

/* A segment half of it kept or more is linked: writing it again would save less than it costs. */
static int carried_how(const Segment* g) {
    if (g->gone) return DROPPED;
    if (!g->closed || g->kept * 2 >= g->length) return LINKED;
    return g->kept ? WRITTEN_AGAIN : DROPPED;
}

/* The kept records of the segments mostly dead written as one segment of generation `n`, in the order they lie, each
   kept slot made to say where, in the segment told as `as`. Its cover filled. 0, or -1. */
static int records_written(Store* s, int64_t n, int64_t as, Cover* cover) {
    Slot** at = malloc((size_t)(s->kept.used + 1) * sizeof *at);
    int64_t count = 0, to = 0;
    for (int64_t k = 0; at && k < s->kept.capacity; k++) {
        Slot* v = &s->kept.slots[k];
        if (!empty(v) && carried_how(&s->segments[slot_segment(*v)]) == WRITTEN_AGAIN) at[count++] = v;
    }
    if (!at || !count) { free(at); return at ? 0 : -1; }
    qsort(at, (size_t)count, sizeof *at, by_place);
    char file[1300], what[200];
    snprintf(cover->name, NAME, "%d-%lld-%lld-kept.seg", (int)getpid(), (long long)time(NULL), (long long)n);
    snprintf(what, sizeof what, "segments/%s", cover->name);
    below(s, n, what, file, sizeof file);
    FILE* f = fopen(file, "wb");
    int refused = !f;
    for (int64_t k = 0; !refused && k < count; k++) {
        const uint8_t* record = s->segments[slot_segment(*at[k])].map + slot_offset(*at[k]);
        int64_t size = HEADER + (word(record + 8) == OWN_FILE ? 0 : padded(word(record)));
        refused = fwrite(record, (size_t)size, 1, f) != 1;
        at[k]->at = slot_at(as, to);
        to += size;
    }
    if (f) refused |= fclose(f) != 0;
    cover->to = to;
    cover->settled = 1;
    free(at);
    return refused ? -1 : 0;
}

/* `covers` and `t` made a tier of generation `next`: 0, or -1. */
static int tier_carried(Store* s, int64_t next, const Cover* covers, int64_t count, const Table* t) {
    char own[1024];
    snprintf(own, sizeof own, "%s", s->tiers_dir);
    below(s, next, "tiers", s->tiers_dir, sizeof s->tiers_dir);
    int refused = tier_written(s, covers, count, t) != 0 || tier_placed(s) != 0;
    snprintf(s->tiers_dir, sizeof s->tiers_dir, "%s", own);
    return refused ? -1 : 0;
}

/* Every segment carried into generation `n`, and the one tier that says where what was kept lies in it: how many were
   not, or -1. */
static int64_t segments_carried(Store* s, int64_t n) {
    Cover* covers = calloc((size_t)s->count + 1, sizeof(Cover));
    int64_t* told = malloc((size_t)(s->count + 1) * sizeof(int64_t));
    int64_t count = 1, dropped = 0, refused = !covers || !told;
    for (int64_t i = 0; !refused && i < s->count; i++) {
        Segment* g = &s->segments[i];
        int how = carried_how(g);
        told[i] = -1;
        if (g->gone) continue;
        if (how != LINKED) { dropped++; continue; }
        refused |= linked(s, s->generation, n, "segments", g->name);
        if (!g->closed) continue;
        told[i] = count;
        covers[count] = (Cover){ .from = 0, .to = g->length, .settled = 1 };
        snprintf(covers[count++].name, NAME, "%s", g->name);
    }
    if (!refused) refused = records_written(s, n, s->count, &covers[0]) != 0;
    for (int64_t k = 0; !refused && k < s->kept.capacity; k++) {
        Slot* v = &s->kept.slots[k];
        if (empty(v)) continue;
        int64_t i = slot_segment(*v);
        v->at = slot_at(i == s->count ? 0 : told[i], slot_offset(*v));
    }
    if (!s->kept.capacity) table_grow(&s->kept);
    if (!refused) refused = tier_carried(s, n, covers, count, &s->kept) != 0;
    free(covers);
    free(told);
    return refused ? -1 : dropped;
}

/* The file of every blob kept linked into generation `n`: how many were not that stood when the sweep began, or -1. */
static int64_t blobs_carried(Store* s, int64_t n) {
    int64_t dropped = 0, high, low;
    int refused = 0;
    DIR* d = opendir(s->blobs_dir);
    if (!d) return -1;
    struct dirent* e;
    struct stat st;
    while ((e = readdir(d))) {
        if (!named_hash(e->d_name, &high, &low)) continue;
        char from[1300];
        snprintf(from, sizeof from, "%s/%s", s->blobs_dir, e->d_name);
        if (probe(s->kept.slots, s->kept.capacity, high, low)) refused |= linked(s, s->generation, n, "blobs", e->d_name);
        else dropped += stat(from, &st) == 0 && before(changed_at(&st), s->began);
    }
    closedir(d);
    return refused ? -1 : dropped;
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

/* How many segments and files the last sweep let go of. */
int64_t avra_engine_store_went(void* p) { return ((Store*)p)->went; }

/* How many files lie here that no record names. Nothing is written. */
int64_t avra_engine_store_files_stray(void* p) {
    Store* s = p;
    DIR* d = opendir(s->blobs_dir);
    int64_t stray = 0, high, low;
    Slot at;
    struct dirent* e;
    while (d && (e = readdir(d))) stray += named_hash(e->d_name, &high, &low) && !found(s, high, low, &at);
    if (d) closedir(d);
    return stray;
}

