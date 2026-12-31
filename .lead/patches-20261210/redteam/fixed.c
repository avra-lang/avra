/* THE DISK STORE's C. A segment is appended by one writer and locked by it while it lives, so a segment found
   unlocked is a dead writer's, and only a dead writer's torn tail is ever cut. A record is its length, its kind, its
   hash's two words, then its octets padded to a word (a name's octets are the two words of the hash it names, then
   when it was written); a big blob's octets lie in a file of their own and its record holds none. Every file is mapped
   when it is first read, and a mapped file is read where it was mapped even after it is unlinked: a segment's map
   reaches past its end, so it grows in place, and no segment's map is unmapped while the process lives, so a value is
   read where it lies.

   THE INDEX IS TIERS: files that are never written once they stand, each a table of where hashes lie and the segments it
   covers, from where to where. An open reads the records no tier covers, and writes them as a tier of their own once
   they are many; a tier takes in every one not much bigger than itself, so each is over twice the next, their count
   grows with the logarithm of the store and a record is written again as seldom. A segment a tier covers whole, whose
   writer is gone, is not opened until something in it is read. A tier counts for a segment only where it begins at or
   before what the others cover, and what none covers is read again: two processes that write tiers at once, or one that
   removes what another took in, cost a record read twice and never a wrong answer.

   THE LAW OF LETTING GO: nothing is let go while another store stands open here. Every open store holds the file
   `standing` shared for as long as it is open, and a sweep lets go only in HOLDS: each takes `standing` alone, by a try
   that waits for nobody, looks that no segment was made or grew since the sweep last marked, puts at most `HOLD_MOST`
   things aside, and shares it again, so a store that opens waits for one hold and no longer; what was put aside is let
   go after it. All else — marking, writing again what is kept, the index — is done beside builds, where what it replaces still stands. So a store that stands open
   loses nothing it found, and what was written since a sweep marked is marked before anything more goes. A blob's file
   goes only in a hold too, where every record standing is known, and only once none of them is its. A tier holds no
   octets but where others lie, so it goes whenever another says all it said. */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <time.h>
#include <unistd.h>

enum { HEADER = 32, IN_SEGMENT = 0, OWN_FILE = 1, NAMED = 2, SLOTS = 3, NAME = 120 };

/* A SEALED SEGMENT ends in its slots: a record of kind SLOTS whose body is one slot a record before it — its hash's two
   words, where it starts, and when it was written where it is a name, else 0 — then a trailer, the segment's last 32
   octets: the mark, where the SLOTS record starts, and how many slots it holds. An open reads a sealed segment by its
   slots, 32 octets a record, never its records; one with no trailer — still written, or torn — is walked record by
   record. A segment under the mark before this one holds a record's kind for its fourth word, and a name's time is read
   from its record. */
enum { SLOT_WORDS = 4, TRAILER = 32 };
static const int64_t TRAILER_MARK = 0x5454414c53415641, KINDS_MARK = 0x5354414c53415641;

/* How many records no tier covers, or how many segments whose writers are gone, an open reads before it writes them as
   a tier, so the opens after it read none of them. */
enum { RECORDS_MOST = 512, SEGMENTS_MOST = 32 };

/* How many records an open gathers before it writes them as a tier and lets them go, and how long a tier grows before
   only a sweep takes it in: so what an open holds and writes at once is bounded, however much it finds to read. */
enum { RECORDS_AT_ONCE = 400000, TIER_MOST = 48 << 20 };

int64_t avra_engine_store_merged(void* p);

/* How far past its end a segment's map reaches at least, so a segment grows inside the map it was read from. */
static const int64_t RESERVED = (int64_t)1 << 28;

/* Where a hash lies: `at` is its segment and, in the low 40 bits, its offset there; `written` is when it was written
   where it is a name, else 0. */
typedef struct { int64_t high, low, at, written; } Slot;

#define SLOT_SEGMENT 40
static int64_t slot_at(int64_t segment, int64_t offset) { return segment << SLOT_SEGMENT | offset; }
static int64_t slot_segment(Slot v) { return v.at >> SLOT_SEGMENT; }
static int64_t slot_offset(Slot v) { return v.at & (((int64_t)1 << SLOT_SEGMENT) - 1); }

typedef struct {
    const char* in;               /* the directory of segments */
    char name[NAME];
    const uint8_t* map;
    int64_t length, reserved;
    int64_t covered;              /* how far the tiers cover it */
    int64_t scanned;              /* how far its whole records stand in this store's tables */
    int64_t seen;                 /* its length when it was last scanned: longer now, its writer wrote since */
    int fd, own, gone;            /* gone: let go, or not to be opened */
    int settled, covered_settled; /* whether its writer is gone, and whether a tier covers it whole and says so */
    int doomed, staged;           /* whether the sweep lets it go, and whether it is a copy not yet placed */
    pid_t opened_by;              /* the process whose descriptor `fd` is */
} Segment;

typedef struct { Slot* slots; int64_t capacity, used, steps; } Table;

/* What a tier says of a segment: the records from `from` to `to` are in its table, and whether the segment ends there,
   its writer gone. */
typedef struct { int64_t from, to, settled; char name[NAME]; } Cover;

/* A tier's first words, before its covers and its table. */
typedef struct { int64_t mark, capacity, used, covers; } TierHead;
static const int64_t TIER_MARK = 0x3152454954415641;

typedef struct {
    char name[NAME];
    const uint8_t* map;           /* null where this store wrote it: it says nothing this store does not hold */
    int64_t length;
    TierHead head;
    int64_t* segment;             /* its cover k is of this store's segment segment[k], or -1 where that is gone */
    int stands, taken;            /* whether its file stands, and whether the tier staged takes it in */
} Tier;

typedef struct {
    char dir[900], segments_dir[1024], tiers_dir[1024];
    Segment* segments;
    int64_t count, room;
    int32_t* named;               /* the segments by their names: an open-addressed table of their places, -1 where none */
    int64_t named_capacity;
    Table fresh;                  /* what this process scanned or wrote past the tiers */
    int64_t scanned_octets;       /* how many octets of segments this process read past the tiers */
    int64_t merge_steps, merge_slots; /* the slots its last merge placed, and the probes placing them took */
    int sealing;                  /* whether this store is filed to have its own segment sealed when the process ends */
    Tier* tiers;
    int64_t tier_count;
    char tier_staged[NAME];       /* the tier written and not yet placed */
    int writer;
    int64_t io_reads, torn;
    int standing;                 /* `standing`, held shared while this store is open, alone while it sweeps */
    pid_t standing_by;            /* the process that opened it */
    int64_t copy;                 /* the segment the sweep writes again what it keeps in, staged until it is whole; -1 */
    int index_ready;              /* whether the tier staged covers the copy as it is */
    int copy_failed;              /* whether that could not be written: then nothing more goes */
    uint8_t* copies;              /* what is written again and not yet appended */
    int64_t copied, copy_room, copy_octets;
    char (*going)[33];            /* the files left to let go of, named by their hashes */
    int64_t going_count, going_at;
    char (*aside)[1200];          /* what the hold under way put aside, to be let go once it ends */
    int64_t aside_count;
    int64_t swept, holds, hold_most; /* what went, in how many holds, and the most one let go of */
    int64_t hold_micros;          /* the longest hold */
    int lease;                    /* this store's lease file, locked while it lives */
    char lease_path[1100];
    pid_t holder;                 /* the process whose own segment and lease these are */
    int turn;                     /* the lock a turn is taken by, opened by `turn_by` the first time it takes one */
    pid_t turn_by;
    struct timespec listed;       /* when its directory of segments was last changed, as it was last listed */
} Store;

static void sealing_filed(Store* s);
static void leases_kept(Store* s);

static int64_t word(const uint8_t* at) { int64_t v; memcpy(&v, at, 8); return v; }
static int64_t padded(int64_t n) { return (n + 7) & ~(int64_t)7; }
static int empty(const Slot* v) { return !v->high && !v->low; }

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
        if (v.written == at->written && slot_segment(v) != slot_segment(*at)) continue;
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

static int found(Store* s, int64_t high, int64_t low, Slot* out) {
    int met = 0;
    for (int64_t k = s->tier_count; k >= 0; k--) {
        const Tier* t = k < s->tier_count ? &s->tiers[k] : NULL;
        const Slot* all = !t ? s->fresh.slots : t->map ? tier_slots(t) : NULL;
        if (!all) continue;
        for (int64_t mask = (t ? t->head.capacity : s->fresh.capacity) - 1, i = low & mask; !empty(&all[i]); i = (i + 1) & mask) {
            Slot v = all[i];
            if (v.high != high || v.low != low || (t && !tier_slot(s, t, &all[i], &v)) || s->segments[slot_segment(v)].gone) continue;
            if (met && (v.written < out->written || (v.written == out->written && !s->segments[slot_segment(*out)].doomed))) continue;
            *out = v;
            met = 1;
        }
        if (met && !out->written && !s->segments[slot_segment(*out)].doomed) return 1;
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

/* A segment read through a window of its octets that only moves on, for the few words wanted of each of many records: no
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

/* Segment `i` read by its slots where it is sealed: each slot of a record not yet scanned into the fresh table, 32
   octets read a record. 0 where it is not sealed, and is walked instead. */
static int sealed_read(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    if (!g->map || g->length < HEADER + TRAILER) return 0;
    const uint8_t* trailer = g->map + g->length - TRAILER;
    int64_t mark = word(trailer), at = word(trailer + 8), count = word(trailer + 16);
    if ((mark != TRAILER_MARK && mark != KINDS_MARK) || at < 0 || count < 0) return 0;
    if (at + HEADER + count * SLOT_WORDS * 8 + TRAILER != g->length || word(g->map + at + 8) != SLOTS) return 0;
    Window names = { .fd = segment_fd(g) };
    for (int64_t k = 0; k < count; k++) {
        const uint8_t* slot = g->map + at + HEADER + k * SLOT_WORDS * 8;
        int64_t offset = word(slot + 16), written = word(slot + 24);
        if (offset < g->scanned) continue;
        if (mark == KINDS_MARK) written = written == NAMED ? window_word(&names, offset + HEADER + 16) : 0;
        table_put(&s->fresh, (Slot){ word(slot), word(slot + 8), slot_at(i, offset), written });
    }
    free(names.octets);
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
   The map of one whose writer is gone is let go again, nothing in it read yet: it is mapped once something is. A segment
   that cannot be opened is as one gone, until a refresh opens it. */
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
    if (!g->settled) return;
    segment_fd_closed(g);
    munmap((void*)g->map, (size_t)g->reserved);
    g->map = NULL;
    g->reserved = 0;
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
    for (int64_t i = 0; i < s->count; i++) s->segments[i].covered = s->segments[i].covered_settled = 0;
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
                if (c->to < g->covered || (c->to == g->covered && !(c->settled && !g->covered_settled))) continue;
                g->covered = c->to;
                if (c->to > g->scanned) g->scanned = c->to;
                g->covered_settled = (int)c->settled;
                g->settled |= g->covered_settled;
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

/* The tiers the next one takes in, marked: every one where it is `whole`, else every one no longer than `TIER_MOST`
   and not over twice as long as it has grown with those before. How many slots they hold with what was scanned, and the
   largest table. */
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
            if (t->taken || (!whole && (t->length > TIER_MOST || t->length > grown * 2))) continue;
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

/* The files of the tiers the last one placed took in, gone: this store reads on through the maps it has, which hold all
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

/* The tier staged put among the others. */
static int64_t tier_placed(Store* s) {
    char file[1200], staged[1210];
    snprintf(file, sizeof file, "%s/%s", s->tiers_dir, s->tier_staged);
    snprintf(staged, sizeof staged, "%s.staged", file);
    if (rename(staged, file) != 0) return merge_refused(s, staged, errno, NULL);
    s->tiers = realloc(s->tiers, (size_t)(s->tier_count + 1) * sizeof(Tier));
    Tier* t = &s->tiers[s->tier_count++];
    memset(t, 0, sizeof *t);
    snprintf(t->name, sizeof t->name, "%s", s->tier_staged);
    t->stands = 1;
    s->tier_staged[0] = 0;
    return 0;
}

static int64_t tier_kept(Store* s) {
    if (tier_placed(s) != 0) return -1;
    taken_removed(s);
    return 0;
}

/* Every tier merged into one of all this store holds in segments that stand. */
int64_t avra_engine_store_merged(void* p) { return tier_merged(p, 1) == 0 ? tier_kept(p) : -1; }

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
    if (turn >= 0 && tier_merged(s, 0) == 0) tier_kept(s);
    if (turn >= 0) close(turn);
}

/* What this open gathered so far written as a tier and let go, to be read from the tiers that stand now. What none of
   them covers, where one could not be read back, counts as not yet scanned: this store does not find it, and no tier
   says it holds it. 0, or -1 where the disk refused the tier: what was gathered stays. */
static int gathered_kept(Store* s) {
    tiers_opened(s);
    segments_covered(s);
    int64_t past = 0;
    for (int64_t i = 0; i < s->count; i++) past += scanned_past(&s->segments[i]);
    if (past && (tier_merged(s, 0) != 0 || tier_kept(s) != 0)) return -1;
    free(s->fresh.slots);
    s->fresh = (Table){ 0 };
    tiers_opened(s);
    segments_covered(s);
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (!scanned_past(g)) continue;
        g->scanned = g->covered;
        g->settled = 0;
    }
    return 0;
}

/* Every segment the tiers do not cover whole read. Where there is more than is gathered at once, one process reads it
   and the others wait, then read what it wrote: a store that has no tiers yet is gone over by one. */
static void segments_met(Store* s) {
    int turn = -1, refused = 0;
    for (int64_t i = 0; i < s->count; i++) {
        if (s->segments[i].settled) continue;
        segment_met(s, i);
        if (refused || s->fresh.used < RECORDS_AT_ONCE) continue;
        if (turn < 0) turn = merging(s, LOCK_EX);
        refused = gathered_kept(s) != 0;
    }
    if (turn >= 0) close(turn);
    if (!refused) scanned_kept(s);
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
    segments_met(s);
    return s;
}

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

/* Keeps `n` octets under (high, low), a blob of `big` octets or more in a file of its own: written again where a tier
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
    if (s->turn_by == getpid() && s->turn >= 0) close(s->turn);
    tiers_closed(s);
    free(s->named);
    free(s->fresh.slots);
    free(s->going);
    free(s->aside);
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

/* When the directory of `st` was last changed. */
static struct timespec changed_at(const struct stat* st) {
#ifdef __APPLE__
    return st->st_mtimespec;
#else
    return st->st_mtim;
#endif
}

/* What other writers appended since this store opened taken in: new segments, and what known ones grew by — one whose
   writer is gone grows no more. A segment listed that could not be opened before is tried again. */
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
            segment_met(s, i < 0 ? segment_added(s, e->d_name, 0) : i);
            continue;
        }
        if (!s->segments[i].settled) segment_scanned(s, i, 0);
    }
    closedir(d);
    return s->fresh.used - before;
}

/* What was written since taken in: the directory listed again only where a segment was made in it since, so where nobody
   wrote it costs a look at each segment still written. */
int64_t avra_engine_store_refreshed(void* p) {
    Store* s = p;
    struct stat st;
    if (stat(s->segments_dir, &st) != 0) return 0;
    struct timespec changed = changed_at(&st);
    if (changed.tv_sec != s->listed.tv_sec || changed.tv_nsec != s->listed.tv_nsec) {
        s->listed = changed;
        return taken_in(s);
    }
    int64_t before = s->fresh.used;
    for (int64_t i = 0; i < s->count; i++) {
        const Segment* g = &s->segments[i];
        if (i != s->writer && !g->gone && !g->settled && !g->staged) segment_scanned(s, i, 0);
    }
    return s->fresh.used - before;
}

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

/* The most a hold lets go of, segments and files alike, and how many microseconds in it begins to let go of another. */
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

/* The doomed segment after `from` that still stands; -1 where none does. */
static int64_t doomed_after(Store* s, int64_t from) {
    for (int64_t i = from; i < s->count; i++) if (s->segments[i].doomed && !s->segments[i].gone) return i;
    return -1;
}

/* Every file left in `dir` by a process that is gone, gone too: one staged, named by the process that wrote it, and one a
   sweep put aside — one process sweeps at a time, so none is another living one's. */
static void left_removed(const char* dir) {
    DIR* d = opendir(dir);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        pid_t by = (pid_t)strtol(e->d_name, NULL, 10);
        int staged = ends_in(e->d_name, ".staged") && (by <= 0 || (kill(by, 0) != 0 && errno == ESRCH));
        if (!staged && !ends_in(e->d_name, ".aside")) continue;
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
    taken_in(s);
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
    left_removed(s->segments_dir);
    left_removed(s->tiers_dir);
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    left_removed(blobs);
    leases_kept(s);
}

/* What was written again appended whole, and, where it is much, a tier of all that stands staged: done beside builds, what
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

/* The copy put among the segments, and the tier that covers it in place of the others, at once: no store opens between. */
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

/* Up to `HOLD_MOST` doomed segments, then files, put aside, at least one tried: how many. A segment a writer locks
   stands. */
static int64_t some_let_go(Store* s) {
    int64_t gone = 0, until = micros() + HOLD_MICROS;
    for (int64_t i = doomed_after(s, 0); i >= 0 && gone < HOLD_MOST && (!gone || micros() < until); i = doomed_after(s, i + 1)) {
        Segment* g = &s->segments[i];
        char file[1200];
        segment_path(g, file, sizeof file);
        if (flock(segment_fd(g), LOCK_EX | LOCK_NB) != 0 || put_aside(s, file) != 0) { g->doomed = 0; continue; }
        segment_fd_closed(g);
        g->gone = 1;
        gone++;
    }
    for (int64_t from = s->going_at; gone < HOLD_MOST && s->going_at < s->going_count && (s->going_at == from || micros() < until); s->going_at++) {
        int64_t high, low;
        if (!named_hash(s->going[s->going_at], &high, &low) || !unrecorded(s, high, low)) continue;
        char file[1100];
        snprintf(file, sizeof file, "%s/blobs/%s", s->dir, s->going[s->going_at]);
        gone += put_aside(s, file) == 0;
    }
    return gone;
}

enum { SWEPT = 0, MORE = 1, STANDS = 2, MOVED = 3, REFUSED = -1 };

/* ONE STEP OF A SWEEP, one hold at most: SWEPT once everything doomed has gone and the tiers forget it; MORE where there
   is more to let go of; STANDS where another store stands open; MOVED where segments were made since this store last took
   them in — taken in now, to be marked before the next step; STANDS too where one cannot be taken in, since what it records
   is not known; REFUSED where what is kept could not be written again. */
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
    /* What the hold is to let go of opened before it, so that nothing waits for the disk in it. */
    int64_t next = doomed_after(s, 0);
    for (int n = 0; n < HOLD_MOST && next >= 0; n++, next = doomed_after(s, next + 1)) segment_fd(&s->segments[next]);
    if (s->standing < 0 || stood(s, LOCK_EX | LOCK_NB) != 0) {
        if (s->standing >= 0) stood(s, LOCK_SH);
        return STANDS;
    }
    int64_t began = micros(), gone = 0;
    s->aside_count = 0;
    int still = unmoved(s);
    if (still && s->copy >= 0) copy_placed(s);
    else if (still) gone = some_let_go(s);
    stood(s, LOCK_SH);
    int64_t took = micros() - began;
    for (int64_t i = 0; i < s->aside_count; i++) unlink(s->aside[i]);
    if (still) taken_removed(s);
    s->holds++;
    s->swept += gone;
    if (gone > s->hold_most) s->hold_most = gone;
    if (took > s->hold_micros) s->hold_micros = took;
    if (s->copy_failed) return REFUSED;
    if (still) return MORE;
    taken_in(s);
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
    if (s->turn_by != getpid()) {
        char file[1100];
        snprintf(file, sizeof file, "%s/turn", s->dir);
        s->turn = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
        s->turn_by = getpid();
    }
    int r = s->turn < 0 ? 0 : -1;
    while (r != 0) r = flock(s->turn, LOCK_EX) == 0 || errno != EINTR ? 0 : -1;
    return s->turn;
}

void avra_engine_store_turn_ended(int64_t turn) { if (turn >= 0) flock((int)turn, LOCK_UN); }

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
