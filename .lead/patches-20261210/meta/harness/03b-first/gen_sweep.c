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

/* Every generation but the current one gone where nobody stands in it, and what a sweep that died was making. */
static void generations_gone(Store* s) {
    char file[1100];
    below(s, s->generation, "owed", file, sizeof file);
    if (!s->generation || access(file, F_OK) == 0) return;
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

/* A file of `n` octets at `octets` written whole: 0, or -1. */
static int file_written(const char* file, const void* octets, size_t n) {
    int fd = open(file, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) return -1;
    int whole = write(fd, octets, n) == (ssize_t)n;
    return close(fd) == 0 && whole ? 0 : -1;
}

/* A store from before generations given its first, all it holds moved into it: only where no other store stands open in
   it, and none writes there that holds no lock to say so. 0, or -1. */
static int first_generation(Store* s) {
    for (int64_t i = 0; i < s->count; i++) if (i != s->writer && !s->segments[i].gone && !s->segments[i].settled) segment_met(s, i);
    for (int64_t i = 0; i < s->count; i++)
        if (i != s->writer && !s->segments[i].gone && !s->segments[i].settled && s->segments[i].length) return -1;
    if (s->standing < 0 || flock(s->standing, LOCK_EX | LOCK_NB) != 0) {
        if (s->standing >= 0) flocked(s->standing, LOCK_SH);
        return -1;
    }
    char file[1100], to[1100];
    Owed o = { 0, { 0, 0 } };
    below(s, 1, "", file, sizeof file);
    mkdir(file, 0755);
    below(s, 1, "standing", file, sizeof file);
    below(s, 1, "owed", to, sizeof to);
    if (file_written(file, "", 0) != 0 || file_written(to, &o, sizeof o) != 0 || made_current(s, 1) != 0) {
        flocked(s->standing, LOCK_SH);
        return -1;
    }
    const char* kinds[] = { "segments", "blobs", "tiers" };
    for (int k = 0; k < 3; k++) {
        below(s, 0, kinds[k], file, sizeof file);
        below(s, 1, kinds[k], to, sizeof to);
        int moved = rename(file, to);
        (void)moved;
    }
    snprintf(file, sizeof file, "%s/index", s->dir);
    unlink(file);
    below(s, 0, "leases", file, sizeof file);
    dir_removed(file);
    s->handed = 0;
    generation_left(s);
    generation_entered(s);
    return 0;
}

/* Now, as the disk stamps what is made in it: a word written to the lock the sweep holds. */
static Stamp stamped(int fd) {
    struct stat st = { 0 };
    int64_t w = 0;
    if (pwrite(fd, &w, sizeof w, 0) < 0 || fstat(fd, &st) != 0) return (Stamp){ 0, 0 };
    return changed_at(&st);
}

/* A SWEEP BEGUN, beside every store that stands: of the segments whose writers are gone now — this store's own among
   them — it keeps what it is told to, and all of every other. 1; 0 where another process sweeps, or where a store from
   before generations stands open. */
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
    if (!s->generation && first_generation(s) != 0) {
        close(s->sweep);
        s->sweep = -1;
        return 0;
    }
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
        char from[1300], to[1300], what[200];
        segment_path(g, from, sizeof from);
        snprintf(what, sizeof what, "segments/%s", g->name);
        below(s, n, what, to, sizeof to);
        refused |= link(from, to) != 0 && errno != EEXIST;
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
    char own[1024];
    snprintf(own, sizeof own, "%s", s->tiers_dir);
    below(s, n, "tiers", s->tiers_dir, sizeof s->tiers_dir);
    if (!refused) refused = tier_written(s, covers, count, &s->kept) != 0 || tier_placed(s) != 0;
    snprintf(s->tiers_dir, sizeof s->tiers_dir, "%s", own);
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
        char from[1300], to[1300], what[200];
        snprintf(from, sizeof from, "%s/%s", s->blobs_dir, e->d_name);
        snprintf(what, sizeof what, "blobs/%s", e->d_name);
        below(s, n, what, to, sizeof to);
        if (probe(s->kept.slots, s->kept.capacity, high, low)) refused |= link(from, to) != 0 && errno != EEXIST;
        else dropped += stat(from, &st) == 0 && before(changed_at(&st), s->began);
    }
    closedir(d);
    return refused ? -1 : dropped;
}

/* How much room a disk keeps past what a sweep writes, and how many times one marks again what moved as it marked before
   it goes on: what comes after is brought along as it is. */
static const int64_t ROOM_LEFT = (int64_t)1 << 30;
enum { MOVES_MOST = 4 };

enum { SWEPT = 0, STANDS = 2, MOVED = 3, REFUSED = -1 };

/* THE SWEEP ENDED: SWEPT once the next generation is current, no store having waited; MOVED where others wrote since this
   store last took them in — taken in now, to be marked; STANDS where no sweep is this store's, or where a segment cannot
   be read, since what it records is not known; REFUSED where the disk has no room for the next, or refused it: the store
   stands as it did. */
int64_t avra_engine_store_swept(void* p) {
    Store* s = p;
    if (s->sweep < 0 || s->holder != getpid()) return STANDS;
    if (taken_in(s) > 0 && s->moves++ < MOVES_MOST) return MOVED;
    int64_t again = 0;
    char file[1300];
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        segment_path(g, file, sizeof file);
        if (g->gone && access(file, F_OK) == 0) return STANDS;
        if (carried_how(g) == WRITTEN_AGAIN) again += g->kept;
    }
    struct statvfs disk;
    again += (s->kept.capacity + 1024) * (int64_t)sizeof(Slot);
    if (statvfs(s->dir, &disk) == 0 && (int64_t)disk.f_bavail * (int64_t)disk.f_frsize < again + ROOM_LEFT) {
        fprintf(stderr, "the store at %s is not swept: its disk has no room for the next generation\n", s->dir);
        return REFUSED;
    }
    int64_t next = s->generation + 1;
    Owed o = { s->generation, s->began };
    generation_made(s, next);
    below(s, next, "owed", file, sizeof file);
    int64_t blobs = file_written(file, &o, sizeof o) == 0 ? blobs_carried(s, next) : -1;
    int64_t segments = blobs < 0 ? -1 : segments_carried(s, next);
    if (segments < 0 || made_current(s, next) != 0) {
        fprintf(stderr, "the store at %s is not swept: its next generation could not be written\n", s->dir);
        generation_removed(s, next);
        return REFUSED;
    }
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

