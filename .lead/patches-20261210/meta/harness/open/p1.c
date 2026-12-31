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
   that waits for nobody, looks that no segment was made or grew since the sweep last marked, lets go of `HOLD_MOST` things at
   most, and shares it again, so a store that opens waits for one hold and no longer. All else — marking, writing again
   what is kept, the index — is done beside builds, where what it replaces still stands. So a store that stands open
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
    int64_t swept, holds, hold_most; /* what went, in how many holds, and the most one let go of */
    int64_t hold_micros;          /* the longest hold */
    int lease;                    /* this store's lease file, locked while it lives */
    char lease_path[1100];
    pid_t holder;                 /* the process whose own segment and lease these are */
} Store;

static void sealing_filed(Store* s);
static void leases_kept(Store* s);

static int64_t word(const uint8_t* at) { int64_t v; memcpy(&v, at, 8); return v; }
static int64_t padded(int64_t n) { return (n + 7) & ~(int64_t)7; }
static int empty(const Slot* v) { return !v->high && !v->low; }
