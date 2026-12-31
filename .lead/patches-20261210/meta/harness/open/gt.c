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

   THE STORE STANDS IN GENERATIONS, directories `g1`, `g2`, ... of segments, tiers and blobs, and `current` names one.
   Every open store holds its generation's `standing` shared for as long as it is open, so what it found, and every file
   it handed out, stands until it closes. A sweep waits for no store and none waits for it: beside them all it lays the
   next generation — the records kept of segments mostly dead, written again; links of every other segment, of one still
   written among them, so what its writer appends shows in both; links of the blobs kept; one tier over it all — and
   makes it current by one rename. The one before goes once nobody stands in it.

   WHAT IS MADE AS THE SWEEP RUNS IS IN BOTH. A writer makes a file in its own generation, then reads `current` again and
   links it there where it moved, until it reads the same twice, and only then records anything in or of it. A
   generation made current is `owed` what came to stand in the one before since the sweep began: the sweep links it, or
   whoever opens the generation and finds it owed still, and several may at once. So a file made before the look back is
   found by it, and one made after finds the new generation current. A record kept only by a store that stood open
   before, of what the sweep had let go of, is a miss in the next: worked out again, never a wrong answer.

   A STORE BEFORE GENERATIONS stands in its own directory, as generation 0. A sweep moves it whole into `g1`, once no
   store stands open in it. */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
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
    int fd, gone;                 /* gone: let go, or not to be opened */
    int settled, covered_settled; /* whether its writer is gone, and whether a tier covers it whole and says so */
    int closed;                   /* whether its writer was gone when the sweep began */
    int64_t kept;                 /* how many octets of it the sweep keeps */
    pid_t opened_by;              /* the process whose descriptor `fd` is */
} Segment;

typedef struct { Slot* slots; int64_t capacity, used, steps; } Table;

/* What a tier says of a segment: the records from `from` to `to` are in its table, and whether the segment ends there,
   its writer gone. */
typedef struct { int64_t from, to, settled; char name[NAME]; } Cover;

/* A moment, as the disk stamps a file made in it. */
typedef struct { int64_t s, ns; } Stamp;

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
    char dir[900], segments_dir[1024], tiers_dir[1024], blobs_dir[1024];
    int64_t generation;           /* the one this store stands in */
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
    int standing;                 /* its generation's `standing`, held shared while this store is in it */
    pid_t standing_by;            /* the process that opened it */
    int handed;                   /* whether a file of its generation was handed out since its reader last let go */
    int* left;                    /* the locks of generations left whose files a reader still has */
    int left_count;
    int moves;                    /* how often what others wrote was marked again in the sweep under way */
    int64_t went;                 /* how many segments and files the last sweep let go of */
    int sweep;                    /* the lock one process at a time sweeps under, while this store does */
    Stamp began;                  /* when its sweep began, as the disk stamps a file */
    Table kept;                   /* what the sweep keeps, and where it lies */
    pid_t holder;                 /* the process whose own segment this is */
} Store;

static void sealing_filed(Store* s);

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

static int64_t segment_added(Store* s, const char* name) {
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

/* The kind of the record at `*at` of `g`, and `*at` moved past it: -1 where no whole record begins there. */
static int64_t record_passed(const Segment* g, int64_t* at) {
    if (!g->map || *at + HEADER > g->length) return -1;
    int64_t n = word(g->map + *at), kind = word(g->map + *at + 8);
    int64_t end = *at + HEADER + (kind == OWN_FILE ? 0 : padded(n));
    if (n < 0 || kind < IN_SEGMENT || kind > SLOTS || end > g->length) return -1;
    *at = end;
    return kind;
}

/* The slot of the record of `kind` at `at` of segment `i`. */
static Slot record_slot(const Segment* g, int64_t i, int64_t at, int64_t kind) {
    return (Slot){ word(g->map + at + 16), word(g->map + at + 24), slot_at(i, at), kind == NAMED ? written_at(g, at) : 0 };
}

/* Every whole record of segment `i` not yet scanned, into the fresh table; a dead writer's torn tail cut. */
static void segment_scanned(Store* s, int64_t i, int dead) {
    Segment* g = &s->segments[i];
    segment_mapped(g);
    if (g->length <= g->scanned || sealed_read(s, i)) return;
    int64_t at = g->scanned;
    for (int64_t start = at, kind; (kind = record_passed(g, &at)) >= 0; start = at)
        if (kind != SLOTS) table_put(&s->fresh, record_slot(g, i, start, kind));
    s->scanned_octets += at - g->scanned;
    g->scanned = at;
    if (at < g->length && dead && ftruncate(segment_fd(g), at) == 0) {
        s->torn += g->length - at;
        segment_mapped(g);
    }
}

/* Segment `i` read past what the tiers cover, and whether its writer is gone: one that wrote locks it while it lives.
   The map of one whose writer is gone is let go again where nothing in it was read yet: it is mapped once something is. A segment
   that cannot be opened is as one gone, until a refresh opens it. */
static void segment_met(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    g->gone = 0;
    if (i == s->writer) return segment_scanned(s, i, 0);
    int read = g->map != NULL;
    segment_fd_closed(g);
    int fd = segment_fd(g);
    if (fd < 0) { g->gone = 1; return; }
    int dead = flock(fd, LOCK_EX | LOCK_NB) == 0;
    if (dead) flock(fd, LOCK_UN);
    segment_scanned(s, i, dead);
    g->settled = dead && g->length > 0;
    if (!g->settled) return;
    segment_fd_closed(g);
    if (read) return;
    munmap((void*)g->map, (size_t)g->reserved);
    g->map = NULL;
    g->reserved = 0;
}

/* Whether a directory's entry `name` ends in `end`, and is no longer than a name may be. */
static int ends_in(const char* name, const char* end) {
    size_t len = strlen(name), tail = strlen(end);
    return len > tail && len < NAME && strcmp(name + len - tail, end) == 0;
}

/* ── Generations ── */

/* The directory `dir` gone, with the files it holds. */
static void dir_removed(const char* dir) {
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

/* What a generation owes the one before it: which that is, and since when. A `from` of 0 is the store's own directory,
   whose segments and blobs are moved whole. */
typedef struct { int64_t from; Stamp since; } Owed;

static int before(Stamp a, Stamp b) { return a.s < b.s || (a.s == b.s && a.ns < b.ns); }

/* When the file of `st` was last made, renamed or written. */
static Stamp changed_at(const struct stat* st) {
#ifdef __APPLE__
    return (Stamp){ st->st_ctimespec.tv_sec, st->st_ctimespec.tv_nsec };
#else
    return (Stamp){ st->st_ctim.tv_sec, st->st_ctim.tv_nsec };
#endif
}

/* `what` of generation `n`. */
static void below(const Store* s, int64_t n, const char* what, char* out, size_t room) {
    if (n) snprintf(out, room, "%s/g%lld/%s", s->dir, (long long)n, what);
    else snprintf(out, room, "%s/%s", s->dir, what);
}

/* The generation `current` names: 0 where the store has none. */
static int64_t current(const Store* s) {
    char at[1100], to[64];
    snprintf(at, sizeof at, "%s/current", s->dir);
    ssize_t n = readlink(at, to, sizeof to - 1);
    if (n < 2 || to[0] != 'g') return 0;
    to[n] = 0;
    return strtoll(to + 1, NULL, 10);
}

/* Generation `n` made current at once: 0, or -1. */
static int made_current(const Store* s, int64_t n) {
    char at[1100], staged[1200], to[64];
    snprintf(at, sizeof at, "%s/current", s->dir);
    snprintf(staged, sizeof staged, "%s.%d", at, (int)getpid());
    snprintf(to, sizeof to, "g%lld", (long long)n);
    unlink(staged);
    if (symlink(to, staged) == 0 && rename(staged, at) == 0) return 0;
    unlink(staged);
    return -1;
}

/* A file this store made in its generation linked in the one that is current, until that is the same read twice: what
   is recorded after is recorded of a file both hold. 0, or -1 where the disk refused it. */
static int carried(const Store* s, const char* kind, const char* name) {
    char from[1300], to[1300], what[200];
    snprintf(what, sizeof what, "%s/%s", kind, name);
    below(s, s->generation, what, from, sizeof from);
    for (int64_t in = s->generation, now; (now = current(s)) != in; in = now) {
        below(s, now, what, to, sizeof to);
        if (link(from, to) != 0 && errno != EEXIST && current(s) == now) return -1;
    }
    return 0;
}

/* The hash a blob's file is named by, read from its name: 0 where the name is no hash's. */
static int named_hash(const char* name, int64_t* high, int64_t* low) {
    if (strlen(name) != 32) return 0;
    char half[17] = { 0 }, *end;
    memcpy(half, name, 16);
    *high = (int64_t)strtoull(half, &end, 16);
    if (*end) return 0;
    memcpy(half, name + 16, 16);
    *low = (int64_t)strtoull(half, &end, 16);
    return !*end;
}

/* Generation `n`, or a part of it, made where none stands, empty. */
static void generation_made(const Store* s, int64_t n) {
    char dir[1100];
    const char* parts[] = { "", "segments", "tiers", "blobs" };
    for (int k = n ? 0 : 1; k < 4; k++) {
        below(s, n, parts[k], dir, sizeof dir);
        mkdir(dir, 0755);
    }
    below(s, n, "standing", dir, sizeof dir);
    int fd = open(dir, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (fd >= 0) close(fd);
}

/* Generation `n` gone, every file of it; of the store's own directory, what a generation holds. */
static void generation_removed(const Store* s, int64_t n) {
    char dir[1100];
    const char* parts[] = { "segments", "tiers", "blobs", "leases", "" };
    for (int k = 0; k < (n ? 5 : 4); k++) {
        below(s, n, parts[k], dir, sizeof dir);
        dir_removed(dir);
    }
}

static int flocked(int fd, int how) {
    int r;
    do r = flock(fd, how); while (r != 0 && errno == EINTR);
    return r;
}

/* This store's generation held shared by this process: 0, or -1 where it is gone, or held alone by who lets go of it — never
   waited for, since another is current by then. */
static int standing_locked(Store* s) {
    char file[1100];
    below(s, s->generation, "standing", file, sizeof file);
    s->standing = open(file, O_RDWR | O_CLOEXEC);
    s->standing_by = getpid();
    if (s->standing < 0) return -1;
    if (flock(s->standing, LOCK_SH | LOCK_NB) == 0) return 0;
    close(s->standing);
    s->standing = -1;
    return -1;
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

/* ── Opening ── */

/* This store standing in the generation that is current, and only where it is so still once held: one let go of while
   this store waited for it is not stood in. A store that has none, and holds nothing from before there were any, is
   given its first. */
static void standing_taken(Store* s) {
    char old[1100];
    below(s, 0, "segments", old, sizeof old);
    for (int tries = 0; tries < 4000; tries++) {
        s->generation = current(s);
        if (!s->generation && access(old, F_OK) != 0) {
            generation_made(s, 1);
            snprintf(old, sizeof old, "%s/current", s->dir);
            int made = symlink("g1", old);
            (void)made;
            below(s, 0, "segments", old, sizeof old);
            s->generation = current(s);
        }
        if (!s->generation) generation_made(s, 0);
        int held = standing_locked(s) == 0;
        if (held && current(s) == s->generation) return;
        if (held) close(s->standing);
        s->standing = -1;
        if (!held && current(s) == s->generation) usleep(500);
    }
}

/* What this store's generation owes the one before: 0 where it owes nothing. */
static int owed_read(const Store* s, Owed* o) {
    char file[1100];
    below(s, s->generation, "owed", file, sizeof file);
    int fd = s->generation ? open(file, O_RDONLY | O_CLOEXEC) : -1;
    if (fd < 0) return 0;
    int whole = read(fd, o, sizeof *o) == (ssize_t)sizeof *o;
    close(fd);
    return whole;
}

/* `name` of `kind` linked from generation `from` into this store's: a file there already is as good, and one gone there
   was linked by whoever finished first. 0, or -1 where the disk refused it. */
static int brought(const Store* s, int64_t from, const char* kind, const char* name) {
    char at[1300], to[1300], what[200];
    snprintf(what, sizeof what, "%s/%s", kind, name);
    below(s, from, what, at, sizeof at);
    below(s, s->generation, what, to, sizeof to);
    return link(at, to) == 0 || errno == EEXIST || errno == ENOENT ? 0 : -1;
}

/* Every segment and blob that came to stand in the generation before since the sweep began, linked; the store's own
   directory moved whole, each part as it stands or already gone. 0, or -1. */
static int late_brought(const Store* s, Owed o) {
    const char* kinds[] = { "segments", "blobs" };
    int refused = 0;
    for (int k = 0; k < 2; k++) {
        char dir[1024], to[1024], file[1300];
        below(s, o.from, kinds[k], dir, sizeof dir);
        below(s, s->generation, kinds[k], to, sizeof to);
        if (!o.from) {
            refused |= rename(dir, to) != 0 && errno != ENOENT && errno != ENOTEMPTY && errno != EEXIST;
            continue;
        }
        DIR* d = opendir(dir);
        struct dirent* e;
        struct stat st;
        int64_t high, low;
        while (d && (e = readdir(d))) {
            if (k ? !named_hash(e->d_name, &high, &low) : !ends_in(e->d_name, ".seg")) continue;
            snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
            if (stat(file, &st) == 0 && !before(changed_at(&st), o.since)) refused |= brought(s, o.from, kinds[k], e->d_name);
        }
        if (d) closedir(d);
    }
    return refused ? -1 : 0;
}

/* Every blob a segment no tier covers records, linked from generation `from`: those of one still written as the sweep
   began are known by its records alone. 0, or -1. */
static int recorded_brought(Store* s, int64_t from) {
    int refused = 0;
    for (int64_t i = 0; from && i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->covered_settled) continue;
        segment_mapped(g);
        for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
            char name[40];
            if (kind != OWN_FILE) continue;
            snprintf(name, sizeof name, "%016llx%016llx", (unsigned long long)word(g->map + start + 16), (unsigned long long)word(g->map + start + 24));
            refused |= brought(s, from, "blobs", name);
        }
        if (i != s->writer) segment_fd_closed(g);
    }
    return refused;
}

/* This store standing in the generation that is current, all it holds known, and what that owes the one before paid.
   What was mapped stays so: a segment in both is the same file, and one left behind may still be read. */
static int64_t T0[9]; static int64_t tus(void){ struct timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return t.tv_sec*1000000ll+t.tv_nsec/1000; }
static void generation_entered(Store* s) {
    Owed o;
    T0[0]=tus();
    standing_taken(s);
    T0[1]=tus();
    below(s, s->generation, "segments", s->segments_dir, sizeof s->segments_dir);
    below(s, s->generation, "tiers", s->tiers_dir, sizeof s->tiers_dir);
    below(s, s->generation, "blobs", s->blobs_dir, sizeof s->blobs_dir);
    int owes = owed_read(s, &o), refused = owes && late_brought(s, o) != 0;
    T0[2]=tus(); T0[7]=owes;
    generation_made(s, s->generation);
    T0[3]=tus();
    free(s->fresh.slots);
    s->fresh = (Table){ 0 };
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        g->gone = 1;
        g->settled = 0;
        g->scanned = 0;
        if (i != s->writer) segment_fd_closed(g);
    }
    /* The tiers before the segments: a segment one covers and no list names is gone. */
    tiers_opened(s);
    DIR* d = opendir(s->segments_dir);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (!ends_in(e->d_name, ".seg")) continue;
        int64_t i = segment_known(s, e->d_name);
        if (i < 0) i = segment_added(s, e->d_name);
        s->segments[i].gone = 0;
    }
    closedir(d);
    T0[4]=tus();
    segments_covered(s);
    if (owes && recorded_brought(s, o.from) == 0 && !refused) {
        char file[1100];
        below(s, s->generation, "owed", file, sizeof file);
        unlink(file);
    }
    T0[5]=tus();
    segments_met(s);
    T0[6]=tus();
}

/* This store's generation left for the one that is current: held still where its reader was handed a file of it, until
   the reader lets go. */
static void generation_left(Store* s) {
    if (s->standing < 0) return;
    if (s->handed) {
        s->left = realloc(s->left, (size_t)(s->left_count + 1) * sizeof(int));
        s->left[s->left_count++] = s->standing;
    } else close(s->standing);
    s->handed = 0;
    s->standing = -1;
}

void* avra_engine_store_open(const char* dir) {
    Store* s = calloc(1, sizeof(Store));
    snprintf(s->dir, sizeof s->dir, "%s", dir);
    s->writer = -1;
    s->standing = -1;
    s->sweep = -1;
    s->holder = getpid();
    mkdir(dir, 0755);
    generation_entered(s);
    return s;
}

/* The store held by this process: a forked child writes a segment of its own, never its parent's, and stands in its
   generation by a lock of its own, its parent standing there as it takes it. The parent's descriptors are forgotten,
   never closed: a core's fork closes them, and the number may name a file opened since. */
static void held_here(Store* s) {
    if (s->holder == getpid()) return;
    s->holder = getpid();
    s->writer = -1;
    s->sweep = -1;
    s->left_count = 0;
    if (standing_locked(s) != 0) generation_entered(s);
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
    if (carried(s, "segments", name) != 0) {
        unlink(file);
        close(fd);
        return -1;
    }
    s->writer = (int)segment_added(s, name);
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
    for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
        if (kind == SLOTS) continue;
        if (count == room) {
            room *= 2;
            int64_t* grown = realloc(slots, (size_t)room * SLOT_WORDS * 8);
            if (!grown) { free(slots); return; }
            slots = grown;
        }
        Slot v = record_slot(g, 0, start, kind);
        memcpy(slots + count++ * SLOT_WORDS, &v, sizeof v);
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
    snprintf(out, room, "%s/%016llx%016llx", s->blobs_dir, (unsigned long long)high, (unsigned long long)low);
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
    if (carried(s, "blobs", strrchr(file, '/') + 1) != 0) return -1;
    /* Carried again once recorded: a sweep that ran whole between the two read the record of neither. */
    return appended(s, high, low, NULL, n, OWN_FILE) == 0 ? carried(s, "blobs", strrchr(file, '/') + 1) : -1;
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
   blob twice is one file, which stands until this store's reader lets go or the store closes. 0; -1 where the store holds no such blob; -2 where the file cannot be written. */
int64_t avra_engine_store_placed(void* p, int64_t high, int64_t low) {
    Slot at;
    ((Store*)p)->handed = 1;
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
    if (s->sweep >= 0 && s->holder == getpid()) close(s->sweep);
    tiers_closed(s);
    free(s->named);
    free(s->kept.slots);
    free(s->left);
    free(s->fresh.slots);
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

/* How many big blobs the store finds whose file is gone: none in a whole store. A record a sweep did not keep, in a segment
   it linked, is found by none. Nothing is written. */
int64_t avra_engine_store_files_lost(void* p) {
    Store* s = p;
    Table seen = { 0 };
    int64_t lost = 0;
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone) continue;
        segment_mapped(g);
        for (int64_t start = 0, at = 0, kind; (kind = record_passed(g, &at)) >= 0; start = at) {
            Slot v = record_slot(g, i, start, kind);
            Slot told;
            if (kind != OWN_FILE || probe(seen.slots, seen.capacity, v.high, v.low) || !found(s, v.high, v.low, &told)) continue;
            table_put(&seen, v);
            char file[1100];
            blob_path(s, v.high, v.low, file, sizeof file);
            lost += access(file, F_OK) != 0;
        }
    }
    free(seen.slots);
    return lost;
}

/* The octets the files of the current generation hold: its segments and its blobs' own files. */
int64_t avra_engine_store_octets(void* p) {
    Store* s = p;
    int64_t total = 0;
    for (int k = 0; k < 2; k++) {
        char dir[1024], file[1300];
        below(s, current(s), k ? "blobs" : "segments", dir, sizeof dir);
        DIR* d = opendir(dir);
        struct dirent* e;
        struct stat st;
        while (d && (e = readdir(d))) {
            snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
            if (e->d_name[0] != '.' && stat(file, &st) == 0) total += st.st_size;
        }
        if (d) closedir(d);
    }
    return total;
}

/* Whether the process that locked the file open at `fd` is gone: its lock is then taken here, and held. */
static int owner_gone(int fd) { return flock(fd, LOCK_EX | LOCK_NB) == 0; }

/* A MEMORY STORE'S FILES: a directory of its own under the machine's temporary directory, its `owner.lock` locked while
   its process lives. It goes when the store closes or the process exits, and a store opening one first collects every
   such directory whose owner is gone. */

typedef struct { char* dir; int lock; } Scratch;

static Scratch* scratches = NULL;
static int64_t scratch_count = 0;

/* Every directory this process still holds, gone as it exits. */
static void scratches_removed(void) {
    for (int64_t i = 0; i < scratch_count; i++) dir_removed(scratches[i].dir);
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
            if (owner_gone(fd)) dir_removed(dir);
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
        dir_removed(dir);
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
