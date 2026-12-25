/* THE DISK STORE's C. A segment is appended by one writer and locked by it while it lives, and cut by nobody else: one
   found unlocked that ends in no whole record is a dead writer's torn tail or a segment still being copied in, which
   look alike, so what follows its last whole record is stepped over, and read once it is whole. A record is a word of its length
   and its kind, its hash's two words, then its octets padded to a word (a name's octets are the two words of the hash it
   names, then when it was written); a big blob's octets lie in a file of their own and its record holds none. Every
   file is mapped when it is first read, and a mapped file is read where it was mapped even after it is unlinked: a
   segment's map reaches past its end, so it grows in place, and no segment's map is unmapped while the process lives,
   so a value is read where it lies. A blob's own file is mapped once, however often it is read, and unmapped once
   nothing reads it.

   THE INDEX IS TIERS: files that are never written once they stand, each a table of where hashes lie and the segments it
   covers, from where to where. An open reads the records no tier covers, and writes them as a tier of their own once
   they are many; a tier takes in every one not much bigger than itself, so each is over twice the next, their count
   grows with the logarithm of the store and a record is written again as seldom. A segment a tier covers whole, whose
   writer is gone, is not opened until something in it is read. A tier counts for a segment only where it begins at or
   before what the others cover, and what none covers is read again: two processes that write tiers at once, or one that
   removes what another took in, cost a record read twice and never a wrong answer. A tier a disk lost a part of reads
   as if what lay there was never kept: a build works that out again, and the next sweep told to keep it finds the tier
   short of the slots it says it holds, and reads the index again from the segments.

   THE LAW OF LETTING GO: a sweep runs beside builds, none waits for it, and what a standing store found stays. What is
   kept of the deadest segments is written again and placed; the segments are then LISTED TO LEAVE, under the newest of
   the NUMBERS each store holds one of while it is open, and the next number is made. They stand where they lie until
   nobody holds that number nor one before it; then what is kept is told again, as it is now, what of them is in it is
   written again, and they go, and so do the blobs' files nothing names. A store that opens under a later number may
   still find something in them: it writes that again in its own segment as it reads it, and takes up a blob's file by
   saying so in the list. So what a store names was standing when it opened, and is told before it may go, or is its own.
   What it names unread, because the frontier it began from named it, stands as that frontier does: the store holds it by
   a lease as long as it lives. Every store holds the file `standing` shared besides, as compactions before this one ask. */
#include <dirent.h>
#include <errno.h>
#include <pthread.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/uio.h>
#include <time.h>
#include <unistd.h>

#include "avra_box.h"
#include "avra_cores.h"

int avra_lock_taken(int fd, int how, int again);
void avra_lock_ended(int fd);

/* This process's number, asked of the system once: a fork's child asks for its own. */
static pid_t own_process;
static void process_numbered(void) { own_process = getpid(); }
__attribute__((constructor)) static void processes_numbered(void) { process_numbered(); pthread_atfork(NULL, NULL, process_numbered); }

enum { HEADER = 24, IN_SEGMENT = 0, OWN_FILE = 1, NAMED = 2, SLOTS = 3, NAME = 120 };

/* A SEALED SEGMENT ends in its slots: a record of kind SLOTS whose body is one slot a record before it — its hash's low
   word and where it starts — then a trailer, the segment's last 32 octets: the mark, where the SLOTS record starts, and
   how many slots it holds. An open reads a sealed segment by its slots, never its records; one with no trailer — still
   written, or torn — is walked record by record. */
enum { SLOT_WORDS = 2, TRAILER = 32 };
static const int64_t TRAILER_MARK = 0x5454414c53415641;

/* How many records no tier covers, or how many segments whose writers are gone, an open reads before it writes them as
   a tier, so the opens after it read none of them. */
enum { RECORDS_MOST = 512, SEGMENTS_MOST = 32 };

/* How many records an open gathers before it writes them as a tier and lets them go, and how long a tier grows before
   only a sweep takes it in: so what an open holds and writes at once is bounded, however much it finds to read. */
enum { RECORDS_AT_ONCE = 400000, TIER_MOST = 48 << 20 };

int64_t avra_engine_store_merged(void* p);

/* How far past its end a segment's map reaches at least, so a segment grows inside the map it was read from. */
static const int64_t RESERVED = (int64_t)1 << 28;

/* Where a hash lies, known by its low word: `at` is its segment and, in the low 40 bits, its offset there, a multiple of 8,
   so its lowest bit says it is a name. The record's own head says the whole hash, and is asked before a record is given. */
typedef struct { int64_t low, at; } Slot;

#define SLOT_SEGMENT 40
enum { IS_NAME = 1 };
static int64_t slot_at(int64_t segment, int64_t offset) { return segment << SLOT_SEGMENT | offset; }
static int64_t slot_segment(Slot v) { return v.at >> SLOT_SEGMENT; }
static int64_t slot_offset(Slot v) { return v.at & (((int64_t)1 << SLOT_SEGMENT) - 8); }

typedef struct {
    const char* in;               /* the directory of segments */
    char name[NAME];
    const uint8_t* map;
    int64_t length, reserved;
    int64_t covered;              /* how far the tiers cover it */
    int64_t scanned;              /* how far its whole records stand in this store's tables */
    int64_t seen;                 /* its length when it was last scanned: longer now, its writer wrote since */
    int fd, own, gone;            /* gone: let go, or not to be opened */
    int writable;               /* whether `fd` is the one it was made with, which alone may be written through */
    int settled, covered_settled; /* whether its writer is gone, and whether a tier covers it whole and says so */
    int doomed, staged;           /* whether it is to go, and whether it is a copy not yet placed */
    int unread;                   /* whether it stands and could not be opened */
    int64_t left;                 /* the number it is listed to leave under; 0 where it is listed under none */
    pid_t opened_by;              /* the process whose descriptor `fd` is */
} Segment;

typedef struct { Slot* slots; int64_t capacity, used, steps; } Table;

/* What a tier says of a segment: the records from `from` to `to` are in its table, and whether the segment ends there,
   its writer gone. */
typedef struct { int64_t from, to, settled; char name[NAME]; } Cover;

/* A tier's first words, before its covers and its table. */
typedef struct { int64_t mark, capacity, used, covers; } TierHead;
static const int64_t TIER_MARK = 0x3152454954415641;

/* HOW A STORE'S FILES LIE, as one word: every mark, size and kind a reader of a segment or a tier goes by. It is part of
   the root's name, so what lies otherwise lies under another root: a fact a reader goes by is in this list. */
int64_t avra_engine_store_form(void) {
    static const int64_t form[] = {
        TRAILER_MARK, TIER_MARK, HEADER, IN_SEGMENT, OWN_FILE, NAMED, SLOTS, NAME, SLOT_WORDS, TRAILER, SLOT_SEGMENT,
        (int64_t)sizeof(Slot), (int64_t)sizeof(Cover), (int64_t)sizeof(TierHead),
    };
    uint64_t word = 14695981039346656037ull;
    for (size_t i = 0; i < sizeof(form) / sizeof(form[0]); i++) word = (word ^ (uint64_t)form[i]) * 1099511628211ull;
    return (int64_t)word;
}

typedef struct {
    char name[NAME];
    const uint8_t* map;           /* null where this store wrote it: it says nothing this store does not hold */
    int64_t length;
    TierHead head;
    int64_t* segment;             /* its cover k is of this store's segment segment[k], or -1 where that is gone */
    int stands, taken;            /* whether its file stands, and whether the tier staged takes it in */
} Tier;

/* A lease file of this store's, locked while it lives. */
typedef struct { int fd; char path[1100]; } Lease;

struct Leaves;

typedef struct {
    char dir[900], segments_dir[1024], tiers_dir[1024];
    Segment* segments;
    int64_t count, room;
    int32_t* named;               /* the segments by their names: an open-addressed table of their places, -1 where none */
    int64_t named_capacity;
    Table before, fresh;          /* what the process that forked this one had scanned or written past the tiers, left as it was; what this one did */
    int64_t scanned_octets;       /* how many octets of segments this process read past the tiers */
    int64_t merge_steps, merge_slots; /* the slots its last merge placed, and the probes placing them took */
    int sealing;                  /* whether this store is filed to have its own segment sealed when the process ends */
    Tier* tiers;
    int64_t tier_count;
    char tier_staged[NAME];       /* the tier written and not yet placed */
    int writer;
    int64_t end;                  /* how long its own segment is: only it writes there */
    int64_t io_reads, torn;
    int64_t wrote_octets, wrote_records; /* what this process appended, a blob's own file among the octets */
    int standing;                 /* `standing`, held shared while this store is open, alone while it sweeps */
    int number_fd;                /* the number it holds, its file held shared */
    int64_t number;
    Table leaving;                /* the blobs' files listed to leave before its number */
    int sweeping;                 /* whether it is the one that sweeps, which keeps nothing by reading it */
    int64_t* live;                /* where each thing kept lies, as it was told, and whether they are in order */
    int64_t live_count, live_room;
    int counted;
    int unkept, reread;           /* whether a record was not where the index says it is, and whether the index was read again for it */
    int unknown, looked;          /* whether something to be kept is not known, and whether the index was read again just before it was told */
    int64_t absent;               /* how many of what was last told to be kept are not known */
    Table broken;                 /* the records found not to be what they are named by, answered no more */
    Table missing;                /* what was told to be kept and is not known, the index read again for it */
    int copy_failed;              /* whether what is kept could not be told */
    int64_t drained;              /* the last number nobody held when what is kept was told */
    int planned;                  /* whether what is to be written again is counted */
    struct Leaves* leaves;        /* the segments to be written again, and how many were */
    int64_t leaves_count, leaves_at;
    char (*going)[33];            /* the blobs' files nothing kept names */
    int64_t going_count;
    int64_t spare, wants;         /* the octets of the disk to stay free, and what the last step found it short of */
    int64_t copy_most;            /* how many octets one step writes again, unless a single segment holds more */
    int64_t live_records, dead_records;
    int64_t unpaid;               /* the octets written again since what they were copied from was last let go */
    int64_t swept, copied, dead_octets, live_octets;
    Lease read, begun;            /* what its reader leased, and what it began from */
    int64_t* leased;              /* what every live lease holds, as last read */
    int64_t leased_count;
    pid_t holder;                 /* the process whose own segment, lease and descriptors these are */
    int turn;                     /* the lock a turn is taken by, opened the first time it takes one */
    struct timespec listed;       /* when its directory of segments was last changed, as it was last listed */
} Store;

static void sealing_filed(Store* s);
static int slots_written(int fd, const int64_t* slots, int64_t count);
static int written_whole(int fd, const void* b, int64_t n);
static void number_taken(Store* s);
static void held_here(Store* s);
static void leaving_met(Store* s);
static int appended(Store* s, int64_t high, int64_t low, const uint8_t* b, int64_t n, int64_t kind);

static int64_t word(const uint8_t* at) { int64_t v; memcpy(&v, at, 8); return v; }
static int64_t padded(int64_t n) { return (n + 7) & ~(int64_t)7; }
static int empty(const Slot* v) { return !v->low && !v->at; }
/* A record's length and its kind, one word. */
static int64_t record_length(const uint8_t* record) { return word(record) >> 2; }
static int64_t record_kind(const uint8_t* record) { return word(record) & 3; }

/* The file `file`, made where it is none, opened to be locked and never written through: its descriptor, or -1. */
static int lock_opened(const char* file) { return open(file, O_RDONLY | O_CREAT | O_CLOEXEC, 0644); }

/* The lock `name` of the directory `dir`, taken `how` until it is let go: its descriptor, or -1 where it cannot be. */
static int lock_taken(const char* dir, const char* name, int how) {
    char file[1200];
    snprintf(file, sizeof file, "%s/%s", dir, name);
    int fd = lock_opened(file);
    if (fd < 0 || avra_lock_taken(fd, how, 0) == 0) return fd;
    close(fd);
    return -1;
}

static void lock_let_go(int fd) { avra_lock_ended(fd), close(fd); }

/* ── A table: open addressing, never more than 3/4 full ── */

/* Where a hash of the low word `low` is looked for first among `capacity` slots, and where after the slot `i`. */
static int64_t slot_first(int64_t low, int64_t capacity) { return (int64_t)((unsigned __int128)(uint64_t)low * (uint64_t)capacity >> 64); }
static int64_t slot_next(int64_t i, int64_t capacity) { return i + 1 == capacity ? 0 : i + 1; }

static int64_t written_of(const Store* s, Slot v);

static void table_grow(Table* t) {
    Table old = *t;
    t->capacity = t->capacity ? t->capacity * 2 : 1024;
    t->slots = calloc((size_t)t->capacity, sizeof(Slot));
    for (int64_t i = 0, j; i < old.capacity; i++) {
        if (empty(&old.slots[i])) continue;
        for (j = slot_first(old.slots[i].low, t->capacity); !empty(&t->slots[j]);) j = slot_next(j, t->capacity);
        t->slots[j] = old.slots[i];
    }
    free(old.slots);
}

/* Puts `v`, replacing the slot of its hash where one stands in the same segment or was written before it — never a name by
   one written before it: segments are read in the directory's order, not in the order they were written. What several
   segments hold has a slot for each, so it is found while any of them stands. With no store `t` tells of something else by
   a hash, and what is told last stands. */
static void table_put(const Store* s, Table* t, Slot v) {
    if ((t->used + 1) * 4 > t->capacity * 3) table_grow(t);
    for (int64_t i = slot_first(v.low, t->capacity);; i = slot_next(i, t->capacity)) {
        Slot* at = &t->slots[i];
        t->steps++;
        if (empty(at)) { *at = v; t->used++; return; }
        if (at->low != v.low) continue;
        int64_t later = !s || slot_segment(*at) == slot_segment(v) ? v.at - at->at : v.at & at->at & IS_NAME ? written_of(s, v) - written_of(s, *at) : 0;
        if (s && later == 0 && at->at != v.at) continue;
        if (!s || later > 0) *at = v;
        return;
    }
}

static const Cover* tier_covers(const Tier* t) { return (const Cover*)(t->map + sizeof(TierHead)); }
static const Slot* tier_slots(const Tier* t) { return (const Slot*)(tier_covers(t) + t->head.covers); }

/* A tier's slot with its segment this store's; 0 where that segment is gone. */
static int tier_slot(Store* s, const Tier* t, const Slot* at, Slot* out) {
    int64_t i = t->segment[slot_segment(*at)];
    if (i < 0 || s->segments[i].gone) return 0;
    *out = (Slot){ at->low, at->at + ((i - slot_segment(*at)) << SLOT_SEGMENT) };
    return 1;
}

/* Whether `v` is to be read over `than`: the name written last, and of the same the one whose segment is not to go. */
static int read_over(const Store* s, Slot v, Slot than) {
    int64_t later = v.at & than.at & IS_NAME ? written_of(s, v) - written_of(s, than) : 0;
    if (later) return later > 0;
    return s->segments[slot_segment(than)].doomed && !s->segments[slot_segment(v)].doomed;
}

static Slot* table_slot(const Table* t, int64_t low);

/* What the record at `v` is known by among the broken: where it lies, since one hash may have several. */
static Slot broken_as(Slot v) { return (Slot){ v.low ^ v.at, v.at }; }

/* Whether the record at `v` was found not to be what it is named by. */
static int slot_broken(const Store* s, Slot v) {
    return s->broken.used && table_slot(&s->broken, broken_as(v).low);
}

/* The record at `v` answered no more: each is worked out again, and the first a process meets is said. */
static void slot_let_go(Store* s, Slot v) {
    if (slot_broken(s, v)) return;
    if (!s->broken.used)
        fprintf(stderr, "the store at %s lost octets: what `%s` holds at %lld is not what it is named by, so it is worked out again; `avra3 --verify` counts all that was lost\n",
                s->dir, s->segments[slot_segment(v)].name, (long long)slot_offset(v));
    table_put(NULL, &s->broken, broken_as(v));
}

/* The slots of this store's table `k` and how many it has room for: its tiers, then the two of its own, the fresh one last. */
static const Slot* slots_of(const Store* s, int64_t k, int64_t* capacity) {
    const Tier* t = k < s->tier_count ? &s->tiers[k] : NULL;
    const Table* own = k == s->tier_count ? &s->before : &s->fresh;
    *capacity = !t ? own->capacity : t->map ? t->head.capacity : 0;
    return !t ? own->slots : t->map ? tier_slots(t) : NULL;
}

/* What was scanned or written past the tiers let go. */
static void scanned_gone(Store* s) {
    free(s->before.slots);
    free(s->fresh.slots);
    s->before = s->fresh = (Table){ 0 };
}

/* Where a hash of the low word `low` lies in a segment that stands: 0 where the store holds no such hash. A blob is the same wherever it
   is found, so the first in a segment that stays is read; a name is the one written last, so every table is asked. */
static int found(Store* s, int64_t low, Slot* out) {
    int met = 0;
    for (int64_t k = s->tier_count + 1, room; k >= 0; k--) {
        const Tier* t = k < s->tier_count ? &s->tiers[k] : NULL;
        const Slot* slots = slots_of(s, k, &room);
        for (int64_t i = slot_first(low, room); room && !empty(&slots[i]); i = slot_next(i, room)) {
            Slot v = slots[i];
            if (v.low != low) continue;
            if (t ? !tier_slot(s, t, &slots[i], &v) : s->segments[slot_segment(v)].gone) continue;
            if (slot_broken(s, v)) continue;
            if (met && !read_over(s, v, *out)) continue;
            *out = v;
            met = 1;
            if (!(v.at & IS_NAME) && !s->segments[slot_segment(v)].doomed) return 1;
        }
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

/* The segment's file `file` opened `how`: -1 where it cannot be, and where it is no file, since a directory opens to be
   read too. */
static int segment_opened(const char* file, int how) {
    struct stat st;
    int fd = open(file, how, 0644);
    if (fd < 0 || (fstat(fd, &st) == 0 && S_ISREG(st.st_mode))) return fd;
    close(fd);
    errno = EISDIR;
    return -1;
}

/* The descriptor segment `g` is read and locked through, opened by this process the first time it is wanted: one another
   process opened before a fork is forgotten, never closed — the fork closed it, and the number may name a file opened
   since — and the segment opened again by its path. -1 where it cannot be. It is opened to be read alone: macOS expands
   a compressed file whole as it is opened for writing, whatever is written. */
static int segment_fd(Segment* g) {
    if (g->opened_by == own_process) return g->fd;
    char file[1200];
    segment_path(g, file, sizeof file);
    g->opened_by = own_process;
    g->writable = 0;
    g->fd = g->gone ? -1 : segment_opened(file, O_RDONLY);
    return g->fd;
}

/* The descriptor segment `g` is written through: the one this process made it with, held until its last write. -1 where
   that was let go, or was made before a fork: a write through it is refused, and what was to be written is told unkept. */
static int segment_written_fd(const Segment* g) { return g->writable && g->opened_by == own_process ? g->fd : -1; }

static void segment_held(Segment* g, int fd) {
    g->fd = fd;
    g->writable = 1;
    g->opened_by = own_process;
}

/* `g`'s descriptor let go: the next that wants it opens it again. */
static void segment_fd_closed(Segment* g) {
    if (g->opened_by == own_process && g->fd >= 0) close(g->fd);
    g->opened_by = g->writable = 0;
    g->fd = -1;
}

/* How long `g` is now, through its descriptor where this process holds one, else by its path: -1 where it cannot be
   told. */
static int64_t segment_size(const Segment* g) {
    struct stat st;
    char file[1200];
    if (g->opened_by == own_process && g->fd >= 0) return fstat(g->fd, &st) == 0 ? st.st_size : -1;
    segment_path(g, file, sizeof file);
    return stat(file, &st) == 0 ? st.st_size : -1;
}

/* The descriptor of a segment another store wrote let go: one is kept only of what this store writes, so however many
   builds stand beside it, it holds no more. */
static void borrowed_closed(Segment* g) { if (!g->own) segment_fd_closed(g); }

/* The segment's length taken again, mapped anew only where it grew past its reserve: the map before stays standing, since
   a value may still be read where it lies there. A segment that cannot be opened keeps the map it had. One this
   store writes is mapped through an opening of its own: on Linux a lock lives as long as a map made through the descriptor
   it is held by, so a writer that closed would be taken for one that writes still. */
static void segment_mapped(Segment* g) {
    int64_t size = segment_size(g);
    if (size < 0 || (!g->map && !size)) return;
    if (!g->map || size > g->reserved) {
        char file[1200];
        segment_path(g, file, sizeof file);
        int apart = segment_written_fd(g) >= 0, fd = apart ? segment_opened(file, O_RDONLY | O_CLOEXEC) : segment_fd(g);
        int64_t reserve = size * 2 > RESERVED ? size * 2 : RESERVED;
        void* m = fd < 0 ? MAP_FAILED : mmap(NULL, (size_t)reserve, PROT_READ, MAP_SHARED, fd, 0);
        if (apart && fd >= 0) close(fd);
        borrowed_closed(g);
        if (m == MAP_FAILED) return;
        g->map = m;
        g->reserved = reserve;
    }
    g->length = size;
}

/* Whether the whole record at `offset` of `g` lies mapped — its header, and its body where the segment holds it —
   the segment mapped again once where it grew past its map. */
static int record_mapped(Segment* g, int64_t offset) {
    for (int again = 0; again < 2; again++) {
        if (again) segment_mapped(g);
        if (!g->map || offset + HEADER > g->length) continue;
        int64_t n = record_length(g->map + offset), kind = record_kind(g->map + offset);
        if (kind == OWN_FILE || offset + HEADER + n <= g->length) return 1;
    }
    return 0;
}

/* How long the whole record at `at` of `g` is, its header and what of its body the segment holds: 0 where none lies there. */
static int64_t record_size(const Segment* g, int64_t at) {
    if (!g->map || at + HEADER > g->length) return 0;
    int64_t n = record_length(g->map + at), kind = record_kind(g->map + at);
    if (n < 0) return 0;
    int64_t size = HEADER + (kind == OWN_FILE ? 0 : padded(n));
    return at + size <= g->length ? size : 0;
}

/* When the name at `v` was written: its record's third word. */
static int64_t written_of(const Store* s, Slot v) {
    Segment* g = &s->segments[slot_segment(v)];
    return record_mapped(g, slot_offset(v)) ? word(g->map + slot_offset(v) + HEADER + 16) : 0;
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

/* Segment `i` read by its slots where it is sealed: each slot of a record not yet scanned into the fresh table, 16
   octets read a record. 0 where it is not sealed, and is walked instead. */
static int sealed_read(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    if (!g->map || g->length < HEADER + TRAILER) return 0;
    const uint8_t* trailer = g->map + g->length - TRAILER;
    int64_t mark = word(trailer), at = word(trailer + 8), count = word(trailer + 16);
    if (mark != TRAILER_MARK || at < 0 || count < 0) return 0;
    if (at + HEADER + count * SLOT_WORDS * 8 + TRAILER != g->length || record_kind(g->map + at) != SLOTS) return 0;
    for (int64_t k = 0; k < count; k++) {
        const uint8_t* slot = g->map + at + HEADER + k * SLOT_WORDS * 8;
        Slot v = { word(slot), slot_at(i, word(slot + 8)) };
        if (slot_offset(v) >= g->scanned) table_put(s, &s->fresh, v);
    }
    borrowed_closed(g);
    g->scanned = g->length;
    s->scanned_octets += count * SLOT_WORDS * 8 + TRAILER;
    return 1;
}

/* Every whole record of segment `i` not yet scanned, into the fresh table; what follows the last is stepped over. */
static void segment_scanned(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    segment_mapped(g);
    g->seen = g->length;
    if (g->length <= g->scanned || sealed_read(s, i)) return;
    int64_t at = g->scanned;
    for (int64_t size; (size = record_size(g, at)); at += size) {
        int64_t kind = record_kind(g->map + at);
        if (kind != SLOTS) table_put(s, &s->fresh, (Slot){ word(g->map + at + 16), slot_at(i, at | (kind == NAMED)) });
    }
    s->scanned_octets += at - g->scanned;
    g->scanned = at;
    borrowed_closed(g);
}

/* Whether the process that made the file `name` is gone: a name begins with it. */
static int maker_gone(const char* name) {
    pid_t by = (pid_t)strtol(name, NULL, 10);
    return by <= 0 || (kill(by, 0) != 0 && errno == ESRCH);
}

/* When the file or directory of `st` was last changed. */
static struct timespec changed_at(const struct stat* st) {
#ifdef __APPLE__
    return st->st_mtimespec;
#else
    return st->st_mtim;
#endif
}

/* How many seconds a segment that ends in no whole record stands unwritten before nobody is taken to be copying it in. */
enum { TORN_STANDS = 3600 };

/* Whether nobody writes the file open at `fd` any more, whoever holds it. */
static int unwritten_since(int fd) {
    struct stat st;
    return fstat(fd, &st) == 0 && time(NULL) - changed_at(&st).tv_sec > TORN_STANDS;
}

/* Segment `i` read past what the tiers cover, and whether its writer is gone: one that wrote locks it while it lives.
   One that ends in no whole record is not settled while it may still be copied in, so its rest is looked for again.
   The map of one whose writer is gone is let go again, nothing in it read yet: it is mapped once something is. A segment
   that cannot be opened is as one gone, until a refresh opens it. An empty one is its writer's still, unless the process
   that made it is gone. */
static void segment_met(Store* s, int64_t i) {
    Segment* g = &s->segments[i];
    g->gone = 0;
    segment_fd_closed(g);
    int fd = segment_fd(g);
    g->unread = fd < 0 && errno != ENOENT;
    if (fd < 0) { g->gone = 1; return; }
    int dead = flock(fd, LOCK_EX | LOCK_NB) == 0, stale = unwritten_since(fd);
    if (dead) flock(fd, LOCK_UN);
    segment_scanned(s, i);
    segment_fd_closed(g);
    int torn = g->scanned < g->length;
    if (dead && torn) s->torn += g->length - g->scanned;
    g->settled = dead && (g->length > 0 ? !torn || stale : maker_gone(g->name));
    if (!g->settled || !g->map) return;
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
        h.capacity <= h.used ||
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

/* How large a table of `n` slots is made: never fuller than 3/4. */
static int64_t capacity_for(int64_t n) { return n * 4 / 3 + 2; }

/* Whether this store scanned more of `g` than the tiers cover, or found its writer gone where they do not say so. */
static int scanned_past(const Segment* g) {
    return !g->gone && (g->scanned > g->covered || (g->settled && !g->covered_settled));
}

/* Which tiers the next one takes in: those no longer than `TIER_MOST` and not over twice as long as it has grown with
   those before, every one, or those marked already. */
enum { GROWN = 0, WHOLE = 1, TAKEN = 2 };

static int64_t tier_standing(Store* s, const Tier* t, int* whole);

/* The tiers the next one takes in, marked, `how` saying which: how many slots they hold with what was scanned. */
static int64_t tiers_taken(Store* s, int how) {
    int64_t covers = 0, slots = s->before.used + s->fresh.used;
    int whole;
    for (int64_t k = 0; how == TAKEN && k < s->tier_count; k++) if (s->tiers[k].taken) slots += tier_standing(s, &s->tiers[k], &whole);
    if (how == TAKEN) return slots;
    for (int64_t i = 0; i < s->count; i++) covers += scanned_past(&s->segments[i]);
    for (int64_t k = 0; k < s->tier_count; k++) s->tiers[k].taken = 0;
    for (int more = 1; more;) {
        more = 0;
        int64_t grown = (int64_t)sizeof(TierHead) + covers * (int64_t)sizeof(Cover) + capacity_for(slots) * (int64_t)sizeof(Slot);
        for (int64_t k = 0; k < s->tier_count; k++) {
            Tier* t = &s->tiers[k];
            if (t->taken || (how == GROWN && (t->length > TIER_MOST || t->length > grown * 2))) continue;
            t->taken = more = 1;
            slots += t->head.used;
            covers += t->head.covers;
        }
    }
    return slots;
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
    snprintf(s->tier_staged, sizeof s->tier_staged, "%d-%lld-%lld.tier", (int)own_process, (long long)time(NULL), (long long)++made);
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
static int64_t tier_merged(Store* s, int how) {
    int64_t standing = tiers_taken(s, how), capacity = capacity_for(standing + 1);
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
    for (int64_t k = 0, room; !refused && k <= s->tier_count + 1; k++) {
        const Tier* from = k < s->tier_count ? &s->tiers[k] : NULL;
        if (from && !from->taken) continue;
        const Slot* slots = slots_of(s, k, &room);
        for (int64_t j = 0; j < room; j++) {
            Slot v = slots[j];
            if (empty(&v) || (from && !tier_slot(s, from, &slots[j], &v)) || told[slot_segment(v)] < 0) continue;
            table_put(s, &t, v);
        }
    }
    for (int64_t j = 0; !refused && j < t.capacity; j++)
        if (!empty(&t.slots[j])) t.slots[j].at += (told[slot_segment(t.slots[j])] - slot_segment(t.slots[j])) << SLOT_SEGMENT;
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
int64_t avra_engine_store_merged(void* p) { return tier_merged(p, WHOLE) == 0 ? tier_kept(p) : -1; }

/* The lock one process at a time writes a tier under as it opens, taken `how`: its descriptor, or -1. */
static int merging(Store* s, int how) { return lock_taken(s->tiers_dir, "merging", how); }

/* What this open read past the tiers written as one, where it was much: none waits for another that does. */
static void scanned_kept(Store* s) {
    int64_t settled = 0;
    for (int64_t i = 0; i < s->count; i++) settled += s->segments[i].settled && !s->segments[i].covered_settled;
    if (s->fresh.used < RECORDS_MOST && settled < SEGMENTS_MOST) return;
    int turn = merging(s, LOCK_EX | LOCK_NB);
    if (turn >= 0 && tier_merged(s, GROWN) == 0) tier_kept(s);
    lock_let_go(turn);
}

/* What this open gathered so far written as a tier and let go, to be read from the tiers that stand now. What none of
   them covers, where one could not be read back, counts as not yet scanned: this store does not find it, and no tier
   says it holds it. 0, or -1 where the disk refused the tier: what was gathered stays. */
static int gathered_kept(Store* s) {
    tiers_opened(s);
    segments_covered(s);
    int64_t past = 0;
    for (int64_t i = 0; i < s->count; i++) past += scanned_past(&s->segments[i]);
    if (past && (tier_merged(s, GROWN) != 0 || tier_kept(s) != 0)) return -1;
    scanned_gone(s);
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
    lock_let_go(turn);
    if (!refused) scanned_kept(s);
}

void* avra_engine_store_open(const char* dir) {
    Store* s = calloc(1, sizeof(Store));
    snprintf(s->dir, sizeof s->dir, "%s", dir);
    snprintf(s->segments_dir, sizeof s->segments_dir, "%s/segments", dir);
    snprintf(s->tiers_dir, sizeof s->tiers_dir, "%s/tiers", dir);
    s->writer = -1;
    held_here(s);
    mkdir(dir, 0755);
    /* Counted among the stores standing open, once no sweep runs. */
    char made[1024];
    snprintf(made, sizeof made, "%s/standing", dir);
    s->standing = lock_opened(made);
    while (flock(s->standing, LOCK_SH) != 0 && errno == EINTR) {}
    snprintf(made, sizeof made, "%s/leaving", dir);
    mkdir(made, 0755);
    number_taken(s);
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
    leaving_met(s);
    segments_covered(s);
    segments_met(s);
    return s;
}

/* The store held by this process: a forked child writes through, and leases by, a segment and a lease of its own, never
   the ones its parent made — those stay the parent's, locked and unlinked by it alone. Their descriptors are forgotten,
   never closed: a core's fork closes them, and the number may name a file opened since. What its parent gathered is
   left as it is: a slot put into it would copy the page it lies on. */
static void held_here(Store* s) {
    if (s->holder == own_process) return;
    s->holder = own_process;
    if (!s->before.used) { s->before = s->fresh; s->fresh = (Table){ 0 }; }
    if (s->writer >= 0) s->segments[s->writer].own = 0;
    s->writer = -1;
    s->standing = s->number_fd = s->turn = s->read.fd = s->begun.fd = -1;
}

/* A segment of this store's own made and locked, its name ending in `end`, under a name no store opens until it is
   placed: one read before its lock would be taken for a dead writer's. A name taken — its process's number and second had
   before — is passed over. Its place among the segments, or -1. */
static int64_t segment_staged(Store* s, const char* end) {
    char name[NAME], staged[1200];
    static int64_t made = 0;
    int fd;
    do {
        snprintf(name, sizeof name, "%d-%lld-%lld%s.seg", (int)own_process, (long long)time(NULL), (long long)++made, end);
        snprintf(staged, sizeof staged, "%s/%s", s->segments_dir, name);
        int taken = access(staged, F_OK) == 0;
        strcat(staged, ".staged");
        fd = taken ? -1 : segment_opened(staged, O_RDWR | O_CREAT | O_EXCL | O_APPEND);
        if (taken) errno = EEXIST;
    } while (fd < 0 && errno == EEXIST);
    if (fd < 0) return -1;
    flock(fd, LOCK_EX);
    int64_t i = segment_added(s, name, 1);
    segment_held(&s->segments[i], fd);
    s->segments[i].staged = 1;
    return i;
}

/* A segment staged put among the others: 0, or -1 where the disk refuses, and it is gone. */
static int segment_placed(Segment* g) {
    char file[1200], staged[1210];
    segment_path(g, file, sizeof file);
    snprintf(staged, sizeof staged, "%s.staged", file);
    g->staged = 0;
    if (rename(staged, file) == 0) return 0;
    unlink(staged);
    g->gone = 1;
    return -1;
}

/* This store's own segment, made and locked the first time it writes. */
static int64_t own_segment(Store* s) {
    held_here(s);
    if (s->writer >= 0) return s->writer;
    int64_t i = segment_staged(s, "");
    if (i < 0 || segment_placed(&s->segments[i]) != 0) return -1;
    s->writer = (int)i;
    s->end = 0;
    sealing_filed(s);
    return i;
}

/* The segment open at `fd` sealed: `count` slots and their trailer appended. 0, or -1, the segment cut back to what it
   was, so it ends in a whole record and is walked. */
static int slots_written(int fd, const int64_t* slots, int64_t count) {
    struct stat st;
    int64_t body = count * SLOT_WORDS * 8 + TRAILER, kind = SLOTS;
    if (fstat(fd, &st) != 0) return -1;
    int64_t head[3] = { body << 2 | kind, 0, 0 }, trailer[4] = { TRAILER_MARK, st.st_size, count, 0 };
    if (written_whole(fd, head, HEADER) == 0 && written_whole(fd, slots, body - TRAILER) == 0 && written_whole(fd, trailer, TRAILER) == 0) return 0;
    int cut = ftruncate(fd, st.st_size);
    (void)cut;
    return -1;
}

/* This store's own segment sealed — its slots and trailer appended — where this process wrote it: read record by
   record from its start, its own writes alone. A segment written to after it was sealed ends in no trailer, and is
   walked. */
static void own_sealed(Store* s) {
    if (s->holder != own_process || s->writer < 0) return;
    Segment* g = &s->segments[s->writer];
    segment_mapped(g);
    if (!g->map) return;
    int64_t count = 0, room = 1024;
    int64_t* slots = malloc((size_t)room * SLOT_WORDS * 8);
    if (!slots) return;
    for (int64_t at = 0, size; (size = record_size(g, at)); at += size) {
        int64_t kind = record_kind(g->map + at);
        if (kind == SLOTS) continue;
        if (count == room) {
            room *= 2;
            int64_t* grown = realloc(slots, (size_t)room * SLOT_WORDS * 8);
            if (!grown) { free(slots); return; }
            slots = grown;
        }
        slots[count * SLOT_WORDS] = word(g->map + at + 16);
        slots[count * SLOT_WORDS + 1] = at | (kind == NAMED);
        count++;
    }
    slots_written(segment_written_fd(g), slots, count);
    s->end = segment_size(g);
    free(slots);
}

/* Every store a process holds its own segment in, sealed as the process ends — a core, which runs no exit handler of
   its parent, as it leaves. */
static Store* sealing[64];
static int sealing_count = 0;

static void all_sealed(void) {
    for (int k = 0; k < sealing_count; k++) if (sealing[k]) own_sealed(sealing[k]);
}

/* `s` filed to have its own segment sealed when the process ends: once, the first time it makes one. */
static void sealing_filed(Store* s) {
    if (s->sealing || sealing_count == (int)(sizeof sealing / sizeof sealing[0])) return;
    if (sealing_count == 0) {
        atexit(all_sealed);
#if AVRA_CORES
        avra_cores_leave_hook(all_sealed);
#endif
    }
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

/* `n` octets at `b` written to `fd` whole: 0, or -1 where the disk refuses. */
static int written_whole(int fd, const void* b, int64_t n) {
    for (int64_t at = 0; at < n;) {
        ssize_t done = write(fd, (const uint8_t*)b + at, (size_t)(n - at < (1 << 30) ? n - at : 1 << 30));
        if (done < 0 && errno == EINTR) continue;
        if (done <= 0) return -1;
        at += done;
    }
    return 0;
}

/* `n` octets at `b` written as the file of (high, low), under a name of this process's until it is whole: 0, or -1 where
   the disk refuses, and nothing of it stands. */
static int blob_written(Store* s, int64_t high, int64_t low, const uint8_t* b, int64_t n) {
    char file[1100], staged[1120];
    blob_path(s, high, low, file, sizeof file);
    snprintf(staged, sizeof staged, "%s/blobs/%d-%016llx%016llx.staged", s->dir, (int)own_process, (unsigned long long)high, (unsigned long long)low);
    int fd = open(staged, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return -1;
    int whole = written_whole(fd, b, n) == 0;
    close(fd);
    if (whole && rename(staged, file) == 0) return 0;
    unlink(staged);
    return -1;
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

/* ── What leaves ── */

/* THE NUMBERS: one file each under `leaving/`, counted up from 1. Every open store holds the newest there was when it
   opened, shared, and what a sweep lists to leave it lists in the newest: so a number nobody holds, nor any before it, is
   one whose list no open store was opened before. A line of a list is `s` and a segment's name, `b` and a blob's file, or
   `r` and a blob's file a build has taken up again since. */

static void number_path(Store* s, int64_t n, char* out, size_t room) { snprintf(out, room, "%s/leaving/%lld", s->dir, (long long)n); }

static int by_number(const void* a, const void* b) {
    int64_t x = *(const int64_t*)a, y = *(const int64_t*)b;
    return (x > y) - (x < y);
}

/* Every number standing, ascending, in `*out`, the caller's to free: how many. */
static int64_t numbers(Store* s, int64_t** out) {
    char dir[1024];
    snprintf(dir, sizeof dir, "%s/leaving", s->dir);
    DIR* d = opendir(dir);
    int64_t count = 0, room = 0;
    *out = NULL;
    struct dirent* e;
    while (d && (e = readdir(d))) {
        char* end;
        int64_t n = strtoll(e->d_name, &end, 10);
        if (*end || n <= 0) continue;
        if (count == room) *out = realloc(*out, (size_t)(room = room ? room * 2 : 16) * sizeof(int64_t));
        (*out)[count++] = n;
    }
    if (d) closedir(d);
    if (count) qsort(*out, (size_t)count, sizeof(int64_t), by_number);
    return count;
}

static int64_t newest_number(Store* s) {
    int64_t* all;
    int64_t count = numbers(s, &all), n = count ? all[count - 1] : 0;
    free(all);
    return n;
}

/* This store's hold moved to the newest number, made where none stands: taken before anything is listed, and looked at
   again once it is held, since a sweep may have counted it as held by nobody and gone on to the next. */
static void number_taken(Store* s) {
    held_here(s);
    for (int tries = 0; tries < 64; tries++) {
        int64_t n = newest_number(s);
        char file[1100];
        number_path(s, n ? n : 1, file, sizeof file);
        int fd = n ? open(file, O_RDONLY | O_CLOEXEC) : lock_opened(file);
        if (fd < 0) { if (errno == ENOENT && n) continue; break; }
        if (flock(fd, LOCK_SH) == 0 && newest_number(s) == (n ? n : 1)) {
            if (s->number_fd >= 0) close(s->number_fd);
            s->number_fd = fd;
            s->number = n ? n : 1;
            return;
        }
        close(fd);
    }
}

/* Whether some store holds the number `n`: asked, never waited for. */
static int number_held(Store* s, int64_t n) {
    char file[1100];
    number_path(s, n, file, sizeof file);
    int fd = open(file, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return errno != ENOENT;
    int held = flock(fd, LOCK_EX | LOCK_NB) != 0;
    close(fd);
    return held;
}

/* The last number that it and every one before are held by nobody, the newest never among them; 0 where none is. */
static int64_t drained_to(Store* s) {
    int64_t *all, count = numbers(s, &all), n = 0;
    for (int64_t i = 0; i + 1 < count && !number_held(s, all[i]); i++) n = all[i];
    free(all);
    return n;
}

/* The list of the number `n` read whole, a nul after it, the caller's to free, and its length; null where there is none. */
static char* list_read(Store* s, int64_t n, int64_t* length) {
    char file[1100];
    number_path(s, n, file, sizeof file);
    int fd = open(file, O_RDONLY | O_CLOEXEC);
    struct stat st;
    char* all = fd >= 0 && fstat(fd, &st) == 0 ? malloc((size_t)st.st_size + 1) : NULL;
    *length = 0;
    if (all) {
        for (ssize_t got; *length < st.st_size && (got = pread(fd, all + *length, (size_t)(st.st_size - *length), *length)) > 0;) *length += got;
        all[*length] = 0;
    }
    if (fd >= 0) close(fd);
    return all;
}

/* `length` octets of lines at `lines` written at the end of the list of the number `n`, which stands: 0, or -1. A list a
   write was cut short in ends in no line, so its last is closed first. */
static int list_written(Store* s, int64_t n, const char* lines, int64_t length) {
    char file[1100];
    number_path(s, n, file, sizeof file);
    int fd = open(file, O_WRONLY | O_APPEND | O_CLOEXEC);
    if (fd < 0) return -1;
    int r = written_whole(fd, "\n", 1) == 0 && written_whole(fd, lines, length) == 0 ? 0 : -1;
    close(fd);
    return r;
}

/* What the lists before this store's number say leaves, told: each segment among its own, and each blob's file in
   `leaving`, written odd where it leaves and even where it was taken up again after. */
static void leaving_met(Store* s) {
    int64_t *all, count = numbers(s, &all), at = 0;
    s->leaving.used = 0;
    if (s->leaving.slots) memset(s->leaving.slots, 0, (size_t)s->leaving.capacity * sizeof(Slot));
    for (int64_t i = 0; i < count && all[i] < s->number; i++) {
        int64_t length;
        char* list = list_read(s, all[i], &length);
        for (char *line = list, *end; line && (end = strchr(line, '\n')); line = end + 1) {
            *end = 0;
            int64_t high, low, k;
            if (!*line) continue;
            if (*line == 's' && (k = segment_known(s, line + 2)) >= 0) { s->segments[k].doomed = 1; s->segments[k].left = all[i]; }
            if (*line != 's' && named_hash(line + 2, &high, &low)) table_put(NULL, &s->leaving, (Slot){ low, (at += 2) | (*line == 'b') });
        }
        free(list);
    }
    free(all);
}

/* The slot of a hash of the low word `low` in `t`, or null. */
static Slot* table_slot(const Table* t, int64_t low) {
    for (int64_t i = slot_first(low, t->capacity); t->capacity && !empty(&t->slots[i]); i = slot_next(i, t->capacity))
        if (t->slots[i].low == low) return &t->slots[i];
    return NULL;
}

/* The lock a blob's file is let go under, and taken up again under: its descriptor, or -1. */
static int files_turn(Store* s) { return lock_taken(s->dir, "leaving/files", LOCK_EX); }

/* The file of (high, low), which a list before this store's number says leaves, taken up again: said in every such list, so
   the sweep that comes to it lets it stand. */
static void file_taken_up(Store* s, int64_t high, int64_t low) {
    Slot* at = table_slot(&s->leaving, low);
    if (!at || !(at->at & 1)) return;
    char line[40];
    snprintf(line, sizeof line, "r %016llx%016llx\n", (unsigned long long)high, (unsigned long long)low);
    int turn = files_turn(s);
    int64_t *all, count = numbers(s, &all);
    int said = turn >= 0;
    for (int64_t i = 0; i < count && all[i] < s->number; i++) if (list_written(s, all[i], line, 35) != 0 && errno != ENOENT) said = 0;
    free(all);
    lock_let_go(turn);
    if (said) at->at++;
}

/* Whether `file` is there and `n` octets long: a file cut short is as gone as one that went. */
static int file_whole(const char* file, int64_t n) {
    struct stat st;
    return stat(file, &st) == 0 && st.st_size == n;
}

/* Whether the file of (high, low), `n` octets long, stands, and goes on standing while this store does. */
static int file_stands(Store* s, int64_t high, int64_t low, int64_t n) {
    char file[1100];
    if (!s->sweeping) file_taken_up(s, high, low);
    const Slot* at = table_slot(&s->leaving, low);
    if (!s->sweeping && at && at->at & 1) return 0;
    blob_path(s, high, low, file, sizeof file);
    return file_whole(file, n);
}

static int appended(Store* s, int64_t high, int64_t low, const uint8_t* b, int64_t n, int64_t kind) {
    int64_t i = own_segment(s);
    if (i < 0) return -1;
    int64_t head[3] = { n << 2 | kind, high, low }, none = 0, held = kind == OWN_FILE ? 0 : n, size = HEADER + padded(held);
    struct iovec parts[3] = { { head, HEADER }, { (void*)b, (size_t)held }, { &none, (size_t)(size - HEADER - held) } };
    int fd = segment_written_fd(&s->segments[i]);
    int64_t done = writev(fd, parts, 3);
    if (done != size) {
        /* A short write is cut back, so the next record follows a whole one. */
        int cut = done > 0 ? ftruncate(fd, s->end) : 0;
        (void)cut;
        return -1;
    }
    int64_t at = slot_at(i, s->end | (kind == NAMED));
    s->segments[i].scanned = s->end += size;
    table_put(s, &s->fresh, (Slot){ low, at });
    s->wrote_octets += kind == OWN_FILE ? HEADER + n : size;
    s->wrote_records++;
    return 0;
}

static int64_t taken_in(Store* s);

/* The hash of no octets. */
enum { EMPTY_WORDS = 2 };
static const uint64_t EMPTY_HASH[EMPTY_WORDS] = { 0xa6a1f9f5b94913af, 0x49c9dc36ea4d40a0 };

/* Whether the header of `record` is one of (high, low): their words, and a length of nothing only of what holds nothing.
   Octets lost read as zeros, from the start of a record on, so these are the words that tell. */
static int header_means(const uint8_t* record, int64_t high, int64_t low) {
    return word(record + 8) == high && word(record + 16) == low && (record_length(record) > 0 || ((uint64_t)high == EMPTY_HASH[0] && (uint64_t)low == EMPTY_HASH[1]));
}

/* Where the record of (high, low) lies, mapped: 0 where the store holds none to be read. One in a segment that left is
   written again in this store's own, so what this store names outlives it; one whose segment went is looked for again in
   what the sweep that took it wrote. */
static int record_found(Store* s, int64_t high, int64_t low, Slot* at) {
    for (int again = 0; again < 2;) {
        if (!found(s, low, at)) return 0;
        Segment* g = &s->segments[slot_segment(*at)];
        if (record_mapped(g, slot_offset(*at))) {
            if (!header_means(g->map + slot_offset(*at), high, low)) { slot_let_go(s, *at); continue; }
            if (!g->left || s->sweeping) return 1;
            const uint8_t* record = g->map + slot_offset(*at);
            if (appended(s, high, low, record + HEADER, record_length(record), record_kind(record)) != 0) return 0;
            return found(s, low, at) && record_mapped(&s->segments[slot_segment(*at)], slot_offset(*at));
        }
        if (segment_size(g) >= 0) return 0;
        g->gone = 1;
        taken_in(s);
        again++;
    }
    return 0;
}

/* The record (high, low) is read from answered no more by this process, its octets not what they are named by. */
void avra_engine_store_let_go(void* p, int64_t high, int64_t low) {
    Slot at;
    if (record_found(p, high, low, &at)) slot_let_go(p, at);
}

/* How many records this process found not to be what they are named by. */
int64_t avra_engine_store_broken(void* p) { return ((Store*)p)->broken.used; }

int64_t avra_engine_store_contains(void* p, int64_t high, int64_t low);

/* Keeps `n` octets under (high, low), a blob of `big` octets or more in a file of its own: written again where a tier
   names it and its octets are gone. 0, or -1 when it can't. */
int64_t avra_engine_store_put(void* p, int64_t high, int64_t low, const uint8_t* b, int64_t n, int64_t big) {
    Store* s = p;
    if (avra_engine_store_contains(p, high, low) == 0) return 0;
    if (n < big) return appended(s, high, low, b, n, IN_SEGMENT);
    if (!s->sweeping) file_taken_up(s, high, low);
    if (blob_written(s, high, low, b, n) != 0) return -1;
    return appended(s, high, low, NULL, n, OWN_FILE);
}

static int64_t got_length, got_kind;
static int64_t got_apart;             /* whether the last blob got lies in a file of its own, which stands */

/* How many hold the box `b`: what reads a file mapped is told by the box its views hold, which is theirs and never kept here. */
int64_t avra_engine_box_held(const char* b) { return ((const Header*)b - 1)->rc; }

/* The file of (high, low), `n` octets long, mapped; null where it cannot be. It is never written over: what writes the same blob
   again places another file under its name, and a file let go is unlinked, so what is mapped stays whole and the same. */
void* avra_engine_store_file(void* p, int64_t high, int64_t low, int64_t n) {
    Store* s = p;
    char file[1100];
    blob_path(s, high, low, file, sizeof file);
    s->io_reads++;
    int fd = open(file, O_RDONLY);
    if (fd < 0) return NULL;
    void* at = n ? mmap(NULL, (size_t)n, PROT_READ, MAP_SHARED, fd, 0) : MAP_FAILED;
    close(fd);
    return at == MAP_FAILED ? NULL : at;
}

void avra_engine_file_let_go(void* at, int64_t n) { munmap(at, (size_t)n); }

/* Where the octets of (high, low) lie in a segment, mapped, their length kept for `avra_engine_store_got_length`; null when
   absent, or in a file of its own, which `avra_engine_store_got_apart` says. */
const void* avra_engine_store_got(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    got_apart = 0;
    if (!record_found(s, high, low, &at)) return NULL;
    const uint8_t* record = s->segments[slot_segment(at)].map + slot_offset(at);
    got_length = record_length(record);
    got_kind = record_kind(record);
    if (got_kind != OWN_FILE) return record + HEADER;
    got_apart = file_stands(s, high, low, got_length);
    return NULL;
}

int64_t avra_engine_store_got_apart(void) { return got_apart; }

int64_t avra_engine_store_got_length(void) { return got_length; }

/* The two words of the hash (high, low) names; null where it is no name, a blob kept under it among them. */
const void* avra_engine_store_named(void* p, int64_t high, int64_t low) {
    const uint8_t* words = avra_engine_store_got(p, high, low);
    return words && got_kind == NAMED ? words : NULL;
}

/* 0 where the octets of (high, low) are kept here, read from nowhere to say so; -1 where they are not. */
int64_t avra_engine_store_contains(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!record_found(s, high, low, &at)) return -1;
    const uint8_t* record = s->segments[slot_segment(at)].map + slot_offset(at);
    return record_kind(record) != OWN_FILE || file_stands(s, high, low, record_length(record)) ? 0 : -1;
}

/* (high, low) as a file of its own, named by the hash: written once where its octets lie in a segment, so placing a
   blob twice is one file. 0; -1 where the store holds no such blob; -2 where the file cannot be written. */
int64_t avra_engine_store_placed(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!record_found(s, high, low, &at)) return -1;
    if (file_stands(s, high, low, record_length(s->segments[slot_segment(at)].map + slot_offset(at)))) return 0;
    const uint8_t* b = avra_engine_store_got(p, high, low);
    if (!b) return -1;
    return blob_written(p, high, low, b, got_length) == 0 ? 0 : -2;
}

/* The octets free on the store's disk; -1 where the system does not say. */
int64_t avra_engine_store_room(void* p) {
    struct statvfs v;
    return statvfs(((Store*)p)->dir, &v) == 0 ? (int64_t)v.f_bavail * (int64_t)v.f_frsize : -1;
}

int64_t avra_engine_store_io_reads(void* p) { return ((Store*)p)->io_reads; }

/* What this process appended to the store: its octets on disk, and its records. */
int64_t avra_engine_store_wrote_octets(void* p) { return ((Store*)p)->wrote_octets; }
int64_t avra_engine_store_wrote_records(void* p) { return ((Store*)p)->wrote_records; }
int64_t avra_engine_store_torn(void* p) { return ((Store*)p)->torn; }
int64_t avra_engine_store_fresh_count(void* p) { return ((Store*)p)->before.used + ((Store*)p)->fresh.used; }
int64_t avra_engine_store_scanned_octets(void* p) { return ((Store*)p)->scanned_octets; }
int64_t avra_engine_store_merge_steps(void* p) { return ((Store*)p)->merge_steps; }
int64_t avra_engine_store_merge_slots(void* p) { return ((Store*)p)->merge_slots; }

void avra_engine_store_released(void* p);
static void lease_ended(Lease* l);

/* A tier staged and not placed, as a sweep or an open that was refused leaves it, let go: nothing else ever reads it. */
static void unplaced_removed(Store* s) {
    char file[1200];
    if (!s->tier_staged[0]) return;
    snprintf(file, sizeof file, "%s/%s.staged", s->tiers_dir, s->tier_staged);
    unlink(file);
}

void avra_engine_store_close(void* p) {
    Store* s = p;
    unplaced_removed(s);
    sealing_ended(s);
    avra_engine_store_released(p);
    for (int64_t i = 0; i < s->count; i++) {
        segment_fd_closed(&s->segments[i]);
    }
    lease_ended(&s->begun);
    int held[] = { s->standing, s->number_fd, s->turn };
    for (int k = 0; k < 3 && s->holder == own_process; k++) close(held[k]);
    tiers_closed(s);
    free(s->named);
    scanned_gone(s);
    free(s->going);
    free(s->live);
    free(s->leaves);
    free(s->leased);
    free(s->leaving.slots);
    free(s->broken.slots);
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
    if (found(p, low, &was) && written_of(p, was) >= written) written = written_of(p, was) + 1;
    int64_t body[3] = { named_high, named_low, written };
    return appended(p, high, low, (const uint8_t*)body, 24, NAMED);
}

/* After a fork: the child writes a segment of its own, and leaves the parent's to the parent. */
void avra_engine_store_forked(void* p) { held_here(p); }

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
        if (!s->segments[i].settled) segment_scanned(s, i);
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
        if (i != s->writer && !g->gone && !g->settled && !g->staged) segment_scanned(s, i);
    }
    return s->fresh.used - before;
}

/* Whether no store stands open that was opened before this one's number was made: what was listed to leave before waits
   for nobody. */
int64_t avra_engine_store_drained(void* p) {
    Store* s = p;
    int64_t *all, count = numbers(s, &all), held = 0;
    for (int64_t i = 0; i < count && all[i] < s->number && !held; i++) held = number_held(s, all[i]);
    free(all);
    return !held;
}

/* Whether no record this store knows of a hash of the low word `low` stands. */
static int unrecorded(Store* s, int64_t low) {
    Slot at;
    return !found(s, low, &at);
}

/* ── The sweep ── */

/* How much of a segment is dead before it is worth writing again: a quarter. A segment shorter than `SMALL` is, whatever it holds, once more than `SEGMENTS_MOST` such stand. */
static const int64_t SMALL = (int64_t)4 << 20;
enum { DEAD_SHARE = 4 };

/* How many octets of what it writes again a sweep holds at once. */
enum { COPIES_AT = 4 << 20 };

/* How many copies a sweep writes before it lets go of what they were copied from, where no store keeps it from that: so
   it takes that much of the disk and no more, whatever the store holds. */
enum { COPIES_UNPAID = 4 };

enum { SWEPT = 0, MORE = 1, STANDS = 2, MOVED = 3, UNKEPT = 4, SHORT = 5, REFUSED = -1 };

/* Every file left in `dir` by a process that is gone, gone too: each is named by the process that wrote it. */
static void left_removed(Store* s, const char* in) {
    char dir[1024];
    snprintf(dir, sizeof dir, "%s/%s", s->dir, in);
    DIR* d = opendir(dir);
    if (!d) return;
    struct dirent* e;
    while ((e = readdir(d))) {
        if (!(ends_in(e->d_name, ".staged") && maker_gone(e->d_name)) && !ends_in(e->d_name, ".aside")) continue;
        char file[1200];
        snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
        unlink(file);
    }
    closedir(d);
}

/* What is kept is to be told from here on: the numbers nobody holds found first, then what others wrote taken in, so all
   that a store gone by then named is among what is told. */
static void marks_begun(Store* s) {
    number_taken(s);
    s->drained = drained_to(s);
    taken_in(s);
    leaving_met(s);
    for (int64_t i = 0; i < s->count; i++) s->segments[i].doomed = s->segments[i].left != 0;
    s->live_count = s->unkept = s->unknown = s->copy_failed = s->counted = 0;
}

/* A SWEEP BEGUN, which leaves `spare` octets of the disk free, a step writing again `copy_most` at most: what this store itself wrote is swept as any other's. */
void avra_engine_store_sweeping(void* p, int64_t spare, int64_t copy_most) {
    Store* s = p;
    s->sweeping = 1;
    s->spare = spare;
    s->copy_most = copy_most;
    s->planned = s->reread = s->looked = s->unpaid = 0;
    free(s->missing.slots);
    s->missing = (Table){ 0 };
    s->swept = s->copied = s->dead_octets = s->live_octets = s->live_records = s->dead_records = s->wants = 0;
    if (s->writer >= 0 && s->holder == own_process) {
        Segment* g = &s->segments[s->writer];
        own_sealed(s);
        segment_scanned(s, s->writer);
        segment_fd_closed(g);
        g->own = 0;
        g->settled = 1;
        s->writer = -1;
    }
    left_removed(s, "segments");
    left_removed(s, "tiers");
    left_removed(s, "blobs");
    left_removed(s, "leases");
    marks_begun(s);
}

/* (high, low) kept through the sweep: 0, or -1 where no record of it is known. Nothing goes then until the index was read
   again and what is kept told again; what is not known even so lies nowhere, so it has nothing to lose, and what asks
   for it works it out again. */
int64_t avra_engine_store_kept_anew(void* p, int64_t high, int64_t low) {
    Store* s = p;
    Slot at;
    if (!found(s, low, &at)) {
        s->absent++;
        if (s->looked) table_put(NULL, &s->missing, (Slot){ low, 1 });
        else if (!table_slot(&s->missing, low)) s->unknown = 1;
        return -1;
    }
    if (s->live_count == s->live_room) {
        int64_t room = s->live_room ? s->live_room * 2 : 4096;
        int64_t* grown = realloc(s->live, (size_t)room * sizeof(int64_t));
        if (!grown) { s->copy_failed = 1; return -1; }
        s->live = grown;
        s->live_room = room;
    }
    s->live[s->live_count++] = at.at;
    s->counted = 0;
    return 0;
}

/* How many of what was last told to be kept lie nowhere. */
int64_t avra_engine_store_absent(void* p) { return ((Store*)p)->absent; }

/* Whether that was told with the index just read again, so what is not known lies nowhere. */
int64_t avra_engine_store_looked(void* p) { return ((Store*)p)->looked; }

/* Whether a record of (high, low) stands. */
int64_t avra_engine_store_recorded(void* p, int64_t high, int64_t low) { return !unrecorded(p, low); }

/* Whether (high, low) is known to lie nowhere: no record of it with the index just read again, now or earlier in this
   sweep. */
int64_t avra_engine_store_gone(void* p, int64_t high, int64_t low) {
    Store* s = p;
    return unrecorded(s, low) && (s->looked || table_slot(&s->missing, low));
}

/* What is kept put in the order it lies in, each once. */
static void live_counted(Store* s) {
    if (s->counted) return;
    if (s->live_count) qsort(s->live, (size_t)s->live_count, sizeof(int64_t), by_number);
    int64_t n = 0;
    for (int64_t i = 0; i < s->live_count; i++) if (!n || s->live[n - 1] != s->live[i]) s->live[n++] = s->live[i];
    s->live_count = n;
    s->counted = 1;
}

/* The first of what is kept that lies at `at` or after. */
static int64_t live_from(const Store* s, int64_t at) {
    int64_t low = 0, high = s->live_count;
    while (low < high) {
        int64_t middle = (low + high) / 2;
        if (s->live[middle] < at) low = middle + 1; else high = middle;
    }
    return low;
}

/* The records of segment `i` gone over in the order they lie, each slot handed to `each` with how long its record is: read
   from its slots where it is sealed, else header by header, through a window. 0, or -1 where it cannot be read, or where
   `each` ends it. */
static int records_gone_over(Store* s, int64_t i, int (*each)(void*, Slot, int64_t), void* with) {
    Segment* g = &s->segments[i];
    Window w = { .fd = segment_fd(g) };
    int64_t length = w.fd < 0 ? -1 : segment_size(g);
    int r = length < 0 ? -1 : 0;
    int64_t mark = length < HEADER + TRAILER ? 0 : window_word(&w, length - TRAILER), at = 0, count = 0;
    if (mark == TRAILER_MARK) {
        at = window_word(&w, length - TRAILER + 8);
        count = window_word(&w, length - TRAILER + 16);
    }
    int sealed = count > 0 && at >= 0 && at + HEADER + count * SLOT_WORDS * 8 + TRAILER == length && (window_word(&w, at) & 3) == SLOTS;
    for (int64_t k = 0; r == 0 && sealed && k < count; k++) {
        int64_t slot = at + HEADER + k * SLOT_WORDS * 8;
        Slot v = { window_word(&w, slot), slot_at(i, window_word(&w, slot + 8)) };
        int64_t next = k + 1 < count ? window_word(&w, slot + SLOT_WORDS * 8 + 8) & -8 : at;
        r = each(with, v, next - slot_offset(v));
    }
    for (int64_t from = 0, size; r == 0 && !sealed && from + HEADER <= length; from += size) {
        int64_t n = window_word(&w, from) >> 2, kind = window_word(&w, from) & 3;
        if (n < 0) break;
        size = HEADER + (kind == OWN_FILE ? 0 : padded(n));
        if (from + size > length) break;
        if (kind != SLOTS) r = each(with, (Slot){ window_word(&w, from + 16), slot_at(i, from | (kind == NAMED)) }, size);
    }
    free(w.octets);
    segment_fd_closed(g);
    return r;
}

/* What of a segment is kept and what is not, counted as its records are gone over: `at` is the next kept, and `files` how
   long each blob's own file is. */
typedef struct { Store* s; const Table* files; int64_t at, live, dead, kept, gone; } Count;

static int record_counted(void* with, Slot v, int64_t size) {
    Count* c = with;
    while (c->at < c->s->live_count && c->s->live[c->at] < v.at) c->at++;
    int live = c->at < c->s->live_count && c->s->live[c->at] == v.at;
    const Slot* file = live ? NULL : table_slot(c->files, v.low);
    if (live) { c->live += size; c->kept++; } else { c->gone++; c->dead += size + (file ? file->at : 0); }
    return 0;
}

/* Whether a segment this store counted is to be written again, and how much of it is kept. */
typedef struct Leaves { int64_t segment, live, dead; } Leaves;

static int deadest_first(const void* a, const void* b) {
    const Leaves *x = a, *y = b;
    double dx = (double)(x->dead + 1) / (double)(x->live + x->dead + 1), dy = (double)(y->dead + 1) / (double)(y->live + y->dead + 1);
    return dx != dy ? (dx < dy) - (dx > dy) : (x->segment > y->segment) - (x->segment < y->segment);
}

/* Every blob's own file told with how long it is, and each none of what is kept is listed in `going`: named by a record or
   by none, as a sweep or a build that died leaves it. */
static void files_told(Store* s, Table* files) {
    char blobs[1024], file[1200];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    DIR* d = opendir(blobs);
    s->going_count = 0;
    int64_t room = 0;
    struct dirent* e;
    struct stat st;
    while (d && (e = readdir(d))) {
        int64_t high, low;
        Slot at;
        if (!named_hash(e->d_name, &high, &low)) continue;
        snprintf(file, sizeof file, "%s/%s", blobs, e->d_name);
        table_put(NULL, files, (Slot){ low, stat(file, &st) == 0 ? st.st_size : 0 });
        if (found(s, low, &at)) {
            int64_t k = live_from(s, at.at);
            if (k < s->live_count && s->live[k] == at.at) continue;
        }
        if (s->going_count == room) {
            char (*grown)[33] = realloc(s->going, (size_t)(room = room ? room * 2 : 1024) * 33);
            if (!grown) break;
            s->going = grown;
        }
        memcpy(s->going[s->going_count++], e->d_name, 33);
    }
    if (d) closedir(d);
}

/* Every segment standing that no writer holds counted, and those to be written again listed, the deadest first. One whose
   records are not where the index says they are is left alone. */
static void planned(Store* s) {
    Table files = { 0 };
    files_told(s, &files);
    free(s->leaves);
    s->leaves = malloc((size_t)(s->count + 1) * sizeof(Leaves));
    s->leaves_count = s->leaves_at = 0;
    int64_t small = 0;
    for (int64_t i = 0; i < s->count; i++) small += !s->segments[i].gone && !s->segments[i].left && s->segments[i].settled && segment_size(&s->segments[i]) < SMALL;
    for (int64_t i = 0; s->leaves && i < s->count; i++) {
        Segment* g = &s->segments[i];
        if (g->gone || g->left || !g->settled) continue;
        int64_t from = live_from(s, slot_at(i, 0)), to = live_from(s, slot_at(i + 1, 0));
        Count c = { .s = s, .files = &files, .at = from };
        if (records_gone_over(s, i, record_counted, &c) != 0 || c.kept != to - from) continue;
        s->live_octets += c.live;
        s->dead_octets += c.dead;
        s->live_records += c.kept;
        s->dead_records += c.gone;
        int few = small > SEGMENTS_MOST && segment_size(g) < SMALL;
        if (c.live && !few && c.dead * DEAD_SHARE < c.live + c.dead) continue;
        s->leaves[s->leaves_count++] = (Leaves){ i, c.live, c.dead };
        g->doomed = 1;
    }
    if (s->leaves_count) qsort(s->leaves, (size_t)s->leaves_count, sizeof(Leaves), deadest_first);
    free(files.slots);
    s->planned = 1;
}

/* WHAT IS WRITTEN AGAIN: the segment it goes to, its slots, and the stretch of the segment it comes from that is next to
   be read, records that lie together read at once. */
typedef struct {
    Store* s;
    int64_t to, length, at;
    int from;
    int64_t start, run;
    uint8_t* octets;
    int64_t* slots;
    int64_t count, room, checked;
    int unread;
} Copy;

/* The stretch next to be read written again, once every record in it is seen to be the one its slot says. */
static int run_written(Copy* c) {
    if (!c->run) return 0;
    for (int64_t got = 0; got < c->run;) {
        ssize_t n = pread(c->from, c->octets + got, (size_t)(c->run - got), c->start + got);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { c->unread = 1; return -1; }
        got += n;
    }
    for (int64_t to = c->length - c->run; c->checked < c->count; c->checked++) {
        const int64_t* slot = c->slots + c->checked * SLOT_WORDS;
        const uint8_t* record = c->octets + ((slot[1] & -8) - to);
        if (word(record + 16) != slot[0] || (record_kind(record) == NAMED) != (slot[1] & IS_NAME)) { c->unread = 1; return -1; }
    }
    int r = written_whole(segment_written_fd(&c->s->segments[c->to]), c->octets, c->run);
    c->run = 0;
    return r;
}

static int record_copied(void* with, Slot v, int64_t size) {
    Copy* c = with;
    Store* s = c->s;
    while (c->at < s->live_count && s->live[c->at] < v.at) c->at++;
    if (c->at == s->live_count || s->live[c->at] != v.at) return 0;
    int64_t offset = slot_offset(v);
    if (c->run && (offset != c->start + c->run || c->run + size > COPIES_AT) && run_written(c) != 0) return -1;
    if (!c->run && size > COPIES_AT) {
        uint8_t* grown = realloc(c->octets, (size_t)size);
        if (!grown) return -1;
        c->octets = grown;
    }
    if (c->count == c->room) {
        int64_t* grown = realloc(c->slots, (size_t)(c->room = c->room ? c->room * 2 : 4096) * SLOT_WORDS * 8);
        if (!grown) return -1;
        c->slots = grown;
    }
    if (!c->run) c->start = offset;
    memcpy(c->slots + c->count++ * SLOT_WORDS, (int64_t[]){ v.low, c->length | (v.at & IS_NAME) }, SLOT_WORDS * 8);
    c->run += size;
    c->length += size;
    return 0;
}

/* What is kept of the `n` segments at `all` written again in one of its own, sealed, put among the segments and known
   here: SWEPT, SHORT where the disk has no room for it, UNKEPT where a record is not where the index says it is, or
   REFUSED. Where it is not SWEPT nothing of it stands. */
static int64_t written_again(Store* s, const Leaves* all, int64_t n) {
    int64_t live = 0;
    for (int64_t k = 0; k < n; k++) live += all[k].live;
    if (!live) return SWEPT;
    struct statvfs disk;
    if (statvfs(s->dir, &disk) == 0 && (int64_t)disk.f_bavail * (int64_t)disk.f_frsize < live + s->spare) {
        s->wants = live + s->spare;
        return SHORT;
    }
    Copy c = { .s = s, .to = segment_staged(s, "-kept"), .octets = malloc(COPIES_AT) };
    if (c.to < 0) { free(c.octets); return REFUSED; }
    int r = c.octets ? 0 : -1;
    for (int64_t k = 0; r == 0 && k < n; k++) {
        int64_t i = all[k].segment;
        char file[1200];
        segment_path(&s->segments[i], file, sizeof file);
        c.from = open(file, O_RDONLY | O_CLOEXEC);
        c.at = live_from(s, slot_at(i, 0));
        r = c.from < 0 ? -1 : records_gone_over(s, i, record_copied, &c);
        c.unread |= c.from < 0;
        if (r == 0) r = run_written(&c);
        if (c.from >= 0) close(c.from);
    }
    Segment* g = &s->segments[c.to];
    if (r == 0) r = slots_written(segment_written_fd(g), c.slots, c.count);
    if (r != 0) {
        char staged[1210];
        segment_path(g, staged, sizeof staged - 10);
        strcat(staged, ".staged");
        unlink(staged);
        g->gone = 1;
        g->staged = 0;
    } else r = segment_placed(g);
    segment_fd_closed(g);
    for (int64_t k = 0; r == 0 && k < c.count; k++) {
        const int64_t* slot = c.slots + k * SLOT_WORDS;
        table_put(s, &s->fresh, (Slot){ slot[0], slot_at(c.to, slot[1]) });
    }
    g->own = 0;
    g->settled = 1;
    if (r == 0) g->scanned = g->seen = g->length = segment_size(g);
    free(c.octets);
    free(c.slots);
    if (r != 0) return c.unread ? UNKEPT : REFUSED;
    s->copied += live;
    return SWEPT;
}

/* What the index gathered written as a tier and let go where it is much, so a sweep holds no more of it than an open. */
static void gathered_bounded(Store* s) {
    if (s->fresh.used < RECORDS_AT_ONCE) return;
    int turn = merging(s, LOCK_EX);
    gathered_kept(s);
    lock_let_go(turn);
}

/* The next of the segments to leave, as many as hold `copy_most` octets to keep, written again and listed to leave: from
   then on no store that opens under the next number counts on them. Those nothing is kept of go by themselves, so a disk
   with room for no copy is given theirs. */
static int64_t some_left(Store* s) {
    int64_t n = 0, live = 0;
    while (s->leaves_at + n < s->leaves_count && (!n || live + s->leaves[s->leaves_at + n].live <= s->copy_most) && !(n && !live && s->leaves[s->leaves_at + n].live)) live += s->leaves[s->leaves_at + n++].live;
    const Leaves* all = s->leaves + s->leaves_at;
    int64_t r = written_again(s, all, n);
    if (r != SWEPT) return r;
    char* lines = malloc((size_t)n * (NAME + 4));
    int64_t length = 0;
    for (int64_t k = 0; lines && k < n; k++) length += sprintf(lines + length, "s %s\n", s->segments[all[k].segment].name);
    if (!lines || list_written(s, s->number, lines, length) != 0) { free(lines); return REFUSED; }
    free(lines);
    for (int64_t k = 0; k < n; k++) {
        s->segments[all[k].segment].left = s->number;
        s->segments[all[k].segment].doomed = 1;
    }
    s->leaves_at += n;
    s->unpaid += live;
    gathered_bounded(s);
    return MORE;
}

/* The blobs' files nothing kept names, and no record of a segment that stays, listed to leave: how many, or -1. One a
   segment not yet listed records waits for it, so no store opens that counts on a file that goes. Nothing is written for
   them, so they go before what is copied asks for room. */
static int64_t files_left(Store* s) {
    int64_t length = 0, waits = 0, count = 0;
    char* lines = s->going_count ? malloc((size_t)s->going_count * 36) : NULL;
    for (int64_t k = 0; lines && k < s->going_count; k++) {
        int64_t high, low;
        Slot at;
        if (!named_hash(s->going[k], &high, &low)) continue;
        if (found(s, low, &at) && !s->segments[slot_segment(at)].left) {
            if (waits != k) memcpy(s->going[waits], s->going[k], 33);
            waits++;
            continue;
        }
        length += sprintf(lines + length, "b %s\n", s->going[k]);
        count++;
    }
    s->going_count = waits;
    int r = length ? list_written(s, s->number, lines, length) : 0;
    free(lines);
    return r == 0 ? count : -1;
}

/* Every file the list of `n` says leaves, and no build took up again, let go: none that is kept, nor one a record of a
   segment that stays is of. A build takes one up under the lock held here. */
static void files_gone(Store* s, int64_t n) {
    int turn = files_turn(s);
    int64_t length, high, low;
    char* list = turn < 0 ? NULL : list_read(s, n, &length);
    Table said = { 0 };
    for (char *line = list, *end; line && (end = strchr(line, '\n')); line = end + 1) {
        *end = 0;
        if ((*line == 'b' || *line == 'r') && named_hash(line + 2, &high, &low)) table_put(NULL, &said, (Slot){ low, (line - list) << 1 | (*line == 'b') });
    }
    for (int64_t i = 0; i < said.capacity; i++) {
        const Slot* v = &said.slots[i];
        Slot stands;
        char file[1100];
        if (!(v->at & 1) || !named_hash(list + (v->at >> 1) + 2, &high, &low)) continue;
        if (found(s, low, &stands)) {
            int64_t k = live_from(s, stands.at);
            if (!s->segments[slot_segment(stands)].doomed || (k < s->live_count && s->live[k] == stands.at)) continue;
        }
        blob_path(s, high, low, file, sizeof file);
        s->swept += unlink(file) == 0;
    }
    free(said.slots);
    free(list);
    lock_let_go(turn);
}

/* What the number `n` lists let go: no store is open that was opened before it was listed, and what those that were kept
   is told, so what is kept still of its segments is written again first. */
static int64_t number_let_go(Store* s, int64_t n) {
    int64_t count = 0, r = SWEPT;
    Leaves* all = malloc((size_t)(s->count + 1) * sizeof(Leaves));
    for (int64_t i = 0; all && i < s->count; i++) {
        const Segment* g = &s->segments[i];
        if (g->gone || g->left != n) continue;
        Count c = { .s = s, .files = &s->leaving, .at = live_from(s, slot_at(i, 0)) };
        int64_t kept = live_from(s, slot_at(i + 1, 0)) - c.at;
        if (kept && (records_gone_over(s, i, record_counted, &c) != 0 || c.kept != kept)) { free(all); return UNKEPT; }
        all[count++] = (Leaves){ i, c.live, 0 };
    }
    if (!all) return REFUSED;
    for (int64_t at = 0, m; r == SWEPT && at < count; at += m) {
        int64_t live = 0;
        for (m = 0; at + m < count && (!m || live + all[at + m].live <= s->copy_most); m++) live += all[at + m].live;
        r = written_again(s, all + at, m);
        for (int64_t k = at; r == SWEPT && k < at + m; k++) {
            Segment* g = &s->segments[all[k].segment];
            char file[1200];
            segment_path(g, file, sizeof file);
            g->gone = 1;
            s->swept += unlink(file) == 0;
        }
    }
    free(all);
    if (r != SWEPT) return r;
    files_gone(s, n);
    char file[1100];
    number_path(s, n, file, sizeof file);
    unlink(file);
    gathered_bounded(s);
    return MORE;
}

/* How many of a tier's slots are of segments that stand, and whether it holds as many slots as it says: one a disk lost a
   part of reads as if what lay there was never kept. */
static int64_t tier_standing(Store* s, const Tier* t, int* whole) {
    int64_t standing = 0, held = 0;
    for (int64_t j = 0; t->map && j < t->head.capacity; j++) {
        const Slot* at = &tier_slots(t)[j];
        Slot v;
        if (empty(at)) continue;
        held++;
        standing += slot_segment(*at) < t->head.covers && tier_slot(s, t, at, &v);
    }
    *whole = t->map && held == t->head.used;
    return standing;
}

/* The index read again from the segments themselves wherever a tier does not hold what it says it does: that tier goes. */
static void index_read_again(Store* s) {
    int lost = 0;
    for (int64_t k = 0; k < s->tier_count; k++) {
        Tier* t = &s->tiers[k];
        int whole;
        if (!t->map || !t->segment) continue;
        tier_standing(s, t, &whole);
        if (whole) continue;
        char file[1200];
        snprintf(file, sizeof file, "%s/%s", s->tiers_dir, t->name);
        unlink(file);
        lost = 1;
    }
    if (!lost) return;
    scanned_gone(s);
    for (int64_t i = 0; i < s->count; i++) s->segments[i].scanned = s->segments[i].settled = 0;
    tiers_opened(s);
    segments_covered(s);
    segments_met(s);
}

/* The index made as small as what stands: the tiers over half of whose slots are of what went merged anew, as many at once
   as an open gathers. */
static void tiers_anew(Store* s) {
    int turn = merging(s, LOCK_EX);
    for (int more = gathered_kept(s) == 0; more;) {
        more = 0;
        int64_t slots = 0;
        for (int64_t k = 0; k < s->tier_count; k++) {
            Tier* t = &s->tiers[k];
            int whole;
            int64_t standing = tier_standing(s, t, &whole);
            t->taken = whole && t->head.used && standing * 2 <= t->head.used && (!slots || slots + standing <= RECORDS_AT_ONCE);
            if (t->taken) { slots += standing; more = 1; }
        }
        if (!more) break;
        if (tier_merged(s, TAKEN) != 0 || tier_kept(s) != 0) break;
        tiers_opened(s);
        segments_covered(s);
    }
    lock_let_go(turn);
}

/* Whether anything is listed to leave under the number this store holds. */
static int listed(Store* s) {
    char file[1100];
    struct stat st;
    number_path(s, s->number, file, sizeof file);
    return stat(file, &st) == 0 && st.st_size > 0;
}

/* ONE STEP OF A SWEEP, taken beside builds: none waits for it, and it waits for none. SWEPT once what was dead has gone;
   MORE where there is more to do; MOVED where what is kept is to be told again before the next; STANDS where what leaves
   is left to the stores that opened before it did, or where a segment cannot be read, since what it records is not known;
   UNKEPT where a record is not where the index, read again, says it is; SHORT where the disk has no room for what is written again;
   REFUSED where it would not be written. */
static int64_t stepped(Store* s) {
    for (int64_t i = 0; i < s->count; i++) if (s->segments[i].unread) return STANDS;
    if (s->copy_failed) return REFUSED;
    if (s->unkept && s->reread) return UNKEPT;
    if (s->unkept || s->unknown) {
        s->reread |= s->unkept;
        s->looked = 1;
        index_read_again(s);
        marks_begun(s);
        return MOVED;
    }
    s->looked = 0;
    live_counted(s);
    int64_t *all, count = numbers(s, &all), next = count ? all[0] : 0;
    free(all);
    if (next && next <= s->drained) return number_let_go(s, next);
    if (!s->planned) planned(s);
    if (s->going_count) {
        int64_t listed_now = files_left(s);
        if (listed_now) return listed_now < 0 ? REFUSED : MORE;
    }
    int more = s->leaves_at < s->leaves_count, paid = s->unpaid < s->copy_most * COPIES_UNPAID;
    if (more && paid) {
        int64_t r = some_left(s);
        if (r != SHORT || (next == s->number && !listed(s))) return r;
    }
    char file[1100];
    if (listed(s)) {
        number_path(s, s->number + 1, file, sizeof file);
        int fd = lock_opened(file);
        if (fd < 0) return REFUSED;
        close(fd);
    }
    if (newest_number(s) != s->number) number_taken(s);
    if (next < s->number) {
        /* with nothing let go and more to copy, what is copied waits for the last of it */
        if (drained_to(s) <= s->drained && (!more || paid)) return STANDS;
        s->unpaid = 0;
        if (drained_to(s) <= s->drained) return MORE;
        marks_begun(s);
        return MOVED;
    }
    tiers_anew(s);
    s->sweeping = 0;
    return SWEPT;
}

int64_t avra_engine_store_swept(void* p) {
    Store* s = p;
    int64_t came = stepped(s);
    if (came != UNKEPT || s->reread) return came;
    s->unkept = 1;
    return MORE;
}

/* What the last sweep did: 0 how many segments and files went, 1 how many octets it wrote again, 2 and 3 how many it
   counted dead and live. */
int64_t avra_engine_store_sweep_told(void* p, int64_t what) {
    Store* s = p;
    const int64_t told[] = { s->swept, s->copied, s->dead_octets, s->live_octets, s->live_records, s->dead_records };
    return told[what];
}

/* What a sweep that keeps what it was told would do, worked out and not begun: the octets it would write again, the octets
   of the segments it would let go of and of the files with them, and how many files of their own go. */
int64_t avra_engine_store_sweep_planned(void* p, int64_t what) {
    Store* s = p;
    live_counted(s);
    if (!s->planned) planned(s);
    int64_t live = 0, dead = 0;
    for (int64_t k = 0; k < s->leaves_count; k++) { live += s->leaves[k].live; dead += s->leaves[k].dead; }
    const int64_t told[] = { live, dead, s->going_count };
    return told[what];
}

/* How many octets the disk was short of holding, with those to stay free, as the last step found. */
int64_t avra_engine_store_wants(void* p) { return ((Store*)p)->wants; }

/* How many files lie here that no record names: what a sweep that died left. Nothing is written. */
int64_t avra_engine_store_files_stray(void* p) {
    Store* s = p;
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    DIR* d = opendir(blobs);
    if (!d) return 0;
    int64_t stray = 0, high, low;
    struct dirent* e;
    while ((e = readdir(d))) stray += named_hash(e->d_name, &high, &low) && unrecorded(s, low);
    closedir(d);
    return stray;
}

/* A TURN every store here takes to read what a name names and name it anew, one at a time: the lock it is held by, or
   -1 where it cannot be. */
int64_t avra_engine_store_turn_taken(void* p) {
    Store* s = p;
    held_here(s);
    if (s->turn < 0) return s->turn = lock_taken(s->dir, "turn", LOCK_EX);
    return avra_lock_taken(s->turn, LOCK_EX, 0) == 0 ? s->turn : -1;
}

void avra_engine_store_turn_ended(int64_t turn) { avra_lock_ended((int)turn); }

/* How many big blobs the segments standing record whose file is gone or cut short, only those last told to be kept where
   `kept`: of these a whole store has none. Nothing is written. */
int64_t avra_engine_store_files_lost(void* p, int64_t kept) {
    Store* s = p;
    if (kept) live_counted(s);
    Table seen = { 0 };
    int64_t lost = 0;
    for (int64_t i = 0; i < s->count; i++) {
        Segment* g = &s->segments[i];
        segment_mapped(g);
        for (int64_t at = 0, size; !g->gone && (size = record_size(g, at)); at += size) {
            int64_t high = word(g->map + at + 8), low = word(g->map + at + 16), told = seen.used;
            if (record_kind(g->map + at) != OWN_FILE) continue;
            int64_t k = kept ? live_from(s, slot_at(i, at)) : 0;
            if (kept && (k == s->live_count || s->live[k] != slot_at(i, at))) continue;
            table_put(NULL, &seen, (Slot){ low, 1 });
            if (seen.used == told) continue;
            char file[1100];
            blob_path(s, high, low, file, sizeof file);
            lost += !file_whole(file, record_length(g->map + at));
        }
    }
    free(seen.slots);
    return lost;
}

/* The octets the files in `dir` hold. */
static int64_t files_octets(const char* dir) {
    DIR* d = opendir(dir);
    int64_t total = 0;
    struct stat st;
    struct dirent* e;
    while (d && (e = readdir(d))) {
        char file[1200];
        snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
        if (e->d_name[0] != '.' && stat(file, &st) == 0) total += st.st_size;
    }
    if (d) closedir(d);
    return total;
}

/* The octets the store's files hold: each standing segment, its tiers, and each blob's own file. */
int64_t avra_engine_store_octets(void* p) {
    Store* s = p;
    int64_t total = files_octets(s->tiers_dir);
    for (int64_t i = 0; i < s->count; i++) {
        int64_t size = s->segments[i].gone ? 0 : segment_size(&s->segments[i]);
        total += size > 0 ? size : 0;
    }
    char blobs[1024];
    snprintf(blobs, sizeof blobs, "%s/blobs", s->dir);
    return total + files_octets(blobs);
}

/* A LEASE: a reader's hold on blobs it reads by their files, a file of hashes under `leases/`, locked while its reader
   lives. Its store stands open meanwhile, so no other lets anything go; its own sweep keeps what it leased. A lease whose
   reader died is unlocked, holds nothing, and goes. */

/* (high, low) written in the lease `l`, made where it is none yet, its name ending in `end`: under a name no sweep reads
   until it is locked, since one found unlocked is a dead reader's. 0, or the errno it was refused with. */
static int64_t leased_in(Store* s, Lease* l, const char* end, int64_t high, int64_t low) {
    static int64_t made = 0;
    held_here(s);
    errno = 0;
    if (l->fd < 0) {
        char staged[1110];
        snprintf(l->path, sizeof l->path, "%s/leases/%d-%lld%s.lease", s->dir, (int)own_process, (long long)++made, end);
        snprintf(staged, sizeof staged, "%s.staged", l->path);
        l->fd = open(staged, O_RDWR | O_CREAT | O_TRUNC | O_APPEND, 0644);
        if (l->fd < 0) return errno;
        flock(l->fd, LOCK_EX);
        if (rename(staged, l->path) != 0) {
            int64_t fault = errno;
            close(l->fd);
            l->fd = -1;
            return fault;
        }
    }
    int64_t words[2] = { high, low };
    return write(l->fd, words, sizeof words) == (ssize_t)sizeof words ? 0 : errno ? errno : EIO;
}

static void lease_ended(Lease* l) {
    if (l->fd < 0) return;
    unlink(l->path);
    close(l->fd);
    l->fd = -1;
}

/* (high, low) held for this store's reader until it is released. */
int64_t avra_engine_store_leased(void* p, int64_t high, int64_t low) { return leased_in(p, &((Store*)p)->read, "", high, low); }

/* (high, low), which this store begins from, held until it closes. */
int64_t avra_engine_store_begun_from(void* p, int64_t high, int64_t low) { return leased_in(p, &((Store*)p)->begun, "-begun", high, low); }

/* Every blob this store's reader leased let go. */
void avra_engine_store_released(void* p) {
    held_here(p);
    lease_ended(&((Store*)p)->read);
}

/* Whether the process that locked the file open at `fd` is gone: its lock is then taken here, and held. */
static int owner_gone(int fd) { return flock(fd, LOCK_EX | LOCK_NB) == 0; }

/* Every hash the lease in `file` holds gathered; the lease unlinked instead where its reader is gone. */
static void lease_read(Store* s, const char* file, int64_t* room) {
    int fd = open(file, O_RDONLY);
    if (fd < 0) return;
    if (owner_gone(fd)) {
        unlink(file);
        close(fd);
        return;
    }
    int64_t words[2];
    while (read(fd, words, sizeof words) == (ssize_t)sizeof words) {
        if (s->leased_count == *room) s->leased = realloc(s->leased, (size_t)(*room = *room ? *room * 2 : 64) * sizeof words);
        memcpy(s->leased + s->leased_count++ * 2, words, sizeof words);
    }
    close(fd);
}

/* What every live lease holds read: how many hashes, each then told by its place. A lease may be of what its reader wrote
   since, so what others wrote is taken in after. */
int64_t avra_engine_store_leases(void* p) {
    Store* s = p;
    char leases[1024];
    snprintf(leases, sizeof leases, "%s/leases", s->dir);
    free(s->leased);
    s->leased = NULL;
    s->leased_count = 0;
    int64_t room = 0;
    DIR* d = opendir(leases);
    if (!d) return 0;
    struct dirent* e;
    while ((e = readdir(d))) {
        char file[1100];
        if (!ends_in(e->d_name, ".lease")) continue;
        snprintf(file, sizeof file, "%s/%s", leases, e->d_name);
        lease_read(s, file, &room);
    }
    closedir(d);
    taken_in(s);
    return s->leased_count;
}

int64_t avra_engine_store_lease_high(void* p, int64_t i) { return ((Store*)p)->leased[i * 2]; }
int64_t avra_engine_store_lease_low(void* p, int64_t i) { return ((Store*)p)->leased[i * 2 + 1]; }

/* What is kept told anew, what was told before forgotten, beginning with what every live lease holds: one is leased before it is read, so it may never have been kept. */
void avra_engine_store_leases_kept(void* p) {
    Store* s = p;
    s->live_count = s->counted = s->absent = s->unknown = 0;
    for (int64_t i = avra_engine_store_leases(p) - 1; i >= 0; i--)
        if (!unrecorded(s, s->leased[i * 2 + 1])) avra_engine_store_kept_anew(s, s->leased[i * 2], s->leased[i * 2 + 1]);
}

/* A MEMORY STORE'S FILES: a directory of its own under the machine's temporary directory, its `owner.lock` locked while
   its process lives. It goes when the store closes or the process exits, and a store opening one first collects every
   such directory whose owner is gone. A forked copy of the process owns none of them: they are forgotten in the copy as
   it is made, so only the process that made one removes it. */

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

/* Every directory this process holds forgotten, none removed: what a forked copy holds as it is made. */
static void scratches_forgotten(void) {
    for (int64_t i = 0; i < scratch_count; i++) close(scratches[i].lock), free(scratches[i].dir);
    scratch_count = 0;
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
    int fd = open(lock, O_RDONLY | O_CREAT, 0644);
    if (fd < 0) return -1;
    flock(fd, LOCK_EX);
    static int armed = 0;
    if (!armed) armed = atexit(scratches_removed) == 0 && pthread_atfork(NULL, NULL, scratches_forgotten) == 0;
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

/* The process the job's file names, 0 where it names none that lives. */
static int64_t job_runner(int fd) {
    char said[24] = {0};
    if (pread(fd, said, sizeof said - 1, 0) <= 0) return 0;
    int64_t pid = strtoll(said, NULL, 10);
    return pid > 0 && (kill((pid_t)pid, 0) == 0 || errno == EPERM) ? pid : 0;
}

/* THE STORE'S OWN JOB — a compaction — is run by one process at a time: the first to take the job's lock holds it while
   it lives, and writes its number in the file it locks. Asked of the directory, the store not opened: one that stands
   open keeps the job from standing alone. 0 where this process holds it now, the number of the process that runs it, -1
   where its lock is held by one that runs no job, -2 where no store stands there. */
int64_t avra_engine_store_job_taken(const char* dir) {
    char file[1100];
    snprintf(file, sizeof file, "%s/job", dir);
    int fd = open(file, O_RDWR | O_CREAT | O_CLOEXEC, 0644);
    if (fd < 0) return -2;
    if (flock(fd, LOCK_EX | LOCK_NB) == 0) {
        char mine[24];
        int n = snprintf(mine, sizeof mine, "%lld\n", (long long)own_process);
        if (ftruncate(fd, 0) != 0 || pwrite(fd, mine, (size_t)n, 0) != n) { /* unnamed: told as held, never waited for */ }
        return 0;
    }
    int64_t runner = job_runner(fd);
    if (runner == 0) { /* one that took it this instant has yet to write its number */
        usleep(50000);
        runner = job_runner(fd);
    }
    close(fd);
    return runner > 0 ? runner : -1;
}
