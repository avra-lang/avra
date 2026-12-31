
/* The store held by this process: a forked child writes through, and leases by, a segment and a lease of its own, never
   the ones its parent made — those stay the parent's, locked and unlinked by it alone. Their descriptors are forgotten,
   never closed: a core's fork closes them, and the number may name a file opened since. */
static void held_here(Store* s) {
    if (s->holder == getpid()) return;
    s->holder = getpid();
    if (s->writer >= 0) s->segments[s->writer].own = 0;
    s->writer = -1;
    s->lease = -1;
}

/* This store's own segment, made and locked the first time it writes. */
static int64_t own_segment(Store* s) {
    held_here(s);
    if (s->writer >= 0) return s->writer;
    char name[NAME], file[1200];
    static int64_t made = 0;
    snprintf(name, sizeof name, "%d-%lld-%lld.seg", (int)getpid(), (long long)time(NULL), (long long)++made);
    snprintf(file, sizeof file, "%s/%s", s->segments_dir, name);
    int fd = open(file, O_RDWR | O_CREAT | O_APPEND, 0644);
    if (fd < 0) return -1;
    flock(fd, LOCK_EX);
    s->writer = (int)segment_added(s, name, 1);
    segment_held(&s->segments[s->writer], fd);
    sealing_filed(s);
    return s->writer;
}

/* This store's own segment sealed — its slots and trailer appended — where this process wrote it: read record by
   record from its start, its own writes alone. A segment written to after it was sealed ends in no trailer, and is
   walked. */
static void own_sealed(Store* s) {
    if (s->holder != getpid() || s->writer < 0) return;
    Segment* g = &s->segments[s->writer];
    segment_mapped(g);
    if (!g->map) return;
    int64_t count = 0, room = 1024;
    int64_t* slots = malloc((size_t)room * SLOT_WORDS * 8);
    if (!slots) return;
    for (int64_t at = 0; at + HEADER <= g->length;) {
        int64_t n = word(g->map + at), kind = word(g->map + at + 8);
        int64_t body = kind == OWN_FILE ? 0 : padded(n);
        if (n < 0 || kind < IN_SEGMENT || kind > SLOTS || at + HEADER + body > g->length) break;
        if (kind != SLOTS) {
            if (count == room) {
                room *= 2;
                int64_t* grown = realloc(slots, (size_t)room * SLOT_WORDS * 8);
                if (!grown) { free(slots); return; }
                slots = grown;
            }
            int64_t* slot = slots + count * SLOT_WORDS;
            slot[0] = word(g->map + at + 16);
            slot[1] = word(g->map + at + 24);
            slot[2] = at;
            slot[3] = kind == NAMED ? written_at(g, at) : 0;
            count++;
        }
        at += HEADER + body;
    }
    int64_t body = count * SLOT_WORDS * 8 + TRAILER;
    uint8_t* record = calloc(1, (size_t)(HEADER + body));
    if (!record) { free(slots); return; }
    struct stat st;
    int fd = segment_fd(g);
    if (fstat(fd, &st) != 0) { free(slots); free(record); return; }
    int64_t kind = SLOTS, at = st.st_size;
    memcpy(record, &body, 8);
    memcpy(record + 8, &kind, 8);
    memcpy(record + HEADER, slots, (size_t)(count * SLOT_WORDS * 8));
    int64_t trailer[4] = { TRAILER_MARK, at, count, 0 };
    memcpy(record + HEADER + count * SLOT_WORDS * 8, trailer, TRAILER);
    if (write(fd, record, (size_t)(HEADER + body)) != HEADER + body) {
        /* A short write is cut back, so the segment ends in a whole record and is walked. */
        int cut = ftruncate(fd, at);
        (void)cut;
    }
    free(slots);
    free(record);
}

/* Every store a process holds its own segment in, sealed as the process ends. */
static Store* sealing[64];
static int sealing_count = 0;

static void all_sealed(void) {
    for (int k = 0; k < sealing_count; k++) if (sealing[k]) own_sealed(sealing[k]);
}

/* `s` filed to have its own segment sealed when the process ends: once, the first time it makes one. */
static void sealing_filed(Store* s) {
    if (s->sealing || sealing_count == (int)(sizeof sealing / sizeof sealing[0])) return;
    if (sealing_count == 0) atexit(all_sealed);
    sealing[sealing_count++] = s;
    s->sealing = 1;
}

/* `s` sealed now and filed no longer: its process closes it. */
static void sealing_ended(Store* s) {
    own_sealed(s);
    for (int k = 0; k < sealing_count; k++) if (sealing[k] == s) sealing[k] = NULL;
}

/* A big or placed blob's file, named by its hash as `EngineHash.spelled` spells it: the high word first. */
static void blob_path(Store* s, int64_t high, int64_t low, char* out, size_t room) {
    snprintf(out, room, "%s/blobs/%016llx%016llx", s->dir, (unsigned long long)high, (unsigned long long)low);
}

static int appended(Store* s, int64_t high, int64_t low, const uint8_t* b, int64_t n, int64_t kind) {
    int64_t i = own_segment(s);
    if (i < 0) return -1;
    int64_t body = kind == OWN_FILE ? 0 : padded(n);
    uint8_t* record = calloc(1, (size_t)(HEADER + body));
    memcpy(record, &n, 8);
    memcpy(record + 8, &kind, 8);
    memcpy(record + 16, &high, 8);
    memcpy(record + 24, &low, 8);
    if (body) memcpy(record + HEADER, b, (size_t)n);
    struct stat st;
    int fd = segment_fd(&s->segments[i]);
    fstat(fd, &st);
    int64_t done = write(fd, record, (size_t)(HEADER + body));
    free(record);
    if (done != HEADER + body) {
        /* A short write is cut back, so the next record follows a whole one. */
        int cut = done > 0 ? ftruncate(fd, st.st_size) : 0;
        (void)cut;
        return -1;
    }
    table_put(&s->fresh, (Slot){ high, low, slot_at(i, st.st_size), kind == NAMED ? word(b + 16) : 0 });
    s->segments[i].scanned = st.st_size + HEADER + body;
    return 0;
}

int64_t avra_engine_store_contains(void* p, int64_t high, int64_t low);

/* Keeps `n` octets under (high, low), a blob of `big` octets or more in a file of its own: written again where an index
   names it and its octets are gone. 0, or -1 when it can't. */
int64_t avra_engine_store_put(void* p, int64_t high, int64_t low, const uint8_t* b, int64_t n, int64_t big) {
    Store* s = p;
    if (avra_engine_store_contains(p, high, low) == 0) return 0;
    if (n < big) return appended(s, high, low, b, n, IN_SEGMENT);
    char file[1100], staged[1120];
    blob_path(s, high, low, file, sizeof file);
    snprintf(staged, sizeof staged, "%s.%d", file, (int)getpid());
    int fd = open(staged, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return -1;
    int64_t done = write(fd, b, (size_t)n);
    close(fd);
    if (done != n || rename(staged, file) != 0) {
        unlink(staged);
        return -1;
    }
    return appended(s, high, low, NULL, n, OWN_FILE);
}

static int64_t got_length;

/* Where the octets of (high, low) lie, mapped, their length kept for `avra_engine_store_got_length`; null when absent. */
const void* avra_engine_store_got(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!found(s, high, low, &at)) return NULL;
    Segment* g = &s->segments[slot_segment(at)];
    if (!record_mapped(g, slot_offset(at))) return NULL;
    const uint8_t* record = g->map + slot_offset(at);
    got_length = word(record);
    if (word(record + 8) != OWN_FILE) return record + HEADER;
    char file[1100];
    blob_path(s, high, low, file, sizeof file);
    s->io_reads++;
    int fd = open(file, O_RDONLY);
    if (fd < 0) return NULL;
    void* m = got_length ? mmap(NULL, (size_t)got_length, PROT_READ, MAP_SHARED, fd, 0) : NULL;
    close(fd);
    return m == MAP_FAILED ? NULL : m;
}

int64_t avra_engine_store_got_length(void) { return got_length; }

/* 0 where the octets of (high, low) are kept here, read from nowhere to say so; -1 where they are not. */
int64_t avra_engine_store_contains(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!found(s, high, low, &at)) return -1;
    Segment* g = &s->segments[slot_segment(at)];
    if (!record_mapped(g, slot_offset(at))) return -1;
    if (word(g->map + slot_offset(at) + 8) != OWN_FILE) return 0;
    char file[1100];
    blob_path(s, high, low, file, sizeof file);
    return access(file, F_OK) == 0 ? 0 : -1;
}

/* (high, low) as a file of its own, named by the hash: written once where its octets lie in a segment, so placing a
   blob twice is one file. 0; -1 where the store holds no such blob; -2 where the file cannot be written. */
int64_t avra_engine_store_placed(void* p, int64_t high, int64_t low) {
    Slot at;
    if (!found(p, high, low, &at)) return -1;
    char file[1100], staged[1120];
    blob_path(p, high, low, file, sizeof file);
    if (access(file, F_OK) == 0) return 0;
    const uint8_t* b = avra_engine_store_got(p, high, low);
    if (!b && got_length) return -1;
    snprintf(staged, sizeof staged, "%s.%d", file, (int)getpid());
    int fd = open(staged, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return -2;
    int64_t done = got_length ? write(fd, b, (size_t)got_length) : 0;
    close(fd);
    if (done == got_length && rename(staged, file) == 0) return 0;
    unlink(staged);
    return -2;
}

/* How many octets a sweep gathers of what it writes again before it appends them. */
static const int64_t COPIES_AT = (int64_t)1 << 22;

/* What a sweep gathered, appended to its own segment whole; -1, and the sweep refused, where it cannot be. */
static int copies_appended(Store* s) {
    int fd = s->copied ? segment_fd(&s->segments[s->copy]) : -1;
    for (int64_t at = 0; at < s->copied;) {
        ssize_t n = write(fd, s->copies + at, (size_t)(s->copied - at));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { s->copy_failed = 1; break; }
        at += n;
    }
    s->copy_octets += s->copied;
    s->copied = 0;
    return s->copy_failed ? -1 : 0;
}

/* The segment a sweep writes again what it keeps in, made and locked under a name no store opens until it is whole. */
static int64_t copy_segment(Store* s) {
    if (s->copy >= 0) return s->copy;
    char name[NAME], file[1200];
    static int64_t made = 0;
    snprintf(name, sizeof name, "%d-%lld-%lld-kept.seg", (int)getpid(), (long long)time(NULL), (long long)++made);
    snprintf(file, sizeof file, "%s/%s.staged", s->segments_dir, name);
    int fd = open(file, O_RDWR | O_CREAT | O_APPEND, 0644);
    if (fd < 0) return -1;
    s->copy = segment_added(s, name, 1);
    segment_held(&s->segments[s->copy], fd);
    s->segments[s->copy].staged = 1;
    s->copy_octets = 0;
    return s->copy;
}

/* The record `v` lies at, gathered to be written again. */
static int copy_gathered(Store* s, Slot v) {
    const uint8_t* at = s->segments[slot_segment(v)].map + slot_offset(v);
    int64_t size = HEADER + (word(at + 8) == OWN_FILE ? 0 : padded(word(at)));
    int64_t i = copy_segment(s);
    if (i < 0) { s->copy_failed = 1; return -1; }
    if (s->copied + size > s->copy_room) {
        if (copies_appended(s) != 0) return -1;
        int64_t room = size > COPIES_AT ? size : COPIES_AT;
        if (room > s->copy_room) {
            free(s->copies);
            s->copies = malloc((size_t)room);
            s->copy_room = s->copies ? room : 0;
            if (!s->copies) { s->copy_failed = 1; return -1; }
        }
    }
    memcpy(s->copies + s->copied, at, (size_t)size);
    s->copied += size;
    Segment* g = &s->segments[i];
    v.at = slot_at(i, g->scanned);
    table_put(&s->fresh, v);
    g->scanned += size;
    return 0;
}

/* The record of (high, low) written again where the segment it stands in is to go; it stands where it was until then. */
int64_t avra_engine_store_kept_anew(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!found(s, high, low, &at)) return -1;
    Segment* g = &s->segments[slot_segment(at)];
    if (!g->doomed) return 0;
    return record_mapped(g, slot_offset(at)) ? copy_gathered(s, at) : -1;
}

int64_t avra_engine_store_io_reads(void* p) { return ((Store*)p)->io_reads; }
int64_t avra_engine_store_torn(void* p) { return ((Store*)p)->torn; }
int64_t avra_engine_store_fresh_count(void* p) { return ((Store*)p)->fresh.used; }
int64_t avra_engine_store_scanned_octets(void* p) { return ((Store*)p)->scanned_octets; }
int64_t avra_engine_store_merge_steps(void* p) { return ((Store*)p)->merge_steps; }
int64_t avra_engine_store_merge_slots(void* p) { return ((Store*)p)->merge_slots; }

void avra_engine_store_released(void* p);

void avra_engine_store_close(void* p) {
    Store* s = p;
    sealing_ended(s);
    avra_engine_store_released(p);
    for (int64_t i = 0; i < s->count; i++) {
        segment_fd_closed(&s->segments[i]);
    }
    if (s->standing >= 0 && s->standing_by == getpid()) close(s->standing);
    tiers_closed(s);
    free(s->named);
    free(s->fresh.slots);
    free(s->going);
    free(s->segments);
    free(s);
}

/* A NAME: a hash that names another, the newest naming winning. Its record holds the named hash's two words and when it
   was written: after the one it replaces, whatever the clock says. */

int64_t avra_engine_store_name(void* p, int64_t high, int64_t low, int64_t named_high, int64_t named_low) {
    struct timespec now;
    clock_gettime(CLOCK_REALTIME, &now);
    int64_t written = (int64_t)now.tv_sec * 1000000000 + now.tv_nsec;
    Slot was;
    if (found(p, high, low, &was) && was.written >= written) written = was.written + 1;
    int64_t body[3] = { named_high, named_low, written };
    return appended(p, high, low, (const uint8_t*)body, 24, NAMED);
}

/* After a fork: the child writes a segment of its own, and leaves the parent's to the parent. */
void avra_engine_store_forked(void* p) { held_here(p); }

/* What other writers appended since this store opened taken in: new segments, and what known ones grew by — one whose
   writer is gone only where `all` are looked at. A segment listed that could not be opened before is tried again. */
static int64_t taken_in(Store* s, int all) {
    DIR* d = opendir(s->segments_dir);
    if (!d) return 0;
    int64_t before = s->fresh.used;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (!ends_in(e->d_name, ".seg")) continue;
        int64_t i = segment_known(s, e->d_name);
        if (i >= 0 && i == s->writer) continue;
        if (i < 0 || s->segments[i].gone) {
            segment_met(s, i < 0 ? segment_added(s, e->d_name, 0) : i);
            continue;
        }
        Segment* g = &s->segments[i];
        if (g->settled && !all) continue;
        if (g->settled && segment_size(g) == g->scanned) g->seen = g->scanned; else segment_scanned(s, i, 0);
    }
    closedir(d);
    return s->fresh.used - before;
}

int64_t avra_engine_store_refreshed(void* p) { return taken_in(p, 0); }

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

/* Whether every segment standing is one this store knows, as long as when it was last scanned: no other store removes
   one, so as many as it knows are those. */
static int unmoved(Store* s) {
    int64_t known = 0;
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->staged) continue;
        known++;
        if (!g->own && segment_size(g) != g->seen) return 0;
    }
    return segments_standing(s) == known;
}

/* Whether no other store stands open here now: asked, never waited for. */
int64_t avra_engine_store_stands_alone(void* p) {
    Store* s = p;
    if (s->standing < 0) return 0;
    int alone = stood(s, LOCK_EX | LOCK_NB) == 0;
    stood(s, LOCK_SH);
    return alone;
}

/* The hash a blob's file is named by, read from its name: 0 where the name is no hash's. */
static int named_hash(const char* name, int64_t* high, int64_t* low) {
    if (strlen(name) != 32) return 0;
    char half[17] = { 0 }, *end;
    memcpy(half, name, 16);
    unsigned long long h = strtoull(half, &end, 16);
    if (*end) return 0;
    memcpy(half, name + 16, 16);
    unsigned long long l = strtoull(half, &end, 16);
    if (*end) return 0;
    *high = (int64_t)h;
    *low = (int64_t)l;
    return 1;
}

/* Whether no record this store knows of (high, low) stands. */
static int unrecorded(Store* s, int64_t high, int64_t low) {
    Slot at;
    return !found(s, high, low, &at);
}

/* The files no record this store knows names, listed to go in turn — what a sweep that died between a segment and its
   files left among them. A build may be writing one now, so each is looked up again in the hold that takes it. What
   there is no room to list is left for the next sweep. */
static void files_going(Store* s) {
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    s->going_count = s->going_at = 0;
    DIR* d = opendir(blobs);
    if (!d) return;
    int64_t room = 0;
    struct dirent* e;
    while ((e = readdir(d))) {
        int64_t high, low;
        if (!named_hash(e->d_name, &high, &low) || !unrecorded(s, high, low)) continue;
        if (s->going_count == room) {
            int64_t more = room ? room * 2 : 1024;
            char (*grown)[33] = realloc(s->going, (size_t)more * 33);
            if (!grown) break;
            s->going = grown;
            room = more;
        }
        memcpy(s->going[s->going_count++], e->d_name, 33);
    }
    closedir(d);
}

/* The most a hold lets go of: segments and files alike. */
enum { HOLD_MOST = 16 };

/* The doomed segment after `from` that still stands; -1 where none does. */
static int64_t doomed_after(Store* s, int64_t from) {
    for (int64_t i = from; i < s->count; i++) if (s->segments[i].doomed && !s->segments[i].gone) return i;
    return -1;
}

/* Every file left staged in `dir` by a process that is gone, gone too: each is named by the process that wrote it. */
static void staged_removed(const char* dir) {
    DIR* d = opendir(dir);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        pid_t by = (pid_t)strtol(e->d_name, NULL, 10);
        if (!ends_in(e->d_name, ".staged") || (by > 0 && (kill(by, 0) == 0 || errno != ESRCH))) continue;
        char file[1200];
        snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
        unlink(file);
    }
    closedir(d);
}

/* A SWEEP BEGUN: every segment standing now is to go — this store's own among them, so what it wrote goes too unless it
   is kept — and what this store's reader leased is kept. */
void avra_engine_store_sweeping(void* p) {
    Store* s = p;
    taken_in(s, 1);
    if (s->writer >= 0) {
        Segment* g = &s->segments[s->writer];
        flock(segment_fd(g), LOCK_UN);
        segment_mapped(g);
        g->seen = g->length;
        g->own = 0;
        s->writer = -1;
    }
    for (int64_t i = 0; i < s->count; i++) s->segments[i].doomed = !s->segments[i].gone && !s->segments[i].staged;
    s->swept = s->holds = s->hold_most = s->hold_micros = 0;
    staged_removed(s->segments_dir);
    staged_removed(s->tiers_dir);
    leases_kept(s);
}

/* What was written again appended whole, and, where it is much, an index that covers it staged: done beside builds, what
   it replaces standing. -1 where the disk refused it: nothing more goes. */
static int copy_ready(Store* s) {
    if (s->copy < 0) return 0;
    if (s->copied) s->index_ready = 0;
    if (!s->copy_failed) copies_appended(s);
    if (s->copy_failed) {
        char staged[1200];
        snprintf(staged, sizeof staged, "%s/%s.staged", s->segments_dir, s->segments[s->copy].name);
        unlink(staged);
        return -1;
    }
    segment_mapped(&s->segments[s->copy]);
    if (s->index_ready || s->copy_octets < COPIES_AT) return 0;
    s->index_ready = tier_merged(s, 1) == 0;
    return s->index_ready ? 0 : -1;
}

/* The copy put among the segments, and the index that covers it over the old one, at once: no store opens between. */
static int copy_placed(Store* s) {
    Segment* g = &s->segments[s->copy];
    char file[1200], staged[1210];
    segment_path(g, file, sizeof file);
    snprintf(staged, sizeof staged, "%s.staged", file);
    if (rename(staged, file) != 0) { s->copy_failed = 1; return -1; }
    g->staged = g->own = 0;
    g->seen = g->length;
    if (s->index_ready) tier_placed(s);
    s->index_ready = 0;
    s->copy = -1;
    return 0;
}

/* Up to `HOLD_MOST` doomed segments, then files, let go: how many. A segment a writer locks stands. */
static int64_t some_let_go(Store* s) {
    int64_t gone = 0;
    for (int64_t i = doomed_after(s, 0); i >= 0 && gone < HOLD_MOST; i = doomed_after(s, i + 1)) {
        Segment* g = &s->segments[i];
        char file[1200];
        segment_path(g, file, sizeof file);
        if (flock(segment_fd(g), LOCK_EX | LOCK_NB) != 0 || unlink(file) != 0) { g->doomed = 0; continue; }
        segment_fd_closed(g);
        g->gone = 1;
        gone++;
    }
    for (; gone < HOLD_MOST && s->going_at < s->going_count; s->going_at++, gone++) {
        int64_t high, low;
        if (!named_hash(s->going[s->going_at], &high, &low) || !unrecorded(s, high, low)) continue;
        char file[1100];
        snprintf(file, sizeof file, "%s/blobs/%s", s->dir, s->going[s->going_at]);
        unlink(file);
    }
    return gone;
}

static int64_t micros(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (int64_t)now.tv_sec * 1000000 + now.tv_nsec / 1000;
}

enum { SWEPT = 0, MORE = 1, STANDS = 2, MOVED = 3, REFUSED = -1 };

/* ONE STEP OF A SWEEP, one hold at most: SWEPT once everything doomed has gone and the index forgets it; MORE where there
   is more to let go of; STANDS where another store stands open; MOVED where segments were made since this store last took
   them in — taken in now, to be marked before the next step; STANDS too where one cannot be
   taken in, since what it records is not known; REFUSED where what is kept could not be written again. */
int64_t avra_engine_store_swept(void* p) {
    Store* s = p;
    if (copy_ready(s) != 0) return REFUSED;
    if (s->copy < 0 && doomed_after(s, 0) < 0 && !s->going_count) files_going(s);
    if (s->copy < 0 && doomed_after(s, 0) < 0 && s->going_at == s->going_count) {
        s->going_count = s->going_at = 0;
        avra_engine_store_merged(p);
        char old[1024];
        snprintf(old, sizeof old, "%s/index", s->dir);
        unlink(old);
        return SWEPT;
    }
    if (s->standing < 0 || stood(s, LOCK_EX | LOCK_NB) != 0) {
        if (s->standing >= 0) stood(s, LOCK_SH);
        return STANDS;
    }
    int64_t began = micros(), gone = 0;
    int still = unmoved(s);
    if (still && s->copy >= 0) copy_placed(s);
    else if (still) gone = some_let_go(s);
    stood(s, LOCK_SH);
    int64_t took = micros() - began;
    s->holds++;
    s->swept += gone;
    if (gone > s->hold_most) s->hold_most = gone;
    if (took > s->hold_micros) s->hold_micros = took;
    if (s->copy_failed) return REFUSED;
    if (still) return MORE;
    taken_in(s, 1);
    s->going_count = s->going_at = 0;
    return unmoved(s) ? MOVED : STANDS;
}

/* What the last sweep did: 0 how many segments and files went, 1 in how many holds, 2 the most one let go of, 3 how many
   microseconds the longest took. */
int64_t avra_engine_store_sweep_told(void* p, int64_t what) {
    Store* s = p;
    return what == 0 ? s->swept : what == 1 ? s->holds : what == 2 ? s->hold_most : s->hold_micros;
}

/* How many files lie here that no record names: what a sweep that died left. Nothing is written. */
int64_t avra_engine_store_files_stray(void* p) {
    Store* s = p;
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    DIR* d = opendir(blobs);
    if (!d) return 0;
    int64_t stray = 0, high, low;
    struct dirent* e;
    while ((e = readdir(d))) stray += named_hash(e->d_name, &high, &low) && unrecorded(s, high, low);
    closedir(d);
    return stray;
}

/* A TURN every store here takes to read what a name names and name it anew, one at a time: the lock it is held by, or
   -1 where it cannot be. */
int64_t avra_engine_store_turn_taken(void* p) {
    Store* s = p;
    char file[1100];
    snprintf(file, sizeof file, "%s/turn", s->dir);
    int fd = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    int r = fd < 0 ? 0 : -1;
    while (r != 0) r = flock(fd, LOCK_EX) == 0 || errno != EINTR ? 0 : -1;
    return fd;
}

void avra_engine_store_turn_ended(int64_t turn) { if (turn >= 0) close((int)turn); }

/* How many big blobs the segments standing record whose file is gone: none in a whole store. Nothing is written. */
int64_t avra_engine_store_files_lost(void* p) {
    Store* s = p;
    Table seen = { 0 };
    int64_t lost = 0;
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        segment_mapped(g);
        for (int64_t at = 0; g->map && !g->gone && at + HEADER <= g->length;) {
            int64_t n = word(g->map + at), kind = word(g->map + at + 8);
            int64_t body = kind == OWN_FILE ? 0 : padded(n), high = word(g->map + at + 16), low = word(g->map + at + 24);
            if (n < 0 || kind < IN_SEGMENT || kind > SLOTS || at + HEADER + body > g->length) break;
            if (kind == OWN_FILE && !probe(seen.slots, seen.capacity, high, low)) {
                table_put(&seen, (Slot){ high, low, slot_at(i, at), 0 });
                char file[1100];
                blob_path(s, high, low, file, sizeof file);
                lost += access(file, F_OK) != 0;
            }
            at += HEADER + body;
        }
    }
    free(seen.slots);
    return lost;
}

/* The octets the store's files hold: each standing segment and each blob's own file. */
int64_t avra_engine_store_octets(void* p) {
    Store* s = p;
    int64_t total = 0;
    struct stat st;
    for (int64_t i = 0; i < s->count; i++) {
        int64_t size = s->segments[i].gone ? 0 : segment_size(&s->segments[i]);
        total += size > 0 ? size : 0;
    }
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    DIR* d = opendir(blobs);
    if (!d) return total;
    struct dirent* e;
    while ((e = readdir(d))) {
        char file[1100];
        snprintf(file, sizeof file, "%s/%s", blobs, e->d_name);
        if (e->d_name[0] != '.' && stat(file, &st) == 0) total += st.st_size;
    }
    closedir(d);
    return total;
}

/* A LEASE: a reader's hold on blobs it reads by their files, a file of hashes under `leases/`, locked while its reader
   lives. Its store stands open meanwhile, so no other lets anything go; its own sweep keeps what it leased. A lease whose
   reader died is unlocked, holds nothing, and goes. */

/* (high, low) held for this store's reader until it is released: 0, or the errno the system refused the lease with. */
int64_t avra_engine_store_leased(void* p, int64_t high, int64_t low) {
    Store* s = p;
    static int64_t made = 0;
    held_here(s);
    if (s->lease < 0) {
        snprintf(s->lease_path, sizeof s->lease_path, "%s/leases/%d-%lld.lease", s->dir, (int)getpid(), (long long)++made);
        s->lease = open(s->lease_path, O_RDWR | O_CREAT | O_APPEND, 0644);
        if (s->lease >= 0) flock(s->lease, LOCK_EX);
    }
    int64_t words[2] = { high, low };
    int64_t fault = s->lease < 0 ? errno : 0;
    if (s->lease >= 0) {
        errno = 0;
        if (write(s->lease, words, sizeof words) != (ssize_t)sizeof words) fault = errno ? errno : EIO;
    }
    return fault;
}

/* Every blob this store's reader leased let go. */
void avra_engine_store_released(void* p) {
    Store* s = p;
    held_here(s);
    if (s->lease < 0) return;
    unlink(s->lease_path);
    close(s->lease);
    s->lease = -1;
}

/* Whether the process that locked the file open at `fd` is gone: its lock is then taken here, and held. */
static int owner_gone(int fd) { return flock(fd, LOCK_EX | LOCK_NB) == 0; }

/* Every hash the lease in `file` holds, kept anew; the lease unlinked instead where its reader is gone. */
static void lease_kept(Store* s, const char* file) {
    int fd = open(file, O_RDONLY);
    if (fd < 0) return;
    if (owner_gone(fd)) {
        unlink(file);
        flock(fd, LOCK_UN);
        close(fd);
        return;
    }
    int64_t words[2];
    while (read(fd, words, sizeof words) == (ssize_t)sizeof words) avra_engine_store_kept_anew(s, words[0], words[1]);
    close(fd);
}

/* What every live lease holds kept anew, and each dead one let go. */
static void leases_kept(Store* s) {
    char leases[1024];
    snprintf(leases, sizeof leases, "%s/leases", s->dir);
    DIR* d = opendir(leases);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        size_t len = strlen(e->d_name);
        if (len < 7 || strcmp(e->d_name + len - 6, ".lease") != 0) continue;
        char file[1100];
        snprintf(file, sizeof file, "%s/%s", leases, e->d_name);
        lease_kept(s, file);
    }
    closedir(d);
}

/* A MEMORY STORE'S FILES: a directory of its own under the machine's temporary directory, its `owner.lock` locked while
   its process lives. It goes when the store closes or the process exits, and a store opening one first collects every
   such directory whose owner is gone. */

typedef struct { char* dir; int lock; } Scratch;

static Scratch* scratches = NULL;
static int64_t scratch_count = 0;

/* The directory `dir` gone, with the files it holds. */
static void scratch_removed(const char* dir) {
    DIR* d = opendir(dir);
    if (d) {
        struct dirent* e;
        while ((e = readdir(d))) {
            if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
            char file[1100];
            snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
            unlink(file);
        }
        closedir(d);
    }
    rmdir(dir);
}

/* Every directory this process still holds, gone as it exits. */
static void scratches_removed(void) {
    for (int64_t i = 0; i < scratch_count; i++) scratch_removed(scratches[i].dir);
}

/* Every memory store's directory under `tmp` whose owner is gone, collected. The names are read whole before any is
   removed: a directory changed while it is read may skip an entry that stands. */
static void gone_owners_collected(const char* tmp) {
    DIR* d = opendir(tmp);
    if (!d) return;
    char** names = NULL;
    int64_t count = 0;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, "avra-engine-", 12) != 0) continue;
        names = realloc(names, (size_t)(count + 1) * sizeof(char*));
        names[count++] = strdup(e->d_name);
    }
    closedir(d);
    for (int64_t i = 0; i < count; i++) {
        char dir[1100], lock[1200];
        snprintf(dir, sizeof dir, "%s/%s", tmp, names[i]);
        snprintf(lock, sizeof lock, "%s/owner.lock", dir);
        int fd = open(lock, O_RDONLY);
        if (fd >= 0) {
            if (owner_gone(fd)) scratch_removed(dir);
            close(fd);
        }
        free(names[i]);
    }
    free(names);
}

/* The directory `dir` made this process's own, under `tmp`, every directory there whose owner is gone collected
   first: 0, or -1 where it cannot be made or locked. */
int64_t avra_engine_scratch_opened(const char* tmp, const char* dir) {
    gone_owners_collected(tmp);
    if (mkdir(dir, 0755) != 0 && errno != EEXIST) return -1;
    char lock[1200];
    snprintf(lock, sizeof lock, "%s/owner.lock", dir);
    int fd = open(lock, O_RDWR | O_CREAT, 0644);
    if (fd < 0) return -1;
    flock(fd, LOCK_EX);
    static int armed = 0;
    if (!armed) armed = atexit(scratches_removed) == 0;
    scratches = realloc(scratches, (size_t)(scratch_count + 1) * sizeof(Scratch));
    scratches[scratch_count++] = (Scratch){ strdup(dir), fd };
    return 0;
}

/* The directory `dir` gone now, and no longer this process's. */
void avra_engine_scratch_closed(const char* dir) {
    for (int64_t i = 0; i < scratch_count; i++) {
        if (strcmp(scratches[i].dir, dir) != 0) continue;
        scratch_removed(dir);
        close(scratches[i].lock);
        free(scratches[i].dir);
        scratches[i] = scratches[--scratch_count];
        return;
    }
}

/* THE STORE'S OWN JOB — a compaction — is run by one process at a time: the first to take the job's lock holds it while
   it lives, and every other is told the job is taken. 1 where this process holds it, 0 where it does not. */
int64_t avra_engine_store_job_taken(void* p) {
    Store* s = p;
    char file[1100];
    snprintf(file, sizeof file, "%s/job", s->dir);
    int fd = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (fd < 0) return 0;
    if (flock(fd, LOCK_EX | LOCK_NB) != 0) {
        close(fd);
        return 0;
    }
    return 1;
}
