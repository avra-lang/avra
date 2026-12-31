
/* ── A table: open addressing over a power of two, never more than 7/8 full ── */

static void table_put(Table* t, Slot v);

static void table_grow(Table* t) {
    Table old = *t;
    t->capacity = t->capacity ? t->capacity * 2 : 1024;
    t->slots = calloc((size_t)t->capacity, sizeof(Slot));
    t->used = 0;
    for (int64_t i = 0; i < old.capacity; i++) if (!empty(&old.slots[i])) table_put(t, old.slots[i]);
    free(old.slots);
}

/* Puts `v`, replacing the slot of its hash where one stands — but never a name by one written before it: segments are
   read in the directory's order, not in the order they were written. */
static void table_put(Table* t, Slot v) {
    if ((t->used + 1) * 8 > t->capacity * 7) table_grow(t);
    int64_t mask = t->capacity - 1;
    for (int64_t i = v.low & mask;; i = (i + 1) & mask) {
        Slot* at = &t->slots[i];
        t->steps++;
        if (empty(at)) { *at = v; t->used++; return; }
        if (at->high != v.high || at->low != v.low) continue;
        if (v.written >= at->written) *at = v;
        return;
    }
}

static const Slot* probe(const Slot* slots, int64_t capacity, int64_t high, int64_t low) {
    if (!capacity) return NULL;
    int64_t mask = capacity - 1;
    for (int64_t i = low & mask;; i = (i + 1) & mask) {
        const Slot* at = &slots[i];
        if (empty(at)) return NULL;
        if (at->high == high && at->low == low) return at;
    }
}

static const Cover* tier_covers(const Tier* t) { return (const Cover*)(t->map + sizeof(TierHead)); }
static const Slot* tier_slots(const Tier* t) { return (const Slot*)(tier_covers(t) + t->head.covers); }

/* A tier's slot with its segment this store's; 0 where that segment is gone. */
static int tier_slot(Store* s, const Tier* t, const Slot* at, Slot* out) {
    int64_t i = t->segment[slot_segment(*at)];
    if (i < 0 || s->segments[i].gone) return 0;
    *out = *at;
    out->at = slot_at(i, slot_offset(*at));
    return 1;
}

/* Where (high, low) lies in a segment that stands: 0 where the store holds no such hash. A blob is the same wherever it
   is found; a name is the one written last, so each table is asked. */
static int found(Store* s, int64_t high, int64_t low, Slot* out) {
    const Slot* at = probe(s->fresh.slots, s->fresh.capacity, high, low);
    int met = at && !s->segments[slot_segment(*at)].gone;
    if (met) *out = *at;
    for (int64_t k = s->tier_count - 1; k >= 0 && !(met && !out->written); k--) {
        const Tier* t = &s->tiers[k];
        Slot other;
        if (!t->map || !(at = probe(tier_slots(t), t->head.capacity, high, low))) continue;
        if (!tier_slot(s, t, at, &other) || (met && other.written <= out->written)) continue;
        *out = other;
        met = 1;
    }
    return met;
}

/* ── Segments ── */

static int64_t name_hash(const char* name) {
    uint64_t h = 1469598103934665603u;
    for (; *name; name++) h = (h ^ (uint8_t)*name) * 1099511628211u;
    return (int64_t)(h ^ h >> 32);
}

/* Where the segment `name` is told in the table of names, or the empty place it would be. */
static int32_t* segment_place(Store* s, const char* name) {
    int64_t mask = s->named_capacity - 1;
    int64_t i = name_hash(name) & mask;
    while (s->named[i] >= 0 && strcmp(s->segments[s->named[i]].name, name) != 0) i = (i + 1) & mask;
    return &s->named[i];
}

/* The segment `name`, or -1 where this store knows none. */
static int64_t segment_known(Store* s, const char* name) { return s->named ? *segment_place(s, name) : -1; }

static int64_t segment_added(Store* s, const char* name, int own) {
    if (s->count == s->room) {
        s->room = s->room ? s->room * 2 : 16;
        s->segments = realloc(s->segments, (size_t)s->room * sizeof(Segment));
        s->named_capacity = s->room * 2;
        s->named = realloc(s->named, (size_t)s->named_capacity * sizeof(int32_t));
        memset(s->named, 0xff, (size_t)s->named_capacity * sizeof(int32_t));
        for (int64_t i = 0; i < s->count; i++) *segment_place(s, s->segments[i].name) = (int32_t)i;
    }
    Segment* g = &s->segments[s->count];
    memset(g, 0, sizeof *g);
    g->in = s->segments_dir;
    snprintf(g->name, sizeof g->name, "%s", name);
    g->fd = -1;
    g->own = own;
    *segment_place(s, name) = (int32_t)s->count;
    return s->count++;
}

static void segment_path(const Segment* g, char* out, size_t room) { snprintf(out, room, "%s/%s", g->in, g->name); }

/* The descriptor segment `g` is read and locked through, opened by this process the first time it is wanted: one another
   process opened before a fork is forgotten, never closed — the fork closed it, and the number may name a file opened
   since — and the segment opened again by its path. -1 where it cannot be. */
static int segment_fd(Segment* g) {
    if (g->opened_by == getpid()) return g->fd;
    char file[1200];
    segment_path(g, file, sizeof file);
    g->opened_by = getpid();
    g->fd = g->gone ? -1 : open(file, O_RDWR);
    return g->fd;
}

static void segment_held(Segment* g, int fd) {
    g->fd = fd;
    g->opened_by = getpid();
}

/* `g`'s descriptor let go: the next that wants it opens it again. */
static void segment_fd_closed(Segment* g) {
    if (g->opened_by == getpid() && g->fd >= 0) close(g->fd);
    g->opened_by = 0;
    g->fd = -1;
}

/* How long `g` is now, through its descriptor where this process holds one, else by its path: -1 where it cannot be
   told. */
static int64_t segment_size(const Segment* g) {
    struct stat st;
    char file[1200];
    if (g->opened_by == getpid() && g->fd >= 0) return fstat(g->fd, &st) == 0 ? st.st_size : -1;
    segment_path(g, file, sizeof file);
    return stat(file, &st) == 0 ? st.st_size : -1;
}

/* The segment's length taken again, mapped anew only where it grew past its reserve: the map before stays standing, since
   a value may still be read where it lies there. A segment that cannot be opened keeps the map it had. */
static void segment_mapped(Segment* g) {
    struct stat st;
    int fd = segment_fd(g);
    if (fd < 0 || fstat(fd, &st) != 0) return;
    if (g->map && st.st_size <= g->reserved) {
        g->length = st.st_size;
        return;
    }
    if (st.st_size == 0) return;
    int64_t reserve = st.st_size * 2 > RESERVED ? st.st_size * 2 : RESERVED;
    void* m = mmap(NULL, (size_t)reserve, PROT_READ, MAP_SHARED, fd, 0);
    if (m == MAP_FAILED) return;
    g->map = m;
    g->length = st.st_size;
    g->reserved = reserve;
}

/* Whether the whole record at `offset` of `g` lies mapped — its header, and its body where the segment holds it —
   the segment mapped again once where it grew past its map. One whose writer is gone grows no more, and is read through
   its map alone. */
static int record_mapped(Segment* g, int64_t offset) {
    for (int again = 0; again < 2; again++) {
        if (again) segment_mapped(g);
        if (again && g->settled) segment_fd_closed(g);
        if (!g->map || offset + HEADER > g->length) continue;
        int64_t n = word(g->map + offset), kind = word(g->map + offset + 8);
        if (kind == OWN_FILE || offset + HEADER + n <= g->length) return 1;
    }
    return 0;
}

/* When the name whose record is at `offset` of `g` was written: its third word. */
static int64_t written_at(const Segment* g, int64_t offset) {
    return offset + HEADER + 24 <= g->length ? word(g->map + offset + HEADER + 16) : 0;
}

/* Segment `i` read by its slots where it is sealed: each slot of a record not yet scanned into the fresh table, 32
   octets read a record. 0 where it is not sealed, and is walked instead. */
static int sealed_read(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    if (!g->map || g->length < HEADER + TRAILER) return 0;
    const uint8_t* trailer = g->map + g->length - TRAILER;
    int64_t mark = word(trailer), at = word(trailer + 8), count = word(trailer + 16);
    if ((mark != TRAILER_MARK && mark != KINDS_MARK) || at < 0 || count < 0) return 0;
    if (at + HEADER + count * SLOT_WORDS * 8 + TRAILER != g->length || word(g->map + at + 8) != SLOTS) return 0;
    for (int64_t k = 0; k < count; k++) {
        const uint8_t* slot = g->map + at + HEADER + k * SLOT_WORDS * 8;
        int64_t offset = word(slot + 16), written = word(slot + 24);
        if (offset < g->scanned) continue;
        if (mark == KINDS_MARK) written = written == NAMED ? written_at(g, offset) : 0;
        table_put(&s->fresh, (Slot){ word(slot), word(slot + 8), slot_at(i, offset), written });
    }
    g->scanned = g->length;
    s->scanned_octets += count * SLOT_WORDS * 8 + TRAILER;
    return 1;
}

/* Every whole record of segment `i` not yet scanned, into the fresh table; a dead writer's torn tail cut. */
static void segment_scanned(Store* s, int64_t i, int dead) {
    Segment* g = &s->segments[i];
    segment_mapped(g);
    g->seen = g->length;
    if (g->length <= g->scanned || sealed_read(s, i)) return;
    int64_t at = g->scanned;
    while (at + HEADER <= g->length) {
        int64_t n = word(g->map + at), kind = word(g->map + at + 8);
        int64_t body = kind == OWN_FILE ? 0 : padded(n);
        if (n < 0 || kind < IN_SEGMENT || kind > SLOTS || at + HEADER + body > g->length) break;
        Slot v = { word(g->map + at + 16), word(g->map + at + 24), slot_at(i, at), kind == NAMED ? written_at(g, at) : 0 };
        if (kind != SLOTS) table_put(&s->fresh, v);
        at += HEADER + body;
    }
    s->scanned_octets += at - g->scanned;
    g->scanned = at;
    if (at < g->length && dead && ftruncate(segment_fd(g), at) == 0) {
        s->torn += g->length - at;
        segment_mapped(g);
        g->seen = g->length;
    }
}

/* Segment `i` read past what the tiers cover, and whether its writer is gone: one that wrote locks it while it lives.
   A segment that cannot be opened is as one gone, until a refresh opens it. */
static void segment_met(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    g->gone = 0;
    segment_fd_closed(g);
    int fd = segment_fd(g);
    if (fd < 0) { g->gone = 1; return; }
    int dead = flock(fd, LOCK_EX | LOCK_NB) == 0;
    if (dead) flock(fd, LOCK_UN);
    segment_scanned(s, i, dead);
    g->settled = dead && g->length > 0;
    if (g->settled) segment_fd_closed(g);
}

/* Whether a directory's entry `name` ends in `end`, and is no longer than a name may be. */
static int ends_in(const char* name, const char* end) {
    size_t len = strlen(name), tail = strlen(end);
    return len > tail && len < NAME && strcmp(name + len - tail, end) == 0;
}

/* ── Tiers ── */

/* The tier `name` mapped: 0, or the error it could not be opened for. One that is no whole tier is told as holding
   nothing, so the next tier written takes its place. */
static int tier_opened(Store* s, const char* name) {
    char file[1200];
    snprintf(file, sizeof file, "%s/%s", s->tiers_dir, name);
    int fd = open(file, O_RDONLY);
    if (fd < 0) return errno;
    s->tiers = realloc(s->tiers, (size_t)(s->tier_count + 1) * sizeof(Tier));
    Tier* t = &s->tiers[s->tier_count++];
    memset(t, 0, sizeof *t);
    snprintf(t->name, sizeof t->name, "%s", name);
    t->stands = 1;
    struct stat st;
    void* m = fstat(fd, &st) == 0 && st.st_size >= (int64_t)sizeof(TierHead)
        ? mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_SHARED, fd, 0) : MAP_FAILED;
    close(fd);
    if (m == MAP_FAILED) return 0;
    TierHead h = *(const TierHead*)m;
    int64_t room = st.st_size - (int64_t)sizeof(TierHead);
    if (h.mark != TIER_MARK || h.covers < 0 || h.covers > room / (int64_t)sizeof(Cover) || h.used < 0 ||
        h.capacity <= h.used || (h.capacity & (h.capacity - 1)) ||
        room - h.covers * (int64_t)sizeof(Cover) != h.capacity * (int64_t)sizeof(Slot)) {
        munmap(m, (size_t)st.st_size);
        return 0;
    }
    t->map = m;
    t->length = st.st_size;
    t->head = h;
    return 0;
}

static void tiers_closed(Store* s) {
    for (int64_t k = 0; k < s->tier_count; k++) {
        if (s->tiers[k].map) munmap((void*)s->tiers[k].map, (size_t)s->tiers[k].length);
        free(s->tiers[k].segment);
    }
    free(s->tiers);
    s->tiers = NULL;
    s->tier_count = 0;
}

/* Every tier standing mapped. One listed and gone was taken in by another since, which the list may not name, so they
   are listed again. */
static void tiers_opened(Store* s) {
    for (int tries = 0, again = 1; again && tries < 16; tries++) {
        tiers_closed(s);
        again = 0;
        DIR* d = opendir(s->tiers_dir);
        if (!d) return;
        struct dirent* e;
        while (!again && (e = readdir(d))) if (ends_in(e->d_name, ".tier")) again = tier_opened(s, e->d_name) == ENOENT;
        closedir(d);
    }
}

/* How far the tiers cover each segment: one that begins past what the others cover counts once one that reaches its
   beginning was met, so they are gone over until none says more. */
static void segments_covered(Store* s) {
    for (int64_t k = 0; k < s->tier_count; k++) {
        Tier* t = &s->tiers[k];
        t->segment = malloc((size_t)(t->head.covers + 1) * sizeof(int64_t));
        for (int64_t j = 0; j < t->head.covers; j++) t->segment[j] = segment_known(s, tier_covers(t)[j].name);
    }
    for (int more = 1, past = 1; more && past;) {
        more = past = 0;
        for (int64_t k = 0; k < s->tier_count; k++) {
            const Tier* t = &s->tiers[k];
            for (int64_t j = 0; j < t->head.covers; j++) {
                const Cover* c = &tier_covers(t)[j];
                if (t->segment[j] < 0) continue;
                Segment* g = &s->segments[t->segment[j]];
                if (c->from > g->covered) { past = 1; continue; }
                if (c->to < g->covered || (c->to == g->covered && !(c->settled && !g->settled))) continue;
                g->covered = g->scanned = c->to;
                g->settled = g->covered_settled = (int)c->settled;
                more = 1;
            }
        }
    }
}

/* The smallest table that holds `n` slots, never fuller than 7/8. */
static int64_t capacity_for(int64_t n) {
    int64_t capacity = 1024;
    while (n * 8 > capacity * 7) capacity *= 2;
    return capacity;
}

/* Whether this store scanned more of `g` than the tiers cover, or found its writer gone where they do not say so. */
static int scanned_past(const Segment* g) {
    return !g->gone && (g->scanned > g->covered || (g->settled && !g->covered_settled));
}

/* The tiers the next one takes in, marked: every one where it is `whole`, else every one not over twice as long as it
   has grown with those before. How many slots and covers they hold with what was scanned, and the largest table. */
static void tiers_taken(Store* s, int whole, int64_t* slots, int64_t* capacity) {
    int64_t covers = 0;
    *slots = s->fresh.used;
    *capacity = 1024;
    for (int64_t i = 0; i < s->count; i++) covers += scanned_past(&s->segments[i]);
    for (int64_t k = 0; k < s->tier_count; k++) s->tiers[k].taken = 0;
    for (int more = 1; more;) {
        more = 0;
        int64_t grown = (int64_t)sizeof(TierHead) + covers * (int64_t)sizeof(Cover) + capacity_for(*slots) * (int64_t)sizeof(Slot);
        for (int64_t k = 0; k < s->tier_count; k++) {
            Tier* t = &s->tiers[k];
            if (t->taken || (!whole && t->length > grown * 2)) continue;
            t->taken = more = 1;
            *slots += t->head.used;
            covers += t->head.covers;
            if (t->head.capacity > *capacity) *capacity = t->head.capacity;
        }
    }
}

/* What is said of a segment joined with what `c` says: one stretch where they meet, and the one that begins first where
   they do not — what the other covered is then read again. */
static void cover_joined(Cover* to, Cover c) {
    int none = !to->settled && to->to == to->from;
    if (none || (c.from < to->from && c.to < to->from)) {
        to->from = c.from;
        to->to = c.to;
        to->settled = c.settled;
    } else if (c.from <= to->to) {
        if (c.to > to->to || (c.to == to->to && c.settled)) { to->to = c.to; to->settled = c.settled; }
        if (c.from < to->from) to->from = c.from;
    }
}

/* A merge the disk refused, said in the system's words: what was staged goes, and the store stands as it was. */
static int64_t merge_refused(Store* s, const char* staged, int err, FILE* f) {
    if (f) fclose(f);
    if (staged) unlink(staged);
    s->tier_staged[0] = 0;
    fprintf(stderr, "the store at %s could not merge its index: %s\n", s->dir, strerror(err));
    return -1;
}

/* `covers` and `t` written whole as the tier staged, under a name no store opens. */
static int64_t tier_written(Store* s, const Cover* covers, int64_t count, const Table* t) {
    static int64_t made = 0;
    char staged[1200];
    snprintf(s->tier_staged, sizeof s->tier_staged, "%d-%lld-%lld.tier", (int)getpid(), (long long)time(NULL), (long long)++made);
    snprintf(staged, sizeof staged, "%s/%s.staged", s->tiers_dir, s->tier_staged);
    struct statvfs disk;
    int64_t need = (int64_t)sizeof(TierHead) + count * (int64_t)sizeof(Cover) + t->capacity * (int64_t)sizeof(Slot);
    if (statvfs(s->dir, &disk) == 0 && (int64_t)disk.f_bavail * (int64_t)disk.f_frsize < need)
        return merge_refused(s, NULL, ENOSPC, NULL);
    FILE* f = fopen(staged, "wb");
    if (!f) return merge_refused(s, NULL, errno, NULL);
    TierHead head = { TIER_MARK, t->capacity, t->used, count };
    errno = 0;
    int whole = fwrite(&head, sizeof head, 1, f) == 1 &&
        fwrite(covers, sizeof(Cover), (size_t)count, f) == (size_t)count &&
        fwrite(t->slots, sizeof(Slot), (size_t)t->capacity, f) == (size_t)t->capacity;
    if (!whole) return merge_refused(s, staged, errno ? errno : EIO, f);
    return fclose(f) == 0 ? 0 : merge_refused(s, staged, errno, NULL);
}

/* A tier staged beside the others, of what this store scanned past them and what the tiers it takes in hold of segments
   that stand: each table gone over once, into one with room for all from the start. */
static int64_t tier_merged(Store* s, int whole) {
    int64_t standing, capacity;
    tiers_taken(s, whole, &standing, &capacity);
    while (standing * 8 > capacity * 7) capacity *= 2;
    Table t = { calloc((size_t)capacity, sizeof(Slot)), capacity, 0, 0 };
    Cover* covers = calloc((size_t)s->count + 1, sizeof(Cover));
    int64_t* told = malloc((size_t)(s->count + 1) * sizeof(int64_t));
    int64_t count = 0, refused = !t.slots || !covers || !told;
    if (refused) merge_refused(s, NULL, ENOMEM, NULL);
    for (int64_t k = 0; !refused && k < s->tier_count; k++) {
        const Tier* from = &s->tiers[k];
        for (int64_t j = 0; from->taken && j < from->head.covers; j++)
            if (from->segment[j] >= 0) cover_joined(&covers[from->segment[j]], tier_covers(from)[j]);
    }
    /* The covers in the order of their segments, those that say nothing dropped, and each segment's place among them. */
    for (int64_t i = 0; !refused && i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (scanned_past(g)) cover_joined(&covers[i], (Cover){ .from = g->covered, .to = g->scanned, .settled = g->settled });
        told[i] = -1;
        if (g->gone || (covers[i].to == covers[i].from && !covers[i].settled)) continue;
        told[i] = count;
        covers[count] = covers[i];
        snprintf(covers[count].name, NAME, "%s", g->name);
        count++;
    }
    for (int64_t k = 0; !refused && k <= s->tier_count; k++) {
        const Tier* from = k < s->tier_count ? &s->tiers[k] : NULL;
        if (from && (!from->taken || !from->map)) continue;
        const Slot* slots = from ? tier_slots(from) : s->fresh.slots;
        for (int64_t j = 0, n = from ? from->head.capacity : s->fresh.capacity; j < n; j++) {
            Slot v = slots[j];
            if (empty(&v) || (from && !tier_slot(s, from, &slots[j], &v)) || told[slot_segment(v)] < 0) continue;
            v.at = slot_at(told[slot_segment(v)], slot_offset(v));
            table_put(&t, v);
        }
    }
    s->merge_steps = t.steps;
    s->merge_slots = standing;
    if (!refused) refused = tier_written(s, covers, count, &t) != 0;
    free(t.slots);
    free(covers);
    free(told);
    return refused ? -1 : 0;
}

/* The tier staged put among the others, and what it took in gone: this store reads on through the maps it has, which
   hold all the new one does. */
static int64_t tier_placed(Store* s) {
    char file[1200], staged[1210];
    snprintf(file, sizeof file, "%s/%s", s->tiers_dir, s->tier_staged);
    snprintf(staged, sizeof staged, "%s.staged", file);
    if (rename(staged, file) != 0) return merge_refused(s, staged, errno, NULL);
    for (int64_t k = 0; k < s->tier_count; k++) {
        Tier* t = &s->tiers[k];
        if (!t->taken || !t->stands) continue;
        char old[1200];
        snprintf(old, sizeof old, "%s/%s", s->tiers_dir, t->name);
        unlink(old);
        t->stands = 0;
    }
    s->tiers = realloc(s->tiers, (size_t)(s->tier_count + 1) * sizeof(Tier));
    Tier* t = &s->tiers[s->tier_count++];
    memset(t, 0, sizeof *t);
    snprintf(t->name, sizeof t->name, "%s", s->tier_staged);
    t->stands = 1;
    s->tier_staged[0] = 0;
    return 0;
}

/* Every tier merged into one of all this store holds in segments that stand. */
int64_t avra_engine_store_merged(void* p) { return tier_merged(p, 1) == 0 ? tier_placed(p) : -1; }

/* What this open read past the tiers written as one, where it was much: by one process at a time, and none waits. */
static void scanned_kept(Store* s) {
    int64_t settled = 0;
    for (int64_t i = 0; i < s->count; i++) settled += s->segments[i].settled && !s->segments[i].covered_settled;
    if (s->fresh.used < RECORDS_MOST && settled < SEGMENTS_MOST) return;
    char file[1200];
    snprintf(file, sizeof file, "%s/merging", s->tiers_dir);
    int fd = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (fd < 0) return;
    if (flock(fd, LOCK_EX | LOCK_NB) == 0 && tier_merged(s, 0) == 0) tier_placed(s);
    close(fd);
}

/* `standing` locked `how`: 0, or -1 where it is refused. */
static int stood(Store* s, int how) {
    int r;
    do r = flock(s->standing, how); while (r != 0 && errno == EINTR);
    return r;
}

/* This store counted among those standing open, once no sweep runs. */
static void standing_opened(Store* s) {
    char file[1100];
    snprintf(file, sizeof file, "%s/standing", s->dir);
    s->standing = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    s->standing_by = getpid();
    if (s->standing >= 0) stood(s, LOCK_SH);
}

void* avra_engine_store_open(const char* dir) {
    Store* s = calloc(1, sizeof(Store));
    snprintf(s->dir, sizeof s->dir, "%s", dir);
    snprintf(s->segments_dir, sizeof s->segments_dir, "%s/segments", dir);
    snprintf(s->tiers_dir, sizeof s->tiers_dir, "%s/tiers", dir);
    s->writer = -1;
    s->lease = -1;
    s->copy = -1;
    s->holder = getpid();
    mkdir(dir, 0755);
    standing_opened(s);
    char made[1024];
    snprintf(made, sizeof made, "%s/leases", dir);
    mkdir(made, 0755);
    snprintf(made, sizeof made, "%s/blobs", dir);
    mkdir(made, 0755);
    mkdir(s->segments_dir, 0755);
    mkdir(s->tiers_dir, 0755);
    /* The tiers before the segments: a segment one covers and no list names is gone. */
    tiers_opened(s);
    DIR* d = opendir(s->segments_dir);
    if (!d) return s;
    struct dirent* e;
    while ((e = readdir(d))) if (ends_in(e->d_name, ".seg")) segment_added(s, e->d_name, 0);
    closedir(d);
    segments_covered(s);
    for (int64_t i = 0; i < s->count; i++) if (!s->segments[i].settled) segment_met(s, i);
    scanned_kept(s);
    return s;
}
