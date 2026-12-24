// The Avra runtime — the native half of the language's semantics.
//
// Every function here is a CONTRACT the compiler lowers against:
// what `${x}` prints, what `==` means for strings, what an index
// out of bounds does. Language semantics live in this tree, in this
// file — never in a dependency.
//
// MEMORY MODEL (v3): a HEADER, not a registry. Every allocation
// this runtime hands a program carries sixteen bytes before its
// payload: a tag that says the header is ours, the box's kind, and
// its refcount. avra_rc_retain / avra_rc_release read the header
// the payload's own cache line holds — no table, no probe, no
// rehash. The tag is what restores "not mine": a pointer whose
// header does not carry it (a raw scalar, a foreign address) is
// left alone. THE LAW THE TAG BACKS: every pointer Avra holds
// carries a header — the backend's string constants (see
// avra_llvm_build_text), the runtime's own literals,
// argv and the environment included — so a retain never reads
// before an address that is not ours. A STATIC box is immortal:
// its header is read and never written, so a constant may live in
// read-only memory. Strings and ARRAYS both carry headers; an
// array's kind decides its reclaim, which releases its OWNED slots
// first (the compiler marks them at pack time via
// avra_array_push_owned), so nesting reclaims by recursion. Reads
// of owned slots go through avra_array_get_owned, which retains —
// every managed read is a +1 the reader's scope releases, so
// aliasing shares the pointer while counts balance.
//
// TRAP CONTRACT: an impossible-at-runtime operation (index out of
// bounds) prints one line to stderr — worded EXACTLY like the
// evaluator's refusal — and exits 1. The divergence registry pins
// both sides.

#ifndef __APPLE__
#define _GNU_SOURCE
#endif
#include <setjmp.h>
#ifndef __wasm__
#include <unwind.h>
#include <execinfo.h>
#include <dlfcn.h>
#endif
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <limits.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
#include <errno.h>
#ifdef __APPLE__
#include <pthread.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <malloc/malloc.h>
#elif defined(__wasm32__)
#include <malloc.h>
#else
#include <link.h>
#include <malloc.h>
#include <sys/random.h>
#endif
#include <time.h>
#include <unistd.h>
#include "avra_box.h"
#include "avra_settings.h"
// THE SLABS (below, beside `fresh`) need a reserved address range, which a wasm module has no way to
// ask for: there the small blocks stay malloc's. `-DAVRA_SLABS=0` builds a host runtime without them,
// the control a measurement of them runs against.
#ifndef AVRA_SLABS
#if !defined(__wasm32__)
#define AVRA_SLABS 1
#else
#define AVRA_SLABS 0
#endif
#endif
#if AVRA_SLABS
#include <sys/mman.h>
#endif
#include "avra_platform.h"
#include "avra_runtime.h"
#include "avra_stack.h"
#include "avra_hot.h"

// ── The runtime's own words ─────────────────────────────────────
//
// A trap, a guard and a report are FORMATTED HERE, never by libc's
// printf: its engine is ten kilobytes a wasm module would carry to
// print one index. The conversions are the ones these words use —
// %s %c %d %lld %llx %p %% under a width and `-` — and the `format`
// attribute holds every call to that subset's types. A number a
// program prints is a FLOAT's or an int's own row, not this.

// Where formatted text lands: a buffer, drained to `to` each time it
// fills when there is one, cut at its end when there is none.
typedef struct { char* base; char* at; char* end; FILE* to; } Words;

static void words_drain(Words* w) {
    if (w->to) fwrite(w->base, 1, (size_t)(w->at - w->base), w->to);
    w->at = w->base;
}

static void words_put(Words* w, const char* s, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (w->at == w->end) {
            if (!w->to) return;
            words_drain(w);
        }
        *w->at++ = s[i];
    }
}

static void words_fill(Words* w, int n, char c) {
    for (; n > 0; n--) words_put(w, &c, 1);
}

// `v` in `base`, written backwards from `end`; answers its first digit.
static char* digits_before(char* end, unsigned long long v, unsigned base) {
    do { *--end = "0123456789abcdef"[v % base]; v /= base; } while (v);
    return end;
}

static void rt_vfmt(Words* w, const char* fmt, va_list ap) {
    for (; *fmt; fmt++) {
        if (*fmt != '%') { words_put(w, fmt, 1); continue; }
        int left = 0, zero = 0;
        for (fmt++; *fmt == '-' || *fmt == '0'; fmt++) {
            if (*fmt == '-') left = 1; else zero = 1;
        }
        int width = 0;
        int number = 0;
        while (*fmt >= '0' && *fmt <= '9') width = width * 10 + (*fmt++ - '0');
        char held[24];
        char* end = held + sizeof held;
        const char* s = end;
        if (*fmt == 's') {
            s = va_arg(ap, const char*);
            end = (char*)s + strlen(s);
        } else if (*fmt == 'c') {
            *--end = (char)va_arg(ap, int);
            s = end++;
        } else if (*fmt == 'd' || (fmt[0] == 'l' && fmt[1] == 'l' && fmt[2] == 'd')) {
            long long v = *fmt == 'd' ? va_arg(ap, int) : va_arg(ap, long long);
            number = 1;
            if (*fmt == 'l') fmt += 2;
            char* at = digits_before(end, v < 0 ? 0ULL - (unsigned long long)v : (unsigned long long)v, 10);
            if (v < 0) *--at = '-';
            s = at;
        } else if (fmt[0] == 'l' && fmt[1] == 'l' && fmt[2] == 'x') {
            fmt += 2;
            number = 1;
            s = digits_before(end, va_arg(ap, unsigned long long), 16);
        } else if (*fmt == 'p') {
            char* at = digits_before(end, (unsigned long long)(uintptr_t)va_arg(ap, void*), 16);
            *--at = 'x';
            *--at = '0';
            s = at;
        } else {
            // `%%` is itself; a conversion outside the subset shows as written
            if (*fmt != '%') words_put(w, "%", 1);
            s = fmt;
            end = (char*)fmt + 1;
        }
        int n = (int)(end - s);
        // `0` pads a number with zeros after its sign, as printf does
        if (zero && number && !left) {
            if (*s == '-') { words_put(w, s, 1); s++; n--; width--; }
            words_fill(w, width - n, '0');
        } else if (!left) {
            words_fill(w, width - n, ' ');
        }
        words_put(w, s, (size_t)n);
        if (left) words_fill(w, width - n, ' ');
    }
}

// `snprintf`'s place: the text in `out`, cut at `cap`, terminated.
void avra_fmt(char* out, size_t cap, const char* fmt, ...) {
    Words w = { out, out, out + cap - 1, NULL };
    va_list ap;
    va_start(ap, fmt);
    rt_vfmt(&w, fmt, ap);
    va_end(ap);
    *w.at = 0;
}

// Who a report speaks for, before each of its lines: empty in the process that began the run, `core <pid>: ` in a
// process forked from it.
static char g_say_who[32] = "";

// `fprintf(stderr, …)`'s place, whole however long the line.
__attribute__((noinline, cold))
void avra_say(const char* fmt, ...) {
    char line[160];
    Words w = { line, line, line + sizeof line, stderr };
    if (g_say_who[0]) words_put(&w, g_say_who, strlen(g_say_who));
    va_list ap;
    va_start(ap, fmt);
    rt_vfmt(&w, fmt, ap);
    va_end(ap);
    words_drain(&w);
}

// A number an env flag spells, as `strtoull` reads one: blanks, a
// sign, then digits in `base` up to the first that is none — 0 reads
// `0x` as hex, a leading `0` as octal, the rest as decimal; 16 takes
// the `0x` or leaves it. One past the widest word is the widest word.
unsigned long long avra_number(const char* s, unsigned base) {
    while (*s == ' ' || (*s >= '\t' && *s <= '\r')) s++;
    int negative = *s == '-';
    if (*s == '-' || *s == '+') s++;
    int hexed = s[0] == '0' && (s[1] == 'x' || s[1] == 'X');
    if (hexed && (base == 0 || base == 16)) { s += 2; base = 16; }
    if (base == 0) base = *s == '0' ? 8 : 10;
    unsigned long long v = 0;
    int past = 0;
    for (;; s++) {
        unsigned d = *s >= '0' && *s <= '9' ? (unsigned)(*s - '0')
                   : (*s | 32) >= 'a' && (*s | 32) <= 'f' ? (unsigned)((*s | 32) - 'a') + 10 : 16;
        if (d >= base) break;
        past |= v > (~0ULL - d) / base;
        v = v * base + d;
    }
    if (past) return ~0ULL;
    return negative ? 0ULL - v : v;
}

// ── The box header ──────────────────────────────────────────────
// The layouts are avra_box.h's — shared with the backend, which lays
// them out as static data.

// The payload's header. NULL for a pointer that is not a box: the
// null pointer, an unaligned address or one in the null page (a box
// is sixteen-aligned and never there — a small scalar mistaken for
// one is refused before anything is read), or a header without the
// tag.
static Header* hdr(void* p) { return avra_hdr(p); }

// SIZE CLASSES: a box of up to CLASS_MAX payload bytes is a block of its class, never malloc's — a
// parse mints and drops a record per match, and malloc and free were a third of it. A record's
// header `len` holds its payload bytes; a string's holds its text length, one less than its payload.
// The class follows from either; past the classes a box is malloc's. Where the slabs stand (below,
// beside `fresh`) a class's blocks come from its pages; elsewhere from a per-class free list that is
// BOUNDED: past LIST_LIMIT a freed box goes back to malloc, since unbounded lists hoarded a phase's
// freed memory by class and nearly doubled a gate's peak.
#define CLASS_BYTES 16
#if AVRA_SLABS
// A classed box is a slab's block: its header and its class's bytes fill at most SLAB_MAX.
#define CLASS_MAX 1008
#else
#define CLASS_MAX 256
#endif
#define CLASSES (CLASS_MAX / CLASS_BYTES + 1)
#define LIST_LIMIT 16384
#if !AVRA_SLABS
static Header* g_free[CLASSES];
static int64_t g_free_len[CLASSES];
#endif

// THE ACCOUNTING (AVRA_MEM_STATS=1): live bytes by what they hold —
// records, strings, list boxes and their buffers, map boxes and their
// indexes — with each one's high-water mark, printed at exit. What a
// 2.4 GB compiler run is MADE OF, category by category.
enum { ACC_RECORD, ACC_STR, ACC_BYTES, ACC_LIST, ACC_BUF, ACC_MAP, ACC_INDEX, ACC_HANDLE, ACC_KINDS };
// KEYED, never positional: a category inserted mid-enum would take its
// neighbour's name under a positional initialiser, and the report is
// read by whoever is asking where the memory went.
static const char* g_acc_name[ACC_KINDS] = {
    [ACC_RECORD] = "records",    [ACC_STR]   = "strings",
    [ACC_BYTES] = "bytes",
    [ACC_LIST]   = "list boxes", [ACC_BUF]   = "list buffers",
    [ACC_MAP]    = "map boxes",  [ACC_INDEX] = "map indexes",
    [ACC_HANDLE] = "handles",
};
static int64_t g_acc_live[ACC_KINDS];
// THE HANDLE HOOKS: a handle's death (its closer owed, then its box freed), its close where the
// guard keeps the box, and the open handles said at exit. The first handle's open sets them, so a
// program that opens none carries no handle code, and every path that frees calls one tail call.
// They are the program's, never this file's alone: a hook the compiler could see whole would be
// called inline, its code carried and its frame kept.
void (*avra_handle_hook_died)(void* p) = NULL;
void (*avra_handle_hook_closing)(void* p) = NULL;
void (*avra_handle_hook_reported)(void) = NULL;
__attribute__((noreturn)) static void handle_cloned(void);
static int64_t g_acc_peak[ACC_KINDS];
static int64_t g_acc_total_live = 0;
static int64_t g_acc_total_peak = 0;
#if AVRA_INSTRUMENTS
static int g_acc_on = 0;
#else
enum { g_acc_on = 0 };
#endif
// list buffers by capacity (log2), live bytes and count, with peaks
#define CAP_BUCKETS 40
static int64_t g_cap_live[CAP_BUCKETS];
static int64_t g_cap_peak[CAP_BUCKETS];
static int64_t g_cap_count[CAP_BUCKETS];

static int cap_bucket(int64_t cap) {
    int b = 0;
    while ((cap >> b) > 1 && b < CAP_BUCKETS - 1) b++;
    return b;
}

// LIVE LIST BYTES BY THE SITE THAT MADE THEM — the return address of
// the constructor, which is inside the Avra fn that called it; the
// report prints it unslid, so `atos -o build/avra <addr>` names it.
// the table is kept under half full, and a probe gives up at 64
// steps: a full table cost a suite compile a minute of probing
// A census names every minting site of the whole compiler, which outgrows the shipping table.
#ifdef AVRA_CENSUS
#define SITES 1048576
#else
#define SITES 65536
#endif
typedef struct { void* site; int64_t live; int64_t peak; int64_t count; int64_t made; void* sample; } Site;
static Site g_sites[SITES];
static int64_t g_site_slots = 0;
// What was made at sites the table could not file: a listing short of them says how short.
static int64_t g_sites_unfiled = 0;

static Site* site_in(Site* tbl, int64_t* slots, void* site) {
    uint64_t i = ((uint64_t)(uintptr_t)site >> 2) & (SITES - 1);
    for (int step = 0; step < 64; step++) {
        if (tbl[i].site == site) return &tbl[i];
        if (tbl[i].site == NULL) {
            if (*slots >= SITES / 2) return NULL;
            tbl[i].site = site;
            (*slots)++;
            return &tbl[i];
        }
        i = (i + 1) & (SITES - 1);
    }
    return NULL;
}

static Site* site_of(void* site) { return site_in(g_sites, &g_site_slots, site); }

#if !defined(__APPLE__) && !defined(__wasm32__)
static int main_image_bias(struct dl_phdr_info* info, size_t size, void* out) {
    (void)size;
    *(uintptr_t*)out = (uintptr_t)info->dlpi_addr;
    return 1;
}
#endif

// The main image's load slide: a live code address minus it is the
// address the binary files its symbols under (`atos`, `addr2line`).
static intptr_t image_slide(void) {
#ifdef __APPLE__
    return _dyld_get_image_vmaddr_slide(0);
#elif defined(__wasm32__)
    // a wasm module carries no loader slide: every address is its own
    return 0;
#else
    uintptr_t bias = 0;
    dl_iterate_phdr(main_image_bias, &bias);
    return (intptr_t)bias;
#endif
}

// The bytes of the box a runtime row minted last: the census charges them to the site that asked
// (AvraCensusRow), right after the row. A shipping runtime keeps it at zero, so a program built for
// the census links against either.
int64_t avra_census_last_bytes = 0;
// How deep the census's quiet mark stands (`avra_census_quiet`): a site's record counts nothing while it
// is open. Zero in a shipping runtime, for the same reason.
int64_t g_census_quiet_depth = 0;

// THE CENSUS (build with -DAVRA_CENSUS): exact call
// counts, not a sample. Refcount traffic is the compiler's largest
// single cost, and a sampling profiler charges a cascade to whoever
// happened to be on the stack. Counting costs 8% of a run, so it is
// a SEPARATE BUILD and the shipping runtime carries none of it.
#ifdef AVRA_CENSUS

int64_t g_rc_retains, g_rc_releases, g_rc_frees, g_list_gets;
int64_t g_list_pushes;
static int64_t g_empty_made, g_empty_grown;
static int64_t g_once_reads, g_once_steps;
static int64_t g_copies, g_streqs, g_empty_opens;
static int64_t g_boxes_made, g_bufs_made;
// boxes made under the quiet mark it could not mark, counted as any box is; closes past every open
static int64_t g_quiet_unmarked, g_quiet_unbalanced;
static int64_t g_made_by_kind[8];

// The per-caller tables (AVRA_CENSUS_SITES=1). A list write is the
// compiler's commonest single act, so writes are charged to the
// runtime fn that makes them; a concat or a clone is ONE call and
// many writes, so a whole-value copy is charged to the Avra fn that
// asked for it, where the push census would say only "concat".
static Site g_push_sites[SITES];
static int64_t g_push_slots = 0;
static Site g_copy_sites[SITES];
static int64_t g_copy_slots = 0;
// Boxes made, by the runtime row's caller and that caller's own caller: a row that mints is
// asked by the Avra code that wants the box, or by another row that the Avra code asked.
static Site g_made_sites[SITES];
static int64_t g_made_slots = 0;
static Site g_made_up_sites[SITES];
static int64_t g_made_up_slots = 0;
// Empty lists, by the Avra fn that made one and by the one whose push first grew one.
static Site g_empty_sites[SITES];
static int64_t g_empty_slots = 0;
static Site g_empty_grown_sites[SITES];
static int64_t g_empty_grown_slots = 0;
// Unwraps that retain, by the Avra fn that unwrapped.
static Site g_insist_sites[SITES];
static int64_t g_insist_slots = 0;
static int g_sites_census = 0;

// Elements copied by concat, slice and extend, charged to the Avra fn that asked: a copy is
// one call in `copy`, and its length is what a quadratic accumulation spends.
static Site g_append_sites[SITES];
static int64_t g_append_slots = 0;
static void* g_append_site = NULL;

static void note_appended(int64_t n) {
    if (!g_sites_census || n <= 0) return;
    Site* s = site_in(g_append_sites, &g_append_slots, g_append_site);
    if (s) s->made += n;
}

void note_push(void* site) {
    if (!g_sites_census) return;
    Site* s = site_in(g_push_sites, &g_push_slots, site);
    if (s) s->made++;
}

// Blocks asked for, by size: 16-byte steps up to 1024 (the slabs' sizes), then powers of two.
#define SIZE_ROWS 96
static int64_t g_size_blocks[SIZE_ROWS];
static int64_t g_size_bytes[SIZE_ROWS];

static int size_row(int64_t bytes) {
    if (bytes <= 1024) return (int)((bytes + 15) >> 4);
    int row = 65;
    for (int64_t top = 2048; top < bytes && row < SIZE_ROWS - 1; top <<= 1) row++;
    return row;
}

static void note_block(int64_t bytes) {
    int row = size_row(bytes);
    g_size_blocks[row]++;
    g_size_bytes[row] += bytes;
}

static void report_sizes(void) {
    for (int row = 0; row < SIZE_ROWS; row++) {
        if (g_size_blocks[row] == 0) continue;
        int64_t top = row <= 64 ? (int64_t)row * 16 : (int64_t)2048 << (row - 65);
        avra_say("size: up to %lld B: %lld blocks, %lld B\n", (long long)top, (long long)g_size_blocks[row],
                (long long)g_size_bytes[row]);
    }
}

// The Avra fn that asked for the box minted last: its birth stamp names it.
static void* g_last_made_site = NULL;
// The death census, defined beside the box allocator it reads.
static int g_deaths_on;
static void report_deaths(intptr_t slide);

static void note_empty(Site* table, int64_t* slots, void* site, int64_t* total) {
    (*total)++;
    if (!g_sites_census || site == NULL) return;
    Site* s = site_in(table, slots, site);
    if (s) s->made++;
}

// A RETAIN AND THE RELEASE THAT CANCELS IT: a box retained, then released with no count moved
// between, by the pair of sites (the move-at-last-use census). And A FREE AND THE ALLOC IT COULD
// HAVE BEEN: a box freed, then the next box made of the same size class (the reuse census).
typedef struct { void* made; void* dropped; int64_t n; int64_t bytes; } Pair;
#define SITE_PAIRS (1 << 18)
static Pair g_move_pairs[SITE_PAIRS];
static int64_t g_move_slots = 0;
static Pair g_reuse_pairs[SITE_PAIRS];
static int64_t g_reuse_slots = 0;
// A TEXT COMPARE BY ITS CALLER AND ITS CALLER'S CALLER: a compare a map's probe makes is the map row's,
// and the row's caller is the fn that asked by text — the identity-by-text census.
static Pair g_streq_pairs[SITE_PAIRS];
static int64_t g_streq_pair_slots = 0;
static void* g_retained_box = NULL;
static void* g_retained_at = NULL;
static void* g_freed_at = NULL;
static int g_freed_row = 0;
static void pair_in(Pair* table, int64_t size, int64_t* slots, void* made, void* dropped, int64_t bytes);
static void report_pairs(const char* label, Pair* table, int64_t size, intptr_t slide);

static void note_made(void* site, void* up, int64_t bytes) {
    avra_census_last_bytes = bytes;
    g_last_made_site = site;
    note_block(bytes);
    if (g_freed_at != NULL) {
        if (size_row(bytes) == g_freed_row) pair_in(g_reuse_pairs, SITE_PAIRS, &g_reuse_slots, g_freed_at, site, bytes);
        g_freed_at = NULL;
    }
    if (!g_sites_census) return;
    Site* s = site_in(g_made_sites, &g_made_slots, site);
    if (s) { s->made++; s->count += bytes; }
    Site* u = site_in(g_made_up_sites, &g_made_up_slots, up);
    if (u) { u->made++; u->count += bytes; }
}

static void note_insist(void* site) {
    if (!g_sites_census) return;
    Site* s = site_in(g_insist_sites, &g_insist_slots, site);
    if (s) s->made++;
}

static void note_copy(void* site) {
    g_copies++;
    if (!g_sites_census) return;
    Site* s = site_in(g_copy_sites, &g_copy_slots, site);
    if (s) s->made++;
}

// An open of the binary's own empty literal (`[]`, `{}`): no cell crosses, so it is no copy — it is
// the allocation a first write into a fresh empty pays, by the Avra fn that wrote.
static Site g_empty_open_sites[SITES];
static int64_t g_empty_open_slots = 0;

static void note_empty_open(void* site) {
    g_empty_opens++;
    if (!g_sites_census) return;
    Site* s = site_in(g_empty_open_sites, &g_empty_open_slots, site);
    if (s) s->made++;
}

// A RETAIN'S CALLER. The conditional ABI's prize is the retain
// traffic at CALL SEATS, and `retained_args` reaches `.Call`/`.CallPtr`
// alone — a managed list read (`avra_array_get_owned`) and a cell
// retain too, and neither is reachable. The total says nothing about
// the split, so a seat count and a self-time share are measured on
// DIFFERENT AXES and do not multiply. This charges each retain to the
// Avra fn that asked for it, which is the weight that makes them one
// axis again. Census-only: the shipping runtime carries no such read.
static Site g_retain_sites[SITES];
static int64_t g_retain_slots = 0;


void note_retain(void* box, void* site) {
    if (!g_sites_census) return;
    g_retained_box = box;
    g_retained_at = site;
    Site* s = site_in(g_retain_sites, &g_retain_slots, site);
    if (s) s->made++;
}

void note_release(void* box, void* site) {
    if (!g_sites_census) return;
    if (box == g_retained_box) pair_in(g_move_pairs, SITE_PAIRS, &g_move_slots, g_retained_at, site, 0);
    g_retained_box = NULL;
}

// The strings `avra_streq` compares, by the Avra fn that asked.
static Site g_streq_sites[SITES];
static int64_t g_streq_slots = 0;

// A table's heaviest sites with their labels, most first; a printed row is spent.
static int by_made_first(const void* a, const void* b);

// The census's per-site records the backend filed in the main image (AvraCensusRow, avra_box.h):
// every runtime row a body called, by the body and the row's name, and every box a row answered
// owned, by the body and the box's label.
#if defined(__APPLE__)
static AvraCensusRow* census_records(size_t* n) {
    unsigned long bytes = 0;
    const struct mach_header_64* header = (const struct mach_header_64*)_dyld_get_image_header(0);
    uint8_t* at = header ? getsectiondata(header, AVRA_CENSUS_MACHO_SEGMENT, AVRA_CENSUS_MACHO_SECTION, &bytes) : NULL;
    *n = at ? bytes / sizeof(AvraCensusRow) : 0;
    return (AvraCensusRow*)at;
}
#elif defined(__wasm32__)
static AvraCensusRow* census_records(size_t* n) {
    *n = 0;
    return NULL;
}
#else
extern AvraCensusRow __start_avra_census[] __attribute__((weak));
extern AvraCensusRow __stop_avra_census[] __attribute__((weak));
static AvraCensusRow* census_records(size_t* n) {
    *n = __start_avra_census ? (size_t)(__stop_avra_census - __start_avra_census) : 0;
    return __start_avra_census;
}
#endif

// The records of `kind` that counted, as `*n` sites keyed by their fn — `by_label`, by their label —
// each keeping its label. Freed by the caller.
static Site* record_sites(int64_t kind, int by_label, int64_t* n) {
    size_t records = 0;
    AvraCensusRow* r = census_records(&records);
    Site* rows = malloc(sizeof(Site) * (records + 1));
    *n = 0;
    if (!rows) return NULL;
    for (size_t i = 0; i < records; i++) {
        if (r[i].kind != kind || r[i].made <= 0) continue;
        void* label = (void*)(uintptr_t)r[i].label;
        rows[(*n)++] = (Site){ .site = by_label ? label : (void*)(uintptr_t)r[i].fn, .made = r[i].made,
                               .count = r[i].bytes, .sample = label };
    }
    return rows;
}

// `n` sites, heaviest first, at most `limit` said under `name`; the list is freed.
static void sites_said(const char* name, Site* rows, int64_t n, int limit, intptr_t slide) {
    if (!rows) return;
    qsort(rows, (size_t)n, sizeof(Site), by_made_first);
    for (int64_t i = 0; i < n && i < limit; i++) {
        avra_say("%s: site %p %lld %lldB %s\n", name, (void*)((char*)rows[i].site - slide), (long long)rows[i].made,
                (long long)rows[i].count, rows[i].sample ? (const char*)rows[i].sample : "-");
    }
    free(rows);
}

static void report_labelled_sites(const char* name, Site* tbl, int limit, intptr_t slide) {
    Site* rows = malloc(sizeof(Site) * (size_t)(SITES / 2 + 1));
    if (!rows) return;
    int64_t n = 0;
    for (int i = 0; i < SITES; i++) if (tbl[i].site && tbl[i].made > 0) rows[n++] = tbl[i];
    sites_said(name, rows, n, limit, slide);
}

// The records of `kind`, by the fn each stands in.
static void report_records(const char* name, int64_t kind, int limit, intptr_t slide) {
    int64_t n = 0;
    Site* rows = record_sites(kind, 0, &n);
    sites_said(name, rows, n, limit, slide);
}

static int by_label(const void* a, const void* b) {
    return strcmp((const char*)((const Site*)a)->site, (const char*)((const Site*)b)->site);
}

static int by_made_first(const void* a, const void* b) {
    int64_t x = ((const Site*)a)->made, y = ((const Site*)b)->made;
    return x < y ? 1 : x > y ? -1 : 0;
}

static int by_made(const void* a, const void* b) {
    int64_t x = ((const Site*)a)->made, y = ((const Site*)b)->made;
    return x < y ? 1 : x > y ? -1 : 0;
}

// The labels with the most boxes, most first. One label stands at
// one address per module that spells it, so equal texts are summed.
static void report_types(int limit) {
    int64_t n = 0;
    Site* rows = record_sites(AVRA_CENSUS_BOX, 1, &n);
    if (!rows) return;
    if (n == 0) { free(rows); return; }
    qsort(rows, (size_t)n, sizeof(Site), by_label);
    int64_t merged = 0;
    for (int64_t i = 0; i < n; i++) {
        if (merged > 0 && by_label(&rows[merged - 1], &rows[i]) == 0) {
            rows[merged - 1].made += rows[i].made;
            rows[merged - 1].count += rows[i].count;
        }
        else rows[merged++] = rows[i];
    }
    qsort(rows, (size_t)merged, sizeof(Site), by_made);
    int64_t total = 0;
    for (int64_t i = 0; i < merged; i++) total += rows[i].made;
    avra_say("type: %lld boxes answered by owning rows (a _reusing row may answer the box it was handed), %lld labels\n",
            (long long)total, (long long)merged);
    for (int64_t i = 0; i < merged && i < limit; i++) {
        // a share in tenths of a percent, rounded
        long long share = total ? ((long long)rows[i].made * 2000 / total + 1) / 2 : 0;
        avra_say("type: %12lld  %3lld.%lld%%  %14lld B  %s\n", (long long)rows[i].made, share / 10, share % 10,
               (long long)rows[i].count, (const char*)rows[i].site);
    }
    free(rows);
}

// A table's heaviest callers, most first. A printed row is SPENT —
// its count goes negative — so the next pass finds the next one.
static void report_made(const char* label, Site* tbl, int limit, intptr_t slide) {
    report_labelled_sites(label, tbl, limit, slide);
}
#endif

// a clone's site is the Avra fn that wrote to a shared value, not
// the runtime's own clone path
static void* g_clone_site = NULL;
// the hundredth box a site made, whose life the guard can replay
static void* g_sample_next = NULL;
// which box of a site is its sample: the hundredth, or the AVRA_MEM_NTH-th
static int64_t g_sample_nth = 100;
static void rc_history(void* p);

// A FRAMED BOX's `site`: its storage is its maker's frame (`avra_array_framed`), so its death frees none. Never an
// address, so no ledger files it.
#define FRAMED_SITE ((void*)1)

static void acc_site(void* site, int64_t bytes, int64_t count) {
    if (site == NULL || site == FRAMED_SITE) return;
    Site* s = site_of(site);
    if (s == NULL) {
        if (count > 0) g_sites_unfiled += count;
        return;
    }
    s->live += bytes;
    s->count += count;
    if (count > 0) s->made += count;
    if (count > 0 && s->made == g_sample_nth) s->sample = g_sample_next;
    if (s->live > s->peak) s->peak = s->live;
}

static void acc_buf(int64_t cap, int64_t bytes, int64_t count) {
    int b = cap_bucket(cap);
    g_cap_live[b] += bytes;
    g_cap_count[b] += count;
    if (g_cap_live[b] > g_cap_peak[b]) g_cap_peak[b] = g_cap_live[b];
}

static int64_t g_mortal_live;

// A WIDE LIST'S GROWTH, by the Avra fn that pushed it past the bar: the
// pusher is the key, the box's own site (who made the list) the sample,
// so the report names the writer and the holder of every buffer that
// reached AVRA_MEM_WIDE (default 262144) cells.
static size_t buf_bytes(int64_t cap, int words);
static Site g_wide[SITES];
static int64_t g_wide_slots = 0;
static int64_t g_wide_cells = 262144;
// live bytes at which the report is printed and the process ends (3)
static int64_t g_dump_at = 0;

static void note_wide(AvraArray* a, int64_t cap, void* pusher) {
    if (cap < g_wide_cells || pusher == NULL) return;
    Site* w = site_in(g_wide, &g_wide_slots, pusher);
    if (w == NULL) return;
    w->live += (int64_t)buf_bytes(cap, avra_packed(a));
    w->count++;
    w->sample = a->site;
}

static void report_wide(intptr_t slide) {
    for (int shown = 0; shown < 20; shown++) {
        Site* top = NULL;
        for (int i = 0; i < SITES; i++) {
            if (g_wide[i].site && g_wide[i].live > 0 && (top == NULL || g_wide[i].live > top->live)) top = &g_wide[i];
        }
        if (top == NULL) return;
        avra_say("mem:   wide grow by 0x%llx: %lld MB over %lld buffers, list made at 0x%llx\n",
                (unsigned long long)((uintptr_t)top->site - (uintptr_t)slide), (long long)(top->live >> 20),
                (long long)top->count, (unsigned long long)((uintptr_t)top->sample - (uintptr_t)slide));
        top->live = -top->live;
    }
}

// The process the ledger judges: the one whose load settled it. A process forked from it shares
// its stderr and its ledger's counts, and is never the one judged, so it says none of them.
static int64_t g_acc_pid = 0;

static int64_t acc_process(void) {
#ifdef __wasm__
    return 0;
#else
    return (int64_t)getpid();
#endif
}

// Where a site's code stands, as `, +0x<offset> in <image>`: its offset into the image that holds it,
// so the image's own symbols name it whichever image it was linked into — the program, or a library a
// layered build splits it into. Empty where no image claims it.
static void site_place(void* site, char* out, size_t room) {
    out[0] = 0;
#ifndef __wasm__
    Dl_info info;
    if (dladdr(site, &info) && info.dli_fname && info.dli_fbase)
        snprintf(out, room, ", +0x%llx in %s", (unsigned long long)((uintptr_t)site - (uintptr_t)info.dli_fbase),
                info.dli_fname);
#else
    (void)site;
    (void)room;
#endif
}

#if AVRA_MEASURES_MEMORY
static void mem_held_said(void);
#endif

static void live_said(void) { if (g_acc_on || acc_process() == g_acc_pid) avra_say("mem: live %lld bytes at exit\n", (long long)avra_mem_owed()); }

static void acc_report(void) {
    if (acc_process() != g_acc_pid) snprintf(g_say_who, sizeof g_say_who, "core %lld: ", (long long)acc_process());
#ifdef AVRA_CENSUS
    avra_say("rc: %lld retains, %lld releases, %lld reclaims\n",
            (long long)g_rc_retains, (long long)g_rc_releases, (long long)g_rc_frees);
    avra_say("rc: %lld empty lists made, %lld grown\n", (long long)g_empty_made, (long long)g_empty_grown);
    avra_say("rc: %lld list reads, %lld list writes\n",
            (long long)g_list_gets, (long long)g_list_pushes);
    avra_say("once: %lld reads, %lld pointer compares\n",
            (long long)g_once_reads, (long long)g_once_steps);
    avra_say("alloc: %lld boxes, %lld list buffers\n",
            (long long)g_boxes_made, (long long)g_bufs_made);
    avra_say("rc: %lld copies, %lld string compares\n", (long long)g_copies, (long long)g_streqs);
    avra_say("rc: %lld opens of an empty literal\n", (long long)g_empty_opens);
    if (g_quiet_unmarked || g_quiet_unbalanced)
        avra_say("census: %lld box(es) made under the quiet mark could not be marked and are counted; %lld close(s) past every open\n",
                (long long)g_quiet_unmarked, (long long)g_quiet_unbalanced);
    for (int k = 0; k < ACC_KINDS; k++) {
        if (g_made_by_kind[k]) avra_say("alloc:   %-13s %lld\n", g_acc_name[k], (long long)g_made_by_kind[k]);
    }
#endif

    avra_say("mem: peak %lld MB in all\n", (long long)(g_acc_total_peak >> 20));
    // EXACT, never MB-rounded: a small program's leak is bytes, and a
    // shift that floors to zero would certify it clean. What every cache
    // holds is credited out (`avra_mem_owed`), so this line is 0 exactly
    // when nothing outstanding would still need freeing — the soundness
    // runner reads this line alone.
    live_said();
#if AVRA_MEASURES_MEMORY
    mem_held_said();
#endif
    for (int k = 0; k < ACC_KINDS; k++) {
        avra_say("mem:   %-13s peak %6lld MB, now %6lld MB\n", g_acc_name[k],
                (long long)(g_acc_peak[k] >> 20), (long long)(g_acc_live[k] >> 20));
    }
    if (avra_handle_hook_reported) avra_handle_hook_reported(); // LICENSED calls.no_unwind: the hook is the runtime's own C
    intptr_t slide = image_slide();
#ifdef AVRA_CENSUS
    if (g_sites_census) {
        const char* top = getenv(AVRA_SET_CENSUS_TOP);
        report_made("copy", g_copy_sites, top ? (int)avra_number(top, 10) : 12, slide);
        report_made("append", g_append_sites, 16, slide);
        report_made("push", g_push_sites, 16, slide);
        report_made("made", g_made_sites, top ? (int)avra_number(top, 10) : 30, slide);
        report_made("made-up", g_made_up_sites, 30, slide);
        report_made("empty", g_empty_sites, top ? (int)avra_number(top, 10) : 30, slide);
        report_made("empty-grown", g_empty_grown_sites, top ? (int)avra_number(top, 10) : 30, slide);
        report_made("insist", g_insist_sites, top ? (int)avra_number(top, 10) : 20, slide);
        report_made("retain", g_retain_sites, top ? (int)avra_number(top, 10) : 20, slide);
        report_records("typed", AVRA_CENSUS_BOX, top ? (int)avra_number(top, 10) : 30, slide);
        const char* rows_top = getenv(AVRA_SET_CENSUS_ROWS_TOP);
        report_records("rowcall", AVRA_CENSUS_ROWCALL, rows_top ? (int)avra_number(rows_top, 10) : 30, slide);
        report_made("streq", g_streq_sites, top ? (int)avra_number(top, 10) : 30, slide);
        report_made("empty-open", g_empty_open_sites, top ? (int)avra_number(top, 10) : 30, slide);
        report_pairs("move", g_move_pairs, SITE_PAIRS, slide);
        report_pairs("reuse", g_reuse_pairs, SITE_PAIRS, slide);
        report_pairs("streq-pair", g_streq_pairs, SITE_PAIRS, slide);
    }
    const char* types_top = getenv(AVRA_SET_CENSUS_TYPES_TOP);
    report_types(types_top ? (int)avra_number(types_top, 10) : 40);
    report_sizes();
    report_deaths(slide);
#endif
    const char* wanted = getenv(AVRA_SET_MEM_SITES);
    int limit = wanted ? (int)avra_number(wanted, 10) : 24;
    for (int shown = 0; shown < limit; shown++) {
        Site* top = NULL;
        for (int i = 0; i < SITES; i++) {
            if (g_sites[i].site && g_sites[i].peak >= 0 && (top == NULL || g_sites[i].peak > top->peak)) top = &g_sites[i];
        }
        if (top == NULL || top->peak < (wanted ? 1 : (1 << 20))) break;
        char place[1024];
        site_place(top->site, place, sizeof place);
        avra_say("mem:   site 0x%llx peak %6lld MB, now %6lld MB, %lld live of %lld made%s\n",
                (unsigned long long)((uintptr_t)top->site - (uintptr_t)slide), (long long)(top->peak >> 20),
                (long long)(top->live >> 20), (long long)top->count, (long long)top->made, place);
        top->peak = -1;
    }
    if (g_sites_unfiled)
        avra_say("mem:   %lld made at sites the table could not file\n", (long long)g_sites_unfiled);
    // Under the guard nothing is freed, so a sample box still COUNTED
    // at exit is one whose references never balanced: its life, replayed,
    // names the retain nobody released.
    // AVRA_MEM_SITE=<unslid hex> replays that one site's sample
    // whatever its count; without it, every site whose sample never
    // balanced
    const char* asked = getenv(AVRA_SET_MEM_SITE);
    uintptr_t asked_at = asked ? (uintptr_t)avra_number(asked, 16) + (uintptr_t)slide : 0;
    if (avra_set_rc_guard()) {
        int replayed = 0;
        for (int i = 0; i < SITES && replayed < 6; i++) {
            Site* st = &g_sites[i];
            Header* sh = st->site && st->sample ? hdr(st->sample) : NULL;
            if (sh == NULL) continue;
            if (asked_at ? (uintptr_t)st->site != asked_at : sh->rc <= 0) continue;
            avra_say("mem:   LEAK at site 0x%llx (%lld made): its hundredth box ends at rc %d — its life (unslid):\n",
                    (unsigned long long)((uintptr_t)st->site - (uintptr_t)slide), (long long)st->made, sh->rc);
            rc_history(st->sample);
            replayed++;
        }
    }
    report_wide(slide);
    for (int b = 0; b < CAP_BUCKETS; b++) {
        if (g_cap_peak[b] == 0) continue;
        avra_say("mem:     cap %-9lld peak %6lld MB, now %6lld MB in %lld buffers\n",
                (long long)1 << b, (long long)(g_cap_peak[b] >> 20), (long long)(g_cap_live[b] >> 20), (long long)g_cap_count[b]);
    }
}

#if AVRA_MEASURES_MEMORY
static int64_t g_mem_ceiling;
static int64_t g_mem_next;
static const AvraPool* g_pool;

// The pool's answers, or what a process with no pool installed answers: nothing to wait for and
// nothing held.
static int64_t pool_allowed(int64_t in_use) { return g_pool ? g_pool->allowed(in_use) : INT64_MAX; } // LICENSED calls.no_unwind: the pool is the runtime's own C
static int64_t pool_let_go(int64_t in_use) { return g_pool ? g_pool->let_go(in_use) : INT64_MAX; } // LICENSED calls.no_unwind: the pool is the runtime's own C
static int64_t pool_spare_at(void) { return g_pool ? g_pool->spare_at() : INT64_MIN; } // LICENSED calls.no_unwind: the pool is the runtime's own C
static int64_t pool_held(void) { return g_pool ? g_pool->held() : 0; } // LICENSED calls.no_unwind: the pool is the runtime's own C
static int64_t pool_free_bytes(void) { return g_pool ? g_pool->free_bytes() : INT64_MAX; } // LICENSED calls.no_unwind: the pool is the runtime's own C
#endif

void avra_pool_install(const AvraPool* pool) {
#if AVRA_MEASURES_MEMORY
    g_pool = pool;
    int64_t first_look = pool_free_bytes();
    if (first_look < g_mem_next) g_mem_next = first_look;
#else
    (void)pool;
#endif
}

#if !defined(__wasm32__)
#include <sys/file.h>

// The descriptors this process holds a lock by.
static int* g_locks = NULL;
static int g_lock_count = 0;

int avra_locks_held(void) { return g_lock_count; }

static int lock_at(int fd) {
    int i = 0;
    while (i < g_lock_count && g_locks[i] != fd) i++;
    return i;
}

int avra_lock_taken(int fd, int how) {
    int waits = !(how & LOCK_NB), why = 0;
    avra_clock_hold(waits);
    while (flock(fd, how) != 0 && (why = errno) == EINTR) why = 0;
    avra_clock_hold(-waits);
    if (why || lock_at(fd) < g_lock_count) return why;
    g_locks = realloc(g_locks, (size_t)(g_lock_count + 1) * sizeof(int));
    g_locks[g_lock_count++] = fd;
    if (g_pool) g_pool->locks();
    return 0;
}

void avra_lock_ended(int fd) {
    int at = lock_at(fd);
    if (at == g_lock_count) return;
    flock(fd, LOCK_UN);
    g_locks[at] = g_locks[--g_lock_count];
    if (g_pool) g_pool->locks();
}
#endif

void avra_pool_forked(void) {
#if AVRA_MEASURES_MEMORY
    if (g_pool) g_pool->forked();
    g_lock_count = 0;
#endif
}

int64_t avra_pool_admitted(const char* where) {
#if AVRA_MEASURES_MEMORY
    if (g_pool) return g_pool->admitted(where);
#endif
    (void)where;
    return 0;
}

void avra_pool_cores(int64_t n) {
#if AVRA_MEASURES_MEMORY
    if (g_pool) g_pool->cores(n);
#endif
    (void)n;
}

// Settled at load, for the reason `rc_guard_init` gives: a lazy
// getenv inside this carries into every allocation's fast path.
__attribute__((constructor))
static void acc_settled(void) {
#if AVRA_INSTRUMENTS
    g_acc_on = avra_set_mem_stats();
#endif
    g_acc_pid = acc_process();
    if (g_acc_on) atexit(acc_report);
    else if (avra_set_mem_told()) { unsetenv(AVRA_SET_MEM_TOLD); atexit(live_said); }
    const char* dump = getenv(AVRA_SET_MEM_DUMP_AT);
    if (g_acc_on && dump && *dump) g_dump_at = (int64_t)avra_number(dump, 10) << 20;
    const char* wide = getenv(AVRA_SET_MEM_WIDE);
    if (wide && *wide) g_wide_cells = (int64_t)avra_number(wide, 10);
#if AVRA_MEASURES_MEMORY
    const char* ceiling = getenv(AVRA_SET_MEM_CEILING_MB);
    if (ceiling && *ceiling) g_mem_ceiling = (int64_t)avra_number(ceiling, 10) << 20;
    int64_t first_look = pool_free_bytes();
    g_mem_next = first_look < g_mem_ceiling ? first_look : g_mem_ceiling;
#endif
    CENSUS(g_sites_census = avra_set_census_sites());
    CENSUS(g_deaths_on = avra_set_census_deaths());
}

static inline int accounting(void) { return g_acc_on; }

// EVERY BOX AND BUFFER ALIVE, in bytes, counted whether or not the
// report is on: a settlement's memory ceiling reads it, so it is
// never a guess and never a sampler's number. Measured free: the add
// sits in bodies that call malloc or free and already keep a frame,
// and `check packages/std-avrac` timed the same with it gated.
static int64_t g_live_bytes = 0;

// The bytes the slabs hold from the system: every page in use, and every pooled page not yet given
// back. What the allocator holds is malloc's bytes in use and these.
static int64_t g_slab_held = 0;
static inline void slab_relieve(void);

int64_t avra_mem_live(void) { return g_live_bytes; }

// THE MEMORY CEILING: memory in use past AVRA_MEM_CEILING_MB traps, so
// a runaway program ends as a wreck instead of taking the machine. The
// default suits a 16 GB machine; 0 turns it off. Read only where fresh
// memory is taken from the system, never on a recycled box.
// THE LEDGER ONLY SAYS WHEN TO LOOK; THE ALLOCATOR DECIDES. The live
// ledger is cheap and can drift from what is really held, so crossing
// `g_mem_next` measures the allocator's own bytes in use: past the
// ceiling it traps, and under it the next look waits for the ledger to
// grow by the headroom that measurement left.
// AND THE MACHINE'S POOL IS ASKED AT THE SAME LOOK (runtime/avra_pool.c): past
// a small allowance a process reserves the memory it uses from what every
// process on the machine shares, and waits for it when others hold it all, so
// the first look comes at that allowance rather than at the ceiling.
#if AVRA_MEASURES_MEMORY
static int64_t g_mem_ceiling = (int64_t)6000 << 20;
static int64_t g_mem_next = (int64_t)6000 << 20;

// WHAT A FORKED CORE HELD WHEN IT WAS FORKED IS ITS PARENT'S: the parent answers to the pool and
// to its ceiling for that memory, which the two share until one writes it, so a core answers for
// what it adds. Zero in a process no group forked.
static int64_t g_mem_inherited = 0;

static int64_t mem_held(void) {
#ifdef __APPLE__
    malloc_statistics_t st;
    malloc_zone_statistics(NULL, &st);
    return (int64_t)st.size_in_use + g_slab_held;
#else
    struct mallinfo2 mi = mallinfo2();
    return (int64_t)(mi.uordblks + mi.hblkhd) + g_slab_held;
#endif
}

static int64_t mem_in_use(void) {
    int64_t own = mem_held() - g_mem_inherited;
    return own > 0 ? own : 0;
}

// What the ceiling and the pool judge, said beside what the boxes hold: whole pages of the slabs, and malloc's bytes in
// use, those of C the program links among them.
static void mem_held_said(void) {
    avra_say("mem: held %lld MB at exit, %lld MB of it in slabs, %lld MB live\n", (long long)(mem_held() >> 20),
            (long long)(g_slab_held >> 20), (long long)(g_live_bytes >> 20));
}

// What the allocator keeps of freed memory, handed back to the system: a slot given back is
// memory the machine can have, not only memory this process no longer counts.
static void mem_relieved(void) {
    slab_relieve();
#ifdef __APPLE__
    malloc_zone_pressure_relief(NULL, 0);
#else
    malloc_trim(0);
#endif
}

// The in-use at or under which a slot this process holds goes back, as a point on the ledger:
// crossing it downward looks again. INT64_MIN while nothing could go back.
static int64_t g_mem_low = INT64_MIN;

// The next looks, up and down, from `used` measured while the ledger read `live`.
static void mem_looks(int64_t live, int64_t used, int64_t allowed) {
    int64_t limit = allowed < g_mem_ceiling ? allowed : g_mem_ceiling;
    g_mem_next = live + (limit - used);
    int64_t spare = pool_spare_at();
    g_mem_low = spare == INT64_MIN ? INT64_MIN : live - (used - spare);
}

// `taking` is what the caller is about to take: the look judges the use it is about to have.
__attribute__((noinline, cold))
static void mem_ceiling_measure(int64_t taking) {
    int64_t used = mem_in_use() + taking;
    if (used > g_mem_ceiling) {
        char msg[96];
        avra_fmt(msg, sizeof msg, "memory ceiling exceeded: %lld MB (AVRA_MEM_CEILING_MB)",
               (long long)(g_mem_ceiling >> 20));
        avra_trap(msg); // LICENSED traps.process_limit: the memory ceiling is a limit of the process
    }
    int64_t allowed = pool_allowed(used);
    if (allowed < 0) {
        char msg[160];
        avra_fmt(msg, sizeof msg, g_pool->refused(allowed), (long long)(used >> 20)); // LICENSED calls.no_unwind: the pool is the runtime's own C
        avra_trap(msg); // LICENSED traps.process_limit: the pool is a limit of the machine
    }
    mem_looks(g_live_bytes + taking, used, allowed);
}
#endif

// A core, just forked: what it holds now is its parent's to answer for.
void avra_mem_forked(void) {
#if AVRA_MEASURES_MEMORY
    g_mem_inherited = 0;
    g_mem_inherited = mem_held();
#endif
}

// THE POOL IS HELD FOR WHAT IS IN USE, NEVER FOR A PEAK: the slots this process's memory no
// longer fills go back to the machine. Asked when the ledger falls past its low look, and
// before a run waits on a child.
__attribute__((noinline, cold))
void avra_mem_settle(void) {
#if AVRA_MEASURES_MEMORY
    if (g_mem_ceiling <= 0) return;
    int64_t used = mem_in_use();
    int64_t held = pool_held();
    int64_t allowed = pool_let_go(used);
    if (pool_held() < held) mem_relieved();
    mem_looks(g_live_bytes, used, allowed);
#endif
}

static inline void mem_ceiling_check(int64_t taking) {
#if AVRA_MEASURES_MEMORY
    if (__builtin_expect(g_mem_ceiling > 0 && g_live_bytes + taking > g_mem_next, 0)) mem_ceiling_measure(taking);
#else
    (void)taking;
#endif
}

#if AVRA_MEASURES_MEMORY
// Memory handed back to the system, then the pool settled.
__attribute__((noinline, cold))
static void freed_settled(void* p) {
    free(p);
    avra_mem_settle();
}
#endif

// Memory handed back to the system: past the low look, the pool hears of it. Out of line, so a
// caller's free branch stays a tail call and the compare costs no caller a frame.
__attribute__((noinline))
static void mem_freed(void* p) {
#if AVRA_MEASURES_MEMORY
    if (__builtin_expect(g_live_bytes < g_mem_low, 0)) { freed_settled(p); return; }
#endif
    free(p);
}

// Fresh memory from the system, past the ceiling's check: one call in
// the caller either way, so the check adds nothing to a caller's size.
__attribute__((noinline))
static void* fresh(size_t n) {
    mem_ceiling_check((int64_t)n);
    return malloc(n);
}

#if defined(__APPLE__)
// Whether a fork made this process.
static int g_forked;
static void forked_noted(void) { g_forked = 1; }
__attribute__((constructor)) static void forked_watched(void) { pthread_atfork(NULL, NULL, forked_noted); }
#else
enum { g_forked = 0 };
#endif

// ZEROED MEMORY, whoever made this process. Where memory is short, macOS's `calloc` hands a process a fork made
// octets its parent freed, as if they were zero: a table filed into them has no empty place, and a probe of it
// never ends. So there they are cleared here.
static void* zeroed(size_t n, size_t size) {
    void* p = calloc(n, size);
    if (p && __builtin_expect(g_forked, 0)) memset(p, 0, n * size);
    return p;
}

// THE SLABS: every box and every cell buffer of up to SLAB_MAX bytes lives in a page of SLAB_PAGE
// bytes whose blocks are all one size. A page hands out a block it got back first, then the next of
// its untouched end; a freed block goes back to its own page, found by masking its address. So the
// blocks a phase makes together lie together, and a page reuses what it freed while those lines are
// warm — a free list across the whole heap hands out a cold line per block. A page with no block in
// use goes to ONE pool every size draws from, and past SLAB_POOL_KEEP pooled pages a page's memory
// goes back to the system (its address stays reserved, and refills on touch): a cascade that frees a
// phase's boxes leaves at most that much held. The pages are cut from one reserved range, so whether a
// block is a slab's is a compare, never a read of memory it may not own.
#define SLAB_PAGE ((size_t)1 << 16)
#define SLAB_MAX 1024
#define SLAB_SIZES (SLAB_MAX / 16 + 1)
#define SLAB_HEAD 64
#define SLAB_RESERVE ((size_t)1 << 37)
#define SLAB_POOL_KEEP 256

#if AVRA_SLABS
typedef struct SlabPage {
    struct SlabPage* next;
    struct SlabPage* prev;
    void* free;
    uint32_t size;
    uint32_t used;
    uint32_t bump;
    uint32_t open;
} SlabPage;

static char* g_slab_base = NULL;
static char* g_slab_top = NULL;
static char* g_slab_end = NULL;
// Per size, the pages with a block to hand out, the one handing out first.
static SlabPage* g_slab_open[SLAB_SIZES];
// The pooled pages: those still holding their memory first, then those given back.
static SlabPage* g_slab_pool = NULL;
static int64_t g_slab_pooled = 0;
static SlabPage* g_slab_bare = NULL;

static inline int is_slab(const void* p) {
    return (const char*)p >= g_slab_base && (const char*)p < g_slab_top;
}

static inline SlabPage* slab_page_of(const void* p) {
    return (SlabPage*)((uintptr_t)p & ~(uintptr_t)(SLAB_PAGE - 1));
}

// Whether the range was asked for and refused at every size: the small blocks are then malloc's.
static int g_slab_refused = 0;

// The range the pages are cut from, the largest the machine grants from SLAB_RESERVE down to a
// gigabyte. A process whose address space is bounded — under valgrind, or a ulimit — gets a smaller
// range, or none: the small blocks are then malloc's, which the range compare already tells apart.
// The range starts on a huge page and asks for huge pages where the system grants them on request,
// so a process faults its slabs in, and the system frees them at its end, a huge page at a time; a
// page handed back (`slab_relieve`) is still 64 KB, the huge page around it split.
#define SLAB_ALIGN ((size_t)1 << 21)
static void slab_reserve(void) {
    for (size_t want = SLAB_RESERVE; want >= ((size_t)1 << 30); want >>= 1) {
        void* r = mmap(NULL, want + SLAB_ALIGN, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
        if (r == MAP_FAILED) continue;
        g_slab_base = (char*)(((uintptr_t)r + SLAB_ALIGN - 1) & ~(uintptr_t)(SLAB_ALIGN - 1));
        g_slab_top = g_slab_base;
        g_slab_end = g_slab_base + want;
#ifdef MADV_HUGEPAGE
        (void)madvise(g_slab_base, want, MADV_HUGEPAGE);
#endif
        return;
    }
    g_slab_refused = 1;
}

static void slab_open(SlabPage* pg, size_t idx) {
    pg->prev = NULL;
    pg->next = g_slab_open[idx];
    if (pg->next) pg->next->prev = pg;
    g_slab_open[idx] = pg;
    pg->open = 1;
}

static void slab_close(SlabPage* pg, size_t idx) {
    if (pg->prev) pg->prev->next = pg->next; else g_slab_open[idx] = pg->next;
    if (pg->next) pg->next->prev = pg->prev;
    pg->next = pg->prev = NULL;
    pg->open = 0;
}

// A page for blocks of `size` bytes: a pooled one, else one more from the range; absent where the
// range was refused or is spent, and the block is malloc's.
static SlabPage* slab_page(uint32_t size) {
    SlabPage* pg;
    if (g_slab_pool) {
        pg = g_slab_pool;
        g_slab_pool = pg->next;
        g_slab_pooled--;
    } else if (g_slab_bare) {
        pg = g_slab_bare;
        g_slab_bare = pg->next;
        mem_ceiling_check((int64_t)SLAB_PAGE);
        g_slab_held += (int64_t)SLAB_PAGE;
    } else {
        if (g_slab_base == NULL && !g_slab_refused) slab_reserve();
        if (g_slab_refused || g_slab_top + SLAB_PAGE > g_slab_end) return NULL;
        mem_ceiling_check((int64_t)SLAB_PAGE);
        pg = (SlabPage*)g_slab_top;
        g_slab_top += SLAB_PAGE;
        g_slab_held += (int64_t)SLAB_PAGE;
    }
    pg->free = NULL;
    pg->size = size;
    pg->used = 0;
    pg->bump = SLAB_HEAD;
    return pg;
}

// A page with no block in use, pooled; past the pool's keep, its memory goes back first.
static void slab_pooled(SlabPage* pg) {
    if (g_slab_pooled >= SLAB_POOL_KEEP) {
        madvise(pg, SLAB_PAGE, MADV_DONTNEED);
        g_slab_held -= (int64_t)SLAB_PAGE;
        pg->next = g_slab_bare;
        g_slab_bare = pg;
        return;
    }
    pg->next = g_slab_pool;
    g_slab_pool = pg;
    g_slab_pooled++;
}

// Every pooled page's memory given back: the pool is asked to let go.
static inline void slab_relieve(void) {
    while (g_slab_pool) {
        SlabPage* pg = g_slab_pool;
        g_slab_pool = pg->next;
        madvise(pg, SLAB_PAGE, MADV_DONTNEED);
        g_slab_held -= (int64_t)SLAB_PAGE;
        pg->next = g_slab_bare;
        g_slab_bare = pg;
    }
    g_slab_pooled = 0;
}

// A block of at least `bytes` (at most SLAB_MAX), 16-aligned.
static void* slab_alloc(size_t bytes) {
    size_t idx = (bytes + 15) >> 4;
    SlabPage* pg = g_slab_open[idx];
    for (;;) {
        if (pg == NULL) {
            pg = slab_page((uint32_t)(idx << 4));
            if (pg == NULL) return fresh(bytes);
            slab_open(pg, idx);
        }
        void* b = pg->free;
        if (b) {
            pg->free = *(void**)b;
        } else if (pg->bump + pg->size <= SLAB_PAGE) {
            b = (char*)pg + pg->bump;
            pg->bump += pg->size;
        } else {
            slab_close(pg, idx);
            pg = g_slab_open[idx];
            continue;
        }
        pg->used++;
        return b;
    }
}

// A page whose last block just came back, or that was full and has room again: pooled, or opened
// to its size. Out of line, so a free that leaves its page as it was keeps no frame.
__attribute__((noinline))
static void slab_page_changed(SlabPage* pg) {
    size_t idx = pg->size >> 4;
    if (pg->used == 0 && !(g_slab_open[idx] == pg && pg->next == NULL)) {
        if (pg->open) slab_close(pg, idx);
        slab_pooled(pg);
    } else if (!pg->open) {
        slab_open(pg, idx);
    }
}

static void slab_free(void* b) {
    SlabPage* pg = slab_page_of(b);
    *(void**)b = pg->free;
    pg->free = b;
    pg->used--;
    if (__builtin_expect(pg->used == 0 || !pg->open, 0)) slab_page_changed(pg);
}

// A block's size as its allocator gave it.
static size_t slab_block(const void* b) { return slab_page_of(b)->size; }
#else
static inline int is_slab(const void* p) { (void)p; return 0; }
static inline size_t slab_block(const void* b) { (void)b; return 0; }
static inline void slab_relieve(void) {}
#endif

#ifdef AVRA_CENSUS
// THE QUIET MARK (`avra_census_quiet`): a box made while it is open, or cloned or moved from a
// quiet box, is quiet for its whole life. A slab box's mark is one bit per sixteen bytes of the
// range; a box past the slabs is filed in a table of its own.
int64_t g_census_quiet_boxes = 0;
static uint64_t* g_quiet_bits = NULL;
#define QUIET_FAR (1 << 16)
static const Header* g_quiet_far[QUIET_FAR];
static int64_t g_quiet_far_n = 0;

static uint64_t quiet_far_slot(const Header* h) {
    return (((uint64_t)(uintptr_t)h >> 4) * 0x9E3779B97F4A7C15ull >> 48) & (QUIET_FAR - 1);
}

static int64_t quiet_far_find(const Header* h) {
    for (uint64_t i = quiet_far_slot(h), step = 0; step < QUIET_FAR; i = (i + 1) & (QUIET_FAR - 1), step++) {
        if (g_quiet_far[i] == h) return (int64_t)i;
        if (g_quiet_far[i] == NULL) return -1;
    }
    return -1;
}

static int quiet_of(const Header* h) {
#if AVRA_SLABS
    if (is_slab(h)) {
        if (g_quiet_bits == NULL) return 0;
        uint64_t at = (uint64_t)((const char*)h - g_slab_base) >> 4;
        return (int)((g_quiet_bits[at >> 6] >> (at & 63)) & 1);
    }
#endif
    return quiet_far_find(h) >= 0;
}

int avra_census_quiet_box(const void* payload) {
    const Header* h = avra_hdr((void*)payload);
    return h != NULL && quiet_of(h);
}

static int quiet_far_put(const Header* h) {
    if (g_quiet_far_n >= QUIET_FAR / 2) return 0;
    uint64_t i = quiet_far_slot(h);
    while (g_quiet_far[i] != NULL) i = (i + 1) & (QUIET_FAR - 1);
    g_quiet_far[i] = h;
    g_quiet_far_n++;
    return 1;
}

// Linear probing's deletion: each later entry of the run moves back into the hole it may fill.
static void quiet_far_drop(int64_t at) {
    uint64_t hole = (uint64_t)at;
    g_quiet_far[hole] = NULL;
    for (uint64_t i = (hole + 1) & (QUIET_FAR - 1); g_quiet_far[i] != NULL; i = (i + 1) & (QUIET_FAR - 1)) {
        uint64_t home = quiet_far_slot(g_quiet_far[i]);
        if (((i - home) & (QUIET_FAR - 1)) >= ((i - hole) & (QUIET_FAR - 1))) {
            g_quiet_far[hole] = g_quiet_far[i];
            g_quiet_far[i] = NULL;
            hole = i;
        }
    }
}

// A box made under the mark, marked quiet; answers whether it could be, and one that could not is
// counted as any box is, and said at the report.
static int quiet_born(const Header* h) {
#if AVRA_SLABS
    if (is_slab(h)) {
        if (g_quiet_bits == NULL) {
            void* r = mmap(NULL, (size_t)(g_slab_end - g_slab_base) / 16 / 8, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
            if (r == MAP_FAILED) { g_quiet_unmarked++; return 0; }
            g_quiet_bits = (uint64_t*)r;
        }
        uint64_t at = (uint64_t)((const char*)h - g_slab_base) >> 4;
        g_quiet_bits[at >> 6] |= (uint64_t)1 << (at & 63);
        g_census_quiet_boxes++;
        return 1;
    }
#endif
    if (!quiet_far_put(h)) { g_quiet_unmarked++; return 0; }
    g_census_quiet_boxes++;
    return 1;
}

// A box's mark ends with it; answers whether it was quiet.
static int quiet_died(const Header* h) {
#if AVRA_SLABS
    if (is_slab(h)) {
        if (g_quiet_bits == NULL) return 0;
        uint64_t at = (uint64_t)((const char*)h - g_slab_base) >> 4;
        uint64_t bit = (uint64_t)1 << (at & 63);
        if (!(g_quiet_bits[at >> 6] & bit)) return 0;
        g_quiet_bits[at >> 6] &= ~bit;
        g_census_quiet_boxes--;
        return 1;
    }
#endif
    int64_t at = quiet_far_find(h);
    if (at < 0) return 0;
    quiet_far_drop(at);
    g_quiet_far_n--;
    g_census_quiet_boxes--;
    return 1;
}

// A box made from `from` is quiet when `from` is: the mark is held open while it is made.
static int quiet_inherited(const void* from) {
    int held = g_census_quiet_boxes > 0 && avra_census_quiet_box(from);
    g_census_quiet_depth += held;
    return held;
}

static void quiet_restored(int held) { g_census_quiet_depth -= held; }

// Whether bytes moved for `box` reach the report: never a quiet box's, never under the mark.
static int quiet_bytes(const void* box) {
    return g_census_quiet_depth > 0 || (box != NULL && g_census_quiet_boxes > 0 && quiet_of((const Header*)box - 1));
}
#endif

// Whether bytes moved for `owner` stay out of the report; never, without the census.
static inline int bytes_quiet(const void* owner) {
#ifdef AVRA_CENSUS
    return quiet_bytes(owner);
#else
    (void)owner;
    return 0;
#endif
}

// The quiet mark opened (`on` 1) or closed (`on` 0); marks nest. A runtime without the census has
// no counts to keep quiet.
void avra_census_quiet(int64_t on) {
#ifdef AVRA_CENSUS
    g_census_quiet_depth += on ? 1 : -1;
    if (g_census_quiet_depth < 0) { g_census_quiet_depth = 0; g_quiet_unbalanced++; }
#else
    (void)on;
#endif
}

// THE MORTAL LEDGER: every byte a box or buffer holds that a normal
// release path would eventually free. What a `once` cache holds never
// reaches that path again by design, so the leak line reads the ledger
// less what every cached key and answer holds at the end
// (`avra_mem_owed`) — a STATIC aggregate (a const's, baked by the
// backend at compile time) never touches this ledger to begin with.
// This is what lets a leak check read the ledger against zero without
// a cache or a compile-time constant reading as one.
static int64_t g_mortal_live = 0;

// The report's own tables, kept only while it is on; `owner` is the box the bytes are held for.
__attribute__((noinline, cold))
static void acc_note(int k, int64_t bytes, const void* owner) {
    CENSUS(if (quiet_bytes(owner)) return);
    (void)owner;
    g_acc_live[k] += bytes;
    g_acc_total_live += bytes;
    if (g_acc_live[k] > g_acc_peak[k]) g_acc_peak[k] = g_acc_live[k];
    if (g_acc_total_live > g_acc_total_peak) g_acc_total_peak = g_acc_total_live;
    if (__builtin_expect(g_dump_at > 0 && g_acc_total_live > g_dump_at, 0)) {
        g_dump_at = 0;
        avra_say("mem: AVRA_MEM_DUMP_AT crossed — the report follows and the process ends (3)\n");
        exit(3); // LICENSED traps.defect: the accounting found a box it did not count
    }
}

static inline void acc_add(int k, int64_t bytes, const void* owner) {
    g_live_bytes += bytes;
    g_mortal_live += bytes;
    if (__builtin_expect(accounting(), 0)) acc_note(k, bytes, owner);
}

static int acc_kind_of(int32_t kind);

// A box's bytes moved: its kind's category is read only for the report.
// Immortal and static kinds (negative) never reach `box_free`, so they
// are excluded from the mortal ledger at the same test that already
// excludes them from retain/release (`kind < 0`) — a `once` answer's
// OWN box is minted mortal and counted here; what a cache holds is
// credited at the end (`avra_mem_owed`).
static inline void acc_box(int32_t kind, int64_t bytes, const void* owner) {
    g_live_bytes += bytes;
    if (kind >= 0) g_mortal_live += bytes;
    if (__builtin_expect(accounting(), 0)) acc_note(acc_kind_of(kind), bytes, owner);
}

// EVERY KIND NAMED, so a new one is visible here rather than filed
// under whatever the chain ended in. C cannot demand exhaustiveness,
// so the arms are the record: an immortal string is still a STRING,
// and only a genuine record falls through.
static int acc_kind_of(int32_t kind) {
    switch (kind) {
        case KIND_ARRAY:  return ACC_LIST;
        case KIND_MAP:    return ACC_MAP;
        case KIND_STR:    return ACC_STR;
        case KIND_BYTES:  return ACC_BYTES;
        case KIND_HANDLE: return ACC_HANDLE;
        case KIND_STATIC: return ACC_STR;
        case KIND_PLAIN:  return ACC_RECORD;
        case KIND_DEAD:   return ACC_RECORD;
        default:          return ACC_RECORD;
    }
}

static size_t class_of(size_t bytes) {
    size_t cls = (bytes + CLASS_BYTES - 1) / CLASS_BYTES;
    return cls < CLASSES ? cls : 0;
}

#ifdef AVRA_CENSUS
// THE DEATH CENSUS (AVRA_CENSUS_DEATHS=1): every box that dies, by kind and size; each release
// cascade by how many boxes it frees and the site that released its root; and, for a box a slab
// holds, its life in allocations and the pair of sites that made it and released its cascade's root
// — read offline, by symbol, a box made and dying in one fn. A slab block's birth is stamped in a side
// table over the slabs' range, one word per 16 bytes, reserved and filled by touch.
static int g_deaths_on = 0;
__attribute__((unused)) static uint64_t* g_births = NULL;
static uint32_t g_clock = 0;
static void* g_mint_site_of[1 << 20];
static Site g_mint_ids[SITES];
static int64_t g_mint_slots = 0;
static int64_t g_mint_count = 0;
#define DEATH_KINDS 6
static int64_t g_death_n[DEATH_KINDS][SIZE_ROWS];
static int64_t g_death_b[DEATH_KINDS][SIZE_ROWS];
static int64_t g_life_n[34];
static int g_dying = 0;
static int64_t g_cascade_boxes = 0;
static void* g_cascade_site = NULL;
static int64_t g_cascade_n[34];
static int64_t g_cascade_b[34];
static Site g_big_cascades[SITES];
static int64_t g_big_slots = 0;
static int64_t g_empty_list_deaths = 0, g_list_deaths = 0;
// Dying lists by their length (log2) and whether any cell is owned: the scan a death walks.
static int64_t g_dead_len_n[2][34];
static int64_t g_dead_len_cells[2][34];
static int64_t g_dead_laid[2];

static int log2_row(uint64_t v);

static void list_death_noted(AvraArray* a) {
    int owned = 0;
    for (int64_t i = 0; i < a->len; i++) if (avra_mark_at(a, i) & MARK_OWNED) { owned = 1; break; }
    int row = log2_row((uint64_t)a->len + 1);
    g_dead_len_n[owned][row]++;
    g_dead_len_cells[owned][row] += a->len;
    g_dead_laid[a->data == (int64_t*)(a + 1)]++;
}
#define PAIRS (1 << 21)
static Pair g_pairs[PAIRS];
static int64_t g_pair_slots = 0;

static int log2_row(uint64_t v) { int r = 0; while (v > 1 && r < 33) { v >>= 1; r++; } return r; }

__attribute__((unused)) static uint32_t mint_id(void* site) {
    Site* s = site_in(g_mint_ids, &g_mint_slots, site);
    if (s == NULL) return 0;
    if (s->count == 0) {
        if (g_mint_count + 1 >= (1 << 20)) return 0;
        s->count = ++g_mint_count;
        g_mint_site_of[s->count] = site;
    }
    return (uint32_t)s->count;
}

static void death_born(Header* h) {
    g_clock++;
#if !AVRA_SLABS
    (void)h;
    return;
#else
    if (!g_deaths_on || !is_slab(h)) return;
    if (g_births == NULL) {
        void* r = mmap(NULL, (size_t)(g_slab_end - g_slab_base) / 16 * sizeof(uint64_t), PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
        if (r == MAP_FAILED) { g_deaths_on = 0; return; }
        g_births = (uint64_t*)r;
    }
    g_births[((char*)h - g_slab_base) >> 4] = ((uint64_t)g_clock << 32) | mint_id(g_last_made_site);
#endif
}

static void pair_in(Pair* table, int64_t size, int64_t* slots, void* made, void* dropped, int64_t bytes) {
    uint64_t k = ((uint64_t)(uintptr_t)made * 0x9E3779B97F4A7C15ull) ^ (uint64_t)(uintptr_t)dropped;
    uint64_t i = (k >> 11) & (uint64_t)(size - 1);
    for (int step = 0; step < 64; step++) {
        Pair* p = &table[i];
        if (p->n && p->made == made && p->dropped == dropped) { p->n++; p->bytes += bytes; return; }
        if (p->n == 0) {
            if (*slots >= size / 2) return;
            p->made = made; p->dropped = dropped; p->n = 1; p->bytes = bytes; (*slots)++;
            return;
        }
        i = (i + 1) & (uint64_t)(size - 1);
    }
}

__attribute__((unused)) static void pair_noted(void* made, void* dropped, int64_t bytes) {
    pair_in(g_pairs, PAIRS, &g_pair_slots, made, dropped, bytes);
}

// Every pair a table holds, as `<label>: <first site> <second site> <count> <bytes>`, unslid.
static void report_pairs(const char* label, Pair* table, int64_t size, intptr_t slide) {
    for (int64_t i = 0; i < size; i++) {
        Pair* p = &table[i];
        if (p->n == 0) continue;
        avra_say("%s: %p %p %lld %lld\n", label, p->made ? (void*)((char*)p->made - slide) : NULL,
                p->dropped ? (void*)((char*)p->dropped - slide) : NULL, (long long)p->n, (long long)p->bytes);
    }
}

static void death_noted(Header* h, int64_t block) {
    if (!g_deaths_on) return;
    int k = avra_kind(h);
    int kind = k >= 0 && k <= 4 ? k : 5;
    int row = size_row(block);
    g_death_n[kind][row]++;
    g_death_b[kind][row] += block;
    g_cascade_boxes++;
    g_freed_at = g_cascade_site;
    g_freed_row = size_row(block);
#if AVRA_SLABS
    if (!is_slab(h) || g_births == NULL) return;
    uint64_t* at = &g_births[((char*)h - g_slab_base) >> 4];
    uint64_t born = *at;
    *at = 0;
    if (born == 0) return;
    g_life_n[log2_row((uint64_t)(g_clock - (uint32_t)(born >> 32)) + 1)]++;
    pair_noted(g_mint_site_of[born & 0xFFFFFFFFu], g_dying ? g_cascade_site : NULL, block);
#endif
}

static void cascade_opened(void* site) {
    if (!g_deaths_on || g_dying++ > 0) return;
    g_cascade_boxes = 0;
    g_cascade_site = site;
}

static void cascade_closed(void) {
    if (!g_deaths_on || --g_dying > 0) return;
    int row = log2_row((uint64_t)g_cascade_boxes);
    g_cascade_n[row]++;
    g_cascade_b[row] += g_cascade_boxes;
    if (g_cascade_boxes >= 1024) {
        Site* s = site_in(g_big_cascades, &g_big_slots, g_cascade_site);
        if (s) { s->made += g_cascade_boxes; s->count++; }
    }
}

static void report_deaths(intptr_t slide) {
    if (!g_deaths_on) return;
    static const char* kinds[DEATH_KINDS] = {"record/enum", "list", "map", "text", "bytes", "other"};
    for (int k = 0; k < DEATH_KINDS; k++)
        for (int row = 0; row < SIZE_ROWS; row++) {
            if (g_death_n[k][row] == 0) continue;
            int64_t top = row <= 64 ? (int64_t)row * 16 : (int64_t)2048 << (row - 65);
            avra_say("death: kind %s up to %lld B: %lld boxes, %lld B\n", kinds[k], (long long)top,
                    (long long)g_death_n[k][row], (long long)g_death_b[k][row]);
        }
    avra_say("death: lists %lld, of them never written (no cells) %lld\n", (long long)g_list_deaths, (long long)g_empty_list_deaths);
    avra_say("death: lists with cells laid in the box %lld, in a buffer of their own %lld\n", (long long)g_dead_laid[1], (long long)g_dead_laid[0]);
    for (int o = 0; o < 2; o++) for (int r = 0; r < 34; r++) if (g_dead_len_n[o][r])
        avra_say("deadlist: %s length %lld..%lld: %lld lists, %lld cells\n", o ? "some owned" : "none owned",
                ((long long)1 << r) - 1, ((long long)2 << r) - 2, (long long)g_dead_len_n[o][r], (long long)g_dead_len_cells[o][r]);
    for (int r = 0; r < 34; r++) if (g_cascade_n[r])
        avra_say("cascade: %lld..%lld boxes: %lld cascades, %lld boxes\n", (long long)1 << r, ((long long)2 << r) - 1,
                (long long)g_cascade_n[r], (long long)g_cascade_b[r]);
    for (int r = 0; r < 34; r++) if (g_life_n[r])
        avra_say("life: %lld..%lld allocations: %lld boxes\n", (long long)1 << r, ((long long)2 << r) - 1, (long long)g_life_n[r]);
    report_labelled_sites("bigcascade", g_big_cascades, 200, slide);
    Pair* rows = malloc(sizeof(Pair) * (size_t)(g_pair_slots + 1));
    if (!rows) return;
    int64_t n = 0;
    for (int64_t i = 0; i < PAIRS; i++) if (g_pairs[i].n) rows[n++] = g_pairs[i];
    for (int64_t i = 0; i < n; i++)
        avra_say("pair: %p %p %lld %lld\n", rows[i].made ? (void*)((char*)rows[i].made - slide) : NULL,
                rows[i].dropped ? (void*)((char*)rows[i].dropped - slide) : NULL, (long long)rows[i].n, (long long)rows[i].bytes);
    free(rows);
}
#endif

// A fresh box of `size` payload bytes, refcount 1.
#ifdef AVRA_CENSUS
__attribute__((noinline))
#endif
static void* box_alloc(size_t size, int32_t kind) {
    size_t bytes = size > 0 ? size : 1;
    size_t cls = class_of(bytes);
#if AVRA_SLABS
    Header* h = (Header*)(cls ? slab_alloc(sizeof(Header) + cls * CLASS_BYTES) : fresh(sizeof(Header) + bytes));
#else
    Header* h = cls ? g_free[cls] : NULL;
    if (h) {
        g_free[cls] = *(Header**)(h + 1);
        g_free_len[cls]--;
    } else {
        h = (Header*)fresh(sizeof(Header) + (cls ? cls * CLASS_BYTES : bytes));
    }
#endif
    h->tag = AVRA_TAG;
    h->kind_word = (int32_t)((uint32_t)kind & 0xFFu);
    h->rc = 1;
    h->len = (uint32_t)bytes;
#ifdef AVRA_CENSUS
    int quiet = g_census_quiet_depth > 0 && quiet_born(h);
    if (!quiet) {
        g_boxes_made++;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wframe-address"
        note_made(__builtin_return_address(1), __builtin_return_address(2), (int64_t)(sizeof(Header) + bytes));
#pragma clang diagnostic pop
        g_made_by_kind[acc_kind_of(kind)]++;
    }
#endif
    acc_box(kind, (int64_t)(sizeof(Header) + bytes), h + 1);
    CENSUS(if (!quiet) death_born(h));
    return (void*)(h + 1);
}

// A box of `n` payload bytes plus a terminator, its LENGTH in the
// header. The caller names the kind it means — no translation, so a
// new sized kind is one call and not a guess. Every kind made here
// allocates n+1 and must therefore join `box_bytes`'s `+1` arm.
static char* sized_box(size_t n, int32_t kind) {
    char* buf = (char*)box_alloc(n + 1, kind);
    ((Header*)buf - 1)->len = (uint32_t)n;
    return buf;
}

// A string's length in O(1) — the header's, or measured when the
// text is not a box. A ZERO LENGTH IS A LENGTH: distrusting it sent
// an EMPTY box to `strlen`, which discarded its header and answered
// from a terminator instead. That was right only because every text
// box is minted at n+1 with `buf[n]` written — a CONVENTION OF THE
// CALLERS, not a property of this function, and a live bug the day
// a box is allocated at exactly n, which is what a `Bytes` value is.
static size_t str_len(const char* s) {
    Header* h = hdr((void*)s);
    return h ? (size_t)h->len : strlen(s);
}

// The tag goes before the memory does: a stale release of a freed
// box then reads "not mine" instead of a count that is no longer
// anyone's.
// The ALLOCATION size of a box, which is what its size class is filed
// under. EVERY kind `sized_box` makes allocates n+1 and stores n, so
// every one of them is listed here — a new sized kind belongs in both
// places or in neither. C cannot demand that, so the arms are the
// record. KIND_STATIC was missing and under-reported by one: harmless
// only because a static box is immortal and `box_free` never sees
// one, which is safety by immortality rather than by arithmetic.
static size_t box_bytes(Header* h) {
    switch (avra_kind(h)) {
        case KIND_STR:
        case KIND_BYTES:
        case KIND_STATIC: return (size_t)h->len + 1;
        default:          return (size_t)h->len;
    }
}

static void box_free(void* p) {
    Header* h = (Header*)p - 1;
    size_t bytes = box_bytes(h);
    size_t cls = class_of(bytes);
    acc_box(avra_kind(h), -(int64_t)(sizeof(Header) + bytes), p);
    CENSUS(if (!quiet_died(h) && g_census_quiet_depth == 0) death_noted(h, (int64_t)(sizeof(Header) + bytes)));
    h->tag = 0;
#if AVRA_SLABS
    (void)cls;
    if (is_slab(h)) slab_free(h); else mem_freed(h);
#else
    if (cls && g_free_len[cls] < LIST_LIMIT) {
        *(Header**)(h + 1) = g_free[cls];
        g_free[cls] = h;
        g_free_len[cls]++;
    } else {
        mem_freed(h);
    }
#endif
}

// An IMMORTAL copy of `s`: retain and release leave it alone. What
// every text the runtime answers without owning becomes — a
// keyword, an argument, the environment's word.
static const char* str_static(const char* s) {
    size_t n = strlen(s);
    char* buf = sized_box(n, KIND_STATIC);
    memcpy(buf, s, n + 1);
    return buf;
}

// An immutable value answered as ITSELF: one more reference, owned
// by the caller, to the same box.
static const char* shared(const char* p);

// The guard's event log: every retain and release of every box,
// with the caller's address, so a double release can show its own
// history. Debug-only, and BOUNDED: past the budget the log stops
// and the report says so — a guarded run of a large program must
// not take the machine with it.
typedef struct { void* ptr; int delta; void* at; int64_t rc; } RcEvent;
static RcEvent* g_log = NULL;
static size_t g_log_len = 0;
static size_t g_log_cap = 0;
// the guard's log budget, in events; AVRA_RC_LOG_BUDGET overrides it
static size_t g_log_budget = (size_t)1 << 23;
#define RC_LOG_BUDGET g_log_budget

static void rc_note(void* p, int delta, void* at, int64_t rc) {
    if (g_log_len == RC_LOG_BUDGET) return;
    if (g_log_len == g_log_cap) {
        g_log_cap = g_log_cap ? g_log_cap * 2 : 1 << 16;
        g_log = (RcEvent*)realloc(g_log, g_log_cap * sizeof(RcEvent));
    }
    g_log[g_log_len].ptr = p;
    g_log[g_log_len].delta = delta;
    g_log[g_log_len].at = at;
    g_log[g_log_len].rc = rc;
    g_log_len++;
}

static void rc_history(void* p) {
    if (g_log_len == RC_LOG_BUDGET) fputs("    (history truncated at the log's budget)\n", stderr);
    for (size_t i = 0; i < g_log_len; i++) {
        if (g_log[i].ptr == p) {
            intptr_t sl = image_slide();
            avra_say("    %s from 0x%llx -> rc %lld\n",
                    g_log[i].delta > 0 ? "retain" : "release", (unsigned long long)((uintptr_t)g_log[i].at - (uintptr_t)sl), (long long)g_log[i].rc);
        }
    }
}

static void array_reclaim(void* p);
static void array_poison(void* p);
static void map_reclaim(void* p);
static void guard_kept(void* p, Header* h);
static inline int64_t index_bytes(AvraMap* m);
static void* box_clone(void* p);

// DEBUG GUARD (AVRA_RC_GUARD=1): a box that reaches rc 0 is KEPT,
// marked dead, so the next read of it traps at the site that used
// it rather than somewhere later.
#if AVRA_INSTRUMENTS
int avra_rc_guard_on = 0;

// THE GUARD IS READ ONCE, AT LOAD. Retain and release are the two
// hottest functions in the compiler, and a lazy `if (g_guard < 0)`
// inside them carries getenv's register pressure into the fast
// path — clang then sets up a 64-byte frame before the increment.
// Settling it here keeps that path a load, an add and a store.
__attribute__((constructor))
static void rc_guard_init(void) {
    avra_rc_guard_on = avra_set_rc_guard();
    const char* budget = getenv(AVRA_SET_RC_LOG_BUDGET);
    if (budget) g_log_budget = (size_t)avra_number(budget, 10);
    const char* nth = getenv("AVRA_MEM_NTH");
    if (nth) g_sample_nth = (int64_t)avra_number(nth, 10);
}
#else
// The word a program's inlined leaves read (the compiler carries them built with instruments):
// here it is always off.
const int avra_rc_guard_off __asm__(AVRA_LABEL(avra_rc_guard_on)) = 0;
#endif
static void* g_chain[64];
static int g_chain_len = 0;

// An array box's cell count, for the guard's report; -1 when the
// pointer is not an array this runtime owns.
static int64_t guard_len(void* p);

static inline int rc_guarded(void) { return avra_rc_guard_on; }

// Whether the framed storage `h` holds a box still alive: headed and not dead.
static int framed_alive(const Header* h) { return h->tag == AVRA_TAG && avra_kind(h) != KIND_DEAD; }

// A framed box still alive where its storage is done with — its frame ended, or its maker lays another there: a
// count that outlives the frame, which the guard refuses at the frame `site` names.
__attribute__((noinline, cold))
static void framed_outlived(Header* h, const char* when, void* site) {
    if (!framed_alive(h)) return;
    avra_say("avra: a framed box %p is still held (rc %d) when %s, in the fn at %p\n", (void*)(h + 1), h->rc, when, site);
    rc_history(h + 1);
    abort(); // LICENSED traps.defect: AVRA_RC_GUARD found a framed box held past its frame
}

void avra_rc_dead_check(void* p, const char* what) {
    if (!rc_guarded()) return;
    Header* h = hdr(p);
    if (h && avra_kind(h) == KIND_DEAD) {
        avra_say("avra: %s read a RELEASED box %p\n", what, p);
        abort();
    }
}

__attribute__((noinline, cold))
void avra_retain_noted(void* p, Header* h) {
    h->rc++;
    rc_note(p, 1, AVRA_CALLER(), h->rc);
}


// The guard's release: the box is kept and marked dead, its cells
// poisoned; a second release of a dead box reports its history.
__attribute__((noinline, cold))
void avra_release_guarded(void* p, Header* h) {
    if (avra_kind(h) == KIND_DEAD) {
        avra_say("avra: released an already-dead box %p (len %lld)\n", p, (long long)guard_len(p));
        avra_say("  this one from %p\n", AVRA_CALLER());
        rc_history(p);
        for (int k = g_chain_len - 1; k >= 0; k--) {
            avra_say("  reclaiming %p (len %lld)\n", g_chain[k], (long long)guard_len(g_chain[k]));
        }
        abort(); // LICENSED traps.defect: AVRA_RC_GUARD found a freed box released
    }
    if (avra_kind(h) < 0) return;
    h->rc--;
    rc_note(p, -1, AVRA_CALLER(), h->rc);
    if (h->rc > 0) return;
    int32_t kind = avra_kind(h);
    if (kind == KIND_HANDLE) avra_handle_hook_closing(p); // LICENSED calls.no_unwind: the hook is the runtime's own C
    guard_kept(p, h);
    if (kind == KIND_ARRAY) {
        int pushed = g_chain_len < 64;
        if (pushed) { g_chain[g_chain_len] = p; g_chain_len++; }
        array_poison(p);
        if (pushed) g_chain_len--;
    } else if (kind == KIND_MAP) {
        avra_rc_release(((AvraMap*)p)->keys);
        avra_rc_release(((AvraMap*)p)->vals);
    }
}

__attribute__((noinline))
void avra_release_dead(void* p, int32_t kind) {
    CENSUS(int loud = !avra_census_quieted(p));
    CENSUS(if (loud) cascade_opened(__builtin_return_address(0)));
    if (kind == KIND_ARRAY) {
        array_reclaim(p);
    } else if (kind == KIND_MAP) {
        map_reclaim(p);
    } else if (kind == KIND_HANDLE) {
        avra_handle_hook_died(p); // LICENSED calls.no_unwind: the hook is the runtime's own C
    } else {
        box_free(p);
    }
    CENSUS(if (loud) cascade_closed());
}


// ── Reuse in place ──────────────────────────────────────────────
// A `_reusing` twin CONSUMES its first seat: the compiler hands it a
// reference it owns and never reads again. A box that reference holds
// ALONE is written in place and answered; a shared or immortal one is
// left to its other holders, a fresh answer is made, and the handed
// reference is released. The compiler decides when a value may be
// handed over; the count decides whether the box may be written.

static const char* shared(const char* p) {
    avra_rc_retain((void*)p);
    return p;
}

// A text or octet box the handed reference holds alone.
static inline int sole_sized(const char* p) {
    Header* h = hdr((void*)p);
    return h && (avra_kind(h) == KIND_STR || avra_kind(h) == KIND_BYTES) && h->rc == 1;
}

static size_t block_size(Header* h) {
    if (is_slab(h)) return slab_block(h);
#ifdef __APPLE__
    return malloc_size(h);
#else
    return malloc_usable_size(h);
#endif
}

// The content bytes a sized box can hold, its NUL's byte spared. A
// classed box holds its class; a bigger one what its block holds. The
// class is read from the LENGTH, so a box shrunk in place answers the
// smaller class — cheap, and an UNDER-report only, never over: the
// slow path in `sized_moved` asks the block itself before it moves
// anything, so this stays the fast check every append pays.
static size_t sized_capacity(Header* h) {
    size_t cls = class_of((size_t)h->len + 1);
    if (cls) return cls * CLASS_BYTES - 1;
    return block_size(h) - sizeof(Header) - 1;
}

// Whether a sized box can hold `need` content bytes without moving:
// its block has the room, and the class its new length files under
// when freed is no bigger than the block.
static int in_place_fits(Header* h, size_t need) {
    size_t payload = block_size(h) - sizeof(Header);
    size_t cls = class_of(need + 1);
    return need + 1 <= payload && (cls == 0 || cls * CLASS_BYTES <= payload);
}

// A sized box's length moved to `n`, its terminator written.
// Accounting follows the LENGTH, as `box_free` does.
static void sized_resized(Header* h, size_t n) {
    acc_box(avra_kind(h), (int64_t)n - (int64_t)h->len, h + 1);
    h->len = (uint32_t)n;
    ((char*)(h + 1))[n] = '\0';
}

// A sole sized box grown to hold `need` content bytes: in place when
// its block has room, else moved to one with room to double into.
// Answers where the content lives now; the first `len` bytes carry.
__attribute__((noinline))
static char* sized_moved(char* p, size_t need) {
    Header* h = (Header*)p - 1;
    // The CLASS check that sent us here reads the LENGTH, which
    // truncation can shrink well under the block's real size — ask
    // the allocator once, here on the already-slow path, rather than
    // on every append's fast check, before paying for a move the
    // block never needed. `box_free` files a box by its LENGTH's
    // class, so growing in place is sound only while that class
    // still fits the block: an allocator may round a block past its
    // class (glibc does, by 8), and a box grown into that slack would
    // be handed out later as a bigger class than its block holds.
    if (!rc_guarded() && in_place_fits(h, need)) return p;
    size_t n = h->len;
    size_t room = need < 2 * n ? 2 * n : need;
    if (room + 1 <= CLASS_MAX || class_of(n + 1) != 0 || rc_guarded()) {
        // a classed box moves to a fresh one; under the guard every move
        // is fresh, and the old box is kept, marked dead and poisoned, so
        // a stale reader finds garbage rather than the text it expected
        CENSUS(int held = quiet_inherited(p));
        char* out = (char*)box_alloc(room + 1, avra_kind(h));
        CENSUS(quiet_restored(held));
        Header* oh = (Header*)out - 1;
        acc_box(avra_kind(oh), -(int64_t)(room - n), out);
        oh->len = (uint32_t)n;
        memcpy(out, p, n);
        if (rc_guarded()) {
            guard_kept(p, h);
            memset(p, 0xDD, n);
        } else {
            box_free(p);
        }
        return out;
    }
    mem_ceiling_check((int64_t)(sizeof(Header) + room + 1));
    CENSUS(int was = quiet_died(h));
    Header* moved = (Header*)realloc(h, sizeof(Header) + room + 1);
    if (moved == NULL) avra_trap(WORDS("out of memory growing a value in place"));
    CENSUS(if (was) quiet_born(moved));
    return (char*)(moved + 1);
}

static char* sized_grown(char* p, size_t need) {
    if (need >= UINT32_MAX) avra_trap(WORDS("a value is longer than its header can carry"));
    Header* h = (Header*)p - 1;
    char* out = need <= sized_capacity(h) ? p : sized_moved(p, need);
    sized_resized((Header*)out - 1, need);
    return out;
}

// `a` with `b` appended, `a` consumed.
static const char* appended(const char* a, const char* b, size_t m) {
    size_t n = ((Header*)a - 1)->len;
    char* out = sized_grown((char*)a, n + m);
    memcpy(out + n, b, m);
    return out;
}

static const char* str_owned(const char* s, size_t n);

// ── Guarded runs ────────────────────────────────────────────────

// A CATCH POINT PER OPEN RUN, kept by the task that opened it: a trap
// jumps only to a point its own task opened, since a jump across stacks is
// undefined. Points on one chain, innermost first; a run closes its own
// wherever it stands, so tasks that interleave never close each other's.
typedef struct Guard {
    jmp_buf at;
    int64_t task;
    struct Guard* up;
    // a trap this run caught is unwinding toward it: a trap raised by a
    // deferred call meanwhile has no frame left to be caught by
    int unwinding;
#ifndef __wasm__
    // the unwind in flight, owned by the run that started it
    struct _Unwind_Exception exc;
#endif
} Guard;

typedef _Bool (*GuardCode)(void*);

// The open runs, innermost first: read where a cold path asks whether any stands, so a hot one tests one pointer.
struct Guard* avra_guard_chain = NULL;
static char g_guard_text[512];

static void guard_close(Guard* g) {
    for (Guard** at = &avra_guard_chain; *at; at = &(*at)->up) {
        if (*at != g) continue;
        *at = g->up;
        return;
    }
}

#ifndef __wasm__
// THE UNWIND'S STOP: called for each frame the forced unwind reaches, before
// that frame's cleanups run. Frames below the guard's own run theirs and the
// walk goes on; the guard's frame ends it, by a jump to the run's catch point.
static _Unwind_Reason_Code guard_stop(int version, _Unwind_Action actions, _Unwind_Exception_Class cls,
                                      struct _Unwind_Exception* exc, struct _Unwind_Context* ctx, void* arg) {
    (void)version; (void)cls; (void)exc;
    Guard* g = (Guard*)arg;
    if ((actions & _UA_END_OF_STACK) || (uintptr_t)_Unwind_GetCFA(ctx) > (uintptr_t)g) longjmp(g->at, 1);
    return _URC_NO_REASON;
}
#endif

// A trap: the innermost run this task opened takes it, with the words. The
// frames between the trap and the run make their cleanups first (a native
// walk over the unwind tables); where the walk finds no way, the jump is
// direct. A trap raised by a cleanup while its run is unwinding is nobody's to
// catch: it answers the words the process dies with.
static const char* guard_caught(const char* msg) {
    int64_t me = avra_task_id();
    for (Guard* g = avra_guard_chain; g; g = g->up) {
        if (g->task != me) continue;
        if (g->unwinding) {
            static char fatal[600];
            snprintf(fatal, sizeof fatal, "a deferred call trapped while a trap was unwinding: %s", msg);
            return fatal;
        }
        g->unwinding = 1;
        snprintf(g_guard_text, sizeof g_guard_text, "%s", msg);
#ifndef __wasm__
        memset(&g->exc, 0, sizeof g->exc);
        g->exc.exception_class = 0x4156524100000000ULL;
        (void)_Unwind_ForcedUnwind(&g->exc, guard_stop, g);
#endif
        longjmp(g->at, 1);
    }
    return msg;
}

__attribute__((noinline, cold))
int avra_trap_unwinding(void) {
    int64_t me = avra_task_id();
    for (Guard* g = avra_guard_chain; g; g = g->up) {
        if (g->task == me) return g->unwinding;
    }
    return 0;
}

static void ctx_restored(void* frame);

int64_t avra_guard_run(void* body) {
    Guard g;
    g.unwinding = 0;
    g.task = avra_task_id();
    g.up = avra_guard_chain;
    avra_guard_chain = &g;
    // The frame the guard is entered under, put back where it catches: a
    // trap leaves no block's end to hand it back.
    void* frame = avra_task_local->slot[AVRA_SLOT_CTX];
    avra_rc_retain(frame);
    if (setjmp(g.at) != 0) {
        guard_close(&g);
        ctx_restored(frame);
        avra_rc_release(frame);
        return 1;
    }
    (void)((GuardCode)(uintptr_t)((AvraArray*)body)->data[0])(body); // LICENSED calls.no_unwind: a trap the body raises is caught here
    guard_close(&g);
    avra_rc_release(frame);
    return 0;
}

const char* avra_guard_words(void) { return str_owned(g_guard_text, strlen(g_guard_text)); }

// ── The trap contract ───────────────────────────────────────────

// THE CASE IN FLIGHT. A suite runs in one process, so a trap kills
// every case after it — this is how the wreck names which one it
// was running when it died. Every process a case starts is told it
// too (`AVRA_CASE`), so what a child leaves is filed under its case.
const char* avra_case_label = NULL;


const char* avra_case_now(void) {
    return avra_case_label;
}

// A TRAP IS A WRECK, not a verdict: status 2 keeps it distinct from
// the 1 a program leaves when it merely disagrees with its input.
// The program's own lines come first: stdout is block-buffered into a
// pipe, so without the flush a trap's words land AHEAD of lines printed
// before it, in exactly the logs a reader reads after a wreck.
// The schedule the case in flight runs under, or -1: a trap names it
// with the number that replays it. In path mode `avra_case_path` holds
// the order instead, spelled so a trap replays it.
int64_t avra_case_schedule = -1;
char avra_case_path[128] = {0};

// Under AVRA_TRAP_TRACE, the stack a trap stood on, one frame a line, to stderr.
static void trap_traced(void) {
#ifndef __wasm__
    if (!avra_set_trap_trace()) return;
    void* frames[64];
    backtrace_symbols_fd(frames, backtrace(frames, 64), 2);
#endif
}

void avra_trap(const char* msg) {
    msg = guard_caught(msg);
    fflush(stdout);
    if (avra_case_label) {
        fputs("avra: while running ", stderr);
        fputs(avra_case_label, stderr);
        if (avra_case_schedule >= 0) {
            if (avra_case_path[0]) fprintf(stderr, " under path %s — " AVRA_SET_SCHED_PATH "=%s replays it", avra_case_path, avra_case_path);
            else fprintf(stderr, " under schedule %lld — " AVRA_SET_SCHED_SEED "=%lld replays it", (long long)avra_case_schedule, (long long)avra_case_schedule);
        }
        fputc('\n', stderr);
    }
    fputs("avra: ", stderr);
    fputs(msg, stderr);
    fputc('\n', stderr);
    trap_traced();
    exit(2);
}

// ── Printing ────────────────────────────────────────────────────

/* A LINE IS AS LONG AS ITS HEADER SAYS. `fputs` stops at the first
   NUL, so a line holding one was printed truncated with nothing said —
   and the seam's trap does not govern this seat, because writing bytes
   RESOLVES nothing and a correct answer exists: write all of them.
   Making it correct is what lets its row be marked `inert` honestly. */
static void put_line(const char* s) {
    if (s) fwrite(s, 1, str_len(s), stdout);
    fputc('\n', stdout);
    // THE LINE IS ON ITS STREAM WHEN THIS RETURNS: stdout is fully buffered
    // when it is not a terminal, so a live-run flush is what lets a server's
    // line be heard and what keeps a trap from taking the lines before it.
    fflush(stdout);
}

void avra_puts(const char* s) {
    put_line(s);
}

// ── Strings ─────────────────────────────────────────────────────

// Value equality; null equals only null.
// TEXT IS A LENGTH AND BYTES, NEVER A TERMINATOR. A NUL is a
// character like any other — `from_codepoint(0)` mints one with no
// foreign input at all — so a comparison that stops at the first one
// answers about a PREFIX and calls it the whole string. `"ab\0cd"`
// read EQUAL to `"ab"` while `.length` said 5. The length comes
// first: unequal lengths are unequal text in O(1), where `strcmp`
// scanned to the first difference.
int64_t avra_streq(const char* a, const char* b) {
#ifdef AVRA_CENSUS
    int loud = !avra_census_quieted(a) && !avra_census_quieted(b);
    if (loud) g_streqs++;
    if (loud && g_sites_census) {
        Site* s = site_in(g_streq_sites, &g_streq_slots, AVRA_CALLER());
        if (s) s->made++;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wframe-address"
        pair_in(g_streq_pairs, SITE_PAIRS, &g_streq_pair_slots, AVRA_CALLER(), __builtin_return_address(1), 0);
#pragma clang diagnostic pop
    }
#endif
    // one box is one text: a literal compared at its own call site is
    // the same static box every time
    if (a == b) return 1;
    if (a == NULL || b == NULL) return 0;
    size_t la = str_len(a);
    return la == str_len(b) && memcmp(a, b, la) == 0;
}

// An int's decimal text — what `${n}` interpolates and `print`
// shows. Owned.
// `/` and `%` by zero: the interpreter REFUSES, so the native
// binary must too. LLVM's sdiv/srem by zero is undefined behaviour —
// left raw it printed an answer and exited 0, which is a silently
// wrong program.
// Division by -1 is negation, which WRAPS on the smallest int as `-`
// does; C leaves that one quotient undefined, so it is spelled.
int64_t avra_int_div(int64_t a, int64_t b) {
    if (b == 0) { avra_trap(WORDS("division by zero")); }
    if (b == -1) { return (int64_t)((uint64_t)0 - (uint64_t)a); }
    return a / b;
}

/* THE BITWISE SIX. The four unguarded ones exist for the EVALUATOR,
   which is Avra and reaches the machine only through C; the native
   backend emits LLVM instructions for them and never calls these.
   The two SHIFTS are called by both engines, because a shift past the
   width is undefined in C and poison in LLVM, and one guarded body is
   the only way the two engines cannot disagree about where the edge
   is. The words name the LAW, not the mechanism. */
int64_t avra_int_and(int64_t a, int64_t b) { return a & b; }
int64_t avra_int_or(int64_t a, int64_t b)  { return a | b; }
int64_t avra_int_xor(int64_t a, int64_t b) { return a ^ b; }
int64_t avra_int_not(int64_t a)            { return ~a; }



/* WHETHER THE EXACT ANSWER FITS: 1 when `a op b` has no int, 0 when it
   does. `checked_*` answers absence on a 1; one body serves both engines.
   A shift fits when its count is 0..63 and no set bit leaves the word. */
int64_t avra_int_add_overflows(int64_t a, int64_t b) { int64_t r; return __builtin_add_overflow(a, b, &r); }
int64_t avra_int_sub_overflows(int64_t a, int64_t b) { int64_t r; return __builtin_sub_overflow(a, b, &r); }
int64_t avra_int_mul_overflows(int64_t a, int64_t b) { int64_t r; return __builtin_mul_overflow(a, b, &r); }
int64_t avra_int_shl_overflows(int64_t a, int64_t b) {
    if (b < 0 || b >= 64) { return 1; }
    int64_t r = (int64_t)((uint64_t)a << (uint64_t)b);
    return (r >> b) != a;
}

int64_t avra_int_mod(int64_t a, int64_t b) {
    if (b == 0) { avra_trap(WORDS("division by zero")); }
    if (b == -1) { return 0; }
    return a % b;
}

// Formatted first and boxed at its exact length: a box's header
// length is what `box_free` files it by, so it must describe the
// allocation — shrinking it afterwards misfiles the box.
// Digits written backwards from the end of a scratch buffer — the
// magnitude taken as unsigned, so the smallest int has one too.
#define INT_SPELLED_MAX 24

static const char* int_spelled(int64_t v, char digits[INT_SPELLED_MAX], size_t* n) {
    char* end = digits + INT_SPELLED_MAX;
    char* p = end;
    uint64_t m = v < 0 ? (uint64_t)0 - (uint64_t)v : (uint64_t)v;
    do { *--p = (char)('0' + m % 10); m /= 10; } while (m != 0);
    if (v < 0) *--p = '-';
    *n = (size_t)(end - p);
    return p;
}

const char* avra_int_text(int64_t v) {
    char digits[INT_SPELLED_MAX];
    size_t n;
    const char* p = int_spelled(v, digits, &n);
    char* buf = sized_box(n, KIND_STR);
    memcpy(buf, p, n);
    buf[n] = '\0';
    return buf;
}

// TEXT -> INT, the walk `avra_int_text` inverts. `-`? digits, the
// ceiling on both sides, nothing else — no space, no `+`, no
// fraction. Reads the header's LENGTH, never `strlen`: a NUL inside
// is an ordinary byte the digit test refuses on sight, not a place
// the walk stops early and calls the prefix a number.
//
// THE MAGNITUDE ACCUMULATES NEGATIVE, whichever sign the text wears,
// and is negated back only for a positive answer. A POSITIVE walk
// bounded by `9223372036854775807` can never reach
// `-9223372036854775808` without first wrapping past it — the same
// wall the lexer's own token grammar hits, and why that literal has
// no spelling in the language today. Walking negative instead needs
// no wider type: the accumulator's floor is `INT64_MIN` for a `-`
// text and one short of it for a bare one, so a positive answer's
// final negation never overflows either.
static int64_t avra_int_parse_walk(const char* s, int64_t n, int64_t* out) {
    int64_t i = 0;
    int64_t negative = 0;
    if (n > 0 && s[0] == '-') { negative = 1; i = 1; }
    if (i == n) return 0;
    int64_t limit = negative ? (0 - 9223372036854775807 - 1) : (0 - 9223372036854775807);
    int64_t limit_div10 = limit / 10;
    int64_t limit_last = 0 - (limit - limit_div10 * 10);
    int64_t v = 0;
    for (; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c < '0' || c > '9') return 0;
        int64_t d = c - '0';
        if (v < limit_div10 || (v == limit_div10 && d > limit_last)) return 0;
        v = v * 10 - d;
    }
    *out = negative ? v : (0 - v);
    return 1;
}

// Whether `s` is exactly an int, by the walk above.
int64_t avra_str_parses_int(const char* s) {
    int64_t out = 0;
    return avra_int_parse_walk(s, (int64_t)str_len(s), &out);
}

// The int `s` spells — meaningful only where `avra_str_parses_int`
// answered true, so the two must read the SAME bytes: one walk, two
// exported doors onto it.
int64_t avra_str_parsed_int(const char* s) {
    int64_t out = 0;
    avra_int_parse_walk(s, (int64_t)str_len(s), &out);
    return out;
}

// TEXT -> FLOAT: `-`? digits, then `.` digits and an exponent
// (`e`/`E`, a sign, digits) each optional — the spelling `strtod`
// shares with every number format we read, and NOTHING it adds: no
// space, no `+` lead, no `inf`/`nan`, no hex. The walk reads the
// header's length and answers the span it covers, so `strtod` is
// only ever handed text the walk already read whole.
static int64_t avra_float_parse_walk(const char* s, int64_t n) {
    int64_t i = 0;
    if (i < n && s[i] == '-') i++;
    int64_t from = i;
    while (i < n && s[i] >= '0' && s[i] <= '9') i++;
    if (i == from) return 0;
    if (i < n && s[i] == '.') {
        from = ++i;
        while (i < n && s[i] >= '0' && s[i] <= '9') i++;
        if (i == from) return 0;
    }
    if (i < n && (s[i] == 'e' || s[i] == 'E')) {
        i++;
        if (i < n && (s[i] == '+' || s[i] == '-')) i++;
        from = i;
        while (i < n && s[i] >= '0' && s[i] <= '9') i++;
        if (i == from) return 0;
    }
    return i == n;
}

// The double a walked text spells, read from a bounded copy so the
// terminator `strtod` stops at is one this fn wrote.
static double avra_float_parse_read(const char* s, int64_t n) {
    char* t = malloc((size_t)n + 1);
    memcpy(t, s, (size_t)n);
    t[n] = '\0';
    double d = strtod(t, NULL);
    free(t);
    return d;
}

// Whether `s` is exactly a float the type HOLDS: the walk above,
// and finite — past the largest double is absent, never infinity.
// Underflow is kept: the nearest double, as a float literal is.
int64_t avra_str_parses_float(const char* s) {
    int64_t n = (int64_t)str_len(s);
    return avra_float_parse_walk(s, n) && isfinite(avra_float_parse_read(s, n));
}

// The float `s` spells — meaningful only where
// `avra_str_parses_float` answered true.
double avra_str_parsed_float(const char* s) {
    return avra_float_parse_read(s, (int64_t)str_len(s));
}

// A bool's keyword — static, immortal.
const char* avra_bool_text(int64_t b) {
    static const char* words[2] = { NULL, NULL };
    if (words[0] == NULL) { words[0] = str_static("false"); words[1] = str_static("true"); }
    return words[b != 0];
}

// ── Aggregates: int64 slot arrays ───────────────────────────────
// Slots carry every value category: ints and bools directly,
// pointers cast down by the compiler (rt_arg). An array is a box
// of kind 1 — see the memory model note.

// ONE BUFFER holds a list's cells and, after them, its owned marks:
// one allocation per list, not two — and a packed list's buffer is its
// cells alone (`words`). A buffer of a small capacity — one to eight
// exactly (a record's slots, a literal's elements), then sixteen and
// thirty-two — is recycled through a free list per capacity and
// shape; a bigger one is malloc's and grows in place.
#define ARRAY_FIRST 8
// No list holds more cells than this: a capacity past it is a
// corrupted box, and the program stops rather than asking the
// machine for the memory.
#define CELL_CEILING ((int64_t)1 << 31)
#define BUF_SIZES 10
#define BUF_CLASSES (2 * BUF_SIZES)
static void* g_buf_free[BUF_CLASSES];
static int64_t g_buf_free_len[BUF_CLASSES];

static size_t buf_bytes(int64_t cap, int words) {
    return (size_t)cap * (sizeof(int64_t) + (words ? 0 : 1));
}

// A list's own buffer's bytes, at its capacity.
static size_t array_buf_bytes(const AvraArray* a) {
    return buf_bytes(a->cap, avra_packed(a));
}

// The class of a capacity: 0..7 for one to eight, 8 for sixteen, 9
// for thirty-two, the same past BUF_SIZES for a packed buffer; -1 past
// the classes.
static int buf_class(int64_t cap, int words) {
    int at = words ? BUF_SIZES : 0;
    if (cap >= 1 && cap <= 8) return at + (int)cap - 1;
    if (cap == 16) return at + 8;
    if (cap == 32) return at + 9;
    return -1;
}

// A buffer for the list `owner`.
static int64_t* buf_alloc(int64_t cap, int words, const void* owner) {
    size_t bytes = buf_bytes(cap, words);
    acc_add(ACC_BUF, (int64_t)bytes, owner);
    if (g_acc_on > 0 && !bytes_quiet(owner)) acc_buf(cap, (int64_t)bytes, 1);
    COUNTED(owner, g_bufs_made++; note_block((int64_t)bytes));
#if AVRA_SLABS
    if (bytes <= SLAB_MAX) return (int64_t*)slab_alloc(bytes);
    return (int64_t*)fresh(bytes);
#endif
    int cls = buf_class(cap, words);
    if (cls >= 0 && g_buf_free[cls]) {
        int64_t* buf = (int64_t*)g_buf_free[cls];
        g_buf_free[cls] = *(void**)buf;
        g_buf_free_len[cls]--;
        return buf;
    }
    return (int64_t*)fresh(bytes);
}

static void buf_free(int64_t* buf, int64_t cap, int words, const void* owner) {
    acc_add(ACC_BUF, -(int64_t)buf_bytes(cap, words), owner);
    if (g_acc_on > 0 && !bytes_quiet(owner)) acc_buf(cap, -(int64_t)buf_bytes(cap, words), -1);
#if AVRA_SLABS
    if (is_slab(buf)) slab_free(buf); else mem_freed(buf);
    return;
#endif
    int cls = buf_class(cap, words);
    if (cls >= 0 && g_buf_free_len[cls] < LIST_LIMIT) {
        *(void**)buf = g_buf_free[cls];
        g_buf_free[cls] = buf;
        g_buf_free_len[cls]++;
    } else {
        mem_freed(buf);
    }
}

// The marks live after the cells; a packed list has none.
static void array_marks(AvraArray* a, int words) {
    a->marks = words ? NULL : (uint8_t*)(a->data + a->cap);
}

// A mark written into cell `i`. A packed list keeps no marks: a zero
// mark is already what it answers, and any other is a defect — an owned
// or absent cell in a list made for scalars.
__attribute__((noinline, cold, noreturn))
static void packed_marked(void) {
    avra_trap(WORDS("defect: an owned or absent cell written into a packed list")); // LICENSED traps.defect: a packed list is made only for a scalar element
}

static inline void mark_put(AvraArray* a, int64_t i, uint8_t mark) {
    if (__builtin_expect(a->marks != NULL, 1)) a->marks[i] = mark;
    else if (mark != 0) packed_marked();
}

// A box that will hold `n` slots — a record's, a literal's — takes
// a buffer of exactly `n`; `n` of 0 is a builder's box, which grows.
// A LIST'S ONE CONSTRUCTION. `avra_array_new` is `avra_array_sized`
// with no size asked, so the shape is written once and the site is
// handed in — a return address read inside would name this fn, not
// the caller the accounting wants.
static int laid_out(AvraArray* a);

// The bytes a list holds: its box, and its buffer when the cells are
// not laid inside the box.
static int64_t array_bytes(AvraArray* a) {
    int64_t box = (int64_t)(sizeof(Header) + ((Header*)a - 1)->len);
    return laid_out(a) ? box : box + (int64_t)array_buf_bytes(a);
}

__attribute__((noinline, cold))
static void sized_noted(AvraArray* a, void* ra) {
    a->site = g_clone_site ? g_clone_site : ra;
    g_sample_next = a;
    acc_site(a->site, array_bytes(a), 1);
}

// A box is one block — its cells and marks laid right after the
// AvraArray, as static data is — so a record costs one allocation, and
// so does an EMPTY list: it holds no cells until the first push grows
// it out of the box.
// One of `cap` cells, their marks yet to be written.
static inline AvraArray* array_laid(int64_t cap, void* ra, int words) {
    AvraArray* a = (AvraArray*)box_alloc(sizeof(AvraArray) + buf_bytes(cap, words), KIND_ARRAY);
    a->cap = cap;
    a->data = (int64_t*)(a + 1);
    a->len = 0;
    array_marks(a, words);
    a->site = NULL;
    COUNTED(NULL, if (cap == 0) note_empty(g_empty_sites, &g_empty_slots, ra, &g_empty_made));
    if (__builtin_expect(g_acc_on > 0, 0) && !bytes_quiet(a)) sized_noted(a, ra);
    return a;
}

static AvraArray* array_made(int64_t cap, void* ra, int words) {
    AvraArray* a = array_laid(cap, ra, words);
    if (!words) memset(a->marks, 0, (size_t)cap);
    return a;
}

void* avra_array_sized(int64_t n) { return array_made(n < 0 ? 0 : n, AVRA_CALLER(), 0); }

void* avra_array_new(void) { return array_made(0, AVRA_CALLER(), 0); }

// THE PACKED LIST'S CONSTRUCTIONS, for a list of plain scalars: the
// same shapes, with no marks.
void* avra_array_sized_words(int64_t n) { return array_made(n < 0 ? 0 : n, AVRA_CALLER(), 1); }

// A FRAMED BOX: `avra_array_sized`'s box laid in `mem`, storage its maker's frame holds — the header, the AvraArray,
// then `n` cells and their marks, 16-aligned — so making it allocates nothing. It counts, fills and dies as a sized box
// does; only its storage differs: `site` says so, and its death frees none. The backend makes one only where nothing
// that holds it outlives the frame.
void* avra_array_framed(void* mem, int64_t n) {
    Header* h = (Header*)mem;
    if (__builtin_expect(rc_guarded(), 0)) framed_outlived(h, "its storage is laid again", AVRA_CALLER());
    h->tag = AVRA_TAG;
    h->kind_word = KIND_ARRAY;
    h->rc = 1;
    h->len = (uint32_t)(sizeof(AvraArray) + buf_bytes(n, 0));
    AvraArray* a = (AvraArray*)(h + 1);
    a->cap = n;
    a->data = (int64_t*)(a + 1);
    a->len = 0;
    array_marks(a, 0);
    memset(a->marks, 0, (size_t)n);
    a->site = FRAMED_SITE;
    return a;
}

// THE FRAME'S END, for each framed box it holds: under the guard, a box still alive there has a count that outlives
// its storage — a dangling box the next frame overwrites — and that traps, naming the frame that made it.
void avra_frame_left(void* mem) {
    if (__builtin_expect(rc_guarded(), 0)) framed_outlived((Header*)mem, "its frame ended", AVRA_CALLER());
}

void* avra_array_new_words(void) { return array_made(0, AVRA_CALLER(), 1); }

// `n` cells, each the word `w`: a packed list laid out full, its cells
// written by one fill. A count below zero makes the empty list.
void* avra_array_filled_words(int64_t n, int64_t w) {
    if (n < 0) n = 0;
    if (n >= CELL_CEILING) avra_trap(WORDS("a list grew past any possible size — a corrupted box")); // LICENSED traps.defect: no list holds more cells than this
    AvraArray* a = array_made(n, AVRA_CALLER(), 1);
    if (w == 0) memset(a->data, 0, (size_t)n * sizeof(int64_t));
    else for (int64_t i = 0; i < n; i++) a->data[i] = w;
    a->len = n;
    return a;
}

// An empty list with room for `n` cells in a buffer beside its box, so
// `avra_array_fit` can give back the room its cells never took. A count
// below zero makes the empty list.
static void* array_reserved(int64_t n, void* ra, int words) {
    if (n <= 0) return array_made(0, ra, words);
    if (n >= CELL_CEILING) avra_trap(WORDS("a list grew past any possible size — a corrupted box")); // LICENSED traps.defect: no list holds more cells than this
    AvraArray* a = (AvraArray*)box_alloc(sizeof(AvraArray), KIND_ARRAY);
    a->data = buf_alloc(n, words, a);
    a->cap = n;
    a->len = 0;
    array_marks(a, words);
    if (!words) memset(a->marks, 0, (size_t)n);
    a->site = NULL;
    if (__builtin_expect(g_acc_on > 0, 0) && !bytes_quiet(a)) sized_noted(a, ra);
    return a;
}

void* avra_array_reserved(int64_t n) { return array_reserved(n, AVRA_CALLER(), 0); }

void* avra_array_reserved_words(int64_t n) { return array_reserved(n, AVRA_CALLER(), 1); }

// A list holding fewer cells than half its room, its cells moved to a
// buffer of exactly their count and the old one freed; an empty one
// keeps no buffer at all. A list whose cells lie in its box, or one at
// least half full, is left as it is.
void avra_array_fit(void* p) {
    AvraArray* a = (AvraArray*)p;
    if (laid_out(a) || a->len * 2 >= a->cap) return;
    int words = avra_packed(a);
    int64_t before = a->site ? array_bytes(a) : 0;
    int64_t* old = a->data;
    int64_t old_cap = a->cap;
    if (a->len == 0) {
        a->data = (int64_t*)(a + 1);
        a->cap = 0;
    } else {
        int64_t* buf = buf_alloc(a->len, words, a);
        memcpy(buf, old, (size_t)a->len * sizeof(int64_t));
        if (!words) memcpy((uint8_t*)(buf + a->len), a->marks, (size_t)a->len);
        a->data = buf;
        a->cap = a->len;
    }
    buf_free(old, old_cap, words, a);
    array_marks(a, words);
    if (a->site) acc_site(a->site, array_bytes(a) - before, 0);
}

// The guard's reclaim: children released as usual, the box kept and
// its cells poisoned, so a stale reader trips instead of finding a
// plausible value.
static void array_poison(void* p) {
    AvraArray* a = (AvraArray*)p;
    for (int64_t i = 0; i < a->len; i++) {
        if (avra_mark_at(a, i) & MARK_OWNED) avra_rc_release((void*)(uintptr_t)a->data[i]);
    }
    memset(a->data, 0xDD, (size_t)a->len * sizeof(int64_t));
}

// A BOX THE GUARD KEEPS IS FREED TO EVERY LEDGER: marked dead, and the
// bytes its reclaim would free — the box, a list's cells, a map's index —
// leave the live and mortal counts, so a guarded run's budget and leak
// line read what an unguarded run holds. Asked before the mark, while
// the header still says what the box is.
static void guard_kept(void* p, Header* h) {
    if (avra_kind(h) == KIND_ARRAY && ((AvraArray*)p)->site == FRAMED_SITE) {
        avra_set_kind(h, KIND_DEAD);
        h->rc = 0;
        return;
    }
    if (avra_kind(h) == KIND_ARRAY) {
        AvraArray* a = (AvraArray*)p;
        if (a->site) acc_site(a->site, -array_bytes(a), -1);
        if (!laid_out(a)) acc_add(ACC_BUF, -(int64_t)array_buf_bytes(a), p);
    } else if (avra_kind(h) == KIND_MAP) {
        acc_add(ACC_INDEX, -index_bytes((AvraMap*)p), p);
    }
    acc_box(avra_kind(h), -(int64_t)(sizeof(Header) + box_bytes(h)), p);
    avra_set_kind(h, KIND_DEAD);
    h->rc = 0;
}

static int64_t guard_len(void* p) {
    Header* h = hdr(p);
    return h == NULL ? -1 : ((AvraArray*)p)->len;
}

// The first cell at or after `i`, before `len`, whose mark is owned; `len` where none is. THE MARKS
// ARE READ A WORD AT A TIME — eight cells per load, a word with no owned bit skipped whole — and the
// tail shorter than a word a byte at a time, so no read passes `len`, the end of the marks that
// hold cells. A word is assembled by `memcpy`, which asks nothing of the marks' alignment; the
// owned bit is bit 0 of each mark, and the runtime is little-endian (avra_box.h), so the first set
// byte is the lowest.
static inline int64_t next_owned(const uint8_t* marks, int64_t i, int64_t len) {
    while (len - i >= 8) {
        uint64_t w;
        memcpy(&w, marks + i, 8);
        w &= 0x0101010101010101ull * MARK_OWNED;
        if (w) return i + (__builtin_ctzll(w) >> 3);
        i += 8;
    }
    while (i < len && !(marks[i] & MARK_OWNED)) i++;
    return i;
}


// A dying list's own box freed: its header's LENGTH is its payload's bytes, as `box_bytes` reads a
// list's, so the ledger moves by what `box_free` would move it by.
#if AVRA_SLABS
// The same, with the accounting's report or the census on: every ledger moved, then the box freed.
__attribute__((noinline, cold))
static void array_box_counted_freed(AvraArray* a) {
    Header* h = (Header*)a - 1;
    int64_t bytes = (int64_t)(sizeof(Header) + h->len);
    acc_box(KIND_ARRAY, -bytes, a);
    CENSUS(if (!quiet_died(h) && g_census_quiet_depth == 0) death_noted(h, bytes));
    h->tag = 0;
#if AVRA_SLABS
    if (is_slab(h)) slab_free(h); else mem_freed(h);
#else
    mem_freed(h);
#endif
}
#endif

static inline void array_box_freed(AvraArray* a) {
#if AVRA_SLABS && !defined(AVRA_CENSUS)
    if (__builtin_expect(accounting(), 0)) {
        array_box_counted_freed(a);
        return;
    }
    Header* h = (Header*)a - 1;
    int64_t bytes = (int64_t)(sizeof(Header) + h->len);
    g_live_bytes -= bytes;
    g_mortal_live -= bytes;
    h->tag = 0;
    if (is_slab(h)) slab_free(h); else mem_freed(h);
#elif AVRA_SLABS
    array_box_counted_freed(a);
#else
    box_free(a);
#endif
}

// A framed box dead: a buffer its cells grew into is freed, and the box, its storage being the frame, is marked
// unheaded where it lies — the frame's end then reads it dead.
static void framed_died(AvraArray* a) {
    if (!laid_out(a)) buf_free(a->data, a->cap, avra_packed(a), a);
    ((Header*)a - 1)->tag = 0;
}

// A dying list's storage freed where its cells lie apart or the accounting follows it: the site's
// bytes, the cells' own buffer, then the box.
__attribute__((noinline))
static void array_storage_apart_freed(AvraArray* a) {
    if (a->site == FRAMED_SITE) {
        framed_died(a);
        return;
    }
    if (a->site != NULL) acc_site(a->site, -array_bytes(a), -1);
    if (!laid_out(a)) buf_free(a->data, a->cap, avra_packed(a), a);
    array_box_freed(a);
}

// A dying list's storage freed: a list whose cells lie in its box, with no site counting it — most
// of them — is its box alone, freed by a leaf that keeps no frame.
static inline void array_storage_freed(AvraArray* a) {
    if (__builtin_expect(a->site != NULL || !laid_out(a), 0)) {
        array_storage_apart_freed(a);
        return;
    }
    array_box_freed(a);
}

// A dying list's owned cells released, from the first, at `i`, then its storage freed. Out of line,
// so a list that owns nothing is freed by a leaf that keeps no frame. The cells and marks cannot
// move while it runs: nothing else holds the list.
__attribute__((noinline))
static void array_cells_released(AvraArray* a, int64_t i) {
    const int64_t* data = a->data;
    const uint8_t* marks = a->marks;
    int64_t len = a->len;
    for (; i < len; i = next_owned(marks, i + 1, len)) avra_rc_release((void*)(uintptr_t)data[i]);
    array_storage_freed(a);
}

// Releases every owned slot, then the array itself.
static void array_reclaim(void* p) {
    AvraArray* a = (AvraArray*)p;
    COUNTED(a, if (g_deaths_on) { g_list_deaths++; if (a->cap == 0) g_empty_list_deaths++; list_death_noted(a); });
    int64_t first = avra_packed(a) ? a->len : next_owned(a->marks, 0, a->len);
    if (first < a->len) {
        array_cells_released(a, first);
        return;
    }
    array_storage_freed(a);
}


__attribute__((noinline, cold, noreturn))
static void avra_wrote_static(void);

// THE BINARY'S OWN DATA: a box the backend laid out, its flags byte all
// ones (runtime/avra_box.h), or the one empty list below, laid out the
// same way — never a box minted here, made immortal later. Nothing
// grows one or writes one in place: every write opens its box first,
// and an open copies it.
static int box_is_static(const Header* h) {
    return IS_IMMORTAL(avra_kind(h)) && ((const uint8_t*)h)[AVRA_FLAGS_AT] == 0xFF;
}

// THE EMPTY LIST an answer that holds nothing is: the box the backend
// lays out for `[]`, laid out once here — its header immortal with the
// static flags, its no cells right after it — so a concat or a slice
// that comes out empty allocates nothing.
static struct { Header h; AvraArray a; } g_empty_list __attribute__((aligned(16))) = {
    { AVRA_TAG, KIND_IMMORTAL(KIND_ARRAY), 0, (uint32_t)sizeof(AvraArray) },
    { 0, 0, (int64_t*)(&g_empty_list.a + 1), (uint8_t*)(&g_empty_list.a + 1), NULL },
};

static void* empty_list(void) { return &g_empty_list.a; }

// THE EMPTY PACKED LIST `[]` is for a list of plain scalars: laid out the
// same way, with no marks, so the open its first push makes clones a
// packed list.
static struct { Header h; AvraArray a; } g_empty_words __attribute__((aligned(16))) = {
    { AVRA_TAG, KIND_IMMORTAL(KIND_ARRAY), 0, (uint32_t)sizeof(AvraArray) },
    { 0, 0, (int64_t*)(&g_empty_words.a + 1), NULL, NULL },
};

void* avra_array_empty_words(void) { return &g_empty_words.a; }

// Doubles the capacity: a classed buffer moves to the next class, a
// big one grows in place; the marks follow the cells to their new
// place, the new marks zero.
// A LAID-OUT BOX'S CELLS LIE INSIDE THE BOX ITSELF — static data (the
// backend lays the buffer right after the AvraArray) and every sized
// box — so that buffer is never the allocator's to free or realloc: a
// grow moves the cells out and leaves the laid-out ones where they
// are, and the box frees them with itself.
static int laid_out(AvraArray* a) {
    return a->data == (int64_t*)(a + 1);
}

static void array_grow(AvraArray* a, void* pusher) {
    if (box_is_static((Header*)a - 1)) avra_wrote_static();
    int64_t old_cap = a->cap;
    COUNTED(a, if (old_cap == 0) note_empty(g_empty_grown_sites, &g_empty_grown_slots, pusher, &g_empty_grown));
    int64_t cap = old_cap < ARRAY_FIRST ? ARRAY_FIRST : old_cap * 2;
    int64_t* buf;
    int fixed = laid_out(a);
    int words = avra_packed(a);
    int64_t before = a->site ? array_bytes(a) : 0;
    if (fixed || buf_class(old_cap, words) >= 0 || is_slab(a->data) || buf_bytes(cap, words) <= SLAB_MAX) {
        buf = buf_alloc(cap, words, a);
        memcpy(buf, a->data, (size_t)old_cap * sizeof(int64_t));
        if (!words) memcpy((uint8_t*)(buf + cap), a->marks, (size_t)old_cap);
        if (!fixed) buf_free(a->data, old_cap, words, a);
    } else {
        mem_ceiling_check((int64_t)buf_bytes(cap, words));
        COUNTED(a, note_block((int64_t)buf_bytes(cap, words)));
        buf = (int64_t*)realloc(a->data, buf_bytes(cap, words));
        acc_add(ACC_BUF, (int64_t)(buf_bytes(cap, words) - buf_bytes(old_cap, words)), a);
        if (g_acc_on > 0 && !bytes_quiet(a)) { acc_buf(old_cap, -(int64_t)buf_bytes(old_cap, words), -1); acc_buf(cap, (int64_t)buf_bytes(cap, words), 1); }
        if (!words) memmove((uint8_t*)(buf + cap), (uint8_t*)(buf + old_cap), (size_t)old_cap);
    }
    a->data = buf;
    a->cap = cap;
    array_marks(a, words);
    if (!words) memset(a->marks + a->len, 0, (size_t)(cap - a->len));
    if (a->site) acc_site(a->site, array_bytes(a) - before, 0);
    if (g_acc_on > 0 && !bytes_quiet(a)) note_wide(a, cap, pusher);
}

// A FULL LIST'S WRITE, whole and out of line, so the common write
// TAIL-calls it and keeps no frame of its own. The binary's own data is
// laid out full (its length its capacity), so every push into it comes
// here, and is refused before anything grows. So does an owned push into
// a packed list, refused before anything is written. The pusher the
// accounting names is the leaf's caller: the leaf tail-calls here, or
// is inlined into the caller that calls here.
__attribute__((noinline))
static void push_grown(AvraArray* a, int64_t v, uint8_t mark, void* pusher) {
    if (mark != 0 && avra_packed(a)) packed_marked();
    if (a->len == a->cap) {
        if (a->cap >= CELL_CEILING || a->cap < 0) avra_trap(WORDS("a list grew past any possible size — a corrupted box")); // LICENSED traps.defect: a corrupted box
        array_grow(a, pusher);
    }
    a->data[a->len] = v;
    mark_put(a, a->len, mark);
    a->len++;
}

__attribute__((noinline, cold))
void avra_push_grown(void* arr, int64_t v) {
    push_grown((AvraArray*)arr, v, 0, __builtin_return_address(0));
}

__attribute__((noinline, cold))
void avra_push_owned_grown(void* arr, void* v) {
    push_grown((AvraArray*)arr, (int64_t)(uintptr_t)v, MARK_OWNED, __builtin_return_address(0));
    avra_rc_retain(v);
}

__attribute__((noinline, cold))
void avra_push_moved_grown(void* arr, void* v) {
    push_grown((AvraArray*)arr, (int64_t)(uintptr_t)v, MARK_OWNED, __builtin_return_address(0));
}

void avra_array_reserve(void* arr, int64_t spare) {
    AvraArray* a = (AvraArray*)arr;
    while (a->cap - a->len < spare) {
        if (a->cap >= CELL_CEILING || a->cap < 0) avra_trap(WORDS("a list grew past any possible size — a corrupted box"));
        array_grow(a, __builtin_return_address(0));
    }
}



// Worded exactly like the evaluator's refusal — the divergence
// registry pins both.
// `v!` — slot 1 of a tagged value, insisting slot 0 says PRESENT.
// The writer claimed absence would not happen; if it does the
// program STOPS rather than reading a slot never written.
// `v!` on a NICHE nullable — the pointer IS the value and absence is
// the null pointer, so insisting is identity through the guard. The
// wording matches avra_insist_scalar and the evaluator: the
// divergence registry pins all three.
// The answer is the SAME box, so it comes back OWNED: the caller's
// scope releases both the subject and the answer, and a reference
// that escapes through `!` must survive its subject's release.
void* avra_insist(void* p) {
    if (!p) { avra_trap(WORDS("unwrapped an absent value")); }
    COUNTED(NULL, note_insist(__builtin_return_address(0)));
    avra_rc_retain(p);
    return p;
}

// `v!` whose answer RIDES its subject's reference: the guard alone. The
// memory pass chooses it wherever the subject stands past every use of
// the answer, and the owned twin below everywhere else.
void* avra_unwrap(void* p) {
    if (!p) { avra_trap(WORDS("unwrapped an absent value")); }
    return p;
}

// `v!` whose answer outlives its subject: the same box, its own +1.
void* avra_unwrap_owned(void* p) {
    if (!p) { avra_trap(WORDS("unwrapped an absent value")); }
    COUNTED(NULL, note_insist(__builtin_return_address(0)));
    avra_rc_retain(p);
    return p;
}

// ── THE ONCE CACHE ───────────────────────────────────────────────
// A `once fn`'s answer, settled for the process and asked by the
// fn's own SYMBOL — unique in a binary by the linker's own law.
// The cache keeps ONE reference to the key and ONE to the value,
// forever: both are the caller's, consumed here (callee-cleans).
// Every ask answers the value OWNED, so the caller's scope releases
// its own reference and the cache's survives. THE TABLE GROWS: a
// program holds as many `once` values as it has `once` fns, so no
// count fixed here can be right for every program.

typedef struct {
    void* key;
    void* value;
    // whether caching made the answer immortal: it was minted mortal, so
    // the ledger counted it — a backend-baked static answer never was
    int counted;
    // whether nothing can make it anew: what the entry's own run bound
    int bound;
    // the slot of each body that holds it, emptied where it is let go
    void*** slots;
    int slot_count;
} OnceSlot;

static OnceSlot* g_once = NULL;
static int g_once_count = 0;
static int g_once_cap = 0;

// A POINTER INDEX, AND THE STRCMP ONLY IF IT MISSES. A key is a
// symbol constant, so after the first read the pointer matches — but
// SCANNING for it costs the i-th `once` i compares on EVERY read, and
// a program holding twenty tables paid nineteen per read where this
// compiler's single table paid three. The scan is an index now: the
// key POINTER is the hash, so a hit is one probe whatever the count.
// The strcmp pass stays for a key arriving as a DIFFERENT constant,
// and it must not run before the pointer one; it is safe in that
// order because `avra_once_set` refuses a duplicate, so no two
// entries can share a string. A key found that way is INDEXED on the
// way out, so it costs the scan once rather than once per read.
static int* g_once_ix = NULL;   /* index + 1; 0 is empty; a power of two, a quarter full at most */
static int g_once_ix_cap = 0;

static int once_slot(const void* key) {
    return (int)(((uintptr_t)key >> 4) & (g_once_ix_cap - 1));
}

static void once_index(const void* key, int at) {
    int i = once_slot(key);
    for (int step = 0; step < g_once_ix_cap; step++) {
        if (g_once_ix[i] == 0) { g_once_ix[i] = at + 1; return; }
        i = (i + 1) & (g_once_ix_cap - 1);
    }
}

// A CHILD MADE FOR A PROGRAM OF ITS OWN FORGETS THE PARENT'S ANSWERS. A `once` is keyed by its name, and the first
// answer under a name stands, so a program run in a process forked from another that shares its packages would read
// the parent's answer for its own `once` — the parent's engine, mid-question, standing for the program's. The entries
// stay allocated: the child never frees what its parent made.
void avra_once_forked(void) {
    g_once_count = 0;
    if (g_once_ix != NULL) memset(g_once_ix, 0, (size_t)g_once_ix_cap * sizeof(int));
}

// The table made room for one more value: its slots doubled, its index
// four times their number and every key filed in it again.
static void once_grow(void) {
    int cap = g_once_cap == 0 ? 256 : g_once_cap * 2;
    OnceSlot* slots = (OnceSlot*)realloc(g_once, (size_t)cap * sizeof(OnceSlot));
    int* ix = (int*)zeroed((size_t)cap * 4, sizeof(int));
    if (slots == NULL || ix == NULL) { avra_trap(WORDS("out of memory growing the `once` cache")); } // LICENSED traps.process_limit: out of memory is a limit of the process
    g_once = slots;
    g_once_cap = cap;
    free(g_once_ix);
    g_once_ix = ix;
    g_once_ix_cap = cap * 4;
    for (int j = 0; j < g_once_count; j++) { once_index(g_once[j].key, j); }
}

static int once_at(const char* key) {
    if (g_once_ix_cap == 0) { return -1; }
    int i = once_slot(key);
    for (int step = 0; step < g_once_ix_cap; step++) {
        COUNTED(NULL, g_once_steps++);
        int at = g_once_ix[i];
        if (at == 0) break;
        if (g_once[at - 1].key == (void*)key) return at - 1;
        i = (i + 1) & (g_once_ix_cap - 1);
    }
    for (int j = 0; j < g_once_count; j++) {
        if (strcmp((const char*)g_once[j].key, key) == 0) {
            once_index(key, j);
            return j;
        }
    }
    return -1;
}

// A runtime row BORROWS its arguments — only an Avra call retains
// for its callee — so the cache takes its OWN reference to each
// thing it keeps, and gives one away with every answer.
void* avra_once_get(void* key) {
    COUNTED(NULL, g_once_reads++);
    int at = once_at((const char*)key);
    void* held = at < 0 ? NULL : g_once[at].value;
    if (!held) avra_units_making((const char*)key);
    avra_rc_retain(held);
    return held;
}

// WHAT AN IMMORTAL HOLDS IS NOT LIVE DEBT. A `once` answer lives for the
// process, and so does everything it holds when the process ends —
// whether it held it the moment it was cached or took it in after (a
// table filled ask by ask, a pool of writers parked between answers):
// no release will ever reach any of it, so none of it is owed. The
// credit is taken at the end, over what every cached key and answer
// reaches then, each box once and by its layout alone: an array's owned
// slots (a list's items, a record's or an enum's fields, a cell's value,
// a closure's captures — every one of them an array), a map's keys and
// values. No box is guessed at: the runtime mints no other kind that
// holds one. An immortal box reached is a backend-baked constant, which
// the ledger never counted, or another cache's answer, credited as its
// own root. Accounting only — nothing is freed and no count moves.

// The bytes one box adds to the mortal ledger by itself: its header and
// payload, and an array's buffer. A static box never entered the ledger.
static int64_t own_bytes(Header* h) {
    int32_t k = avra_kind(h);
    if (k == KIND_STATIC || k == KIND_DEAD) return 0;
    switch (KIND_SHAPE(k)) {
        case KIND_ARRAY: return array_bytes((AvraArray*)(h + 1));
        case KIND_MAP: return (int64_t)(sizeof(Header) + sizeof(AvraMap)) + index_bytes((AvraMap*)(h + 1));
        case KIND_STR:
        case KIND_BYTES: return (int64_t)(sizeof(Header) + h->len + 1);
        default: return (int64_t)(sizeof(Header) + h->len);
    }
}

// The boxes a walk has reached, so each is credited once.
typedef struct { uintptr_t* slots; size_t cap; size_t used; } Reached;

static int reached_first(Reached* r, uintptr_t p) {
    if ((r->used + 1) * 2 > r->cap) {
        Reached grown = { zeroed(r->cap ? r->cap * 2 : 1024, sizeof(uintptr_t)), r->cap ? r->cap * 2 : 1024, 0 };
        if (grown.slots == NULL) return 0;
        for (size_t i = 0; i < r->cap; i++) if (r->slots[i]) reached_first(&grown, r->slots[i]);
        free(r->slots);
        *r = grown;
    }
    size_t i = (size_t)((p >> 4) * 11400714819323198485ull) & (r->cap - 1);
    while (r->slots[i]) {
        if (r->slots[i] == p) return 0;
        i = (i + 1) & (r->cap - 1);
    }
    r->slots[i] = p;
    r->used++;
    return 1;
}

// A stack of boxes still to walk.
typedef struct { uintptr_t* items; size_t len; size_t cap; } Pending;

static void pending_push(Pending* q, uintptr_t p) {
    if (q->len == q->cap) {
        size_t cap = q->cap ? q->cap * 2 : 1024;
        uintptr_t* items = realloc(q->items, cap * sizeof(uintptr_t));
        if (items == NULL) return;
        q->items = items;
        q->cap = cap;
    }
    q->items[q->len++] = p;
}

// The holdings of the box at `p` queued.
static void holdings_queued(Pending* q, uintptr_t p, Header* h) {
    switch (KIND_SHAPE(avra_kind(h))) {
        case KIND_ARRAY: {
            AvraArray* a = (AvraArray*)p;
            if (avra_packed(a)) break;
            for (int64_t i = 0; i < a->len; i++) {
                if (a->marks[i] & MARK_OWNED) pending_push(q, (uintptr_t)a->data[i]);
            }
            break;
        }
        case KIND_MAP: {
            AvraMap* m = (AvraMap*)p;
            pending_push(q, (uintptr_t)m->keys);
            pending_push(q, (uintptr_t)m->vals);
            break;
        }
        default: break;
    }
}

// Every mortal box the queued holdings reach, not reached before, its own
// bytes summed. An immortal box met on the way is a backend-baked static
// aggregate — the ledger never counted it, and it holds nothing mortal —
// or another cache's answer, credited as a root of its own.
static int64_t held_from_queue(Reached* r, Pending* q) {
    int64_t total = 0;
    while (q->len) {
        uintptr_t p = q->items[--q->len];
        Header* h = hdr((void*)p);
        if (h == NULL || avra_kind(h) < 0 || !reached_first(r, p)) continue;
        total += own_bytes(h);
        holdings_queued(q, p, h);
    }
    return total;
}

// The bytes every cached key and answer holds now: each answer's own box
// — minted mortal, made immortal when it was cached — and every mortal box
// a key or an answer reaches.
static int64_t cache_held(void) {
    Reached r = { NULL, 0, 0 };
    Pending q = { NULL, 0, 0 };
    int64_t total = 0;
    for (int j = 0; j < g_once_count; j++) {
        Header* h = hdr(g_once[j].value);
        if (h == NULL || !g_once[j].counted || !reached_first(&r, (uintptr_t)g_once[j].value)) continue;
        total += own_bytes(h);
        holdings_queued(&q, (uintptr_t)g_once[j].value, h);
    }
    for (int j = 0; j < g_once_count; j++) pending_push(&q, (uintptr_t)g_once[j].key);
    total += held_from_queue(&r, &q);
    free(r.slots);
    free(q.items);
    return total;
}

// What the program still owes at this point: every mortal byte not held
// by a cache.
int64_t avra_mem_owed(void) { return g_mortal_live - cache_held(); }

// A slot more at the table's end, `key`'s where it is indexed.
static OnceSlot* once_added(void* key, int indexed) {
    if (g_once_count == g_once_cap) { once_grow(); }
    OnceSlot* s = &g_once[g_once_count];
    memset(s, 0, sizeof *s);
    s->key = key;
    if (indexed) { avra_rc_retain(key); once_index(key, g_once_count); }
    g_once_count++;
    return s;
}

// The name last made and not kept: its body's commit, next, keeps nothing either.
static const void* g_once_unkept = NULL;

void avra_once_set(void* key, void* value) {
    if (!avra_units_made((const char*)key)) { g_once_unkept = key; return; }
    // the guard answered absent, so a second setter cannot happen;
    // if it did, the FIRST answer stands
    int at = once_at((const char*)key);
    if (at >= 0 && g_once[at].value) { return; }
    OnceSlot* s = at >= 0 ? &g_once[at] : once_added(key, 1);
    avra_rc_retain(value);
    // THE ANSWER BECOMES IMMORTAL. It is held for the life of the
    // process, so every later retain and release of it is bookkeeping
    // for a death that cannot happen — 104M of them in one framer
    // run. Marked here, where the cache takes its reference, so the
    // kind reflects the fact rather than the intention. Credited out
    // of the mortal ledger in the same breath, while `kind` still
    // names its true shape — a cache held for the process's life is
    // not a leak, so it must not read as bytes still owed.
    Header* vh = hdr(value);
    int counted = vh != NULL && avra_kind(vh) >= 0;
    if (counted) avra_set_kind(vh, KIND_IMMORTAL(avra_kind(vh)));
    s->value = value;
    s->counted = counted;
}

// A VALUE LET GO IS MADE ANEW BY WHOEVER READS IT NEXT: what it was made of moved (std-engine's kept.av). Its box stands
// till the process ends, for a body may hold it yet, so it stays credited, under a name nothing asks. One the entry's
// run bound has no maker to run again.
int avra_once_forgotten(const char* key) {
    int at = once_at(key);
    if (at < 0 || !g_once[at].value || g_once[at].bound) return 0;
    void* was = g_once[at].value;
    int counted = g_once[at].counted;
    for (int i = 0; i < g_once[at].slot_count; i++) *g_once[at].slots[i] = NULL;
    g_once[at].value = NULL;
    OnceSlot* past = once_added((void*)"", 0);
    past->value = was;
    past->counted = counted;
    return 1;
}

// THE NATIVE FAST PATH'S COLD HALF. A compiled `once fn` keeps its
// own answer in a process-lifetime GLOBAL SLOT (one word, null until
// set) so every REPEAT call is a load and a null test, no call at
// all — this runs once, the first time the slot is still null, and
// settles both tables together: the keyed one (`avra_once_set`,
// unchanged — the credit and the immortal flip happen exactly there)
// and this fn's own slot, which the table's winner fills either way.
// A second caller racing the first still calls this — `avra_once_set`
// is the dedup, so the LOSER's slot is written the WINNER's value,
// never its own; only the loser's own local answer (this call's
// `value`, unused here after) differs from what the slot now holds.
void avra_once_slot_commit(void* key, void* value, void** slot) {
    if (g_once_unkept && strcmp((const char*)g_once_unkept, (const char*)key) == 0) { g_once_unkept = NULL; return; }
    int at = once_at((const char*)key);
    int bound = at < 0 || !g_once[at].value;
    if (bound) {
        avra_once_set(key, value);
        at = once_at((const char*)key);
        if (at < 0) return;
    }
    OnceSlot* s = &g_once[at];
    s->bound |= bound;
    int known = 0;
    for (int i = 0; i < s->slot_count; i++) known |= s->slots[i] == slot;
    if (!known) {
        void*** slots = (void***)realloc(s->slots, (size_t)(s->slot_count + 1) * sizeof(void**));
        if (slots == NULL) { avra_trap(WORDS("out of memory growing the `once` cache")); } // LICENSED traps.process_limit: out of memory is a limit of the process
        s->slots = slots;
        s->slots[s->slot_count++] = slot;
    }
    *slot = s->value;
}

// `v!` on a PAIR nullable — the flag guards, the value passes.
int64_t avra_insist_scalar(int64_t present, int64_t value) {
    if (!present) { avra_trap(WORDS("unwrapped an absent value")); }
    return value;
}

// A READ'S TWO COLD ENDINGS, out of line and NORETURN so the read
// itself needs no frame: an 80-byte message buffer written into the
// hot path cost every one of a compile's hundreds of millions of
// reads a 128-byte stack reservation.
/* A STRING CROSSING TO C IS ONE STRING. Avra measures text by the
   header's length and C reads to the first NUL, so a string holding
   one is TWO VALUES at the seam — the guard and the callee inspect
   different bytes, and a name that was checked is not the name that
   is used. Every mature runtime refuses this rather than truncating:
   Rust's `CString::new` answers a `NulError` carrying the position,
   Go's `syscall.ByteSliceFromString` answers EINVAL, Python raises
   `ValueError: embedded null byte`, Node throws
   `ERR_INVALID_ARG_VALUE`. Avra traps, with the offset, and never
   truncates and never escapes.

   THE CHECK IS AT THE CROSSING AND NOWHERE ELSE, so both engines
   share it: the native lowering calls this and so does the extern
   frame's text staging. A face that refuses earlier with words a
   program can handle — `@std/io`'s `Holed(path, at)` — is the door;
   this is the belt behind it.

   `Bytes` IS THE ESCAPE: a seat that carries its own length is for a
   caller who means octets, and nothing here touches one. */
__attribute__((noinline, cold, noreturn))
static void trap_nul(size_t at) {
    char msg[96];
    avra_fmt(msg, sizeof msg,
           "a string holding a NUL crossed to C as two strings — byte %lld",
           (long long)at);
    avra_trap(msg);
    abort();
}

const char* avra_str_crossing(const char* s) {
    /* THE GUARD READS THE SAME BYTES THE CALLEE WILL, so it asks the
       HEADER directly and never `str_len`. That helper falls back to
       `strlen` for a pointer that is not ours, and a scan bounded by
       `strlen` can never find an interior NUL — it would pass every
       foreign string VACUOUSLY while looking exactly like a check.
       A foreign pointer has no interior NUL by definition: whatever C
       handed us ends where C says it ends. So the check is SKIPPED
       there, deliberately and visibly, rather than performed on a
       length that makes it meaningless. */
    Header* h = hdr((void*)s);
    if (__builtin_expect(h != NULL, 1)) {
        const char* at = (const char*)memchr(s, 0, (size_t)h->len);
        if (__builtin_expect(at != NULL, 0)) trap_nul((size_t)(at - s));
    }
    return s;
}

__attribute__((noinline, cold, noreturn))
void avra_trap_bounds(int64_t i, int64_t len) {
    char msg[80];
    avra_fmt(msg, sizeof msg, "index %lld is out of bounds (length %lld)",
           (long long)i, (long long)len);
    avra_trap(msg);
    abort();
}

__attribute__((noinline, cold, noreturn))
static void trap_slice(int64_t lo, int64_t hi, int64_t len) {
    char msg[96];
    avra_fmt(msg, sizeof msg, "slice %lld..%lld is out of bounds (length %lld)",
           (long long)lo, (long long)hi, (long long)len);
    avra_trap(msg);
    abort();
}

// An index held to its list under the guard, whole and out of line: the box is alive, and one whose elements are each `k`
// words is read at that stride alone. Neither writes anything but the guard's own table.
__attribute__((noinline, cold))
int64_t avra_holds_guarded(void* arr, int64_t i) {
    avra_rc_dead_check(arr, "an index");
    return (uint64_t)i < (uint64_t)((AvraArray*)arr)->len;
}
__attribute__((noinline, cold))
int64_t avra_stride_holds_guarded(void* arr, int64_t i, int64_t k) {
    avra_rc_dead_check(arr, "an index");
    avra_stride_checked(arr, k);
    return (uint64_t)i < (uint64_t)((AvraArray*)arr)->len / (uint64_t)k;
}

// THE GUARDED READ, whole and out of line. The guard is a BRANCH on
// the read's path, never a call — a call there would cost the read a
// frame it does not otherwise need.
__attribute__((noinline, cold))
int64_t avra_get_guarded(void* arr, int64_t i) {
    avra_rc_dead_check(arr, "array_get");
    AvraArray* a = (AvraArray*)arr;
    if (i < 0 || i >= a->len) avra_trap_bounds(i, a->len);
    return a->data[i];
}

// The guarded read plus its retain, whole: the composition an
// inlined avra_array_get_owned would otherwise pay for is here
// instead, once, out of line.
__attribute__((noinline, cold))
void* avra_get_owned_guarded(void* arr, int64_t i) {
    void* v = (void*)(uintptr_t)avra_get_guarded(arr, i);
    Header* h = hdr(v);
    if (h != 0 && avra_kind(h) >= 0) avra_retain_noted(v, h);
    return v;
}



// A mut CELL's own reference dies: releases whatever the cell
// currently holds. What is not a counted box no-ops by construction.
// A cell settles by giving up its reference AND forgetting it: a
// scope re-entered (a loop body) finds an empty cell, so an
// iteration that never stores releases nothing.
void avra_cell_release(void* slot) {
    avra_rc_release(*(void**)slot);
    *(void**)slot = NULL;
}

// ── Places: copy-on-write ───────────────────────────────────────

// `n` cells of `src` from `lo` on, added to `out` with their marks, each owned one counted once more.
static void cells_added(AvraArray* out, AvraArray* src, int64_t lo, int64_t n) {
    avra_array_reserve(out, n);
    memcpy(out->data + out->len, src->data + lo, (size_t)n * sizeof(int64_t));
    for (int64_t i = 0; i < n && !(avra_packed(src) && avra_packed(out)); i++) {
        mark_put(out, out->len + i, avra_mark_at(src, lo + i));
        if (avra_mark_at(src, lo + i) & MARK_OWNED) avra_rc_retain((void*)(uintptr_t)src->data[lo + i]);
    }
    out->len += n;
}

// A copy of `a`, packed where `a` is, with room for `spare` more: each cell read once, and an owned one counted once more.
static inline void* array_copied(const AvraArray* a, int64_t spare, void* ra) {
    int64_t n = a->len, room = n + (spare > 0 ? spare : 0);
    const int64_t* from = a->data;
    const uint8_t* marks = a->marks;
    AvraArray* c = array_laid(room, ra, marks == NULL);
    c->len = n;
    if (marks == NULL) return memcpy(c->data, from, (size_t)n * sizeof(int64_t)), c;
    int64_t* to = (int64_t*)(c + 1);
    uint8_t* marked = (uint8_t*)(to + room);
    for (int64_t i = 0; i < n; i++) {
        to[i] = from[i];
        marked[i] = marks[i];
        if (marks[i] & MARK_OWNED) avra_retained((void*)(uintptr_t)from[i]);
    }
    if (room > n) memset(marked + n, 0, (size_t)(room - n));
    return c;
}

// The only write that changes an empty list is a push, so an empty one is laid out with a first push's cells: the open
// and the push are one allocation.
static void* array_clone(AvraArray* a) { return array_copied(a, a->len > 0 ? 0 : ARRAY_FIRST, AVRA_CALLER()); }

// Shared means a count above one — the holder's own reference is
// the one. What is not a counted box is never one a place opens.
// AN IMMORTAL VALUE IS SHARED BY DEFINITION — nothing can hold the
// only reference to something that never dies, so a write through it
// must COPY. Without this an immortal box reads as UNIQUE and the
// write lands in the process-wide original.
static int is_shared(void* p) {
    Header* h = hdr(p);
    if (h == NULL) return 0;
    if (IS_IMMORTAL(avra_kind(h))) return 1;
    return avra_kind(h) >= 0 && h->rc > 1;
}

// AVRA_ALIAS_LOG: one stderr line per ACTUAL uniquify clone (never
// per call — is_shared already gates this branch to the rare case),
// naming the caller's return address and the cloned box's ELEMENT
// COUNT. A list, a record and an enum's payload are ALL the same
// AvraArray shape (array_clone treats every non-map box so, box_clone
// above), so `n` here is `a->len` — the field count for a record, the
// element count for a list — never the header's `len`, which is the
// WRAPPER struct's own fixed byte size (40, sizeof(AvraArray)) and
// says nothing about what the box holds. The flag is read once, in a
// constructor, so a shipping run pays no getenv; the log fn is its
// own out-of-line, cold body so the two hot leaves below carry no
// extra frame for it — only the clone branch they already pay for
// gains one more call.
#if AVRA_INSTRUMENTS
static int g_alias_log = 0;

__attribute__((constructor))
static void alias_log_init(void) {
    g_alias_log = avra_set_alias_log();
}
#else
enum { g_alias_log = 0 };
#endif

__attribute__((noinline, cold))
static void alias_log_clone(void* site, void* box) {
    if (!g_alias_log) return;
    Header* h = hdr(box);
    int64_t n = -1;
    if (h) {
        n = (KIND_SHAPE(avra_kind(h)) == KIND_MAP) ? ((AvraMap*)box)->keys->len : ((AvraArray*)box)->len;
    }
    // UNSLID: `atos -o <binary> <addr>` reads a file offset, not a
    // live ASLR address — subtract the image's own slide so the
    // printed address is directly symbolicatable after the fact.
    intptr_t slide = image_slide();
    avra_say("ALIAS_CLONE site=%p kind=%d n=%lld\n", (void*)((char*)site - slide), h ? (int)KIND_SHAPE(avra_kind(h)) : -999, (long long)n);
}

// Empties a cell WITHOUT releasing what it held: the cell's reference
// moves to the value loaded from it, which a reusing twin consumes
// before the store that refills the cell.
void avra_cell_forget(void* slot) {
    *(void**)slot = NULL;
}

// Opens a mut cell's box for writing: itself when nothing else
// holds it, else a clone stored into the cell (the old reference
// released). The answer is BORROWED from the cell.
// A mut cell's box cloned into the cell: the slow half of `avra_cell_unique` (avra_hot.c), taken when another holds it
// or it is the binary's own data.
__attribute__((noinline, cold))
void* avra_cell_cloned(void* slot) {
    void* p = *(void**)slot;
    if (!is_shared(p)) return p;
    g_clone_site = AVRA_CALLER();
    void* c = box_clone(p);
    alias_log_clone(g_clone_site, c);
    g_clone_site = NULL;
    *(void**)slot = c;
    avra_rc_release(p);
    return c;
}

// Opens a mut cell's box only when it is the binary's own data: a
// clone stored into the cell. A counted box stands, whoever else holds
// it — a fresh local is its own, and an identity its hooks capture
// stays one. The answer is BORROWED from the cell.
void* avra_cell_thawed(void* slot) {
    void* p = *(void**)slot;
    Header* h = hdr(p);
    if (h == NULL || !IS_IMMORTAL(avra_kind(h))) return p;
    return avra_cell_unique(slot);
}

// avra_box_thawed's rare tail: `p` IS the binary's own data, so a
// fresh clone answers instead of `p` itself — already counted. OWNED
// either way, so the memory pass releases what it gets back exactly
// once. `ra` is the ORIGINAL call site, carried in from the hot leaf
// so the clone log names the write, not this out-of-line half.
// A seat its caller must open was handed the binary's own data.
__attribute__((noinline, cold, noreturn))
void avra_seat_static(void) {
    avra_trap(WORDS("defect: a writing seat was handed the binary's own data, unopened")); // LICENSED traps.defect: a caller left a writing seat's box unopened
    abort();
}

void* avra_box_thawed_cloned(void* p, void* ra) {
    g_clone_site = ra;
    void* c = box_clone(p);
    alias_log_clone(g_clone_site, c);
    g_clone_site = NULL;
    return c;
}

// A value enum's TAGGED BOX: its tag, then its word — owned, and
// counted, when bit `tag` of `counted` says the variant carries a
// pointer. The shape a boxed enum has, so every reader reads it alike.
// A nullable's absent tag (-1) is the null pointer.
void* avra_enum_boxed(int64_t tag, int64_t word, int64_t counted) {
    if (tag < 0) return NULL;
    void* box = array_made(2, AVRA_CALLER(), 0);
    avra_array_push(box, tag);
    if ((counted >> tag) & 1) avra_array_push_owned(box, (void*)(uintptr_t)word);
    else avra_array_push(box, word);
    return box;
}

// A tagged box's tag: -1, a nullable's absence, for the null pointer.
int64_t avra_enum_tag(void* box) {
    return box ? ((AvraArray*)box)->data[0] : -1;
}

// A tagged box's word, borrowed from it: 0 for a variant laid out with
// no payload slot, and for the null pointer.
int64_t avra_enum_word(void* box) {
    AvraArray* a = (AvraArray*)box;
    return a && a->len > 1 ? a->data[1] : 0;
}

// The same one level down: the box in a slot, made unique in place —
// avra_slot_unique's whole row, which its leaf hands every open but a
// unique box's in a box no log or guard must see.
__attribute__((noinline, cold))
void* avra_slot_opened(void* arr, int64_t i) {
    avra_box_touch(arr);
    void* p = (void*)(uintptr_t)avra_array_get(arr, i);
    if (!is_shared(p)) return p;
    if (box_is_static((Header*)arr - 1)) avra_wrote_static();
    AvraArray* a = (AvraArray*)arr;
    g_clone_site = AVRA_CALLER();
    void* c = box_clone(p);
    alias_log_clone(g_clone_site, c);
    g_clone_site = NULL;
    a->data[i] = (int64_t)(uintptr_t)c;
    mark_put(a, i, MARK_OWNED);
    avra_rc_release(p);
    return c;
}

// The same, for a slot whose word may be a scalar: only a slot that
// OWNS a box is opened; any other word is answered as it stands.
void* avra_owned_slot_unique(void* arr, int64_t i) {
    AvraArray* a = (AvraArray*)arr;
    int64_t w = avra_array_get(arr, i);
    if (!(avra_mark_at(a, i) & MARK_OWNED)) return (void*)(uintptr_t)w;
    return avra_slot_unique(arr, i);
}

// A CELL'S HELD BOX PARTED FROM ITS SEED'S OTHER HOLDERS: a counted box
// another holder shares is cloned into the slot, as avra_owned_slot_unique
// opens it; the binary's own data is left where it stands. NOTHING WRITES
// AN IMMORTAL BOX IN PLACE — every write through a cell opens its box first
// (avra_slot_unique, avra_cell_unique, avra_cell_thawed, avra_box_thawed, the
// cell bytes rows' sole-holder test), and each of those opens clones an
// immortal box — so a cell holding one shares nothing writable with the
// binding it was made from, and its first write makes its box.
void* avra_owned_slot_unshared(void* arr, int64_t i) {
    AvraArray* a = (AvraArray*)arr;
    int64_t w = avra_array_get(arr, i);
    if (!(avra_mark_at(a, i) & MARK_OWNED)) return (void*)(uintptr_t)w;
    Header* h = hdr((void*)(uintptr_t)w);
    if (h != NULL && IS_IMMORTAL(avra_kind(h))) return (void*)(uintptr_t)w;
    return avra_slot_unique(arr, i);
}

// avra_slot_set under the guard: the guarded read's dead-box check and
// bound, then the write.
__attribute__((noinline, cold))
void avra_slot_set_guarded(void* arr, int64_t i, int64_t v) {
    avra_get_guarded(arr, i);
    avra_slot_put(arr, i, v);
}

void avra_slot_put_owned(void* arr, int64_t i, void* v) {
    if (avra_packed((AvraArray*)arr)) packed_marked();
    avra_rc_retain(v);
    avra_slot_put(arr, i, (int64_t)(uintptr_t)v);
    ((AvraArray*)arr)->marks[i] = MARK_OWNED;
}

void avra_slot_put_moved(void* arr, int64_t i, void* v) {
    if (avra_packed((AvraArray*)arr)) packed_marked();
    avra_slot_put(arr, i, (int64_t)(uintptr_t)v);
    ((AvraArray*)arr)->marks[i] = MARK_OWNED;
}

// avra_slot_put into a box the turn's log must stamp first: logged,
// then the leaf's write, whose log test now answers no.
__attribute__((noinline, cold))
void avra_slot_put_logged(void* arr, int64_t i, int64_t v) {
    avra_box_changed(arr);
    avra_slot_put(arr, i, v);
}

// A write landed in the binary's own data.
__attribute__((noinline, cold, noreturn))
static void avra_wrote_static(void) {
    avra_trap(WORDS("defect: a write landed in the binary's own data — a box never opened for writing")); // LICENSED traps.defect: a writer skipped the open of a static box
}

// A slot write into a box with a flag set: the binary's own data
// refused, a box a site observed stamped and logged on its turn's first
// write, then the write as the leaf writes it.
__attribute__((noinline, cold))
void avra_slot_put_flagged(void* arr, int64_t i, int64_t v) {
    if (box_is_static((Header*)arr - 1)) avra_wrote_static();
    avra_box_touch(arr);
    AvraArray* a = (AvraArray*)arr;
    int64_t old = a->data[i];
    uint8_t mark = avra_mark_at(a, i);
    a->data[i] = v;
    if (mark != 0) a->marks[i] = 0;
    if (mark & MARK_OWNED) avra_rc_release((void*)(uintptr_t)old);
}

// RETAIN-AT-PACK for a slot write: the incoming value is retained
// FIRST (a self-store must not free what it keeps), then the old
// content goes.
// The box in slot `i`, its reference handed to the caller and the slot left empty, for a write at
// that slot that follows with nothing between that reads it. A slot holding no reference of its own,
// or one in a box whose writes are logged or guarded, answers a retained read and stands.
void* avra_slot_taken(void* arr, int64_t i) {
    AvraArray* a = (AvraArray*)arr;
    if (__builtin_expect(i < 0 || i >= a->len, 0)) avra_trap_bounds(i, a->len);
    if (avra_rc_guard_on || avra_box_flags(arr) != 0 || avra_packed(a) || !(a->marks[i] & MARK_OWNED)) return avra_array_get_owned(arr, i);
    void* v = (void*)(uintptr_t)a->data[i];
    a->data[i] = 0;
    a->marks[i] = 0;
    return v;
}

void avra_slot_set_owned(void* arr, int64_t i, void* v) {
    if (avra_packed((AvraArray*)arr)) packed_marked();
    avra_rc_retain(v);
    avra_slot_set(arr, i, (int64_t)(uintptr_t)v);
    ((AvraArray*)arr)->marks[i] = MARK_OWNED;
}

// A value enum's word pushed: owned, and counted, when bit `tag` of
// `counted` says the variant carries a pointer.
void avra_array_push_tagged(void* arr, int64_t word, int64_t tag, int64_t counted) {
    if (tag >= 0 && ((counted >> tag) & 1)) { avra_array_push_owned(arr, (void*)(uintptr_t)word); return; }
    avra_array_push(arr, word);
}

// A value enum's word written into slot `i`, the same way.
void avra_slot_set_tagged(void* arr, int64_t i, int64_t word, int64_t tag, int64_t counted) {
    if (tag >= 0 && ((counted >> tag) & 1)) { avra_slot_set_owned(arr, i, (void*)(uintptr_t)word); return; }
    avra_slot_set(arr, i, word);
}

// A MOVE into a slot: the caller hands over the reference it owns, so
// the slot keeps it without a retain — the pack of a value that dies
// there, which the caller then never releases.
void avra_slot_set_moved(void* arr, int64_t i, void* v) {
    if (avra_packed((AvraArray*)arr)) packed_marked();
    avra_slot_set(arr, i, (int64_t)(uintptr_t)v);
    ((AvraArray*)arr)->marks[i] = MARK_OWNED;
}

// A NULLABLE SCALAR IN A SLOT is its word and one mark bit: absent,
// the word is zero and `MARK_ABSENT` set. No box — the mark byte is
// already there, beside every cell.
void avra_array_push_maybe(void* arr, int64_t present, int64_t v) {
    if (!present && avra_packed((AvraArray*)arr)) packed_marked();
    avra_array_push(arr, present ? v : 0);
    AvraArray* a = (AvraArray*)arr;
    mark_put(a, a->len - 1, present ? 0 : MARK_ABSENT);
}

void avra_slot_set_maybe(void* arr, int64_t i, int64_t present, int64_t v) {
    if (!present && avra_packed((AvraArray*)arr)) packed_marked();
    avra_slot_set(arr, i, present ? v : 0);
    mark_put((AvraArray*)arr, i, present ? 0 : MARK_ABSENT);
}

// The twins for a nullable over a MANAGED value: present, the slot
// keeps its own reference (its word may be a null pointer); absent,
// there is nothing to keep.
void avra_array_push_maybe_owned(void* arr, int64_t present, void* v) {
    if (present) avra_array_push_owned(arr, v);
    else avra_array_push_maybe(arr, 0, 0);
}

void avra_slot_set_maybe_owned(void* arr, int64_t i, int64_t present, void* v) {
    if (present) avra_slot_set_owned(arr, i, v);
    else avra_slot_set_maybe(arr, i, 0, 0);
}

// Whether the slot a pop is about to hand over is present; an empty
// list traps as the pop would.
int64_t avra_array_last_present(void* arr) {
    AvraArray* a = (AvraArray*)arr;
    if (a->len == 0) avra_trap(WORDS("pop on an empty list"));
    return !(avra_mark_at(a, a->len - 1) & MARK_ABSENT);
}

int64_t avra_slot_present(void* arr, int64_t i) {
    AvraArray* a = (AvraArray*)arr;
    avra_array_get(arr, i);
    return !(avra_mark_at(a, i) & MARK_ABSENT);
}

// ── Maps: string-keyed, insertion-ordered ───────────────────────

// Two arrays keep the written order (keys owned — the map holds
// its own reference to every key; values marked owned at set) and
// an index over key hashes finds a slot. Kind 2.
//
// KEYS ARE REQUEST DATA — headers, query parameters, JSON object keys —
// so a hash an adversary can predict is a probe chain an adversary can
// build. Three laws hold the cost of a map to the number of its keys:
// - THE HASH READS THE WHOLE KEY, by its header length, as equality
//   does: a NUL is a character, and a hash that stopped at one filed
//   every key sharing the prefix before it on one chain.
// - THE HASH IS KEYED, by secrets drawn from the OS once per process,
//   so no collision can be computed ahead of time. A fork INHERITS
//   them: a core's maps were indexed before it was forked, and a
//   reseed would strand every one.
// - A PROBE PAST THE TRIPWIRE REKEYS THE MAP under SipHash-1-3 —
//   a seed-independent weakness in the fast hash, or a leaked seed,
//   costs that one map a slower hash, never a quadratic one.
// The index finds a key's slot; its shapes are below ("The index").

// The chunks a probe may step past its home before the map is filed
// again keyed. An honest table five to a chunk walks up to a dozen at a
// million keys, one more each time the table doubles; a chain an
// adversary built fills a chunk per seven colliding keys and passes 64
// within a few hundred.
enum { PROBE_TRIPWIRE = 64 };

// The fast hash's seed and secret; then SipHash's key.
uint64_t avra_text_key[2];
static uint64_t g_sip_key[2];

static uint64_t splitmix(uint64_t* x) {
    uint64_t z = (*x += 0x9e3779b97f4a7c15ull);
    z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ull;
    z = (z ^ (z >> 27)) * 0x94d049bb133111ebull;
    return z ^ (z >> 31);
}

// n words of the kernel's entropy; the clock and the address space
// when it has none to give, which the tripwire still bounds.
static void os_entropy(uint64_t* w, size_t n) {
#ifdef __APPLE__
    arc4random_buf(w, n * sizeof *w);
#elif defined(__wasm32__)
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    uint64_t x = (uint64_t)t.tv_nsec ^ ((uint64_t)t.tv_sec << 32) ^ (uint64_t)(uintptr_t)&t ^ (uint64_t)getpid();
    for (size_t i = 0; i < n; i++) w[i] = splitmix(&x);
#else
    size_t got = 0;
    while (got < n * sizeof *w) {
        ssize_t r = getrandom((char*)w + got, n * sizeof *w - got, 0);
        if (r > 0) { got += (size_t)r; continue; }
        if (r < 0 && errno == EINTR) continue;
        struct timespec t;
        clock_gettime(CLOCK_MONOTONIC, &t);
        uint64_t x = (uint64_t)t.tv_nsec ^ ((uint64_t)t.tv_sec << 32) ^ (uint64_t)(uintptr_t)&t ^ (uint64_t)getpid();
        for (size_t i = 0; i < n; i++) w[i] = splitmix(&x);
        return;
    }
#endif
}

static inline uint64_t wide_mix(uint64_t a, uint64_t b) {
    __uint128_t r = (__uint128_t)a * b;
    return (uint64_t)r ^ (uint64_t)(r >> 64);
}

// Drawn before any program code runs; `AVRA_HASH_SEED` pins them, so a
// run can be replayed. The seed never reaches output: a map iterates
// in written order.
__attribute__((constructor(101)))
static void hash_seeded(void) {
    uint64_t w[4];
#if AVRA_INSTRUMENTS
    const char* pinned = getenv(AVRA_SET_HASH_SEED);
#else
    const char* pinned = NULL;
#endif
    if (pinned) {
        uint64_t x = avra_number(pinned, 0);
        for (int i = 0; i < 4; i++) w[i] = splitmix(&x);
    } else {
        os_entropy(w, 4);
    }
    avra_text_key[0] = w[0];
    avra_text_key[1] = w[1] | 1;
    g_sip_key[0] = w[2];
    g_sip_key[1] = w[3];
}

static inline uint64_t read8(const uint8_t* p) { uint64_t v; memcpy(&v, p, 8); return v; }
static inline uint64_t read4(const uint8_t* p) { uint32_t v; memcpy(&v, p, 4); return v; }

// The fast hash: wyhash's shape, every secret the process's own.
__attribute__((always_inline))
static inline uint64_t fast_hash(const char* s, size_t n) {
    const uint8_t* p = (const uint8_t*)s;
    const uint64_t* k = avra_text_key;
    uint64_t seed = k[0], a, b;
    if (__builtin_expect(n <= 16, 1)) {
        if (n >= 4) {
            size_t q = (n >> 3) << 2;
            a = (read4(p) << 32) | read4(p + q);
            b = (read4(p + n - 4) << 32) | read4(p + n - 4 - q);
        } else if (n > 0) {
            a = ((uint64_t)p[0] << 16) | ((uint64_t)p[n >> 1] << 8) | p[n - 1];
            b = 0;
        } else {
            a = b = 0;
        }
    } else {
        size_t i = n;
        for (; i > 16; i -= 16, p += 16) seed = wide_mix(read8(p) ^ k[1], read8(p + 8) ^ seed);
        a = read8(p + i - 16);
        b = read8(p + i - 8);
    }
    __uint128_t r = (__uint128_t)(a ^ k[1]) * (b ^ seed);
    return wide_mix((uint64_t)r ^ k[0] ^ n, (uint64_t)(r >> 64) ^ k[1]);
}

#define SIP_ROTL(x, b) (uint64_t)(((x) << (b)) | ((x) >> (64 - (b))))
#define SIP_ROUND do { \
    v0 += v1; v1 = SIP_ROTL(v1, 13); v1 ^= v0; v0 = SIP_ROTL(v0, 32); \
    v2 += v3; v3 = SIP_ROTL(v3, 16); v3 ^= v2; \
    v0 += v3; v3 = SIP_ROTL(v3, 21); v3 ^= v0; \
    v2 += v1; v1 = SIP_ROTL(v1, 17); v1 ^= v2; v2 = SIP_ROTL(v2, 32); \
} while (0)

// SipHash-1-3 under the process's key: what a rekeyed map files by.
// Out of line, so the fast path carries none of it.
__attribute__((noinline, cold))
static uint64_t sip_hash(uint64_t k0, uint64_t k1, const char* s, size_t n) {
    const uint8_t* p = (const uint8_t*)s;
    uint64_t v0 = 0x736f6d6570736575ull ^ k0, v1 = 0x646f72616e646f6dull ^ k1;
    uint64_t v2 = 0x6c7967656e657261ull ^ k0, v3 = 0x7465646279746573ull ^ k1;
    for (const uint8_t* end = p + (n & ~(size_t)7); p != end; p += 8) {
        uint64_t m = read8(p);
        v3 ^= m;
        SIP_ROUND;
        v0 ^= m;
    }
    uint64_t last = (uint64_t)n << 56;
    for (size_t i = 0; i < (n & 7); i++) last |= (uint64_t)p[i] << (8 * i);
    v3 ^= last;
    SIP_ROUND;
    v0 ^= last;
    v2 ^= 0xff;
    SIP_ROUND;
    SIP_ROUND;
    SIP_ROUND;
    return v0 ^ v1 ^ v2 ^ v3;
}

// The word `k` under the process's own SipHash keys, twice, the keys swapped for the second: 128 bits no other process
// draws alike.
void avra_word_keyed(int64_t k, uint64_t out[2]) {
    out[0] = sip_hash(g_sip_key[0], g_sip_key[1], (const char*)&k, 8);
    out[1] = sip_hash(g_sip_key[1], g_sip_key[0], (const char*)&k, 8);
}

// ── The index ───────────────────────────────────────────────────
//
// A map's index is ONE block: a head, then what its mode keeps.
// - UNBUILT (icap 0, no block): static data arrives so, and so does a
//   fresh map; the first lookup builds the index its keys need.
// - SMALL (icap -1): up to SMALL entries, in entry order an 8-bit tag of
//   each key's hash and the hash's low 32 bits — the head, the tags and
//   the bits 64 bytes. A lookup compares the eight tags at once, the
//   bits where a tag matches, and the text only then — no table.
// - CHUNKED (icap > 0, a power of two): `icap` chunks of one cache line
//   each — seven tags, an overflow count, seven words. A word is an
//   entry's slot + 1 in its low half (0 is none) and the low 32 bits of
//   its key's hash above; its tag, 7 bits of the same hash with the top
//   bit set (0 is an empty place). A lookup reads its home chunk, compares
//   the seven tags at once, reads only the words whose tag matches and
//   whose hash bits agree, and the text only then: one cache line, most
//   often, for a hit or a miss. A chunk's OVERFLOW counts the keys whose
//   probe passed it full, so a miss ends at the first chunk nothing
//   passed — a remove frees its place and counts its passes back, and the
//   index never holds a tombstone. Chunks step by growing strides (one,
//   two, three, …), which visits every chunk of a power-of-two table. A
//   word carries its key's hash bits, so the table grows without hashing
//   a key again.
//
// A REMOVE LEAVES A HOLE IN THE ENTRIES, never a shift: the entry's key
// and value are released and its cells zeroed (a hole's key is NULL), so
// the rest keep their slots and their order. The holes close up in one
// pass once they outnumber the live entries, which keeps a remove O(1)
// amortized. A SMALL map has no holes: it shifts its eight cells at most.
//
// THE ENTRIES ARE SHARED, NEVER COPIED, by a walk and a clone: a walk
// is handed the map's own arrays, retained, when they hold no hole, and a
// write into the map copies an array first while anything else holds it
// — so a walk reads the entries in place and still walks the snapshot it
// began on, and a clone shares them until its first write.

enum { SMALL = 8, CHUNK_SLOTS = 7, CHUNK_FILL = 5, CHUNK_BYTES = 64, GROW_FOUR_BELOW = 64 };

typedef struct {
    uint8_t tag[CHUNK_SLOTS];
    uint8_t overflow;  // the probes that passed this chunk full; 255 is past counting, and never falls
    int64_t word[CHUNK_SLOTS];
} Chunk;
_Static_assert(sizeof(Chunk) == CHUNK_BYTES, "a chunk is one cache line");

typedef struct {
    uint64_t meta;  // the generation << 1 | which hash filed it (set: the keyed fallback)
    int64_t filed;  // the words a table holds
    int64_t holes;  // entries a remove emptied, not yet closed up
} IndexHead;

// The head sits in its own cache line before a table's chunks, so the
// chunks are aligned; a SMALL index is the head, its tags and its hash
// bits, 64 bytes.
enum { HEAD_BYTES = CHUNK_BYTES };
_Static_assert(sizeof(IndexHead) <= HEAD_BYTES, "the index head fits its line");
typedef struct { uint8_t tag[SMALL]; uint32_t h32[SMALL]; } SmallIndex;
enum { SMALL_BYTES = sizeof(IndexHead) + sizeof(SmallIndex) };
_Static_assert(SMALL_BYTES <= CHUNK_BYTES, "a small index fits one cache line");

#if __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "the map's tags are read as little-endian words"
#endif

// Lanes compared a word at a time. A match may be reported past a true
// one (a borrow crossing a lane); every match is checked against its
// word or its tag, so a false one costs a compare and no more.
static const uint64_t LANES8_LO = 0x0101010101010101ull;
// the seven tag lanes of a chunk's first word, its overflow byte left out
static const uint64_t TAG_LANES = 0x0080808080808080ull;

static inline uint64_t word_at(const void* p) { uint64_t v; memcpy(&v, p, 8); return v; }

static inline uint64_t tags_matching(uint64_t tags, uint8_t tag) {
    uint64_t x = tags ^ (LANES8_LO * tag);
    return (x - LANES8_LO) & ~x & TAG_LANES;
}

static inline uint64_t tags_empty(uint64_t tags) { return ~tags & TAG_LANES; }

// the same over all eight lanes: a SMALL index's tags
static inline uint64_t tags_matching_all(uint64_t tags, uint8_t tag) {
    uint64_t x = tags ^ (LANES8_LO * tag);
    return (x - LANES8_LO) & ~x & (TAG_LANES | 0x8000000000000000ull);
}

static inline int lane_of(uint64_t bits) { return __builtin_ctzll(bits) >> 3; }

// The head begins the block: a SMALL index follows it at once, a table's
// chunks at the next cache line.
static inline int64_t head_bytes(int64_t icap) { return icap < 0 ? (int64_t)sizeof(IndexHead) : HEAD_BYTES; }
static inline IndexHead* index_head(AvraMap* m) { return (IndexHead*)((char*)m->index - head_bytes(m->icap)); }

// A block for an index of `icap`, zeroed: a SMALL one from the slab a
// box comes from — it needs no alignment — and a table's aligned by hand
// to the cache line its chunks fill, the allocation it came from kept in
// the head line's last word. The system allocator's aligned path costs a
// growing map more than its growth: measured, a third of a thousand-key
// build.
enum { HEAD_RAW = HEAD_BYTES / (int)sizeof(void*) - 1 };
_Static_assert(sizeof(IndexHead) <= HEAD_RAW * sizeof(void*), "the head leaves its line's last word free");

static void* index_block(int64_t icap, size_t bytes) {
    if (icap < 0) {
#if AVRA_SLABS
        void* small = slab_alloc(bytes);
        memset(small, 0, bytes);
        return small;
#else
        void* small = zeroed(1, bytes);
        if (small == NULL) avra_trap("out of memory"); // LICENSED traps.defect: the system refused memory
        return small;
#endif
    }
    char* raw = (char*)zeroed(1, bytes + CHUNK_BYTES);
    if (raw == NULL) avra_trap("out of memory"); // LICENSED traps.defect: the system refused memory
    void** block = (void**)(((uintptr_t)raw + CHUNK_BYTES - 1) & ~(uintptr_t)(CHUNK_BYTES - 1));
    block[HEAD_RAW] = raw;
    return block;
}

static void index_block_freed(void* block, int64_t icap) {
    if (icap < 0) {
#if AVRA_SLABS
        if (is_slab(block)) { slab_free(block); return; }
#endif
        mem_freed(block);
        return;
    }
    mem_freed(((void**)block)[HEAD_RAW]);
}
static inline Chunk* index_chunks(AvraMap* m) { return (Chunk*)m->index; }
static inline SmallIndex* index_small(AvraMap* m) { return (SmallIndex*)m->index; }

static inline uint8_t chunk_tag(uint32_t h32) { return (uint8_t)(0x80 | ((h32 >> 25) & 0x7f)); }
// a SMALL tag reads the hash's top bits, apart from the 32 its entry keeps
static inline uint8_t small_tag(uint64_t h) { return (uint8_t)(0x80 | (h >> 57)); }

// The generations: a number no other building of any index is given,
// so a probe's word can say which index it walked. The last number is
// SPENT: an index that wears it hands out no word at all.
enum { GEN_BITS = 36 };
static const uint64_t GEN_SPENT = ((uint64_t)1 << GEN_BITS) - 1;
static uint64_t g_index_gen;

static uint64_t gen_minted(void) {
    uint64_t gen = __atomic_add_fetch(&g_index_gen, 1, __ATOMIC_RELAXED);
    return gen < GEN_SPENT ? gen : GEN_SPENT;
}

static inline int map_keyed(AvraMap* m) { return m->index ? (int)(index_head(m)->meta & 1) : 0; }
static inline uint64_t map_gen(AvraMap* m) { return index_head(m)->meta >> 1; }
static inline int64_t map_holes(AvraMap* m) { return m->index ? index_head(m)->holes : 0; }

// A new generation for an index whose places a probe's word may name:
// what a remove does, since it frees a place an earlier miss passed.
static inline void index_regenerated(AvraMap* m) {
    IndexHead* h = index_head(m);
    h->meta = (gen_minted() << 1) | (h->meta & 1);
}

__attribute__((always_inline))
static inline uint64_t key_hash(int keyed, const char* key) {
    size_t n = str_len(key);
    return __builtin_expect(keyed, 0) ? sip_hash(g_sip_key[0], g_sip_key[1], key, n) : fast_hash(key, n);
}


// A map's key is one word: a text box's address, the key itself when the
// map holds words, the index of the key's first cell in its keys array
// when it holds its keys as cells, or the address of the key's words when
// they are whole words alone. These read it by the map's class.
typedef int64_t MapKey;

// Whether a map keeps a value under each key: a set keeps none.
static inline int map_valued(const AvraMap* m) { return m->vals != NULL; }

// Whether a map's keys are machine words.
static inline int map_words(const AvraMap* m) { return m->key_class == AVRA_KEYS_WORDS; }

// Whether a map holds each key inline, as its cells or as its words.
static inline int map_celled(const AvraMap* m) {
    return m->key_class >= AVRA_KEYS_CELLS && m->key_class < AVRA_KEYS_CELLS_END;
}

// Whether a celled map's keys are whole words alone.
static inline int map_plain_cells(const AvraMap* m) { return m->key_class >= AVRA_KEYS_PLAIN; }

// How many cells a celled map's key fills.
static inline int64_t key_width(const AvraMap* m) {
    return m->key_class - (map_plain_cells(m) ? AVRA_KEYS_PLAIN : AVRA_KEYS_CELLS);
}

// How many cells of the keys array one key fills: its cells for a celled map, else one.
static inline int64_t map_stride(const AvraMap* m) { return map_celled(m) ? key_width(m) : 1; }

// The descriptor a map keyed by a composite key type holds as its class; null for every class the runtime keeps.
static inline const AvraArray* map_described(const AvraMap* m) {
    return m->key_class >= AVRA_KEYS_CELLS_END ? (const AvraArray*)(uintptr_t)m->key_class : NULL;
}

// How a probe reads a map's keys, fixed by the row that asks: PLAIN by the map's own class, text or
// words, which runs no code but the runtime's; DESCRIBED through the composite key type's own hash and
// equality; CELLS a key's cells in the keys array, by their marks; AT a key's words where they stand;
// THERE a key's cells in another map's keys array, which a `CellsThere` names, so no key is copied to ask.
// A row of a plain map never asks another path, so its probe reaches no call out and reads no stride.
typedef enum { KEYS_PLAIN, KEYS_DESCRIBED, KEYS_CELLS, KEYS_AT, KEYS_THERE } KeyPath;

// The cells of a key from cell `at` of the keys array `keys`.
typedef struct { const AvraArray* keys; int64_t at; } CellsThere;

// The path a map of any class is probed by.
static inline KeyPath map_key_path(const AvraMap* m) {
    if (map_described(m)) return KEYS_DESCRIBED;
    if (!map_celled(m)) return KEYS_PLAIN;
    return map_plain_cells(m) ? KEYS_AT : KEYS_CELLS;
}

// How many keys the keys array `keys` holds, a hole counted: a cell each, else the stride each.
static inline int64_t map_slots(const AvraMap* m, const AvraArray* keys, KeyPath kp) {
    if (kp == KEYS_CELLS || kp == KEYS_THERE) return keys->len / (m->key_class - AVRA_KEYS_CELLS);
    if (kp == KEYS_AT) return keys->len / (m->key_class - AVRA_KEYS_PLAIN);
    return keys->len;
}

// The key slot `s` of `keys` holds, as a probe compares it.
static inline MapKey map_key_of(const AvraMap* m, const AvraArray* keys, int64_t s, KeyPath kp) {
    if (kp == KEYS_CELLS || kp == KEYS_THERE) return s * (m->key_class - AVRA_KEYS_CELLS);
    if (kp == KEYS_AT) return (MapKey)(uintptr_t)(keys->data + s * (m->key_class - AVRA_KEYS_PLAIN));
    return keys->data[s];
}

// A composite key's hash, its type's own fold under the process's seeds — or, past the probe
// tripwire, under the SipHash secrets, which the fold takes as its seeds.
__attribute__((always_inline))
static inline uint64_t described_hash(const AvraArray* ops, int keyed, MapKey k) {
    AvraKeyHash hash = (AvraKeyHash)(uintptr_t)ops->data[0];
    return __builtin_expect(keyed, 0) ? hash(k, g_sip_key[0], g_sip_key[1]) : hash(k, avra_text_key[0], avra_text_key[1]); // LICENSED calls.no_unwind: the compiler lays no descriptor out, so this is the runtime's own reading of a shape
}

__attribute__((always_inline))
static inline uint64_t word_hash(int keyed, int64_t k) {
    return __builtin_expect(keyed, 0) ? sip_hash(g_sip_key[0], g_sip_key[1], (const char*)&k, 8)
                                      : wide_mix((uint64_t)k ^ avra_text_key[0], avra_text_key[1]);
}

static uint64_t shape_hash(int64_t k, uint64_t s0, uint64_t s1);
static int64_t shape_same(int64_t x, int64_t y);

// A KEY'S CELL, read alike wherever a key's cells are walked: a word as itself, a box by its shape, an absent
// cell apart from a present zero. `cells_*` and `shape_*` walk cells laid two ways and read each by these two.
__attribute__((always_inline))
static inline uint64_t cell_part(uint8_t mark, int64_t word, uint64_t s0, uint64_t s1) {
    uint64_t part = (mark & MARK_OWNED) ? shape_hash(word, s0, s1) : (uint64_t)word;
    return part ^ ((uint64_t)(mark & MARK_ABSENT) << 62);
}

__attribute__((always_inline))
static inline int cell_alike(uint8_t ma, int64_t x, uint8_t mb, int64_t y) {
    if ((ma ^ mb) & MARK_ABSENT) return 0;
    return x == y || ((ma & mb & MARK_OWNED) && shape_same(x, y));
}

// A key laid as the `n` cells of `keys` from `at`, folded cell by cell and mixed once.
__attribute__((always_inline))
static inline uint64_t cells_hash(const AvraArray* keys, int64_t at, int64_t n, uint64_t s0, uint64_t s1) {
    const int64_t* cell = keys->data + at;
    uint64_t fold = (uint64_t)n ^ s0;
    for (int64_t i = 0; i < n; i++) {
        fold = (fold ^ cell_part(avra_mark_at(keys, at + i), cell[i], s0, s1)) * 0x9e3779b97f4a7c15ull;
        fold ^= fold >> 29;
    }
    return wide_mix(fold, s1);
}

// Whether the `n` cells of `xs` from `a` and of `ys` from `b` read alike, cell by cell.
__attribute__((always_inline))
static inline int cells_same(const AvraArray* xs, int64_t a, const AvraArray* ys, int64_t b, int64_t n) {
    const int64_t* x = xs->data + a;
    const int64_t* y = ys->data + b;
    for (int64_t i = 0; i < n; i++)
        if (!cell_alike(avra_mark_at(xs, a + i), x[i], avra_mark_at(ys, b + i), y[i])) return 0;
    return 1;
}

// A key of `n` whole words at `w`, folded word by word and mixed once.
__attribute__((always_inline))
static inline uint64_t words_hash(const int64_t* w, int64_t n, uint64_t s0, uint64_t s1) {
    uint64_t fold = (uint64_t)n ^ s0;
    for (int64_t i = 0; i < n; i++) {
        fold = (fold ^ (uint64_t)w[i]) * 0x9e3779b97f4a7c15ull;
        fold ^= fold >> 29;
    }
    return wide_mix(fold, s1);
}

// Whether the keys of `n` whole words at `a` and at `b` hold the same words.
__attribute__((always_inline))
static inline int words_same(const int64_t* a, const int64_t* b, int64_t n) {
    for (int64_t i = 0; i < n; i++) {
        if (a[i] != b[i]) return 0;
    }
    return 1;
}

__attribute__((always_inline))
static inline uint64_t map_key_hash(const AvraMap* m, int keyed, MapKey k, KeyPath kp) {
    if (kp == KEYS_DESCRIBED) return described_hash(map_described(m), keyed, k);
    if (kp == KEYS_CELLS || kp == KEYS_THERE) {
        int64_t n = m->key_class - AVRA_KEYS_CELLS;
        const AvraArray* keys = kp == KEYS_THERE ? ((const CellsThere*)(uintptr_t)k)->keys : m->keys;
        int64_t at = kp == KEYS_THERE ? ((const CellsThere*)(uintptr_t)k)->at : k;
        return __builtin_expect(keyed, 0) ? cells_hash(keys, at, n, g_sip_key[0], g_sip_key[1])
                                          : cells_hash(keys, at, n, avra_text_key[0], avra_text_key[1]);
    }
    if (kp == KEYS_AT) {
        const int64_t* w = (const int64_t*)(uintptr_t)k;
        int64_t n = m->key_class - AVRA_KEYS_PLAIN;
        return __builtin_expect(keyed, 0) ? words_hash(w, n, g_sip_key[0], g_sip_key[1])
                                          : words_hash(w, n, avra_text_key[0], avra_text_key[1]);
    }
    if (map_words(m)) return word_hash(keyed, k);
    return key_hash(keyed, (const char*)(uintptr_t)k);
}

__attribute__((always_inline))
static inline int map_key_same(const AvraMap* m, MapKey a, MapKey b, KeyPath kp) {
    if (kp == KEYS_THERE) {
        const CellsThere* there = (const CellsThere*)(uintptr_t)b;
        return cells_same(m->keys, a, there->keys, there->at, m->key_class - AVRA_KEYS_CELLS);
    }
    if (a == b) return 1;
    if (kp == KEYS_DESCRIBED) return ((AvraKeySame)(uintptr_t)map_described(m)->data[1])(a, b) != 0; // LICENSED calls.no_unwind: the compiler lays no descriptor out, so this is the runtime's own reading of a shape
    if (kp == KEYS_CELLS) return cells_same(m->keys, a, m->keys, b, m->key_class - AVRA_KEYS_CELLS);
    if (kp == KEYS_AT) return words_same((const int64_t*)(uintptr_t)a, (const int64_t*)(uintptr_t)b, m->key_class - AVRA_KEYS_PLAIN);
    if (map_words(m)) return 0;
    return avra_streq((const char*)(uintptr_t)a, (const char*)(uintptr_t)b);
}

// A celled map's hole: its key's first cell so marked, which no key's cell is — a word map spends
// MARK_ABSENT on its holes, and a celled key's own cell may be absent.
enum { MARK_HOLE = 8 };

// Whether entry `i` stands: a text map's hole is a null key, a word map's
// a key marked absent, since every word is some key, and a celled map's a
// first cell marked a hole.
static inline int map_entry_live(const AvraMap* m, const AvraArray* keys, int64_t i) {
    if (map_celled(m)) return !(avra_mark_at(keys, i * map_stride(m)) & MARK_HOLE);
    return map_words(m) ? !(avra_mark_at(keys, i) & MARK_ABSENT) : keys->data[i] != 0;
}

static inline int64_t index_word(uint32_t h32, int64_t slot) {
    return (int64_t)(((uint64_t)h32 << 32) | (uint64_t)(slot + 1));
}

// The index block's bytes, its head included; none while unbuilt.
static inline int64_t index_bytes(AvraMap* m) {
    if (!m->index) return 0;
    return m->icap < 0 ? SMALL_BYTES : HEAD_BYTES + m->icap * CHUNK_BYTES;
}

static void index_free(AvraMap* m) {
    acc_add(ACC_INDEX, -index_bytes(m), m);
    if (m->index) index_block_freed(index_head(m), m->icap);
    m->index = NULL;
    m->icap = 0;
}

// A fresh block for `icap` (SMALL's -1, or a table's chunks), zeroed —
// every place empty, every count nothing — keyed as asked and carrying
// the map's holes over.
static void index_made(AvraMap* m, int64_t icap, int keyed) {
    if (icap >= CELL_CEILING || icap == 0 || icap < -1) avra_trap(WORDS("a map grew past any possible size — a corrupted box")); // LICENSED traps.defect: a corrupted box
    int64_t holes = map_holes(m);
    index_free(m);
    size_t bytes = icap < 0 ? SMALL_BYTES : HEAD_BYTES + (size_t)icap * CHUNK_BYTES;
    void* block = index_block(icap, bytes);
    IndexHead* h = (IndexHead*)block;
    // a SMALL index wears no generation: a word handed to it is checked against its own tags
    // (a miss) or its slot's key (a hit), so the mint — an atomic add — is spent only on a table
    h->meta = (icap < 0 ? 0 : gen_minted() << 1) | (keyed ? 1 : 0);
    h->filed = 0;
    h->holes = holes;
    m->index = (int64_t*)((char*)block + head_bytes(icap));
    m->icap = icap;
    acc_add(ACC_INDEX, index_bytes(m), m);
    mem_ceiling_check(0);
}

// The chunk a probe from `home` reaches after `walked` steps.
static inline uint64_t chunk_step(uint64_t c, int64_t walked, uint64_t mask) { return (c + (uint64_t)walked) & mask; }

// Files slot `s` under hash bits `h32` in the first chunk of its probe
// with an empty place, counting a pass on each full chunk before it;
// answers how many chunks past home that was.
static int64_t index_filed(AvraMap* m, uint32_t h32, int64_t s) {
    Chunk* chunks = index_chunks(m);
    uint64_t mask = (uint64_t)m->icap - 1, c = h32 & mask;
    int64_t walked = 0;
    uint64_t free;
    while ((free = tags_empty(word_at(chunks[c].tag))) == 0) {
        if (chunks[c].overflow != 255) chunks[c].overflow++;
        c = chunk_step(c, ++walked, mask);
    }
    int lane = lane_of(free);
    chunks[c].tag[lane] = chunk_tag(h32);
    chunks[c].word[lane] = index_word(h32, s);
    index_head(m)->filed++;
    return walked;
}

// The chunks a map of `n` entries files into: the least power of two
// that holds them six to a chunk.
static int64_t table_for(int64_t n) {
    int64_t icap = 1;
    while (n > icap * CHUNK_FILL) icap *= 2;
    return icap;
}

static void index_rehashed(AvraMap* m, int64_t icap, int keyed, KeyPath kp);

// A probe past the tripwire, in chunks; and a map that passed it, filed
// again under the keyed hash.
static inline int past_tripwire(int64_t walked) { return walked > PROBE_TRIPWIRE; }

__attribute__((noinline, cold))
static void map_rekeyed(AvraMap* m, KeyPath kp) {
    index_rehashed(m, m->icap, 1, kp);
}

// Every live entry filed afresh, its key HASHED again, into a table of
// `icap` chunks (or the tags of a SMALL index, for -1) under the hash
// `keyed` names. A key the fast hash files past the tripwire files them
// all again, keyed.
static void index_rehashed(AvraMap* m, int64_t icap, int keyed, KeyPath kp) {
    index_made(m, icap, keyed);
    AvraArray* keys = m->keys;
    int64_t n = map_slots(m, keys, kp);
    if (icap < 0) {
        for (int64_t s = 0; s < n; s++) {
            uint64_t h = map_key_hash(m, 0, map_key_of(m, keys, s, kp), kp);
            index_small(m)->tag[s] = small_tag(h);
            index_small(m)->h32[s] = (uint32_t)h;
        }
        return;
    }
    for (int64_t s = 0; s < n; s++) {
        if (!map_entry_live(m, keys, s)) continue;
        if (past_tripwire(index_filed(m, (uint32_t)map_key_hash(m, keyed, map_key_of(m, keys, s, kp), kp), s)) && !keyed) { index_rehashed(m, icap, 1, kp); return; }
    }
}

// The words of a table filed again into one of `icap` chunks, by the
// hash bits each word carries — no key is read — then slot `s` under
// `h32` when `s` is not negative. A word filed past the tripwire hashes
// every key again, keyed; a keyed table files on, having no stronger
// hash to fall back to.
static void index_refiled(AvraMap* m, int64_t icap, uint32_t h32, int64_t s, KeyPath kp) {
    int64_t old_cap = m->icap;
    IndexHead* old = index_head(m);
    int64_t holes = old->holes;
    int keyed = (int)(old->meta & 1);
    Chunk* chunks = index_chunks(m);
    // detached, so index_made leaves the old block to be read
    acc_add(ACC_INDEX, -index_bytes(m), m);
    m->index = NULL;
    m->icap = 0;
    index_made(m, icap, keyed);
    index_head(m)->holes = holes;
    int passed = 0;
    for (int64_t c = 0; c < old_cap && !(passed && !keyed); c++) {
        for (int lane = 0; lane < CHUNK_SLOTS; lane++) {
            int64_t w = chunks[c].word[lane];
            if ((uint32_t)w == 0) continue;
            passed |= past_tripwire(index_filed(m, (uint32_t)((uint64_t)w >> 32), (int64_t)(uint32_t)w - 1));
        }
    }
    index_block_freed(old, old_cap);
    if (!(passed && !keyed) && s >= 0) passed |= past_tripwire(index_filed(m, h32, s));
    if (passed && !keyed) index_rehashed(m, icap, 1, kp);
}

// A SMALL index outgrown by slot `s`: its entries filed into a table by
// the hash bits each kept — no key is read — then `s` under `h32`.
static void index_grown(AvraMap* m, uint32_t h32, int64_t s) {
    SmallIndex held = *index_small(m);
    index_made(m, table_for(s + 1), 0);
    for (int64_t i = 0; i < s; i++) index_filed(m, held.h32[i], i);
    index_filed(m, h32, s);
}

static AvraMap* map_made(int64_t n, int64_t key_class, int valued) {
    AvraMap* m = (AvraMap*)box_alloc(sizeof(AvraMap), KIND_MAP);
    m->key_class = key_class;
    m->keys = (AvraArray*)(n > 0 ? avra_array_sized(n * map_stride(m)) : avra_array_new());
    m->vals = !valued ? NULL : (AvraArray*)(n > 0 ? avra_array_sized(n) : avra_array_new());
    m->index = NULL;
    m->icap = 0;
    if (n > SMALL) index_made(m, table_for(n), 0);
    return m;
}

void* avra_map_new(void) { return map_made(0, AVRA_KEYS_TEXT, 1); }

// A map keyed by machine words: an int, a bool, a payload-free enum.
void* avra_map_w_new(void) { return map_made(0, AVRA_KEYS_WORDS, 1); }

// A map that will hold `n` keys — a literal of `n` pairs: its arrays reserved for them, and past
// a SMALL map's count its table made at the size they need, so the writes that fill it grow
// nothing.
void* avra_map_sized(int64_t n) { return map_made(n, AVRA_KEYS_TEXT, 1); }

void* avra_map_w_sized(int64_t n) { return map_made(n, AVRA_KEYS_WORDS, 1); }

int64_t avra_text_key_hash(const char* s);
int64_t avra_bytes_key_hash(const char* b);
int64_t avra_bytes_eq(const char* a, const char* b);

// What a key's box is read as: its octets, or a list of cells. Text and octets are one leaf — a text read out of
// octets keeps the octets' box, so its kind says how it was made and never what it is.
static int32_t shape_leaf(const void* p) {
    int32_t k = avra_kind((const Header*)p - 1);
    return k == KIND_STATIC || KIND_SHAPE(k) == KIND_STR || KIND_SHAPE(k) == KIND_BYTES ? KIND_BYTES : KIND_ARRAY;
}

// A KEY READ BY ITS SHAPE: every box says its kind and every cell whether it holds a box, so one walk
// hashes and compares any record, enum or list a program keys a map by — text and octets by their
// bytes, a list cell by cell, a box a cell holds by its own walk. Equal keys fold alike, so they hash equal. An
// absent box — a nullable part's null — holds no header and folds as nothing.
static uint64_t shape_hash(int64_t k, uint64_t s0, uint64_t s1) {
    if (!k) return wide_mix(s0, s1);
    int32_t kind = shape_leaf((const void*)(uintptr_t)k);
    if (kind == KIND_BYTES) return wide_mix((uint64_t)avra_bytes_key_hash((const char*)(uintptr_t)k) ^ s0, s1);
    const AvraArray* a = (const AvraArray*)(uintptr_t)k;
    uint64_t fold = wide_mix((uint64_t)a->len ^ s0, s1);
    for (int64_t i = 0; i < a->len; i++) fold = wide_mix(fold ^ cell_part(avra_mark_at(a, i), a->data[i], s0, s1), s1);
    return fold;
}

static int map_same(AvraMap* a, AvraMap* b);

// Whether two values read alike by their shape: an absent box is like another absent one alone, and two maps by what
// each holds under every key. No key holds a map, so `shape_hash` never meets one: a hash would hear its order.
static int64_t shape_same(int64_t x, int64_t y) {
    if (x == y) return 1;
    if (!x || !y) return 0;
    int32_t kx = shape_leaf((const void*)(uintptr_t)x), ky = shape_leaf((const void*)(uintptr_t)y);
    if (kx != ky) return 0;
    if (kx == KIND_BYTES) return avra_bytes_eq((const char*)(uintptr_t)x, (const char*)(uintptr_t)y) != 0;
    if (KIND_SHAPE(avra_kind((const Header*)(uintptr_t)x - 1)) == KIND_MAP) return map_same((AvraMap*)(uintptr_t)x, (AvraMap*)(uintptr_t)y);
    const AvraArray* a = (const AvraArray*)(uintptr_t)x;
    const AvraArray* b = (const AvraArray*)(uintptr_t)y;
    if (a->len != b->len) return 0;
    for (int64_t i = 0; i < a->len; i++)
        if (!cell_alike(avra_mark_at(a, i), a->data[i], avra_mark_at(b, i), b->data[i])) return 0;
    return 1;
}

// Whether two values read alike by their shape, either of them absent.
int64_t avra_shape_same(const void* x, const void* y) { return shape_same((int64_t)(uintptr_t)x, (int64_t)(uintptr_t)y); }

// A box's own key by its shape: null is apart from every box, and equal boxes fold alike.
int64_t avra_f64_bits(double v) { int64_t bits; memcpy(&bits, &v, sizeof bits); return bits; }

int64_t avra_shape_key(const void* x) {
    if (!x) return 0;
    return (int64_t)wide_mix(shape_hash((int64_t)(uintptr_t)x, 0x9e3779b97f4a7c15ull, 0xbf58476d1ce4e5b9ull), 0x94d049bb133111ebull);
}

static int64_t shape_ops_cells[2] = { (int64_t)(uintptr_t)shape_hash, (int64_t)(uintptr_t)shape_same };

// The descriptor of a key read by its shape: what a composite-keyed map is made with when no type laid one out.
static const AvraArray shape_ops = { 2, 2, shape_ops_cells, NULL, NULL };

// `ops`, else the shape's own descriptor.
static int64_t described(const void* ops) { return (int64_t)(uintptr_t)(ops ? ops : (const void*)&shape_ops); }

// A map keyed by a composite key type, hashed and compared by the descriptor `ops` its type's
// derivation laid out.
void* avra_map_g_new(const void* ops) { return map_made(0, described(ops), 1); }

void* avra_map_g_sized(int64_t n, const void* ops) { return map_made(n, described(ops), 1); }

// A set: a map of keys alone, keeping no value under any — its value column absent — under each
// key class a map has.
void* avra_set_new(void) { return map_made(0, AVRA_KEYS_TEXT, 0); }
void* avra_set_w_new(void) { return map_made(0, AVRA_KEYS_WORDS, 0); }
void* avra_set_g_new(const void* ops) { return map_made(0, described(ops), 0); }

// The class of a map whose keys are `k` cells each, laid inline past `from`: AVRA_KEYS_CELLS for cells
// read by their marks, AVRA_KEYS_PLAIN for whole words alone.
static int64_t celled(int64_t from, int64_t k) {
    if (k < 1 || k >= AVRA_KEYS_PLAIN - AVRA_KEYS_CELLS) avra_trap(WORDS("defect: a map's key is laid in no cells, or in more than a map holds inline")); // LICENSED traps.defect: the compiler sized a key no layout has
    return from + k;
}

// A map keyed by a value `k` cells wide — a record, a value enum or a nullable held in registers —
// each key laid inline in its keys array, `k` cells to an entry.
void* avra_map_c_new(int64_t k) { return map_made(0, celled(AVRA_KEYS_CELLS, k), 1); }

void* avra_map_c_sized(int64_t n, int64_t k) { return map_made(n, celled(AVRA_KEYS_CELLS, k), 1); }

// A map keyed by `k` whole words held in registers, each key laid inline as its words; a probe hands
// a row the address its words stand at.
void* avra_map_p_new(int64_t k) { return map_made(0, celled(AVRA_KEYS_PLAIN, k), 1); }

void* avra_map_p_sized(int64_t n, int64_t k) { return map_made(n, celled(AVRA_KEYS_PLAIN, k), 1); }

// Releases both arrays (their owned slots follow), then the map.
__attribute__((noinline))
static void map_reclaim(void* p) {
    AvraMap* m = (AvraMap*)p;
    avra_rc_release(m->keys);
    avra_rc_release(m->vals);
    index_free(m);
    box_free(m);
}

// THE FIRST LOOKUP BUILDS THE INDEX, out of line — a hot lookup pays
// one predictable compare. A STATIC map arrives with none: the backend
// lays out its keys and values and leaves the hash to the runtime, so
// there is ONE hash and not a copy of it in the compiler. A map of
// SMALL keys or fewer takes tags; a larger one a table SIZED FOR ITS
// KEYS under the load it keeps — a table too small for them has no
// EMPTY byte, and a miss's probe never ends.
__attribute__((noinline, cold))
static void map_index_first(AvraMap* m, KeyPath kp) {
    int64_t n = map_slots(m, m->keys, kp);
    index_rehashed(m, n <= SMALL ? -1 : table_for(n), 0, kp);
}

static inline void map_indexed(AvraMap* m, KeyPath kp) {
    if (__builtin_expect(m->icap == 0, 0)) map_index_first(m, kp);
}

// AN ARRAY THE MAP WRITES IS ITS OWN: one a walk, a clone or a list
// answered by `keys` still holds is copied first, holes and all, so
// every slot the index names stays where it was.
__attribute__((noinline, cold))
static void array_unshared(AvraArray** a) {
    AvraArray* c = (AvraArray*)array_clone(*a);
    avra_rc_release(*a);
    *a = c;
}

static inline AvraArray* map_keys_owned(AvraMap* m) {
    if (__builtin_expect(is_shared(m->keys), 0)) array_unshared(&m->keys);
    return m->keys;
}

static inline AvraArray* map_vals_owned(AvraMap* m) {
    if (__builtin_expect(is_shared(m->vals), 0)) array_unshared(&m->vals);
    return m->vals;
}

// THE PROBES, COUNTED (AVRA_MAP_STATS=1): every walk of an index, said
// at exit — how a fused read-then-write is held to one.
static int g_map_stats;
static int64_t g_map_probes;

#if AVRA_INSTRUMENTS
static void map_stats_report(void) {
    avra_say("map: %lld probes\n", (long long)g_map_probes);
}
#endif

__attribute__((constructor))
static void map_stats_settled(void) {
#if AVRA_INSTRUMENTS
    g_map_stats = avra_set_map_stats();
    if (g_map_stats) atexit(map_stats_report);
#endif
}

// Where a key's probe ended: its slot or -1; where — a hit's place, a
// miss's place to file the key (the first empty place of its probe, or a
// SMALL map's next tag) — and the key's hash and how many chunks past
// home that place is. A place is its chunk * 8 + its lane.
typedef struct { int64_t slot; uint64_t hash; uint64_t at; int64_t walked; } Probe;

__attribute__((always_inline))
static inline Probe small_probe(AvraMap* m, MapKey key, uint64_t h, KeyPath kp) {
    const SmallIndex* x = index_small(m);
    const AvraArray* keys = m->keys;
    int64_t n = map_slots(m, keys, kp);
    uint32_t h32 = (uint32_t)h;
    // a place past the entries holds tag 0, which no tag equals
    for (uint64_t b = tags_matching_all(word_at(x->tag), small_tag(h)); b; b &= b - 1) {
        int64_t s = lane_of(b);
        if (s < n && x->h32[s] == h32 && map_key_same(m, map_key_of(m, keys, s, kp), key, kp)) return (Probe){ s, h, (uint64_t)s, 0 };
    }
    return (Probe){ -1, h, (uint64_t)n, 0 };
}

// A table's probe. `placing` asks where a miss would file the key, which
// may lie past the chunk the miss ends at: that chunk ends the search
// when nothing passed it, full or not.
__attribute__((always_inline))
static inline Probe chunk_probe(AvraMap* m, MapKey key, uint64_t h, int placing, KeyPath kp) {
    uint64_t mask = (uint64_t)m->icap - 1;
    uint32_t h32 = (uint32_t)h;
    uint8_t tag = chunk_tag(h32);
    const Chunk* chunks = index_chunks(m);
    const AvraArray* keys = m->keys;
    uint64_t at = UINT64_MAX;
    int64_t at_walked = 0;
    uint64_t c = h32 & mask;
    for (int64_t walked = 0;; c = chunk_step(c, ++walked, mask)) {
        const Chunk* ch = &chunks[c];
        uint64_t tags = word_at(ch->tag);
        for (uint64_t b = tags_matching(tags, tag); b; b &= b - 1) {
            int lane = lane_of(b);
            int64_t w = ch->word[lane];
            if ((uint32_t)((uint64_t)w >> 32) != h32 || (uint32_t)w == 0) continue;
            int64_t s = (int64_t)(uint32_t)w - 1;
            if (map_key_same(m, map_key_of(m, keys, s, kp), key, kp)) return (Probe){ s, h, c * 8 + (uint64_t)lane, walked };
        }
        if (placing && at == UINT64_MAX) {
            uint64_t e = tags_empty(tags);
            if (e) { at = c * 8 + (uint64_t)lane_of(e); at_walked = walked; }
        }
        if (ch->overflow == 0) {
            if (!placing || at != UINT64_MAX) return (Probe){ -1, h, at, at_walked };
            // the key is not here; its place lies further on
            uint64_t e;
            while ((e = tags_empty(word_at(chunks[c = chunk_step(c, ++walked, mask)].tag))) == 0) {}
            return (Probe){ -1, h, c * 8 + (uint64_t)lane_of(e), walked };
        }
    }
}

__attribute__((always_inline))
static inline Probe map_probed(AvraMap* m, MapKey key, int placing, KeyPath kp) {
    map_indexed(m, kp);
    if (__builtin_expect(g_map_stats, 0)) g_map_probes++;
    // a SMALL map is never keyed: eight keys build no chain
    if (m->icap < 0) return small_probe(m, key, map_key_hash(m, 0, key, kp), kp);
    return chunk_probe(m, key, map_key_hash(m, map_keyed(m), key, kp), placing, kp);
}

__attribute__((always_inline))
static inline Probe map_probe(AvraMap* m, MapKey key, KeyPath kp) { return map_probed(m, key, 1, kp); }

// The slot a key names, or -1.
static inline int64_t map_find(AvraMap* m, MapKey key, KeyPath kp) {
    return map_probed(m, key, 0, kp).slot;
}

// Slot `s` filed at the place `at` names, `walked` chunks past home —
// -1 when a probe's word named the place and not the walk, which is
// then found, and stays -1 for a place no probe of these hash bits
// reaches — counting a pass on each chunk its probe steps over; answers
// how many that was.
static int64_t chunk_placed(AvraMap* m, uint32_t h32, uint64_t at, int64_t walked, int64_t s) {
    Chunk* chunks = index_chunks(m);
    uint64_t mask = (uint64_t)m->icap - 1, c = h32 & mask, home = at >> 3;
    if (walked < 0) {
        walked = 0;
        for (; c != home; c = chunk_step(c, ++walked, mask)) {
            if (walked >= m->icap) return -1;
        }
        c = h32 & mask;
    }
    for (int64_t k = 0; k < walked; c = chunk_step(c, ++k, mask)) {
        if (chunks[c].overflow != 255) chunks[c].overflow++;
    }
    chunks[home].tag[at & 7] = chunk_tag(h32);
    chunks[home].word[at & 7] = index_word(h32, s);
    index_head(m)->filed++;
    return walked;
}

// A NEW key appended in written order and filed where its miss said, the
// map taking its own reference to it — the index growing first where it
// must. The fresh slot's value is the caller's to push.
__attribute__((always_inline))
static inline int64_t map_filed(AvraMap* m, MapKey key, Probe p, KeyPath kp) {
    int64_t s;
    if (kp == KEYS_CELLS) {
        // the key stands staged where it was written: the keys array takes it as it lies
        m->keys->len = key + map_stride(m);
        s = key / map_stride(m);
    } else if (kp == KEYS_AT) {
        // the key's words copied in where it stands, nothing in them counted
        const int64_t* w = (const int64_t*)(uintptr_t)key;
        AvraArray* keys = map_keys_owned(m);
        int64_t n = m->key_class - AVRA_KEYS_PLAIN;
        if (keys->cap - keys->len < n) avra_array_reserve(keys, n);
        for (int64_t c = 0; c < n; c++) {
            keys->data[keys->len + c] = w[c];
            mark_put(keys, keys->len + c, 0);
        }
        keys->len += n;
        s = keys->len / n - 1;
    } else {
        if (map_words(m)) avra_array_push(map_keys_owned(m), key);
        else avra_array_push_owned(map_keys_owned(m), (void*)(uintptr_t)key);
        s = m->keys->len - 1;
    }
    if (m->icap < 0) {
        if (s < SMALL) {
            index_small(m)->tag[s] = small_tag(p.hash);
            index_small(m)->h32[s] = (uint32_t)p.hash;
        } else {
            index_grown(m, (uint32_t)p.hash, s);
        }
        return s;
    }
    uint32_t h32 = (uint32_t)p.hash;
    if (index_head(m)->filed + 1 > m->icap * CHUNK_FILL) {
        // a young table quadruples: half the re-files and the tables a growing map makes, and a
        // map still filling ends at the size doubling reaches
        index_refiled(m, (m->icap < GROW_FOUR_BELOW ? 4 : 2) * m->icap, h32, s, kp);
        return s;
    }
    int64_t walked = chunk_placed(m, h32, p.at, p.walked, s);
    if (walked < 0) walked = index_filed(m, h32, s);
    if (__builtin_expect(past_tripwire(walked) && !map_keyed(m), 0)) map_rekeyed(m, kp);
    return s;
}

// The slot a key names — a NEW key appended and filed. `*fresh` says which.
__attribute__((always_inline))
static inline int64_t map_claimed(AvraMap* m, MapKey key, int* fresh, KeyPath kp) {
    Probe p = map_probe(m, key, kp);
    *fresh = p.slot < 0;
    if (p.slot >= 0) return p.slot;
    return map_filed(m, key, p, kp);
}

// `map_claimed`, out of line: the one copy every write but a plain `set` shares.
__attribute__((noinline))
static int64_t map_claim(AvraMap* m, MapKey key, int* fresh, KeyPath kp) { return map_claimed(m, key, fresh, kp); }

// A TABLE'S LAST MISS: the hash of the key its latest probe missed, kept
// in the head line past the head, so a write under a miss's word files
// only the key that probe walked for — never another at its place.
_Static_assert(sizeof(IndexHead) + sizeof(uint64_t) <= HEAD_RAW * sizeof(void*), "the last miss fits the head line");
static inline uint64_t* table_missed(AvraMap* m) { return (uint64_t*)((char*)index_head(m) + sizeof(IndexHead)); }

// A PROBE AS ONE WORD, so the write that follows a read walks nothing:
// a hit is its slot; a miss is negative — the sign bit, the generation
// of the index it walked, where it would be filed. A miss past the
// tripwire, past what the word can hold, or in an index whose generation
// is spent is -1 and says nothing.
enum { TOKEN_AT_BITS = 27 };
static const uint64_t TOKEN_AT_MASK = ((uint64_t)1 << TOKEN_AT_BITS) - 1;

static inline int64_t probe_token(AvraMap* m, Probe p) {
    if (p.slot >= 0) return p.slot;
    uint64_t gen = map_gen(m);
    if (past_tripwire(p.walked) || p.at >> TOKEN_AT_BITS || gen == GEN_SPENT) return -1;
    if (m->icap > 0) __atomic_store_n(table_missed(m), p.hash, __ATOMIC_RELAXED);
    return (int64_t)(((uint64_t)1 << 63) | (gen << TOKEN_AT_BITS) | p.at);
}

// `map_claim` for a key whose probe a word may still hold. THE WORD IS
// BELIEVED ONLY WHERE THE MAP ITSELF CONFIRMS IT, whatever the caller
// proved: a hit's slot must hold this very key; a miss must be of the
// index the probe walked — the same generation — its key the one that
// probe walked for (a table's last miss), and its place still free:
// within one generation places only fill (a remove mints a new one),
// and this key's own arrival would have filled that one. A SMALL
// map's miss is checked against its own tags. Anything else is probed
// afresh. One copy, out of line, for every write under a token.
__attribute__((noinline))
static int64_t map_claim_at(AvraMap* m, MapKey key, int64_t token, int* fresh, KeyPath kp) {
    if (token == -1) return map_claim(m, key, fresh, kp);
    if (token >= 0) {
        if (token < map_slots(m, m->keys, kp)) {
            if (map_entry_live(m, m->keys, token) && map_key_same(m, map_key_of(m, m->keys, token, kp), key, kp)) { *fresh = 0; return token; }
        }
        return map_claim(m, key, fresh, kp);
    }
    uint64_t at = (uint64_t)token & TOKEN_AT_MASK;
    uint64_t gen = ((uint64_t)token >> TOKEN_AT_BITS) & GEN_SPENT;
    if (token == -1 || m->icap == 0 || gen != map_gen(m)) return map_claim(m, key, fresh, kp);
    Probe p;
    if (m->icap < 0) {
        // a SMALL map checks its own tags: the filing hashes the key either way, and one compare
        // of eight tags says whether it arrived since — so its remove need mint no generation
        p = small_probe(m, key, map_key_hash(m, 0, key, kp), kp);
        if (p.slot >= 0) { *fresh = 0; return p.slot; }
    } else if ((at >> 3) >= (uint64_t)m->icap || (at & 7) >= CHUNK_SLOTS || index_chunks(m)[at >> 3].tag[at & 7] != 0) {
        return map_claim(m, key, fresh, kp);
    } else {
        uint64_t h = map_key_hash(m, map_keyed(m), key, kp);
        if (h != __atomic_load_n(table_missed(m), __ATOMIC_RELAXED)) return map_claim(m, key, fresh, kp);
        p = (Probe){ -1, h, at, -1 };
    }
    *fresh = 1;
    return map_filed(m, key, p, kp);
}

int64_t avra_map_len(void* map) {
    AvraMap* m = (AvraMap*)map;
    return map_slots(m, m->keys, map_key_path(m)) - map_holes(m);
}

// Whether each entry of `a` is one of `b`'s: its key found there by one probe, where it stands, and the cells of its
// value alike. The two hold as many entries, so none of `b`'s is left over.
__attribute__((always_inline))
static inline int entries_same(AvraMap* a, AvraMap* b, KeyPath kp) {
    int64_t n = map_slots(a, a->keys, kp), width = map_celled(a) ? map_stride(a) : 1;
    int64_t wide = !a->vals || n == 0 ? 0 : a->vals->len / n;
    map_indexed(b, kp);
    for (int64_t s = 0; s < n; s++) {
        if (!map_entry_live(a, a->keys, s)) continue;
        CellsThere there = { a->keys, s * width };
        int64_t at = kp == KEYS_CELLS ? map_find(b, (MapKey)(uintptr_t)&there, KEYS_THERE)
                                      : map_find(b, map_key_of(a, a->keys, s, kp), kp);
        if (at < 0) return 0;
        if (wide && !cells_same(a->vals, s * wide, b->vals, at * wide, wide)) return 0;
    }
    return 1;
}

// Whether two maps of one type hold the same keys and the same value under each, in whatever order: their counts first,
// then one probe an entry.
static int map_same(AvraMap* a, AvraMap* b) {
    if (avra_map_len(a) != avra_map_len(b)) return 0;
    if (avra_map_len(a) == 0) return 1;
    switch (map_key_path(a)) {
        case KEYS_DESCRIBED: return entries_same(a, b, KEYS_DESCRIBED);
        case KEYS_CELLS: return entries_same(a, b, KEYS_CELLS);
        case KEYS_AT: return entries_same(a, b, KEYS_AT);
        default: return entries_same(a, b, KEYS_PLAIN);
    }
}

// The cells of `a`, `k` an entry, whose key in `keys` is not a hole, in
// order, as a fresh list — owned cells retained.
static void* array_closed(const AvraMap* m, AvraArray* a, int64_t k) {
    const AvraArray* keys = m->keys;
    int64_t n = map_slots(m, keys, map_key_path(m));
    int64_t live = 0;
    for (int64_t i = 0; i < n; i++) live += map_entry_live(m, keys, i);
    AvraArray* c = array_made(live > 0 ? live * k : ARRAY_FIRST, AVRA_CALLER(), avra_packed(a));
    for (int64_t i = 0; i < n; i++) {
        if (!map_entry_live(m, keys, i)) continue;
        for (int64_t j = i * k; j < i * k + k; j++) {
            c->data[c->len] = a->data[j];
            if (a->marks) {
                c->marks[c->len] = a->marks[j];
                if (a->marks[j] & MARK_OWNED) avra_rc_retain((void*)(uintptr_t)a->data[j]);
            }
            c->len++;
        }
    }
    return c;
}

// The map's keys in insertion order, as a fresh list — the map keeps
// its own reference to each, so the copy retains them.
void* avra_map_keys(void* map) {
    AvraMap* m = (AvraMap*)map;
    return map_holes(m) == 0 ? array_clone(m->keys) : array_closed(m, m->keys, map_stride(m));
}

// The map's values in insertion order, as a fresh list.
void* avra_map_vals(void* map) {
    AvraMap* m = (AvraMap*)map;
    return map_holes(m) == 0 ? array_clone(m->vals) : array_closed(m, m->vals, 1);
}

// WHAT A WALK READS: the map's keys, and its values, in insertion order —
// its own array, retained, when it holds no hole, else a fresh list of
// the live ones. A walk only reads it, and a write into the map while the
// walk holds it copies the array first, so the walk reads its snapshot in
// place. Never a list a program can write: `keys` and `values` answer a
// fresh one, which a binding they seed may write in place.
void* avra_map_walk_keys(void* map) {
    AvraMap* m = (AvraMap*)map;
    if (map_holes(m) == 0) { avra_rc_retain(m->keys); return m->keys; }
    return array_closed(m, m->keys, map_stride(m));
}

void* avra_map_walk_vals(void* map) {
    AvraMap* m = (AvraMap*)map;
    if (map_holes(m) == 0) { avra_rc_retain(m->vals); return m->vals; }
    return array_closed(m, m->vals, 1);
}

// The `k` cells from `from` moved down to `to`, words and marks.
static inline void cells_moved(AvraArray* a, int64_t to, int64_t from, int64_t k) {
    for (int64_t c = 0; c < k; c++) {
        a->data[to + c] = a->data[from + c];
        if (a->marks) a->marks[to + c] = a->marks[from + c];
    }
}

// Both arrays' holes closed up in one pass, the live entries keeping
// their order and their references, then every key filed again. A value
// is `k` cells; a key is the map's stride.
static void map_closed_up(AvraMap* m, int64_t k, KeyPath kp) {
    AvraArray* keys = map_keys_owned(m);
    AvraArray* vals = map_valued(m) ? map_vals_owned(m) : NULL;
    int64_t kk = map_stride(m), n = map_slots(m, keys, kp);
    int64_t j = 0;
    for (int64_t i = 0; i < n; i++) {
        if (!map_entry_live(m, keys, i)) continue;
        cells_moved(keys, j * kk, i * kk, kk);
        if (vals) cells_moved(vals, j * k, i * k, k);
        j++;
    }
    for (int64_t i = j * kk; i < keys->len; i++) {
        keys->data[i] = 0;
        if (keys->marks) keys->marks[i] = 0;
    }
    if (vals) {
        for (int64_t i = j * k; i < vals->len; i++) {
            vals->data[i] = 0;
            if (vals->marks) vals->marks[i] = 0;
        }
        vals->len = j * k;
    }
    keys->len = j * kk;
    int keyed = map_keyed(m);
    index_head(m)->holes = 0;
    index_rehashed(m, table_for(j), keyed, kp);
}

// Cell `s` of an array the map holds alone, emptied: what it owned released, its word and mark zeroed.
static inline void hole_left(AvraArray* a, int64_t s) {
    uint8_t mark = avra_mark_at(a, s);
    int64_t old = a->data[s];
    a->data[s] = 0;
    if (mark != 0) a->marks[s] = 0;
    if (mark & MARK_OWNED) avra_rc_release((void*)(uintptr_t)old);
}

// Slot `s` of a key whose hash is `h` taken out: its key and value
// released, the rest keeping their insertion order. A table empties the
// key's place — `at`, `walked` chunks past home — counts the passes its
// filing made back, and leaves a hole in the entries, closing the holes
// up once they outnumber the live entries; and it takes a new
// generation, since a place a miss passed is free now. A SMALL map shifts
// its few cells. A value is `stride` cells; a key is the map's stride.
static void map_removed(AvraMap* m, int64_t s, uint64_t h, uint64_t at, int64_t walked, int64_t stride, KeyPath kp) {
    int64_t kk = map_stride(m);
    if (m->icap < 0) {
        // eight entries at most, moved down in one loop: the calls a memmove each would cost more
        AvraArray* keys = map_keys_owned(m);
        AvraArray* vals = map_valued(m) ? map_vals_owned(m) : NULL;
        for (int64_t c = s * kk; c < (s + 1) * kk; c++) {
            if (avra_mark_at(keys, c) & MARK_OWNED) avra_rc_release((void*)(uintptr_t)keys->data[c]);
        }
        if (vals) {
            for (int64_t c = s * stride; c < (s + 1) * stride; c++) {
                if (avra_mark_at(vals, c) & MARK_OWNED) avra_rc_release((void*)(uintptr_t)vals->data[c]);
            }
        }
        SmallIndex* x = index_small(m);
        int64_t n = map_slots(m, keys, kp) - 1;
        for (int64_t i = s; i < n; i++) {
            cells_moved(keys, i * kk, (i + 1) * kk, kk);
            if (vals) cells_moved(vals, i * stride, (i + 1) * stride, stride);
            x->tag[i] = x->tag[i + 1];
            x->h32[i] = x->h32[i + 1];
        }
        keys->len = n * kk;
        for (int64_t c = n * kk; c < (n + 1) * kk; c++) mark_put(keys, c, 0);
        if (vals) {
            vals->len = n * stride;
            for (int64_t c = n * stride; c < (n + 1) * stride; c++) mark_put(vals, c, 0);
        }
        x->tag[n] = 0;
        x->h32[n] = 0;
        return;
    }
    Chunk* chunks = index_chunks(m);
    uint64_t mask = (uint64_t)m->icap - 1, c = (uint32_t)h & mask;
    chunks[at >> 3].tag[at & 7] = 0;
    chunks[at >> 3].word[at & 7] = 0;
    for (int64_t k = 0; k < walked; c = chunk_step(c, ++k, mask)) {
        if (chunks[c].overflow != 255) chunks[c].overflow--;
    }
    index_head(m)->filed--;
    AvraArray* keys = map_keys_owned(m);
    for (int64_t k = s * kk; k < (s + 1) * kk; k++) hole_left(keys, k);
    if (map_celled(m)) mark_put(keys, s * kk, MARK_HOLE);
    else if (map_words(m)) mark_put(keys, s, MARK_ABSENT);
    if (map_valued(m)) {
        AvraArray* vals = map_vals_owned(m);
        for (int64_t v = s * stride; v < (s + 1) * stride; v++) hole_left(vals, v);
    }
    IndexHead* hd = index_head(m);
    hd->holes++;
    index_regenerated(m);
    if (hd->holes * 2 > map_slots(m, m->keys, kp)) map_closed_up(m, stride, kp);
}

// A key removed, its value `stride` cells. A key that is not there removes nothing.
static inline void keyed_remove(void* map, MapKey key, int64_t stride, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    Probe p = map_probed(m, key, 0, kp);
    if (p.slot >= 0) map_removed(m, p.slot, p.hash, p.at, p.walked, stride, kp);
}

// A key removed at the slot its read's word named, which a hit's read
// before the remove already found: the word is believed only where the
// slot holds this very key, else the key is probed afresh. The text is
// not compared again where the slot holds the very box, and a table finds
// the key's place by the word naming the slot, comparing no text at all.
static inline void keyed_remove_at(void* map, MapKey key, int64_t token, int64_t stride, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    if (token < 0 || token >= map_slots(m, m->keys, kp) || m->icap == 0) { keyed_remove(map, key, stride, kp); return; }
    if (!map_entry_live(m, m->keys, token) || !map_key_same(m, map_key_of(m, m->keys, token, kp), key, kp)) { keyed_remove(map, key, stride, kp); return; }
    // a SMALL map shifts its cells by the slot alone: no hash, no place
    if (m->icap < 0) { map_removed(m, token, 0, 0, 0, stride, kp); return; }
    uint64_t h = map_key_hash(m, map_keyed(m), key, kp);
    const Chunk* chunks = index_chunks(m);
    uint64_t mask = (uint64_t)m->icap - 1, c = (uint32_t)h & mask;
    int64_t want = index_word((uint32_t)h, token);
    for (int64_t walked = 0; walked <= m->icap; c = chunk_step(c, ++walked, mask)) {
        for (uint64_t b = tags_matching(word_at(chunks[c].tag), chunk_tag((uint32_t)h)); b; b &= b - 1) {
            int lane = lane_of(b);
            if (chunks[c].word[lane] == want) { map_removed(m, token, h, c * 8 + (uint64_t)lane, walked, stride, kp); return; }
        }
        if (chunks[c].overflow == 0) break;
    }
    keyed_remove(map, key, stride, kp);
}

static inline int64_t keyed_has(void* map, MapKey key, KeyPath kp) {
    return map_find((AvraMap*)map, key, kp) >= 0;
}

// The value under a key — read only after avra_map_has said so.
static inline int64_t keyed_get(void* map, MapKey key, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int64_t s = map_find(m, key, kp);
    return s < 0 ? 0 : m->vals->data[s];
}

static inline void* keyed_get_owned(void* map, MapKey key, KeyPath kp) {
    void* v = (void*)(uintptr_t)keyed_get(map, key, kp);
    avra_rc_retain(v);
    return v;
}

// A key's ONE probe: the slot it names, or a negative word for a key
// that is not there. The reads below take that slot, so `get` hashes
// once whatever it asks after — and a write handed the word back
// (`avra_map_set_at`) walks nothing where the map confirms it.
static inline int64_t keyed_slot(void* map, MapKey key, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    return probe_token(m, map_probe(m, key, kp));
}

// The value in a slot `avra_map_slot` named.
int64_t avra_map_value_at(void* map, int64_t slot) {
    return avra_array_get(((AvraMap*)map)->vals, slot);
}

void* avra_map_value_at_owned(void* map, int64_t slot) {
    void* v = (void*)(uintptr_t)avra_map_value_at(map, slot);
    avra_rc_retain(v);
    return v;
}

// The value in a slot `avra_map_slot` named, owned: the slot's own reference
// handed out and the slot left empty, for a write at that slot that follows
// with nothing between that reads it. A slot that holds no reference of its
// own — a word, or a box whose writes are logged — answers a retained read.
void* avra_map_value_taken_at(void* map, int64_t slot) {
    AvraArray* vals = map_vals_owned((AvraMap*)map);
    if (avra_box_flags(vals) != 0 || avra_packed(vals) || !(vals->marks[slot] & MARK_OWNED)) return avra_map_value_at_owned(map, slot);
    void* v = (void*)(uintptr_t)vals->data[slot];
    vals->data[slot] = 0;
    vals->marks[slot] = 0;
    return v;
}

// Whether the value in a slot `avra_map_slot` named is there.
int64_t avra_map_present_at(void* map, int64_t slot) {
    return avra_slot_present(((AvraMap*)map)->vals, slot);
}

// A write under a key: an existing slot is overwritten (the old
// owned value released), a new key appends in written order and
// the map takes its own reference to the key. Answers the slot.
__attribute__((always_inline))
static inline int64_t map_put_at(AvraMap* m, MapKey key, int64_t token, int64_t v, KeyPath kp) {
    int fresh;
    int64_t s = map_claim_at(m, key, token, &fresh, kp);
    if (fresh) avra_array_push(map_vals_owned(m), v);
    else avra_slot_set(map_vals_owned(m), s, v);
    return s;
}

// A write under a key no probe's word names — the commonest write, so its claim is its own.
static inline int64_t map_put(AvraMap* m, MapKey key, int64_t v, KeyPath kp) {
    int fresh;
    int64_t s = map_claimed(m, key, &fresh, kp);
    if (fresh) avra_array_push(map_vals_owned(m), v);
    else avra_slot_set(map_vals_owned(m), s, v);
    return s;
}

static inline void keyed_set(void* map, MapKey key, int64_t v, KeyPath kp) {
    map_put((AvraMap*)map, key, v, kp);
}

// A nullable scalar under a key: its word, its absence in the value
// cell's mark — the slots' own law, one table over.
static inline void keyed_set_maybe(void* map, MapKey key, int64_t present, int64_t v, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int64_t s = map_put(m, key, present ? v : 0, kp);
    m->vals->marks[s] = present ? 0 : MARK_ABSENT;
}

// Whether the value under a key is there — 0 for a key that is not.
static inline int64_t keyed_value_present(void* map, MapKey key, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int64_t s = map_find(m, key, kp);
    return s >= 0 && !(m->vals->marks[s] & MARK_ABSENT);
}

static inline void keyed_set_owned(void* map, MapKey key, void* v, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int fresh;
    int64_t s = map_claim(m, key, &fresh, kp);
    if (fresh) avra_array_push_owned(map_vals_owned(m), v);
    else avra_slot_set_owned(map_vals_owned(m), s, v);
}

static inline void keyed_set_maybe_owned(void* map, MapKey key, int64_t present, void* v, KeyPath kp) {
    if (present) keyed_set_owned(map, key, v, kp);
    else keyed_set_maybe(map, key, 0, 0, kp);
}

// THE SET FAMILY UNDER A TOKEN: the write `avra_map_slot`'s word
// already found the place for. Each is its twin above, less the probe.
static inline void keyed_set_at(void* map, MapKey key, int64_t token, int64_t v, KeyPath kp) {
    map_put_at((AvraMap*)map, key, token, v, kp);
}

static inline void keyed_set_at_maybe(void* map, MapKey key, int64_t token, int64_t present, int64_t v, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int64_t s = map_put_at(m, key, token, present ? v : 0, kp);
    m->vals->marks[s] = present ? 0 : MARK_ABSENT;
}

static inline void keyed_set_at_owned(void* map, MapKey key, int64_t token, void* v, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int fresh;
    int64_t s = map_claim_at(m, key, token, &fresh, kp);
    if (fresh) avra_array_push_owned(map_vals_owned(m), v);
    else avra_slot_set_owned(map_vals_owned(m), s, v);
}

static inline void keyed_set_at_maybe_owned(void* map, MapKey key, int64_t token, int64_t present, void* v, KeyPath kp) {
    if (present) keyed_set_at_owned(map, key, token, v, kp);
    else keyed_set_at_maybe(map, key, token, 0, 0, kp);
}

// THE KEYED ROWS, three times: under a text key, under a word key for a map
// made by `avra_map_w_new`, and under a composite key's box for one made by
// `avra_map_g_new`.
int64_t avra_map_has(void* map, const char* key) { return keyed_has(map, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
int64_t avra_map_w_has(void* map, int64_t key) { return keyed_has(map, key, KEYS_PLAIN); }
int64_t avra_map_get(void* map, const char* key) { return keyed_get(map, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
int64_t avra_map_w_get(void* map, int64_t key) { return keyed_get(map, key, KEYS_PLAIN); }
void* avra_map_get_owned(void* map, const char* key) { return keyed_get_owned(map, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
void* avra_map_w_get_owned(void* map, int64_t key) { return keyed_get_owned(map, key, KEYS_PLAIN); }
int64_t avra_map_slot(void* map, const char* key) { return keyed_slot(map, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
int64_t avra_map_w_slot(void* map, int64_t key) { return keyed_slot(map, key, KEYS_PLAIN); }
void avra_map_set(void* map, const char* key, int64_t v) { keyed_set(map, (MapKey)(uintptr_t)key, v, KEYS_PLAIN); }
void avra_map_w_set(void* map, int64_t key, int64_t v) { keyed_set(map, key, v, KEYS_PLAIN); }
void avra_map_set_owned(void* map, const char* key, void* v) { keyed_set_owned(map, (MapKey)(uintptr_t)key, v, KEYS_PLAIN); }
void avra_map_w_set_owned(void* map, int64_t key, void* v) { keyed_set_owned(map, key, v, KEYS_PLAIN); }
void avra_map_set_maybe(void* map, const char* key, int64_t present, int64_t v) { keyed_set_maybe(map, (MapKey)(uintptr_t)key, present, v, KEYS_PLAIN); }
void avra_map_w_set_maybe(void* map, int64_t key, int64_t present, int64_t v) { keyed_set_maybe(map, key, present, v, KEYS_PLAIN); }
void avra_map_set_maybe_owned(void* map, const char* key, int64_t present, void* v) { keyed_set_maybe_owned(map, (MapKey)(uintptr_t)key, present, v, KEYS_PLAIN); }
void avra_map_w_set_maybe_owned(void* map, int64_t key, int64_t present, void* v) { keyed_set_maybe_owned(map, key, present, v, KEYS_PLAIN); }
int64_t avra_map_value_present(void* map, const char* key) { return keyed_value_present(map, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
int64_t avra_map_w_value_present(void* map, int64_t key) { return keyed_value_present(map, key, KEYS_PLAIN); }
void avra_map_remove(void* map, const char* key) { keyed_remove(map, (MapKey)(uintptr_t)key, 1, KEYS_PLAIN); }
void avra_map_w_remove(void* map, int64_t key) { keyed_remove(map, key, 1, KEYS_PLAIN); }
void avra_map_remove_at(void* map, const char* key, int64_t token) { keyed_remove_at(map, (MapKey)(uintptr_t)key, token, 1, KEYS_PLAIN); }
void avra_map_w_remove_at(void* map, int64_t key, int64_t token) { keyed_remove_at(map, key, token, 1, KEYS_PLAIN); }
void avra_map_set_at(void* map, const char* key, int64_t token, int64_t v) { keyed_set_at(map, (MapKey)(uintptr_t)key, token, v, KEYS_PLAIN); }
void avra_map_w_set_at(void* map, int64_t key, int64_t token, int64_t v) { keyed_set_at(map, key, token, v, KEYS_PLAIN); }
void avra_map_set_at_maybe(void* map, const char* key, int64_t token, int64_t present, int64_t v) { keyed_set_at_maybe(map, (MapKey)(uintptr_t)key, token, present, v, KEYS_PLAIN); }
void avra_map_w_set_at_maybe(void* map, int64_t key, int64_t token, int64_t present, int64_t v) { keyed_set_at_maybe(map, key, token, present, v, KEYS_PLAIN); }
void avra_map_set_at_owned(void* map, const char* key, int64_t token, void* v) { keyed_set_at_owned(map, (MapKey)(uintptr_t)key, token, v, KEYS_PLAIN); }
void avra_map_w_set_at_owned(void* map, int64_t key, int64_t token, void* v) { keyed_set_at_owned(map, key, token, v, KEYS_PLAIN); }
void avra_map_set_at_maybe_owned(void* map, const char* key, int64_t token, int64_t present, void* v) { keyed_set_at_maybe_owned(map, (MapKey)(uintptr_t)key, token, present, v, KEYS_PLAIN); }
void avra_map_w_set_at_maybe_owned(void* map, int64_t key, int64_t token, int64_t present, void* v) { keyed_set_at_maybe_owned(map, key, token, present, v, KEYS_PLAIN); }

int64_t avra_map_g_has(void* map, void* key) { return keyed_has(map, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }
int64_t avra_map_g_get(void* map, void* key) { return keyed_get(map, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }
void* avra_map_g_get_owned(void* map, void* key) { return keyed_get_owned(map, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }
int64_t avra_map_g_slot(void* map, void* key) { return keyed_slot(map, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }
void avra_map_g_set(void* map, void* key, int64_t v) { keyed_set(map, (MapKey)(uintptr_t)key, v, KEYS_DESCRIBED); }
void avra_map_g_set_owned(void* map, void* key, void* v) { keyed_set_owned(map, (MapKey)(uintptr_t)key, v, KEYS_DESCRIBED); }
void avra_map_g_set_maybe(void* map, void* key, int64_t present, int64_t v) { keyed_set_maybe(map, (MapKey)(uintptr_t)key, present, v, KEYS_DESCRIBED); }
void avra_map_g_set_maybe_owned(void* map, void* key, int64_t present, void* v) { keyed_set_maybe_owned(map, (MapKey)(uintptr_t)key, present, v, KEYS_DESCRIBED); }
int64_t avra_map_g_value_present(void* map, void* key) { return keyed_value_present(map, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }
void avra_map_g_remove(void* map, void* key) { keyed_remove(map, (MapKey)(uintptr_t)key, 1, KEYS_DESCRIBED); }
void avra_map_g_remove_at(void* map, void* key, int64_t token) { keyed_remove_at(map, (MapKey)(uintptr_t)key, token, 1, KEYS_DESCRIBED); }
void avra_map_g_set_at(void* map, void* key, int64_t token, int64_t v) { keyed_set_at(map, (MapKey)(uintptr_t)key, token, v, KEYS_DESCRIBED); }
void avra_map_g_set_at_maybe(void* map, void* key, int64_t token, int64_t present, int64_t v) { keyed_set_at_maybe(map, (MapKey)(uintptr_t)key, token, present, v, KEYS_DESCRIBED); }
void avra_map_g_set_at_owned(void* map, void* key, int64_t token, void* v) { keyed_set_at_owned(map, (MapKey)(uintptr_t)key, token, v, KEYS_DESCRIBED); }
void avra_map_g_set_at_maybe_owned(void* map, void* key, int64_t token, int64_t present, void* v) { keyed_set_at_maybe_owned(map, (MapKey)(uintptr_t)key, token, present, v, KEYS_DESCRIBED); }

// A MAP OF WIDE VALUES: each value its `k` cells laid in place in the
// values array, slot `s`'s from cell `s * k`. The stride is the value
// type's, handed in by every row that moves a value; the cells themselves
// are written and read in the values array, as a list's are.

// The first cell of `key`'s value, the values array opened for the write:
// a fresh key's `k` cells appended empty.
static inline int64_t keyed_claim(void* map, MapKey key, int64_t k, KeyPath kp) {
    AvraMap* m = (AvraMap*)map;
    int fresh;
    int64_t s = map_claimed(m, key, &fresh, kp);
    AvraArray* vals = map_vals_owned(m);
    if (fresh) for (int64_t c = 0; c < k; c++) avra_array_push(vals, 0);
    return s * k;
}

int64_t avra_map_claim(void* map, const char* key, int64_t k) { return keyed_claim(map, (MapKey)(uintptr_t)key, k, KEYS_PLAIN); }
int64_t avra_map_w_claim(void* map, int64_t key, int64_t k) { return keyed_claim(map, key, k, KEYS_PLAIN); }
int64_t avra_map_g_claim(void* map, void* key, int64_t k) { return keyed_claim(map, (MapKey)(uintptr_t)key, k, KEYS_DESCRIBED); }
void avra_map_remove_cells_at(void* map, const char* key, int64_t token, int64_t k) { keyed_remove_at(map, (MapKey)(uintptr_t)key, token, k, KEYS_PLAIN); }
void avra_map_w_remove_cells_at(void* map, int64_t key, int64_t token, int64_t k) { keyed_remove_at(map, key, token, k, KEYS_PLAIN); }
void avra_map_g_remove_cells_at(void* map, void* key, int64_t token, int64_t k) { keyed_remove_at(map, (MapKey)(uintptr_t)key, token, k, KEYS_DESCRIBED); }

// THE KEYED ROWS OF A CELLED MAP. A key is STAGED first: `avra_map_c_stage` appends its empty cells
// past the keys the map holds and answers where they begin, the program writes the key's cells
// there through `avra_map_key_cells`, and hands that place to a row as the key. A row that files
// the key keeps its cells where they lie; any other takes them back out. No key is copied or boxed.
int64_t avra_map_c_stage(void* map) {
    AvraMap* m = (AvraMap*)map;
    AvraArray* keys = map_keys_owned(m);
    int64_t base = keys->len, n = key_width(m);
    if (keys->cap - base < n) avra_array_reserve(keys, n);
    for (int64_t c = base; c < base + n; c++) {
        keys->data[c] = 0;
        mark_put(keys, c, 0);
    }
    keys->len = base + n;
    return base;
}

// The keys array a staged key's cells are written into: the map's own, unretained, read only
// until the row the staged key is handed to.
void* avra_map_key_cells(void* map) { return ((AvraMap*)map)->keys; }

// The map with the key staged at `base` standing past its keys, so a probe reads the keys alone.
static inline void* staged_in(void* map, int64_t base) {
    map_keys_owned((AvraMap*)map)->len = base;
    return map;
}

// The key staged at `base` taken back out where the row filed it not, what its cells owned released.
static inline void staged_out(void* map, int64_t base) {
    AvraMap* m = (AvraMap*)map;
    if (m->keys->len > base) return;
    for (int64_t c = base; c < base + key_width(m); c++) hole_left(m->keys, c);
}

int64_t avra_map_c_has(void* map, int64_t key) {
    int64_t r = keyed_has(staged_in(map, key), key, KEYS_CELLS);
    staged_out(map, key);
    return r;
}
int64_t avra_map_c_get(void* map, int64_t key) {
    int64_t r = keyed_get(staged_in(map, key), key, KEYS_CELLS);
    staged_out(map, key);
    return r;
}
void* avra_map_c_get_owned(void* map, int64_t key) {
    void* r = keyed_get_owned(staged_in(map, key), key, KEYS_CELLS);
    staged_out(map, key);
    return r;
}
int64_t avra_map_c_slot(void* map, int64_t key) {
    int64_t r = keyed_slot(staged_in(map, key), key, KEYS_CELLS);
    staged_out(map, key);
    return r;
}
int64_t avra_map_c_value_present(void* map, int64_t key) {
    int64_t r = keyed_value_present(staged_in(map, key), key, KEYS_CELLS);
    staged_out(map, key);
    return r;
}
void avra_map_c_set(void* map, int64_t key, int64_t v) {
    keyed_set(staged_in(map, key), key, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_owned(void* map, int64_t key, void* v) {
    keyed_set_owned(staged_in(map, key), key, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_maybe(void* map, int64_t key, int64_t present, int64_t v) {
    keyed_set_maybe(staged_in(map, key), key, present, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_maybe_owned(void* map, int64_t key, int64_t present, void* v) {
    keyed_set_maybe_owned(staged_in(map, key), key, present, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_at(void* map, int64_t key, int64_t token, int64_t v) {
    keyed_set_at(staged_in(map, key), key, token, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_at_maybe(void* map, int64_t key, int64_t token, int64_t present, int64_t v) {
    keyed_set_at_maybe(staged_in(map, key), key, token, present, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_at_owned(void* map, int64_t key, int64_t token, void* v) {
    keyed_set_at_owned(staged_in(map, key), key, token, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_set_at_maybe_owned(void* map, int64_t key, int64_t token, int64_t present, void* v) {
    keyed_set_at_maybe_owned(staged_in(map, key), key, token, present, v, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_remove(void* map, int64_t key) {
    keyed_remove(staged_in(map, key), key, 1, KEYS_CELLS);
    staged_out(map, key);
}
void avra_map_c_remove_at(void* map, int64_t key, int64_t token) {
    keyed_remove_at(staged_in(map, key), key, token, 1, KEYS_CELLS);
    staged_out(map, key);
}
int64_t avra_map_c_claim(void* map, int64_t key, int64_t k) {
    int64_t r = keyed_claim(staged_in(map, key), key, k, KEYS_CELLS);
    staged_out(map, key);
    return r;
}
void avra_map_c_remove_cells_at(void* map, int64_t key, int64_t token, int64_t k) {
    keyed_remove_at(staged_in(map, key), key, token, k, KEYS_CELLS);
    staged_out(map, key);
}

// THE KEYED ROWS OF A MAP KEYED BY WHOLE WORDS, each handed the address its key's words stand at.
// Nothing in such a key is counted or absent, so nothing is staged: a probe reads the words where
// they stand, and a filing copies them in.
int64_t avra_map_p_has(void* map, int64_t key) { return keyed_has(map, key, KEYS_AT); }
int64_t avra_map_p_get(void* map, int64_t key) { return keyed_get(map, key, KEYS_AT); }
void* avra_map_p_get_owned(void* map, int64_t key) { return keyed_get_owned(map, key, KEYS_AT); }
int64_t avra_map_p_slot(void* map, int64_t key) { return keyed_slot(map, key, KEYS_AT); }
int64_t avra_map_p_value_present(void* map, int64_t key) { return keyed_value_present(map, key, KEYS_AT); }
void avra_map_p_set(void* map, int64_t key, int64_t v) { keyed_set(map, key, v, KEYS_AT); }
void avra_map_p_set_owned(void* map, int64_t key, void* v) { keyed_set_owned(map, key, v, KEYS_AT); }
void avra_map_p_set_maybe(void* map, int64_t key, int64_t present, int64_t v) { keyed_set_maybe(map, key, present, v, KEYS_AT); }
void avra_map_p_set_maybe_owned(void* map, int64_t key, int64_t present, void* v) { keyed_set_maybe_owned(map, key, present, v, KEYS_AT); }
void avra_map_p_set_at(void* map, int64_t key, int64_t token, int64_t v) { keyed_set_at(map, key, token, v, KEYS_AT); }
void avra_map_p_set_at_maybe(void* map, int64_t key, int64_t token, int64_t present, int64_t v) { keyed_set_at_maybe(map, key, token, present, v, KEYS_AT); }
void avra_map_p_set_at_owned(void* map, int64_t key, int64_t token, void* v) { keyed_set_at_owned(map, key, token, v, KEYS_AT); }
void avra_map_p_set_at_maybe_owned(void* map, int64_t key, int64_t token, int64_t present, void* v) { keyed_set_at_maybe_owned(map, key, token, present, v, KEYS_AT); }
void avra_map_p_remove(void* map, int64_t key) { keyed_remove(map, key, 1, KEYS_AT); }
void avra_map_p_remove_at(void* map, int64_t key, int64_t token) { keyed_remove_at(map, key, token, 1, KEYS_AT); }
int64_t avra_map_p_claim(void* map, int64_t key, int64_t k) { return keyed_claim(map, key, k, KEYS_AT); }
void avra_map_p_remove_cells_at(void* map, int64_t key, int64_t token, int64_t k) { keyed_remove_at(map, key, token, k, KEYS_AT); }

// The map's values array, retained: where a claimed value's cells are
// written and a found one's read.
void* avra_map_cells(void* map) {
    AvraMap* m = (AvraMap*)map;
    avra_rc_retain(m->vals);
    return m->vals;
}

// The map's values in insertion order, `k` cells each, as a fresh list.
void* avra_map_vals_cells(void* map, int64_t k) {
    AvraMap* m = (AvraMap*)map;
    return map_holes(m) == 0 ? array_clone(m->vals) : array_closed(m, m->vals, k);
}

// A key added to a set, which answers whether it was new: a key it holds stays where it stands.
static inline int64_t keyed_add(void* set, MapKey key, KeyPath kp) {
    int fresh = 0;
    (void)map_claim((AvraMap*)set, key, &fresh, kp);
    return fresh;
}

// A key taken out of a set, which answers whether it held it.
static inline int64_t keyed_taken(void* set, MapKey key, KeyPath kp) {
    AvraMap* m = (AvraMap*)set;
    Probe p = map_probed(m, key, 0, kp);
    if (p.slot < 0) return 0;
    map_removed(m, p.slot, p.hash, p.at, p.walked, 1, kp);
    return 1;
}

// THE SET ROWS, under a text key, a word key, and a composite key's box; a set asks whether it holds a
// key, counts and walks its keys through the map's own rows.
int64_t avra_set_add(void* set, const char* key) { return keyed_add(set, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
int64_t avra_set_w_add(void* set, int64_t key) { return keyed_add(set, key, KEYS_PLAIN); }
int64_t avra_set_g_add(void* set, void* key) { return keyed_add(set, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }
int64_t avra_set_remove(void* set, const char* key) { return keyed_taken(set, (MapKey)(uintptr_t)key, KEYS_PLAIN); }
int64_t avra_set_w_remove(void* set, int64_t key) { return keyed_taken(set, key, KEYS_PLAIN); }
int64_t avra_set_g_remove(void* set, void* key) { return keyed_taken(set, (MapKey)(uintptr_t)key, KEYS_DESCRIBED); }

// A composite key's hash is a fold over its parts, each mixed into the running word: the seed is
// its first state, so a word part alone hashes as a word key does.
int64_t avra_key_mix(int64_t h, int64_t part, int64_t s1) { return (int64_t)wide_mix((uint64_t)h ^ (uint64_t)part, (uint64_t)s1); }

// A text part's own hash, folded in as one part.
int64_t avra_text_key_hash(const char* s) { return (int64_t)fast_hash(s, str_len(s)); }

// The index walks so far, counted from the first ask — for the
// runtime's own tests.
int64_t avra_map_probes(void) {
    g_map_stats = 1;
    return g_map_probes;
}

// THE INDEX, MEASURED — for the runtime's own tests, never a hot path:
// the longest walk any present key takes from its home, in chunks
// stepped past it,
// whether the map fell back to its keyed hash, and the fast hash a fresh
// map files text by.
int64_t avra_map_worst_probe(void* map) {
    AvraMap* m = (AvraMap*)map;
    map_indexed(m, map_key_path(m));
    if (m->icap < 0) return 0;
    uint64_t mask = (uint64_t)m->icap - 1;
    int64_t worst = 0;
    for (int64_t c = 0; c < m->icap; c++) {
        for (int lane = 0; lane < CHUNK_SLOTS; lane++) {
            int64_t w = index_chunks(m)[c].word[lane];
            if ((uint32_t)w == 0) continue;
            uint64_t d = (uint32_t)((uint64_t)w >> 32) & mask;
            int64_t walked = 0;
            while (d != (uint64_t)c) d = chunk_step(d, ++walked, mask);
            if (walked > worst) worst = walked;
        }
    }
    return worst;
}

int64_t avra_map_keyed(void* map) {
    AvraMap* m = (AvraMap*)map;
    map_indexed(m, map_key_path(m));
    return map_keyed(m);
}

uint64_t avra_text_hash(const char* s) { return fast_hash(s, str_len(s)); }

// SipHash-1-3 under a given key, for the runtime's own tests to hold to
// a reference vector.
uint64_t avra_sip_hash_keyed(uint64_t k0, uint64_t k1, const char* s, int64_t n) {
    return sip_hash(k0, k1, s, (size_t)n);
}

// A map's shallow clone: both arrays SHARED (a write copies them), the
// index copied whole under a generation of its own. A fresh box, rc 1.
static void* map_clone(AvraMap* m) {
    AvraMap* c = (AvraMap*)box_alloc(sizeof(AvraMap), KIND_MAP);
    avra_rc_retain(m->keys);
    avra_rc_retain(m->vals);
    c->keys = m->keys;
    c->vals = m->vals;
    c->index = NULL;
    c->icap = 0;
    c->key_class = m->key_class;
    if (m->index) {
        int64_t bytes = index_bytes(m);
        void* block = index_block(m->icap, (size_t)bytes);
        // the head, its spare word aside, and the body
        memcpy(block, index_head(m), sizeof(IndexHead));
        memcpy((char*)block + head_bytes(m->icap), m->index, (size_t)(bytes - head_bytes(m->icap)));
        IndexHead* h = (IndexHead*)block;
        if (m->icap > 0) h->meta = (gen_minted() << 1) | (h->meta & 1);
        c->index = (int64_t*)((char*)block + head_bytes(m->icap));
        c->icap = m->icap;
        acc_add(ACC_INDEX, bytes, c);
        mem_ceiling_check(0);
    }
    return c;
}

// Whether a box is the binary's own empty literal: laid out static, holding nothing.
__attribute__((unused)) static int empty_literal(void* p, const Header* h) {
    if (h == NULL || !box_is_static(h)) return 0;
    if (KIND_SHAPE(avra_kind(h)) != KIND_MAP) return ((AvraArray*)p)->len == 0;
    AvraArray* keys = ((AvraMap*)p)->keys;
    return keys == NULL || keys->len == 0;
}

// The clone a place opens — by the box's kind, counted once under the Avra fn that opened it: an open
// of an empty literal apart from a copy.
static void* box_clone(void* p) {
    Header* h = hdr(p);
    if (h && KIND_SHAPE(avra_kind(h)) == KIND_HANDLE) handle_cloned();
    CENSUS(void* site = g_clone_site ? g_clone_site : AVRA_CALLER());
    COUNTED(p, if (empty_literal(p, h)) note_empty_open(site); else note_copy(site));
    CENSUS(int held = quiet_inherited(p));
    void* out = (h && KIND_SHAPE(avra_kind(h)) == KIND_MAP) ? map_clone((AvraMap*)p) : array_clone((AvraArray*)p);
    CENSUS(quiet_restored(held));
    return out;
}

// ── Text building ───────────────────────────────────────────────

// Concatenate string slots with `sep` between — what interpolation
// joins. Owned.
const char* avra_str_join(void* arr, const char* sep) {
    AvraArray* a = (AvraArray*)arr;
    size_t sep_len = str_len(sep);
    size_t total = 1;
    for (int64_t i = 0; i < a->len; i++) {
        const char* s = (const char*)a->data[i];
        total += s ? str_len(s) : 0;
        if (i > 0) total += sep_len;
    }
    char* buf = sized_box(total - 1, KIND_STR);
    char* p = buf;
    for (int64_t i = 0; i < a->len; i++) {
        if (i > 0) { memcpy(p, sep, sep_len); p += sep_len; }
        const char* s = (const char*)a->data[i];
        if (s) { size_t l = str_len(s); memcpy(p, s, l); p += l; }
    }
    *p = '\0';
    return buf;
}

// A bracketed element list — shared by the typed printers below.
static const char* list_text(void* arr, const char* (*text)(int64_t)) {
    AvraArray* a = (AvraArray*)arr;
    void* parts = avra_array_new();
    for (int64_t i = 0; i < a->len; i++) {
        avra_array_push(parts, (int64_t)(uintptr_t)text(a->data[i]));
    }
    const char* body = avra_str_join(parts, ", ");
    size_t l = str_len(body);
    char* buf = sized_box(l + 2, KIND_STR);
    buf[0] = '[';
    memcpy(buf + 1, body, l);
    buf[l + 1] = ']';
    buf[l + 2] = '\0';
    return buf;
}

// `[1, 2, 3]` — exactly how the evaluator prints an int list.
const char* avra_ints_text(void* arr) {
    return list_text(arr, avra_int_text);
}

// `[true, false]` — exactly how the evaluator prints a bool list.
const char* avra_bools_text(void* arr) {
    return list_text(arr, avra_bool_text);
}

// A string slot prints as itself, unquoted — the evaluator's way.
static const char* str_slot_text(int64_t v) {
    static const char* absent = NULL;
    if (absent == NULL) absent = str_static("null");
    return v ? (const char*)(uintptr_t)v : absent;
}

// `[a, b]` — exactly how the evaluator prints a string list.
const char* avra_strs_text(void* arr) {
    return list_text(arr, str_slot_text);
}

// ── The list vocabulary ─────────────────────────────────────────

// The last slot, removed — a trap on an empty list. The plain form
// answers a scalar; the owned twin hands the slot's reference to
// the caller (no retain when the slot owned it, one when it did
// not), so the answer is owned either way.
int64_t avra_array_pop(void* arr) {
    AvraArray* a = (AvraArray*)arr;
    if (a->len == 0) avra_trap(WORDS("pop on an empty list"));
    a->len--;
    if (avra_mark_at(a, a->len) & MARK_OWNED) avra_trap(WORDS("a managed slot popped as a scalar"));
    return a->data[a->len];
}

void* avra_array_pop_owned(void* arr) {
    AvraArray* a = (AvraArray*)arr;
    if (a->len == 0) avra_trap(WORDS("pop on an empty list"));
    a->len--;
    void* v = (void*)(uintptr_t)a->data[a->len];
    if (avra_mark_at(a, a->len) & MARK_OWNED) {
        a->marks[a->len] = 0;
    } else {
        avra_rc_retain(v);
    }
    return v;
}

// `src`'s slots from lo up to hi appended to `out`.
static void array_append(void* out, AvraArray* src, int64_t lo, int64_t hi) {
    COUNTED(out, note_appended(hi - lo));
    cells_added((AvraArray*)out, src, lo, hi - lo);
}

// Whether a list made from `a`'s and `b`'s cells is packed: a packed
// list is made only for a scalar element, so either source being packed
// says the element is one.
static int words_of(const AvraArray* a, const AvraArray* b) {
    return avra_packed(a) || avra_packed(b);
}

// `a`'s slots, then `b`'s: the empty list when both are empty, the other side
// itself when one is (its row says its answer may be either seat), else a
// fresh list. Owned.
void* avra_array_concat(void* a, void* b) {
    if (((AvraArray*)a)->len + ((AvraArray*)b)->len == 0) return words_of((AvraArray*)a, (AvraArray*)b) ? avra_array_empty_words() : empty_list();
    if (((AvraArray*)b)->len == 0) { avra_rc_retain(a); return a; }
    if (((AvraArray*)a)->len == 0) { avra_rc_retain(b); return b; }
    CENSUS(g_append_site = g_clone_site ? g_clone_site : AVRA_CALLER());
    COUNTED(NULL, note_copy(AVRA_CALLER()));
    void* site = g_clone_site ? g_clone_site : AVRA_CALLER();
    g_clone_site = site;
    void* out = array_made(0, site, words_of((AvraArray*)a, (AvraArray*)b));
    g_clone_site = NULL;
    array_append(out, (AvraArray*)a, 0, ((AvraArray*)a)->len);
    array_append(out, (AvraArray*)b, 0, ((AvraArray*)b)->len);
    return out;
}

// The slots from lo up to hi, clamped to the list: a fresh list, or
// the empty list when lo is not below hi. Owned.
void* avra_array_slice(void* arr, int64_t lo, int64_t hi) {
    CENSUS(g_append_site = g_clone_site ? g_clone_site : AVRA_CALLER());
    AvraArray* a = (AvraArray*)arr;
    if (lo < 0) lo = 0;
    if (hi > a->len) hi = a->len;
    if (lo >= hi) return avra_packed(a) ? avra_array_empty_words() : empty_list();
    void* out = array_made(hi - lo, g_clone_site ? g_clone_site : AVRA_CALLER(), avra_packed(a));
    array_append(out, a, lo, hi);
    return out;
}

// A list box the handed reference holds alone — never an immortal one.
static inline int sole_array(void* p) {
    Header* h = hdr(p);
    return h && avra_kind(h) == KIND_ARRAY && h->rc == 1;
}

// `arr` cut to the slots from lo up to hi, in place when it is held
// alone: the slots cut away released, the kept ones moved down.
void* avra_array_slice_reusing(void* arr, int64_t lo, int64_t hi) {
    if (!sole_array(arr)) {
        g_clone_site = AVRA_CALLER();
        void* out = avra_array_slice(arr, lo, hi);
        g_clone_site = NULL;
        avra_rc_release(arr);
        return out;
    }
    AvraArray* a = (AvraArray*)arr;
    if (lo < 0) lo = 0;
    if (hi > a->len) hi = a->len;
    if (hi < lo) hi = lo;
    if (!avra_packed(a)) {
        for (int64_t i = 0; i < a->len; i++) {
            if ((i < lo || i >= hi) && (a->marks[i] & MARK_OWNED)) avra_rc_release((void*)(uintptr_t)a->data[i]);
        }
    }
    int64_t n = hi - lo;
    if (lo > 0) {
        memmove(a->data, a->data + lo, (size_t)n * sizeof(int64_t));
        if (a->marks) memmove(a->marks, a->marks + lo, (size_t)n);
    }
    if (a->marks) memset(a->marks + n, 0, (size_t)(a->len - n));
    a->len = n;
    return arr;
}

// ── Strided lists ───────────────────────────────────────────────
// A list whose element is several words laid in place, `k` a cell: the rows that answer in
// ELEMENTS take `k` from the site, which knows its element type; every other row moves words.

// THE GUARD'S STRIDE CHECK: a box read at two strides is a defect — the site and the box disagree
// on what an element is. The guard keeps every freed box, so no address is reused while it runs and
// the first stride a box is read at is its own for the whole run.
#define STRIDE_SEEN (1 << 16)
static struct { const void* box; int64_t k; } g_stride_seen[STRIDE_SEEN];

__attribute__((noinline, cold))
void avra_stride_checked(void* arr, int64_t k) {
    AvraArray* a = (AvraArray*)arr;
    if (k < 1 || a->len % k != 0) avra_trap(WORDS("defect: a strided list holds a part of an element")); // LICENSED traps.defect: every write of a strided list writes whole elements
    uint64_t h = ((uint64_t)(uintptr_t)arr >> 4) * 0x9E3779B97F4A7C15ull;
    for (int64_t n = 0; n < STRIDE_SEEN; n++) {
        int64_t at = (int64_t)((h + (uint64_t)n) & (STRIDE_SEEN - 1));
        if (g_stride_seen[at].box == arr) {
            if (g_stride_seen[at].k != k) avra_trap(WORDS("defect: a strided list read at two strides")); // LICENSED traps.defect: a site's stride is its element type's
            return;
        }
        if (g_stride_seen[at].box == NULL) {
            g_stride_seen[at].box = arr;
            g_stride_seen[at].k = k;
            return;
        }
    }
}

// Where the last element's words begin, the list as it was: a pop reads them, then takes the words
// off. An empty list traps as a pop of it would.
int64_t avra_stride_last(void* arr, int64_t k) {
    AvraArray* a = (AvraArray*)arr;
    if (__builtin_expect(avra_rc_guard_on, 0)) avra_stride_checked(arr, k);
    if (a->len < k) avra_trap(WORDS("pop on an empty list"));
    return a->len - k;
}

// The elements from lo up to hi, clamped in ELEMENTS before they are words, so no bound a program
// writes overflows the multiply.
static void stride_clamped(void* arr, int64_t* lo, int64_t* hi, int64_t k) {
    int64_t n = ((AvraArray*)arr)->len / k;
    if (*lo < 0) *lo = 0;
    if (*lo > n) *lo = n;
    if (*hi > n) *hi = n;
    if (*hi < *lo) *hi = *lo;
}

void* avra_stride_slice(void* arr, int64_t lo, int64_t hi, int64_t k) {
    if (__builtin_expect(avra_rc_guard_on, 0)) avra_stride_checked(arr, k);
    stride_clamped(arr, &lo, &hi, k);
    g_clone_site = g_clone_site ? g_clone_site : AVRA_CALLER();
    void* out = avra_array_slice(arr, lo * k, hi * k);
    g_clone_site = NULL;
    return out;
}

void* avra_stride_slice_reusing(void* arr, int64_t lo, int64_t hi, int64_t k) {
    if (__builtin_expect(avra_rc_guard_on, 0)) avra_stride_checked(arr, k);
    stride_clamped(arr, &lo, &hi, k);
    return avra_array_slice_reusing(arr, lo * k, hi * k);
}

// `a`'s slots then `b`'s, onto `a` when it is held alone; `a` itself when `b`
// is empty, and `b` when `a` is.
void* avra_array_concat_reusing(void* a, void* b) {
    CENSUS(g_append_site = g_clone_site ? g_clone_site : AVRA_CALLER());
    if (((AvraArray*)b)->len == 0) return a;
    if (((AvraArray*)a)->len == 0) { avra_rc_retain(b); avra_rc_release(a); return b; }
    if (a == b || !sole_array(a)) {
        g_clone_site = AVRA_CALLER();
        void* out = avra_array_concat(a, b);
        g_clone_site = NULL;
        avra_rc_release(a);
        return out;
    }
    AvraArray* src = (AvraArray*)b;
    avra_array_reserve(a, src->len);
    array_append(a, src, 0, src->len);
    return a;
}

// `a`'s slots in a fresh list laid as `a` is, with room for `n` more. Owned.
void* avra_array_opened(void* a, int64_t n) {
    CENSUS(g_append_site = g_clone_site ? g_clone_site : AVRA_CALLER());
    COUNTED(a, note_appended(((AvraArray*)a)->len));
    return array_copied(a, n, AVRA_CALLER());
}

// `a` with room for `n` more, itself when it is held alone. Never the
// runtime's shared empty list, so what is pushed after lands in this box.
void* avra_array_opened_reusing(void* a, int64_t n) {
    if (!sole_array(a)) {
        g_clone_site = AVRA_CALLER();
        void* out = avra_array_opened(a, n);
        g_clone_site = NULL;
        avra_rc_release(a);
        return out;
    }
    if (n > 0) avra_array_reserve(a, n);
    return a;
}

// `src`'s slots appended to `dst`, owned ones retained; `dst` is
// grown once, for all of them.
void avra_array_extend(void* dst, void* src) {
    CENSUS(g_append_site = g_clone_site ? g_clone_site : AVRA_CALLER());
    AvraArray* s = (AvraArray*)src;
    avra_array_reserve(dst, s->len);
    array_append(dst, s, 0, s->len);
}

// ── The string vocabulary ───────────────────────────────────────
// Byte offsets, ends exclusive, clamped to the text; every answer
// that is new text is owned.

static const char* str_owned(const char* s, size_t n) {
    char* buf = sized_box(n, KIND_STR);
    memcpy(buf, s, n);
    buf[n] = '\0';
    return buf;
}

/* ── THE FLOAT SEAM. Avra's float is binary64 and the machine's, so
   these are reinterpretations and IEEE arithmetic, never decimal.

   The compiler that emits a float literal is written in Avra, whose
   own source holds no float, so a literal crosses it as its BIT
   PATTERN in an int64. `_bits` names every entry point that speaks
   that currency; the plain ones take the real thing. */
static double as_double(int64_t bits) { double d; memcpy(&d, &bits, sizeof d); return d; }
static int64_t as_bits(double d) { int64_t b; memcpy(&b, &d, sizeof b); return b; }

/* A literal's text to its bits — compile-time only. Text the lexer
   already shaped as digits, a point and digits, so `strtod` reads all
   of it; anything it would refuse cannot reach here. */
int64_t avra_float_bits(const char* s) { return as_bits(strtod(s, NULL)); }

/* A float's bit pattern, and a bit pattern's float: `memcpy`, so every NaN
   payload, signed zero and subnormal crosses whole. */
int64_t avra_float_to_bits(double f) { return as_bits(f); }
double avra_float_of_bits(int64_t b) { return as_double(b); }

/* Whether the text names a real a `float` HOLDS. Overflow answers
   infinity, and infinity is not the number on the page — the same
   law the integer literal already keeps, where a wrapped value must
   never stand. UNDERFLOW is not refused: every float literal is an
   approximation, and a subnormal is the nearest one. */
int64_t avra_float_fits(const char* s) { return isfinite(strtod(s, NULL)); }

/* THE SHORTEST TEXT THAT READS BACK AS THE SAME DOUBLE — `%.17g`
   round-trips every binary64 but prints 0.1 as 0.10000000000000001,
   so the shortest faithful DIGITS are found by trying. They are then
   laid out positionally for a decimal exponent in [-6, 21) — `100.0`,
   never `1e+02` — and as `d.ddde±x` outside it, the range JavaScript
   and JSON writers share. A `.0` is kept on an integral positional
   value, because a float that prints as `3` is a float wearing an
   int's clothes. Infinity and NaN keep `%g`'s words. */
#define FLOAT_SPELLED_MAX 64

static size_t float_spelled(double d, char out[FLOAT_SPELLED_MAX]) {
    char sci[40];
    if (!isfinite(d)) {
        snprintf(out, FLOAT_SPELLED_MAX, "%g", d);
        return strlen(out);
    }
    for (int prec = 1; prec <= 17; prec++) {
        snprintf(sci, sizeof sci, "%.*e", prec - 1, d);
        if (strtod(sci, NULL) == d) break;
    }
    char digits[20] = {0};
    size_t n = 0;
    const char* c = sci;
    int negative = *c == '-';
    if (negative) c++;
    for (; *c && *c != 'e'; c++) {
        if (*c != '.') digits[n++] = *c;
    }
    int e10 = atoi(c + 1);
    size_t o = 0;
    if (negative) out[o++] = '-';
    if (e10 >= -6 && e10 < 21) {
        if (e10 < 0) {
            out[o++] = '0';
            out[o++] = '.';
            for (int z = 0; z < -e10 - 1; z++) out[o++] = '0';
            memcpy(out + o, digits, n);
            o += n;
        } else {
            size_t whole = (size_t)e10 + 1;
            for (size_t k = 0; k < whole; k++) out[o++] = k < n ? digits[k] : '0';
            out[o++] = '.';
            if (n > whole) {
                memcpy(out + o, digits + whole, n - whole);
                o += n - whole;
            } else {
                out[o++] = '0';
            }
        }
    } else {
        out[o++] = digits[0];
        if (n > 1) {
            out[o++] = '.';
            memcpy(out + o, digits + 1, n - 1);
            o += n - 1;
        }
        o += (size_t)snprintf(out + o, FLOAT_SPELLED_MAX - o, "e%c%d", e10 < 0 ? '-' : '+', e10 < 0 ? -e10 : e10);
    }
    return o;
}

static const char* float_text(double d) {
    char out[FLOAT_SPELLED_MAX];
    size_t n = float_spelled(d, out);
    return str_owned(out, n);
}
const char* avra_float_text(double d) { return float_text(d); }
const char* avra_float_text_bits(int64_t bits) { return float_text(as_double(bits)); }

// ── A text built in one box ─────────────────────────────────────
// AN INTERPOLATION PAYS ONE BOX: its pieces are appended to the runtime's
// one scratch and the text is minted once, at its own length.
// BUILDS NEST: a begin marks where its text starts and its end mints
// from that mark and gives the scratch back to it, so a build begun and
// ended between another's steps — an evaluator spelling its own text
// while it runs a program's — leaves the outer one whole.

static char* g_built = NULL;
static size_t g_built_len = 0;
static size_t g_built_cap = 0;
static size_t* g_built_starts = NULL;
static size_t g_built_depth = 0;
static size_t g_built_starts_cap = 0;

static void built_appended(const char* s, size_t n) {
    if (n == 0) return;
    if (g_built_len + n > g_built_cap) {
        size_t cap = g_built_cap ? g_built_cap : 64;
        while (cap < g_built_len + n) cap *= 2;
        char* grown = realloc(g_built, cap);
        if (!grown) avra_trap(WORDS("a text being built ran out of memory"));
        g_built = grown;
        g_built_cap = cap;
    }
    memcpy(g_built + g_built_len, s, n);
    g_built_len += n;
}

void avra_text_begin(void) {
    if (g_built_depth == g_built_starts_cap) {
        size_t cap = g_built_starts_cap ? g_built_starts_cap * 2 : 8;
        size_t* grown = realloc(g_built_starts, cap * sizeof *grown);
        if (!grown) avra_trap(WORDS("a text being built ran out of memory"));
        g_built_starts = grown;
        g_built_starts_cap = cap;
    }
    g_built_starts[g_built_depth++] = g_built_len;
}

void avra_text_add(const char* s) { built_appended(s, str_len(s)); }

void avra_text_add_int(int64_t v) {
    char digits[INT_SPELLED_MAX];
    size_t n;
    const char* p = int_spelled(v, digits, &n);
    built_appended(p, n);
}

void avra_text_add_float(double d) {
    char out[FLOAT_SPELLED_MAX];
    built_appended(out, float_spelled(d, out));
}

void avra_text_add_bool(int64_t b) {
    if (b != 0) built_appended("true", 4);
    else built_appended("false", 5);
}

const char* avra_text_end(void) {
    size_t start = g_built_depth ? g_built_starts[--g_built_depth] : 0;
    size_t n = g_built_len - start;
    char* buf = sized_box(n, KIND_STR);
    if (n) memcpy(buf, g_built + start, n);
    buf[n] = '\0';
    g_built_len = start;
    return buf;
}

/* The EVALUATOR's arithmetic. It holds a float as bits and reaches
   the machine only through here, so an answer under `avra run` and an
   answer from a compiled program are the same instruction's. */
int64_t avra_float_add(int64_t a, int64_t b) { return as_bits(as_double(a) + as_double(b)); }
int64_t avra_float_sub(int64_t a, int64_t b) { return as_bits(as_double(a) - as_double(b)); }
int64_t avra_float_mul(int64_t a, int64_t b) { return as_bits(as_double(a) * as_double(b)); }
int64_t avra_float_div(int64_t a, int64_t b) { return as_bits(as_double(a) / as_double(b)); }

/* ORDERED comparisons: NaN answers false to every one, IEEE-754's
   rule. `!=` is NOT the negation of `==` for NaN and is spelled
   separately for that reason. */
int64_t avra_float_eq(int64_t a, int64_t b) { return as_double(a) == as_double(b); }
int64_t avra_float_ne(int64_t a, int64_t b) { return as_double(a) != as_double(b); }
int64_t avra_float_lt(int64_t a, int64_t b) { return as_double(a) <  as_double(b); }
int64_t avra_float_le(int64_t a, int64_t b) { return as_double(a) <= as_double(b); }
int64_t avra_float_gt(int64_t a, int64_t b) { return as_double(a) >  as_double(b); }
int64_t avra_float_ge(int64_t a, int64_t b) { return as_double(a) >= as_double(b); }

// ── Bytes ─────────────────────────────────────────────────────────
// Immutable octets in a box of their own kind. THE HEADER'S LENGTH IS
// THE LENGTH: no fallback, no scan, no terminator anyone reads. The
// box is minted at n+1 through `sized_box`, so every sized kind
// shares one size-class rule and the empty value is a real box. The
// spare byte holds a NUL: a Bytes lent to C as a string then reads
// its own content and STOPS — a bounded truncation, never a walk
// past the box, which on network data is a vulnerability and not a
// bug. A length crosses the boundary beside the pointer.

static size_t bytes_len(const char* b) { return (size_t)((const Header*)b - 1)->len; }

static char* bytes_box(size_t n) {
    if (n >= UINT32_MAX) avra_trap(WORDS("a Bytes value is longer than its header can carry"));
    char* b = sized_box(n, KIND_BYTES);
    b[n] = '\0';
    return b;
}

// An owned copy of n foreign octets: how every byte enters.
static const char* bytes_owned(const void* p, size_t n) {
    char* b = bytes_box(n);
    if (n) memcpy(b, p, n);
    return b;
}

/* THE ONE DOOR A FOREIGN BUFFER ENTERS BY, and the only place the
   runtime dereferences a pointer the PROGRAM supplied rather than one
   it allocated or the compiler emitted. A caller hands an address and
   a LENGTH — the length is the whole contract, because a foreign
   buffer has no header to ask and no terminator anyone may trust.

   THE EMPTY CASE IS THE FIRST CASE. C spends the null pointer on
   "nothing to point at"; Avra spends it on "no value". A door that
   answered nothing for an empty buffer would spend that value twice,
   and an empty blob would arrive indistinguishable from SQL NULL. So
   (NULL, 0) is the EMPTY BOX, and only the caller's own absence is
   absence.

   A NULL WITH A LENGTH IS A CALLER CONTRADICTING ITSELF, and so is a
   negative one. Both trap here rather than being read: this door
   cannot tell a wrong length from a right one by looking, so the only
   lengths it refuses are the ones that cannot be true. */
const char* avra_bytes_adopted(const void* p, int64_t n) {
    if (n < 0) avra_trap(WORDS("a foreign buffer is shorter than nothing"));
    if (p == NULL) {
        if (n > 0) avra_trap(WORDS("a foreign buffer claims octets and no address"));
        return bytes_box(0);
    }
    return bytes_owned(p, (size_t)n);
}

// AN EMPTY BUFFER WITH ROOM: its block sized for `n` octets and its
// length zero, so appends fill the block in place until the room is
// spent — `sized_moved` asks the block before it moves anything.
const char* avra_bytes_with_room(int64_t n) {
    if (n < 0) avra_trap(WORDS("a buffer's room is less than nothing"));
    char* b = bytes_box((size_t)n);
    sized_resized((Header*)b - 1, 0);
    return b;
}

// THE BYTES A CELL HOLDS, GROWN BY `m` OCTETS, answering where the new
// octets go. A cell that holds its bytes alone grows them in place, so a
// builder appending to one cell copies nothing until its room is spent;
// bytes the cell shares, or does not own, are copied first, and the cell
// then owns the copy and lets the old go. Nothing else changes: whoever
// shared the old bytes still reads them as they were.
static char* cell_bytes_grown(void* cell, size_t m) {
    avra_box_touch(cell);
    AvraArray* a = (AvraArray*)cell;
    char* b = (char*)(uintptr_t)a->data[0];
    size_t n = bytes_len(b);
    if ((avra_mark_at(a, 0) & MARK_OWNED) && sole_sized(b)) {
        char* out = sized_grown(b, n + m);
        a->data[0] = (int64_t)(uintptr_t)out;
        return out;
    }
    char* out = sized_grown((char*)bytes_owned(b, n), n + m);
    if (avra_mark_at(a, 0) & MARK_OWNED) avra_rc_release(b);
    a->data[0] = (int64_t)(uintptr_t)out;
    mark_put(a, 0, MARK_OWNED);
    return out;
}

// `width` octets of `word`, the most significant first, appended to the
// bytes `cell` holds. A word is one to eight octets.
void avra_cell_bytes_word(void* cell, int64_t word, int64_t width) {
    if (width < 1 || width > 8) avra_trap(WORDS("a word appends one to eight octets"));
    size_t n = bytes_len((const char*)(uintptr_t)((AvraArray*)cell)->data[0]);
    char* out = cell_bytes_grown(cell, (size_t)width) + n;
    for (int64_t k = 0; k < width; k++) out[k] = (char)(((uint64_t)word >> (8 * (width - 1 - k))) & 255);
}

// The octets of `run` appended to the bytes `cell` holds; a run that is
// those bytes themselves appends what they were.
void avra_cell_bytes_run(void* cell, const char* run) {
    size_t m = bytes_len(run);
    if (m == 0) return;
    const char* held = (const char*)(uintptr_t)((AvraArray*)cell)->data[0];
    size_t n = bytes_len(held);
    int itself = run == held;
    char* base = cell_bytes_grown(cell, m);
    memcpy(base + n, itself ? base : run, m);
}


// Equality is the reason the kind exists: lengths, then every byte.
int64_t avra_bytes_eq(const char* a, const char* b) {
    if (a == b) return 1;
    if (!a || !b) return 0;
    size_t n = bytes_len(a);
    return n == bytes_len(b) && memcmp(a, b, n) == 0;
}

// An octets part's own hash inside a composite key, folded in as one part.
int64_t avra_bytes_key_hash(const char* b) { return (int64_t)fast_hash(b, bytes_len(b)); }

// One octet, 0..255. A bad index traps: -1 is not a byte.

// The octets from lo up to hi, owned. Bounds are a precondition: a
// slice traps and never clamps, because a short answer parses.
// A WHOLE slice is the value itself: octets never change, so sharing
// the box answers the same bytes a copy would.
const char* avra_bytes_slice(const char* b, int64_t lo, int64_t hi) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(lo < 0 || hi < lo || hi > n, 0)) trap_slice(lo, hi, n);
    if (lo == 0 && hi == n) return shared(b);
    return bytes_owned(b + lo, (size_t)(hi - lo));
}

// An EMPTY side answers the other, shared.
const char* avra_bytes_concat(const char* a, const char* b) {
    size_t n = bytes_len(a), m = bytes_len(b);
    if (m == 0) return shared(a);
    if (n == 0) return shared(b);
    char* out = bytes_box(n + m);
    memcpy(out, a, n);
    memcpy(out + n, b, m);
    return out;
}

const char* avra_bytes_concat_reusing(const char* a, const char* b) {
    size_t m = bytes_len(b);
    if (m == 0) return a;
    if (a == b || !sole_sized(a)) {
        const char* out = avra_bytes_concat(a, b);
        avra_rc_release((void*)a);
        return out;
    }
    return appended(a, b, m);
}

const char* avra_bytes_slice_reusing(const char* b, int64_t lo, int64_t hi) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(lo < 0 || hi < lo || hi > n, 0)) trap_slice(lo, hi, n);
    if (!sole_sized(b)) {
        const char* out = avra_bytes_slice(b, lo, hi);
        avra_rc_release((void*)b);
        return out;
    }
    if (lo > 0) memmove((char*)b, b + lo, (size_t)(hi - lo));
    sized_resized((Header*)b - 1, (size_t)(hi - lo));
    return b;
}

// Where `needle` first lies wholly inside lo..hi, or -1; an empty
// needle is found at lo. The search reads no octet at or past hi.
static inline int64_t index_within(const char* b, const char* needle, int64_t lo, int64_t hi) {
    int64_t m = (int64_t)bytes_len(needle);
    if (m == 0) return lo;
    if (m > hi - lo) return -1;
    const char* end = b + hi - m + 1;
    for (const char* p = b + lo; (p = (const char*)memchr(p, needle[0], (size_t)(end - p))) != NULL; p++)
        if (memcmp(p, needle, (size_t)m) == 0) return (int64_t)(p - b);
    return -1;
}

// Where `needle` first begins at or after `from`, or -1. `from` may
// equal the length, and an empty needle is found there.
int64_t avra_bytes_index_of(const char* b, const char* needle, int64_t from) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(from < 0 || from > n, 0)) avra_trap_bounds(from, n);
    return index_within(b, needle, from, n);
}

// `index_of` over lo..hi alone: a needle crossing hi is not found.
int64_t avra_bytes_index_in(const char* b, const char* needle, int64_t lo, int64_t hi) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(lo < 0 || hi < lo || hi > n, 0)) trap_slice(lo, hi, n);
    return index_within(b, needle, lo, hi);
}

// Text to octets: total, and FREE — text and octets are one layout
// (length in the header, a spare NUL after), so the answer is the
// same box. A pointer that is not a box is copied in.
const char* avra_bytes_of_str(const char* s) {
    return hdr((void*)s) ? shared(s) : bytes_owned(s, strlen(s));
}

const char* avra_bytes_of_str_reusing(const char* s) {
    if (hdr((void*)s)) return s;
    return bytes_owned(s, strlen(s));
}

// Ints to octets: null when one of them is not a byte.
const char* avra_bytes_of_list(void* arr) {
    AvraArray* a = (AvraArray*)arr;
    for (int64_t i = 0; i < a->len; i++)
        if (a->data[i] < 0 || a->data[i] > 255) return NULL;
    char* out = bytes_box((size_t)a->len);
    for (int64_t i = 0; i < a->len; i++) out[i] = (char)a->data[i];
    return out;
}

// Many values as one box: the lengths summed, one allocation, one copy
// each — what a body assembled from chunks and a response assembled
// from its parts both need, so neither is quadratic.
const char* avra_bytes_gathered(void* arr) {
    AvraArray* a = (AvraArray*)arr;
    size_t total = 0;
    for (int64_t i = 0; i < a->len; i++) total += bytes_len((const char*)(uintptr_t)a->data[i]);
    char* out = bytes_box(total);
    size_t at = 0;
    for (int64_t i = 0; i < a->len; i++) {
        const char* part = (const char*)(uintptr_t)a->data[i];
        size_t n = bytes_len(part);
        memcpy(out + at, part, n);
        at += n;
    }
    return out;
}

// The offset of the first byte that is not UTF-8, or -1 when the
// whole buffer is. THE LEAD BYTE'S RANGE DECIDES EVERYTHING: how many
// continuations follow, and the range the FIRST must fall in, which
// is where overlongs and surrogates are refused. Every later
// continuation is 80..BF. U+0000 is text, one byte; its overlong
// spelling C0 80 is refused at the lead. A truncated sequence is
// reported at its lead, never at the buffer's end.
static int64_t utf8_bad_at(const char* p, size_t n) {
    const unsigned char* b = (const unsigned char*)p;
    size_t i = 0;
    while (i < n) {
        unsigned char c = b[i];
        size_t need;
        unsigned char lo, hi;
        if (c <= 0x7F)                   { i += 1; continue; }
        else if (c >= 0xC2 && c <= 0xDF) { need = 1; lo = 0x80; hi = 0xBF; }
        else if (c == 0xE0)              { need = 2; lo = 0xA0; hi = 0xBF; }
        else if (c >= 0xE1 && c <= 0xEC) { need = 2; lo = 0x80; hi = 0xBF; }
        else if (c == 0xED)              { need = 2; lo = 0x80; hi = 0x9F; }
        else if (c >= 0xEE && c <= 0xEF) { need = 2; lo = 0x80; hi = 0xBF; }
        else if (c == 0xF0)              { need = 3; lo = 0x90; hi = 0xBF; }
        else if (c >= 0xF1 && c <= 0xF3) { need = 3; lo = 0x80; hi = 0xBF; }
        else if (c == 0xF4)              { need = 3; lo = 0x80; hi = 0x8F; }
        else                             { return (int64_t)i; }
        if (i + need >= n) return (int64_t)i;
        if (b[i + 1] < lo || b[i + 1] > hi) return (int64_t)i;
        for (size_t k = 2; k <= need; k++)
            if (b[i + k] < 0x80 || b[i + k] > 0xBF) return (int64_t)i;
        i += need + 1;
    }
    return -1;
}

// Octets to text: null when they are not UTF-8, and the row below
// says where. A NUL is text.
// The same box when they are: one layout, as above.
const char* avra_str_of_bytes(const char* b) {
    return utf8_bad_at(b, bytes_len(b)) < 0 ? shared(b) : NULL;
}

const char* avra_str_of_bytes_reusing(const char* b) {
    if (utf8_bad_at(b, bytes_len(b)) < 0) return b;
    avra_rc_release((void*)b);
    return NULL;
}

int64_t avra_utf8_bad_at(const char* b) { return utf8_bad_at(b, bytes_len(b)); }

// The longest prefix that is whole UTF-8, as text: every octet when
// they all are (the same box), the empty text when the first is not.
// Never null — what follows the prefix is the caller's to slice.
const char* avra_str_of_bytes_prefix(const char* b) {
    int64_t bad = utf8_bad_at(b, bytes_len(b));
    return bad < 0 ? shared(b) : str_owned(b, (size_t)bad);
}

// How many octets at `b` (the place `utf8_bad_at` named) one U+FFFD
// stands for: the lead and every continuation that could still follow
// it — the maximal subpart — and a byte that leads nothing alone.
static size_t utf8_ill_formed(const unsigned char* b, size_t n) {
    unsigned char c = b[0], lo = 0x80, hi = 0xBF;
    size_t need;
    if (c >= 0xC2 && c <= 0xDF)                               need = 1;
    else if (c == 0xE0)                                       { need = 2; lo = 0xA0; }
    else if ((c >= 0xE1 && c <= 0xEC) || c == 0xEE || c == 0xEF) need = 2;
    else if (c == 0xED)                                       { need = 2; hi = 0x9F; }
    else if (c == 0xF0)                                       { need = 3; lo = 0x90; }
    else if (c >= 0xF1 && c <= 0xF3)                          need = 3;
    else if (c == 0xF4)                                       { need = 3; hi = 0x8F; }
    else return 1;
    if (n < 2 || b[1] < lo || b[1] > hi) return 1;
    size_t k = 2;
    while (k <= need && k < n && b[k] >= 0x80 && b[k] <= 0xBF) k++;
    return k;
}

// One pass over the octets as LOSSY text: each whole run is handed to
// `out` (when there is one) and each ill-formed subpart counts three
// octets, U+FFFD's. The size it answers is the text's.
static size_t utf8_lossy(const char* b, size_t n, char* out) {
    size_t i = 0, w = 0;
    while (i < n) {
        int64_t bad = utf8_bad_at(b + i, n - i);
        size_t run = bad < 0 ? n - i : (size_t)bad;
        if (out) memcpy(out + w, b + i, run);
        w += run;
        i += run;
        if (bad < 0) break;
        if (out) memcpy(out + w, "\xEF\xBF\xBD", 3);
        w += 3;
        i += utf8_ill_formed((const unsigned char*)b + i, n - i);
    }
    return w;
}

// The octets as text whatever they hold: each ill-formed subpart reads
// as one U+FFFD. Whole UTF-8 is the same box.
const char* avra_str_of_bytes_lossy(const char* b) {
    size_t n = bytes_len(b);
    if (utf8_bad_at(b, n) < 0) return shared(b);
    size_t size = utf8_lossy(b, n, NULL);
    char* out = sized_box(size, KIND_STR);
    utf8_lossy(b, n, out);
    out[size] = '\0';
    return out;
}

__attribute__((noinline, cold, noreturn))
static void trap_table(int64_t len) {
    char msg[80];
    avra_fmt(msg, sizeof msg, "a class table holds 256 bytes (length %lld)", (long long)len);
    avra_trap(msg);
    abort();
}

// The end of the run of bytes at or after `from` that `table` admits —
// a 256-byte table whose non-zero entry says "in the class". The
// caller asks where a token ENDS, never what each byte is: one scan
// in C is what makes a byte-at-a-time parser fast.
int64_t avra_bytes_run(const char* b, int64_t from, const char* table) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(from < 0 || from > n, 0)) avra_trap_bounds(from, n);
    if (__builtin_expect(bytes_len(table) != 256, 0)) trap_table((int64_t)bytes_len(table));
    const unsigned char* t = (const unsigned char*)table;
    const unsigned char* p = (const unsigned char*)b;
    int64_t i = from;
    while (i < n && t[p[i]]) i++;
    return i;
}

// Where the run of octets `table` admits ends, walking BACK from `from`:
// the least i with every byte of i..from admitted — `from` itself when
// the byte before it is refused. `avra_bytes_run`'s mirror, for a tail
// (trailing whitespace) read without a counter loop.
int64_t avra_bytes_run_back(const char* b, int64_t from, const char* table) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(from < 0 || from > n, 0)) avra_trap_bounds(from, n);
    if (__builtin_expect(bytes_len(table) != 256, 0)) trap_table((int64_t)bytes_len(table));
    const unsigned char* t = (const unsigned char*)table;
    const unsigned char* p = (const unsigned char*)b;
    int64_t i = from;
    while (i > 0 && t[p[i - 1]]) i--;
    return i;
}

// Whether the bytes from lo up to hi are exactly `needle`.
int64_t avra_bytes_eq_at(const char* b, int64_t lo, int64_t hi, const char* needle) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(lo < 0 || hi < lo || hi > n, 0)) trap_slice(lo, hi, n);
    return (size_t)(hi - lo) == bytes_len(needle) && memcmp(b + lo, needle, (size_t)(hi - lo)) == 0;
}

static unsigned char ascii_lower(unsigned char c) { return c >= 'A' && c <= 'Z' ? c + 32 : c; }

// `eq_at` with ASCII letters folded — how a field name is compared.
int64_t avra_bytes_ieq_at(const char* b, int64_t lo, int64_t hi, const char* needle) {
    int64_t n = (int64_t)bytes_len(b);
    if (__builtin_expect(lo < 0 || hi < lo || hi > n, 0)) trap_slice(lo, hi, n);
    if ((size_t)(hi - lo) != bytes_len(needle)) return 0;
    for (int64_t i = 0; i < hi - lo; i++)
        if (ascii_lower((unsigned char)b[lo + i]) != ascii_lower((unsigned char)needle[i])) return 0;
    return 1;
}

// ── Memory-mapped files ──────────────────────────────────────────
// A READ-ONLY VIEW OF A FILE, HANDED TO AVRA AS AN UNMANAGED HANDLE —
// a small malloc'd record (base address, byte length), answered as a
// raw `ptr` rather than one of our headered boxes, because nothing
// here is reference-counted: `avra_rc_release` must never touch it.
// Closing it is the caller's own act, as closing any other native
// handle is.
//
// THE EMPTY CASE IS THE FIRST CASE: a zero-byte file maps to a valid
// handle whose length is zero (`mmap` itself refuses a zero-length
// request, so that call is skipped for it) — only a missing,
// unreadable or non-regular path answers ABSENT, as the null pointer.
// A path carrying a NUL is neither: `open` would resolve a PREFIX of
// it and touch a different file than the one named, so it is REFUSED
// (the two-hats law), checked by comparing the header's length
// against `strlen` — the same fact `avra_str_crossing` reads, a scan
// skipped for a pointer with no header, which by definition has no
// interior NUL to find.
//
// A read never answers a pointer INTO the mapping: `avra_mmap_slice`
// copies its range into an owned, headered Bytes box, and
// `avra_mmap_word_at` reads eight bytes as one big-endian word —
// `avra_str_word_at`'s reader, over a mapping's own bytes instead of
// a text header. Bounds are the mapping's own recorded length, never
// the mapped file's CURRENT size, so a file that changes size after
// opening cannot move where this trap fires.

#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

typedef struct {
    const char* base;  // NULL only when len == 0
    int64_t len;
} AvraMmap;

static AvraMmap* mmap_handle(void* h) {
    if (h == NULL) avra_trap(WORDS("a memory-mapped file's handle is null"));
    return (AvraMmap*)h;
}

// A read-only mapping of `path`, or null for a missing, unreadable or
// non-regular file (a directory included — it is not a file this
// door can map). Absent is the null pointer; nothing else answers it.
void* avra_mmap_open(const char* path) {
    Header* ph = hdr((void*)path);
    if (ph != NULL && strlen(path) != (size_t)ph->len) avra_trap(WORDS("a mapped path holds an embedded NUL"));
    int fd = open(path, O_RDONLY);
    if (fd < 0) return NULL;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) { close(fd); return NULL; }
    const char* base = NULL;
    if (st.st_size > 0) {
        void* m = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
        if (m == MAP_FAILED) { close(fd); return NULL; }
        base = (const char*)m;
    }
    close(fd);  // the mapping outlives the descriptor that made it
    AvraMmap* out = (AvraMmap*)malloc(sizeof(AvraMmap));
    if (out == NULL) avra_trap(WORDS("out of memory mapping a file"));
    out->base = base;
    out->len = (int64_t)st.st_size;
    return out;
}

// The mapping's byte length.
int64_t avra_mmap_len(void* h) {
    return mmap_handle(h)->len;
}

// The bytes from lo up to hi, copied into an owned Bytes box —
// `avra_bytes_slice`'s bound and its trap, over a mapping instead of
// an already-boxed value.
const char* avra_mmap_slice(void* h, int64_t lo, int64_t hi) {
    AvraMmap* m = mmap_handle(h);
    if (__builtin_expect(lo < 0 || hi < lo || hi > m->len, 0)) trap_slice(lo, hi, m->len);
    if (hi == lo) return bytes_box(0);
    return bytes_owned(m->base + lo, (size_t)(hi - lo));
}

// Eight bytes at `i`, as one big-endian word.
int64_t avra_mmap_word_at(void* h, int64_t i) {
    AvraMmap* m = mmap_handle(h);
    if (i < 0 || i + 8 > m->len) avra_trap_bounds(i < 0 ? i : m->len, m->len);
    // One unaligned load, read big-endian: the word the eight octets spell, first octet highest.
    uint64_t w;
    memcpy(&w, m->base + i, sizeof w);
    return (int64_t)__builtin_bswap64(w);
}

// Unmaps and frees the handle. Using `h`, or closing it, again after
// this call is the caller's own defect — the same contract any other
// native handle carries.
void avra_mmap_close(void* h) {
    AvraMmap* m = mmap_handle(h);
    if (m->base != NULL) munmap((void*)m->base, (size_t)m->len);
    free(m);
}

// ── Handles ─────────────────────────────────────────────────────
// A RESOURCE THE OS HOLDS IS RELEASED WHEN ITS LAST REFERENCE DIES. A
// handle is a box (KIND_HANDLE) around what the resource's C answered;
// the compiler wraps an opener's answer in one and unwraps it at every
// seat that reads it, so the C on either side stays raw. Its last release
// runs the closer, once; an early close runs it now and leaves the last
// release nothing to do. Every copy is a counted reference to the one box,
// so no copy outlives the resource, and the done mark lives where every
// copy reads it.
//
// THE TALLY is per resource, by name: how many were opened and how many
// closed, so a run (and a test, by the delta of `avra_handles_open`) can
// say which resource it left open. Resources are few and named by the
// compiler's own static text, so a short list compared by content is the
// whole table; one past its end counts under the last slot's neighbour
// "(other)", never under a wrong name.

#define HANDLE_RESOURCES 64

typedef struct { const char* resource; const char* closer; int64_t opened; int64_t closed; } HandleTally;

static HandleTally g_handle_tally[HANDLE_RESOURCES];
static int g_handle_kinds = 0;

static HandleTally* handle_tally(const char* resource, const char* closer) {
    for (int i = 0; i < g_handle_kinds; i++) {
        if (strcmp(g_handle_tally[i].resource, resource) == 0) return &g_handle_tally[i];
    }
    if (g_handle_kinds == HANDLE_RESOURCES - 1) {
        HandleTally* other = &g_handle_tally[HANDLE_RESOURCES - 1];
        if (other->resource == NULL) { other->resource = "(other)"; other->closer = "(their closers)"; }
        return other;
    }
    HandleTally* t = &g_handle_tally[g_handle_kinds++];
    t->resource = resource;
    t->closer = closer;
    return t;
}

static HandleTally* handle_tally_of(AvraHandle* hd) { return handle_tally(hd->resource, hd->closer); }

// THE CLOSER TABLE: one entry per resource closer the program declares. A
// native program carries its own as `avra_program_closers`, a strong
// definition over the empty weak one here; a program with no resource links
// with the empty one (a definition, never an undefined weak reference, which
// Mach-O refuses). The evaluator sets its entries at a program's start, and an entry it set is the one asked
// first. A handle finds its closer's entry by name once, at its open, and
// keeps the entry's place: its close is a call, never a search.
#define CLOSER_SLOTS 256

__attribute__((weak)) const AvraCloser avra_program_closers[1] = { { NULL, NULL, NULL } };
__attribute__((weak)) const int64_t avra_program_closer_count = 0;

static AvraCloser g_closers[CLOSER_SLOTS];
static int64_t g_closer_count = 0;

void avra_closer_set(const char* closer, void (*call)(void* ctx, int64_t raw), void* ctx) {
    for (int64_t i = 0; i < g_closer_count; i++) {
        if (strcmp(g_closers[i].closer, closer) == 0) { g_closers[i].call = call; g_closers[i].ctx = ctx; return; }
    }
    if (g_closer_count == CLOSER_SLOTS) avra_trap(WORDS("more resource closers than the closer table holds"));
    g_closers[g_closer_count++] = (AvraCloser){ closer, call, ctx };
}

// The closer table's entries in the order a handle's place counts them: the
// evaluator's first, then the program's own.
static int64_t closers_counted(void) { return g_closer_count + avra_program_closer_count; }

static const AvraCloser* closer_entry(int64_t at) {
    return at < g_closer_count ? &g_closers[at] : &avra_program_closers[at - g_closer_count];
}

__attribute__((noinline, cold, noreturn))
static void closer_missing(const char* closer, const char* resource) {
    static char words[256];
    snprintf(words, sizeof words, "no closer `%s` stands in the closer table for a `%s`", closer, resource);
    avra_trap(words);
}

// The place of `closer`'s entry, which a `resource` handle keeps.
static int64_t closer_placed(const char* closer, const char* resource) {
    int64_t n = closers_counted();
    for (int64_t i = 0; i < n; i++) {
        if (strcmp(closer_entry(i)->closer, closer) == 0) return i;
    }
    closer_missing(closer, resource);
}

// The closer `hd` is owed, called with its raw word.
static void closer_called(AvraHandle* hd) {
    const AvraCloser* c = closer_entry(hd->closer_at);
    c->call(c->ctx, hd->raw); // LICENSED calls.no_unwind: a closer is C, which hands back
}

// A handle around `raw`, which `closer` releases: `resource` names what it
// holds. Both are static text the program never frees, and the closer's
// entry is found now, so the close is only a call. Where `absent_at_zero`
// says the resource's C answers its null pointer for none, a zero is no
// handle at all, and the answer is absent; a word resource's zero is a
// real word, and is wrapped.
static void handle_closed(AvraHandle* hd);
static void handle_died(void* p);
static void handle_closing(void* p);
static void handles_reported(void);

void* avra_handle_made(int64_t raw, const char* closer, const char* resource, int64_t absent_at_zero) {
    if (absent_at_zero && raw == 0) return NULL;
    avra_handle_hook_died = handle_died;
    avra_handle_hook_closing = handle_closing;
    avra_handle_hook_reported = handles_reported;
    int64_t at = closer_placed(closer, resource);
    AvraHandle* hd = (AvraHandle*)box_alloc(sizeof(AvraHandle), KIND_HANDLE);
    hd->raw = raw;
    hd->closer_at = at;
    hd->resource = resource;
    hd->closer = closer;
    hd->open = 1;
    handle_tally_of(hd)->opened++;
    return hd;
}

// A handle whose closer's code comes with it: `call`, a unit of the program taking a word it
// reads nothing of and the raw word, is `closer`'s entry before the handle is made.
void* avra_handle_opened(int64_t raw, const char* closer, int64_t call, const char* resource, int64_t absent_at_zero) {
    avra_closer_set(closer, (void (*)(void*, int64_t))(intptr_t)call, NULL);
    return avra_handle_made(raw, closer, resource, absent_at_zero);
}

// The closer owed, run once and marked done.
static void handle_closed(AvraHandle* hd) {
    if (!hd->open) return;
    hd->open = 0;
    handle_tally_of(hd)->closed++;
    closer_called(hd);
}

// A handle's death: its closer owed, then its box freed.
static void handle_died(void* p) {
    handle_closed((AvraHandle*)p);
    box_free(p);
}

// A handle's last release where the guard keeps the box: its closer owed.
static void handle_closing(void* p) { handle_closed((AvraHandle*)p); }

__attribute__((noinline, cold, noreturn))
static void handle_used_closed(AvraHandle* hd) {
    static char words[256];
    snprintf(words, sizeof words, "`%s` already closed this `%s`", hd->closer, hd->resource);
    avra_trap(words);
}

__attribute__((noinline, cold, noreturn))
static void handle_cloned(void) {
    avra_trap(WORDS("a handle is one resource and is never copied")); // LICENSED traps.defect: a handle has no place a write opens, so no path clones one
}

// What the handle's resource answered, for the C that reads it; a handle
// already closed traps, naming its closer and its resource.
int64_t avra_handle_raw(void* h) {
    AvraHandle* hd = (AvraHandle*)h;
    if (__builtin_expect(!hd->open, 0)) handle_used_closed(hd);
    return hd->raw;
}

// The resource released now; its last release then closes nothing. A
// second close is no second release.
void avra_handle_close(void* h) { handle_closed((AvraHandle*)h); }

// How many handles of `resource` are open — opened and not yet closed —
// or of every resource when `resource` is empty.
int64_t avra_handles_open(const char* resource) {
    int64_t open = 0;
    for (int i = 0; i < HANDLE_RESOURCES; i++) {
        HandleTally* t = &g_handle_tally[i];
        if (t->resource == NULL) continue;
        if (resource[0] == 0 || strcmp(t->resource, resource) == 0) open += t->opened - t->closed;
    }
    return open;
}


// THE HANDLES A TEST RUN BEGINS WITH: each resource's open count, by its place in the tally,
// written into `open` (at most `cap` of them); answers how many places it wrote.
int avra_handles_marked(int64_t* open, int cap) {
    int kinds = HANDLE_RESOURCES < cap ? HANDLE_RESOURCES : cap;
    for (int i = 0; i < kinds; i++) open[i] = g_handle_tally[i].opened - g_handle_tally[i].closed;
    return kinds;
}

// Each resource whose open count stands past where `before` left it (its first `kinds` places; a
// resource met since began at none), said to `to` after `lead` as `handles left open: Mapping 1
// (avra_mmap_close), …` — said to nothing where `to` is null; answers whether any was.
int avra_handles_left_open(const int64_t* before, int kinds, FILE* to, const char* lead) {
    int said = 0;
    for (int i = 0; i < HANDLE_RESOURCES; i++) {
        HandleTally* t = &g_handle_tally[i];
        if (t->resource == NULL) continue;
        int64_t grown = t->opened - t->closed - (i < kinds ? before[i] : 0);
        if (grown <= 0) continue;
        if (to != NULL) {
            if (said) fputs(", ", to); else fprintf(to, "%shandles left open: ", lead);
            fprintf(to, "%s %lld (%s)", t->resource, (long long)grown, t->closer);
        }
        said = 1;
    }
    if (said && to != NULL) fputc('\n', to);
    return said;
}

// The handles open at exit, by resource, beside the memory report.
static void handles_reported(void) {
    int64_t opened = 0, closed = 0;
    for (int i = 0; i < HANDLE_RESOURCES; i++) {
        opened += g_handle_tally[i].opened;
        closed += g_handle_tally[i].closed;
    }
    if (opened == 0) return;
    avra_say("handles: %lld open at exit (%lld opened, %lld closed)\n",
            (long long)(opened - closed), (long long)opened, (long long)closed);
    for (int i = 0; i < HANDLE_RESOURCES; i++) {
        HandleTally* t = &g_handle_tally[i];
        if (t->resource == NULL || t->opened == t->closed) continue;
        avra_say("handles:   %s %lld (%s)\n", t->resource, (long long)(t->opened - t->closed), t->closer);
    }
}

// Whether a process by this id is running, by asking the process table
// (signal 0 sends nothing) rather than trusting a cached liveness the
// process itself could never update. A permission-denied answer (a pid
// reused by another user) still means something stands there.
#include <signal.h>
#if defined(__wasm32__)
int64_t avra_pid_alive(int64_t pid) { return 0; }
#else
int64_t avra_pid_alive(int64_t pid) {
    if (kill((pid_t)pid, 0) == 0) return 1;
    return errno == EPERM ? 1 : 0;
}
#endif

#include "avra_random.h"

#if defined(__wasm32__)
// No entropy source stands here: the draw answers absent.
static ssize_t os_random(void* out, size_t n) {
    (void)out; (void)n;
    return -1;
}

const char* avra_random_bytes(int64_t n) { return random_from(n, os_random); }
#else
static ssize_t os_random(void* out, size_t n) {
#ifdef __APPLE__
    arc4random_buf(out, n);
    return (ssize_t)n;
#else
    return getrandom(out, n, 0);
#endif
}

// The OS's entropy as `n` bytes. No weaker source stands behind it: a nonce
// or a token must never be drawn from a clock.
const char* avra_random_bytes(int64_t n) { return random_from(n, os_random); }
#endif

// This process's own id, OS-assigned at birth.
int64_t avra_own_pid(void) {
    return (int64_t)getpid();
}

// ── Descriptors ──────────────────────────────────────────────────
// THE ONE DOOR THROUGH WHICH FOREIGN BYTES BECOME A VALUE. A package's
// own C opens files and sockets and answers descriptors; what flows
// through a descriptor becomes a Bytes here and nowhere else, because
// only the runtime may mint a managed box. A read lands in the READING
// TASK'S own slot and answers a TOKEN the take must present: tasks that
// interleave between a read and its take each take their own bytes, and
// a take of a token that is not the task's last read traps, so a read
// landing between a read and its take in the same task (a deferred call
// is how that happens) is a loud wreck and never a stranger's bytes. The count is the box's length;
// 0 is EOF and needs no take. A write takes a box from an offset and
// answers what the descriptor accepted; a short count is normal. Both
// answer -EAGAIN when a nonblocking descriptor has nothing to give or
// take, and a peer that has gone answers -EPIPE or -ECONNRESET to the
// caller who armed against SIGPIPE.

#include <unistd.h>
#include <errno.h>

enum { FD_SCRATCH = 1 << 20 };
static char g_fd_buf[FD_SCRATCH];
static int64_t g_fd_gen = 0;

// A take presents a token, and three values are not one: 0 is EOF,
// a negative is the errno the read answered, and a superseded token
// names bytes another read has replaced. Each refused in its own
// words, the reserved ones first, so the superseded message is always
// true when it is spoken.
__attribute__((noinline, cold, noreturn))
static void trap_take(int64_t token) {
    char msg[96];
    if (token == 0)
        avra_fmt(msg, sizeof msg, "a take at EOF — `read` answered 0, which names no bytes");
    else if (token < 0)
        avra_fmt(msg, sizeof msg, "a take of an error — `read` answered %lld, not a token", (long long)token);
    else
        avra_fmt(msg, sizeof msg, "a take of read %lld, but read %lld has landed since", (long long)token, (long long)avra_task_local->landed);
    avra_trap(msg);
    abort();
}

// The `n` bytes at `from` landed in the running task's slot, minted
// before anything else can run: the token the take must present. The
// runtime's own producers enter through here.
static int64_t fd_landed(const void* from, int64_t n) {
    void* old = avra_task_local->slot[AVRA_SLOT_LANDED];
    avra_task_local->slot[AVRA_SLOT_LANDED] = (void*)bytes_owned(from, (size_t)n);
    avra_rc_release(old);
    avra_task_local->landed = ++g_fd_gen;
    return avra_task_local->landed;
}

// Up to `max` bytes (capped at 1 MiB) into the scratch: the token of
// what landed, 0 at EOF, -EAGAIN when nothing is ready, -errno
// otherwise.
//
// THE EMPTY CASE IS THE FIRST CASE. `max` is the caller's arithmetic
// — `read(want - have)` reaches zero the turn a frame is complete —
// and this answer encoding already spends 0 on EOF, so a zero-length
// landing has no code of its own. Clamping the ASK to one instead
// bought a byte off the wire that nobody requested: the next message's
// first byte, taken and never reported as taken. A zero ask lands zero
// bytes and presents its token like any other, so the empty answer is
// an empty box and 0 still means EOF alone. A NEGATIVE ask is a bound,
// not a question, and answers -EINVAL rather than reading anything.
void (*avra_fd_drained_hook)(int64_t fd) = NULL;

// ── What a task carries ─────────────────────────────────────────

AvraTaskLocal avra_main_local;
AvraTaskLocal* avra_task_local = &avra_main_local;
_Static_assert(AVRA_SLOT_HEARD < AVRA_SLOT_KEYS && AVRA_SLOT_KEYS <= AVRA_SLOT_LANDED && AVRA_SLOT_LANDED < AVRA_TASK_SLOTS, "a slot key outside the table");

// THE RUNNING TASK'S UNWIND BIT: set where a cancel meets a cancel
// point, and read after every call that may reach one. A switch saves
// it into the task it leaves and loads the next task's.
uint8_t avra_unwinding = 0;

int64_t avra_main_asker = 0;

// The words a cancelled main says, as one format over the canceller `by`; the program's exit
// prints them with stdio and allocates nothing.
static const char* cancelled_format(int64_t by) {
    if (by & AVRA_SCOPE_IDS) return "main was cancelled — awaiting a task cancelled by a `within` limit";
    if (by == 0) return "main was cancelled — awaiting a task cancelled by main";
    return "main was cancelled — awaiting a task cancelled by task %lld";
}

const char* avra_main_cancelled_words(int64_t by) {
    char words[96];
    avra_fmt(words, sizeof words, cancelled_format(by), (long long)by);
    return str_static(words);
}

__attribute__((noinline, cold))
static int32_t main_cancelled(void) {
    int64_t by = avra_main_asker - 1;
    fflush(stdout);
    fputs("avra: ", stderr);
    fprintf(stderr, cancelled_format(by), (long long)by);
    fputc('\n', stderr);
    return 1;
}

void avra_slots_ended(AvraTaskLocal* own) {
    for (int i = 0; i < AVRA_TASK_SLOTS; i++) { avra_rc_release(own->slot[i]); own->slot[i] = NULL; }
}

int32_t avra_main_ended(int32_t code) {
    avra_slots_ended(&avra_main_local);
    return __builtin_expect(avra_main_asker != 0, 0) ? main_cancelled() : code;
}

__attribute__((noinline, cold, noreturn))
static void slot_refused(void) { avra_trap(WORDS("a task has four slots, and this is none of them")); }

__attribute__((noinline))
static void* slot_retained(void* v) {
    avra_rc_retain(v);
    return v;
}

// An empty slot answers from a load and a test.
void* avra_task_slot(int64_t key) {
    if (__builtin_expect((uint64_t)key >= AVRA_SLOT_KEYS, 0)) slot_refused();
    void* v = avra_task_local->slot[key];
    if (!v) return NULL;
    return slot_retained(v);
}

void avra_task_slot_set(int64_t key, void* v) {
    if (__builtin_expect((uint64_t)key >= AVRA_SLOT_KEYS, 0)) slot_refused();
    void* old = avra_task_local->slot[key];
    avra_rc_retain(v);
    avra_task_local->slot[key] = v;
    avra_rc_release(old);
}

int64_t avra_task_id(void) { return avra_task_local->id; }

// THE CONTEXTS A TASK RUNS UNDER: one frame in its context slot, never
// written once made — the frame it replaced first, then triples of a
// context's key, the cell holding the value a set gave it, and the word
// telling that value apart. A set makes the next frame; the end of the
// set's block takes it back to the one it replaced. An empty slot is the
// frame where nothing is set.
// `avra_ctx_now` is the running task's frame, read by a load where code
// asks whether a frame is the one in force; the slot owns the frame, and
// a switch loads the next task's.
void* avra_ctx_now = NULL;

// The running task's frame made `frame`, the slot taking `frame`'s
// reference; the one it replaces released.
static void ctx_made(void* frame) {
    void* was = avra_task_local->slot[AVRA_SLOT_CTX];
    avra_task_local->slot[AVRA_SLOT_CTX] = frame;
    avra_ctx_now = frame;
    avra_rc_release(was);
}

// The cell the running task's frame holds for `key`, or NULL where
// nothing set it.
void* avra_ctx_read(int64_t key) {
    AvraArray* frame = (AvraArray*)avra_task_local->slot[AVRA_SLOT_CTX];
    if (!frame) return NULL;
    for (int64_t i = 1; i + 2 < frame->len; i += 3) {
        if (frame->data[i] == key) return slot_retained((void*)(uintptr_t)frame->data[i + 1]);
    }
    return NULL;
}

// A frame over `before`, holding `pairs`' triples but the one of `skip`
// (none where `skip` is 0), then `key` holding `cell` and `told` where
// `cell` isn't NULL.
static void* ctx_over(void* before, AvraArray* pairs, int64_t skip, int64_t key, void* cell, int64_t told) {
    int64_t n = pairs ? pairs->len : 1;
    void* next = avra_array_sized(n + 3);
    if (before) avra_array_push_owned(next, before);
    else avra_array_push(next, 0);
    for (int64_t i = 1; i + 2 < n; i += 3) {
        if (skip && pairs->data[i] == skip) continue;
        avra_array_push(next, pairs->data[i]);
        avra_array_push_owned(next, (void*)(uintptr_t)pairs->data[i + 1]);
        avra_array_push(next, pairs->data[i + 2]);
    }
    if (cell) {
        avra_array_push(next, key);
        avra_array_push_owned(next, cell);
        avra_array_push(next, told);
    }
    return next;
}

// The running task's frame with `key` holding `cell`, made current.
void avra_ctx_set(int64_t key, void* cell) {
    void* old = avra_task_local->slot[AVRA_SLOT_CTX];
    ctx_made(ctx_over(old, (AvraArray*)old, key, key, cell, 0));
}

// The running task's frame with `key` holding `cell` and the word telling
// that value apart, made current.
void avra_ctx_set_told(int64_t key, void* cell, int64_t told) {
    void* old = avra_task_local->slot[AVRA_SLOT_CTX];
    ctx_made(ctx_over(old, (AvraArray*)old, key, key, cell, told));
}

// The frame the running task's frame replaced made current again.
void avra_ctx_back(void) {
    AvraArray* now = (AvraArray*)avra_task_local->slot[AVRA_SLOT_CTX];
    if (!now) return;
    void* before = (void*)(uintptr_t)now->data[0];
    avra_rc_retain(before);
    ctx_made(before);
}

// The running task's frame, its reference the caller's: what a body that
// runs later is made under.
void* avra_ctx_frame(void) { return avra_ctx_now ? slot_retained(avra_ctx_now) : NULL; }

// Whether the frame `f` holds a cell for `key`.
static int ctx_holds(AvraArray* f, int64_t key) {
    if (!f) return 0;
    for (int64_t i = 1; i + 2 < f->len; i += 3) {
        if (f->data[i] == key) return 1;
    }
    return 0;
}

// The frame `under` replaced by one holding the pairs of `over` laid over
// its own: each key `over` sets holds `over`'s cell, every other key
// `under`'s, and `under` is the frame its back puts back.
static void* ctx_laid(void* under, AvraArray* over) {
    AvraArray* u = (AvraArray*)under;
    void* next = avra_array_sized((u ? u->len : 1) + (over ? over->len : 1));
    if (under) avra_array_push_owned(next, under);
    else avra_array_push(next, 0);
    for (int64_t i = 1; u && i + 2 < u->len; i += 3) {
        if (ctx_holds(over, u->data[i])) continue;
        avra_array_push(next, u->data[i]);
        avra_array_push_owned(next, (void*)(uintptr_t)u->data[i + 1]);
        avra_array_push(next, u->data[i + 2]);
    }
    for (int64_t i = 1; over && i + 2 < over->len; i += 3) {
        avra_array_push(next, over->data[i]);
        avra_array_push_owned(next, (void*)(uintptr_t)over->data[i + 1]);
        avra_array_push(next, over->data[i + 2]);
    }
    return next;
}

// A body made under `frame` entered: where `frame` is the one in force,
// nothing changes and the answer is 0; else the frame made current holds
// `frame`'s contexts laid over the ones in force, so a context `frame`
// sets reads as it was made and any other as where the body runs, and the
// end of the body takes it back as a set's end does; the answer is 1.
int64_t avra_ctx_enter(void* frame) {
    if (frame == avra_ctx_now) return 0;
    void* old = avra_task_local->slot[AVRA_SLOT_CTX];
    // Entered under the very frame `frame` was set over, the frame laid is
    // `frame` itself: its first slot is the one in force, and it holds every
    // context of that one it doesn't set. It is made current as it stands.
    AvraArray* f = (AvraArray*)frame;
    if (f && f->len > 0 && (void*)(uintptr_t)f->data[0] == old) {
        avra_rc_retain(frame);
        ctx_made(frame);
        return 1;
    }
    ctx_made(ctx_laid(old, f));
    return 1;
}

// The frame in force pushed onto `box`, marked as the box's frame: the
// cell a reframe replaces. The box holds a reference to it.
void avra_ctx_frame_pushed(void* box) {
    AvraArray* a = (AvraArray*)box;
    if (avra_ctx_now) avra_array_push_owned(box, avra_ctx_now);
    else avra_array_push(box, 0);
    if (!avra_packed(a)) a->marks[a->len - 1] |= MARK_FRAME;
}

// The box `box`, whose frame is its slot `at`, made under `frame` instead:
// the same box where that slot holds `frame` already, or isn't a frame —
// the box has no slot `at`, or that slot isn't marked as its frame; else a
// copy, `frame` in that slot, marked, and the rest its own. The caller
// holds a reference to what it answers.
void* avra_ctx_reframed(void* box, int64_t at, void* frame) {
    AvraArray* a = (AvraArray*)box;
    if (at < 0 || a->len <= at || avra_packed(a) || !(a->marks[at] & MARK_FRAME)) return slot_retained(box);
    if ((void*)(uintptr_t)a->data[at] == frame) return slot_retained(box);
    AvraArray* copy = (AvraArray*)array_clone(a);
    if (copy->marks[at] & MARK_OWNED) avra_rc_release((void*)(uintptr_t)copy->data[at]);
    avra_rc_retain(frame);
    copy->data[at] = (int64_t)(uintptr_t)frame;
    copy->marks[at] = MARK_FRAME | (frame ? MARK_OWNED : 0);
    return copy;
}

// `frame` current, the one it replaces released: what a guard entered
// under, put back where it catches.
static void ctx_restored(void* frame) {
    avra_rc_retain(frame);
    ctx_made(frame);
}

// WHAT A RUNNING QUERY HEARS OF CONTEXTS. A context read inside a query
// body is one of the answer's reads, as a Db read is: the answer stands
// while every context it read holds what it held. The running task's
// slot holds a stack of recordings, one per query open on it, each a
// list of triples — a context's key, how its value is told apart, and
// the word that tells it — and `avra_ctx_heard_now` is that stack, NULL
// where no query is open: the one word a context read tests. Every
// other cost is the cold path's, out of line.
void* avra_ctx_heard_now = NULL;

// How a context's value is told apart: by its one word (a number, a
// truth, a word enum), by its text, or not at all — an answer that read
// one of those is kept by no cell. A default read is told apart from
// every set, the default being the same value every time.
enum { CTX_WORD = 0, CTX_TEXT = 1, CTX_UNTOLD = 2, CTX_DEFAULT = 3, CTX_TOLD = 4 };

// What tells the value `cell` holds apart, as `kind` tells it.
static int64_t ctx_word(int64_t kind, void* cell) {
    if (!cell) return 0;
    int64_t v = ((AvraArray*)cell)->data[0];
    if (kind == CTX_TEXT) return v ? (int64_t)avra_text_hash((const char*)(uintptr_t)v) : 0;
    return v;
}

// The stack of recordings the running task holds, made where `make`.
static AvraArray* ctx_heard_stack(int make) {
    AvraArray* st = (AvraArray*)avra_task_local->slot[AVRA_SLOT_HEARD];
    if (st || !make) return st;
    st = (AvraArray*)avra_array_sized(2);
    avra_task_local->slot[AVRA_SLOT_HEARD] = st;
    return st;
}

// The recording at `at` of the stack `st`, made where none was heard into yet.
static AvraArray* ctx_recording(AvraArray* st, int64_t at) {
    AvraArray* r = (AvraArray*)(uintptr_t)st->data[at];
    if (r) return r;
    r = (AvraArray*)avra_array_sized(6);
    st->data[at] = (int64_t)(uintptr_t)r;
    if (!avra_packed(st)) st->marks[at] |= MARK_OWNED;
    return r;
}

// The cell the running task's frame holds for `key`, as a word, 0 where
// nothing set it: what tells two places apart by the set in force at
// each, with no reference taken and no value read.
int64_t avra_ctx_entry(int64_t key) {
    AvraArray* frame = (AvraArray*)avra_task_local->slot[AVRA_SLOT_CTX];
    for (int64_t i = 1; frame && i + 2 < frame->len; i += 3) {
        if (frame->data[i] == key) return frame->data[i + 1];
    }
    return 0;
}

// The word a task switched to reads: its stack where a query is open on it, else NULL.
void* avra_ctx_heard_of(void** slots) {
    AvraArray* st = (AvraArray*)slots[AVRA_SLOT_HEARD];
    return st && st->len > 0 ? st : NULL;
}

// THE COLD PATH: a context read inside a query body, its key `key`, its
// value told apart as `kind`, the cell a set gave it or NULL for its
// default — filed on the innermost recording, made at its first read.
__attribute__((noinline, cold))
void avra_ctx_heard(int64_t key, int64_t kind, void* cell) {
    AvraArray* st = ctx_heard_stack(0);
    if (!st || st->len == 0) return;
    AvraArray* top = ctx_recording(st, st->len - 1);
    if (!cell) {
        avra_array_push(top, key);
        avra_array_push(top, CTX_DEFAULT);
        avra_array_push(top, 0);
        return;
    }
    if (kind == CTX_TOLD) {
        AvraArray* frame = (AvraArray*)avra_task_local->slot[AVRA_SLOT_CTX];
        int64_t told = 0;
        for (int64_t i = 1; frame && i + 2 < frame->len; i += 3) {
            if (frame->data[i] == key) { told = frame->data[i + 2]; break; }
        }
        avra_array_push(top, key);
        avra_array_push(top, CTX_TOLD);
        avra_array_push(top, told);
        return;
    }
    avra_array_push(top, key);
    avra_array_push(top, kind);
    avra_array_push(top, ctx_word(kind, cell));
}

// A query body about to run: a recording opened over the ones open — an
// empty place, made into a list only where the body reads a context.
void avra_ctx_listen(void) {
    AvraArray* st = ctx_heard_stack(1);
    avra_array_push(st, 0);
    avra_ctx_heard_now = st;
}

// The body ran: its recording closed and answered, the caller's own, NULL
// where it heard nothing; what it heard is heard by the query open around
// it too, which reads this one's answer.
void* avra_ctx_listened(void) {
    AvraArray* st = ctx_heard_stack(0);
    if (!st || st->len == 0) return NULL;
    st->len -= 1;
    AvraArray* heard = (AvraArray*)(uintptr_t)st->data[st->len];
    st->data[st->len] = 0;
    if (!avra_packed(st)) st->marks[st->len] = 0;
    if (st->len > 0) {
        if (heard) {
            AvraArray* outer = ctx_recording(st, st->len - 1);
            for (int64_t i = 0; i < heard->len; i++) avra_array_push(outer, heard->data[i]);
        }
    } else {
        // No query is open on the task: the word reads NULL, and the stack stays for the next.
        avra_ctx_heard_now = NULL;
    }
    return heard;
}

// An answer reused inside a query body: what it heard is heard again by
// the query open, which stands on it as it stands on the answer.
void avra_ctx_reheard(void* heard) {
    AvraArray* h = (AvraArray*)heard;
    AvraArray* st = ctx_heard_stack(0);
    if (!h || !st || st->len == 0) return;
    AvraArray* top = ctx_recording(st, st->len - 1);
    for (int64_t i = 0; i < h->len; i++) avra_array_push(top, h->data[i]);
}

// Whether every context `heard` records holds now, in the frame in force,
// what it held when it was heard: an answer that read one told apart by
// nothing never does.
int64_t avra_ctx_holds(void* heard) {
    AvraArray* h = (AvraArray*)heard;
    if (!h) return 1;
    AvraArray* frame = (AvraArray*)avra_task_local->slot[AVRA_SLOT_CTX];
    for (int64_t i = 0; i + 2 < h->len; i += 3) {
        int64_t key = h->data[i], kind = h->data[i + 1], word = h->data[i + 2];
        if (kind == CTX_UNTOLD) return 0;
        void* cell = NULL;
        int64_t told = 0;
        for (int64_t j = 1; frame && j + 2 < frame->len; j += 3) {
            if (frame->data[j] == key) { cell = (void*)(uintptr_t)frame->data[j + 1]; told = frame->data[j + 2]; break; }
        }
        if (kind == CTX_DEFAULT) { if (cell) return 0; continue; }
        if (!cell) return 0;
        if (kind == CTX_TOLD) { if (told != word) return 0; continue; }
        if (ctx_word(kind, cell) != word) return 0;
    }
    return 1;
}

int64_t avra_fd_read(int64_t fd, int64_t max) {
    if (__builtin_expect(max < 0, 0)) return -EINVAL;
    if (max == 0) return fd_landed(g_fd_buf, 0);
    size_t n = max > FD_SCRATCH ? FD_SCRATCH : (size_t)max;
    for (;;) {
        // A DESCRIPTOR MAY BLOCK: stdin, a pipe a program opened itself.
        avra_clock_hold(1);
        ssize_t got = read((int)fd, g_fd_buf, n);
        avra_clock_hold(-1);
        if (got > 0) {
            if ((size_t)got < n && avra_fd_drained_hook) avra_fd_drained_hook(fd);
            return fd_landed(g_fd_buf, got);
        }
        if (got == 0) return 0;
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            if (avra_fd_drained_hook) avra_fd_drained_hook(fd);
            return -EAGAIN;
        }
        if (errno != EINTR) return -errno;
    }
}

// The errno a nonblocking descriptor answers when it has nothing to
// give or take — the platform's, asked rather than assumed.
int64_t avra_errno_again(void) { return EAGAIN; }

// The errno for an argument that names nothing — the platform's word.
int64_t avra_errno_invalid(void) { return EINVAL; }

// The errno for a wait whose budget ran out — the platform's word.
int64_t avra_errno_timed_out(void) { return ETIMEDOUT; }

// The bytes a token names, handed over once: a second take of the same
// token answers the empty box, and a take of anything that is not the
// task's last read traps.
const char* avra_fd_taken(int64_t token) {
    if (__builtin_expect(token <= 0 || token != avra_task_local->landed, 0)) trap_take(token);
    const char* b = avra_task_local->slot[AVRA_SLOT_LANDED];
    avra_task_local->slot[AVRA_SLOT_LANDED] = NULL;
    return b ? b : bytes_owned(g_fd_buf, 0);
}

// The box's bytes from `from` written as far as the descriptor takes
// them: the count, -EAGAIN when it takes none, -errno otherwise.
// `from` past the box traps; `from` at its end writes nothing.
int64_t avra_fd_write(int64_t fd, const char* bytes, int64_t from) {
    int64_t n = (int64_t)bytes_len(bytes);
    if (__builtin_expect(from < 0 || from > n, 0)) avra_trap_bounds(from, n);
    if (from == n) return 0;
    for (;;) {
        ssize_t put = write((int)fd, bytes + from, (size_t)(n - from));
        if (put >= 0) return put;
        if (errno == EAGAIN || errno == EWOULDBLOCK) return -EAGAIN;
        if (errno != EINTR) return -errno;
    }
}

// ── The terminal: its size, its mode, and what it is left as ─────

#if defined(__wasm32__)
int64_t avra_fd_tty_size(int64_t fd) { (void)fd; return 0; }
int64_t avra_fd_tty_raw(int64_t fd, int64_t mode) { (void)fd; (void)mode; return 0; }
void avra_fd_exit_writes(int64_t fd, const char* bytes) { (void)fd; (void)bytes; }
#else
#include <sys/ioctl.h>
#include <termios.h>

int64_t avra_fd_tty_size(int64_t fd) {
    struct winsize ws;
    if (ioctl((int)fd, TIOCGWINSZ, &ws) != 0 || ws.ws_col == 0 || ws.ws_row == 0) return 0;
    return (int64_t)ws.ws_col * 65536 + (int64_t)ws.ws_row;
}

// WHAT THE PROCESS LEAVES BEHIND is read by an exit handler and a signal
// handler, so it is plain data written before either can run: the bytes, a
// terminal mode saved before it was changed, and the handlers' priors.
static int g_leave_fd = -1;
static char* g_leave_bytes = NULL;
static size_t g_leave_len = 0;
static int g_tty_fd = -1;
static int g_tty_saved = 0;
static struct termios g_tty_was;
static int g_leave_armed = 0;
static struct sigaction g_leave_prior[NSIG];
static const int g_leave_signals[] = { SIGHUP, SIGINT, SIGQUIT, SIGTERM, SIGSEGV, SIGBUS, SIGABRT, SIGFPE, SIGILL };

// Async-signal-safe: write(2) and tcsetattr(3) only. Idempotent — the bytes
// go out once, the mode is given back once.
static void leave_now(void) {
    if (g_leave_len > 0 && g_leave_fd >= 0) {
        size_t at = 0;
        while (at < g_leave_len) {
            ssize_t put = write(g_leave_fd, g_leave_bytes + at, g_leave_len - at);
            if (put < 0 && errno == EINTR) continue;
            if (put <= 0) break;
            at += (size_t)put;
        }
        g_leave_len = 0;
    }
    if (g_tty_saved) {
        tcsetattr(g_tty_fd, TCSANOW, &g_tty_was);
        g_tty_saved = 0;
    }
}

// A terminating signal: leave, give the signal back to whoever had it, and
// raise it again so the process ends as it would have.
static void leave_on_signal(int sig) {
    leave_now();
    sigaction(sig, &g_leave_prior[sig], NULL);
    raise(sig);
}

static void leave_arm(void) {
    if (g_leave_armed) return;
    g_leave_armed = 1;
    atexit(leave_now);
    for (size_t i = 0; i < sizeof g_leave_signals / sizeof g_leave_signals[0]; i++) {
        int sig = g_leave_signals[i];
        struct sigaction now;
        if (sigaction(sig, NULL, &now) != 0) continue;
        if (now.sa_handler == SIG_IGN) continue;
        struct sigaction mine;
        memset(&mine, 0, sizeof mine);
        mine.sa_handler = leave_on_signal;
        sigemptyset(&mine.sa_mask);
        mine.sa_flags = SA_ONSTACK | SA_RESETHAND;
        g_leave_prior[sig] = now;
        sigaction(sig, &mine, NULL);
    }
}

int64_t avra_fd_tty_raw(int64_t fd, int64_t mode) {
    if (!isatty((int)fd)) return 0;
    leave_arm();
    if (mode == 0) {
        if (!g_tty_saved) return 0;
        tcsetattr(g_tty_fd, TCSANOW, &g_tty_was);
        g_tty_saved = 0;
        return 1;
    }
    if (g_tty_saved) return 1;
    struct termios raw;
    if (tcgetattr((int)fd, &raw) != 0) return 0;
    g_tty_was = raw;
    g_tty_fd = (int)fd;
    if (mode == 2) {
        cfmakeraw(&raw);
    } else {
        raw.c_lflag &= ~(tcflag_t)(ICANON | ECHO);
        raw.c_iflag &= ~(tcflag_t)(IXON | ICRNL);
        raw.c_cc[VMIN] = 1;
        raw.c_cc[VTIME] = 0;
    }
    raw.c_oflag |= OPOST | ONLCR;
    if (tcsetattr((int)fd, TCSANOW, &raw) != 0) return 0;
    g_tty_saved = 1;
    return 1;
}

void avra_fd_exit_writes(int64_t fd, const char* bytes) {
    size_t n = bytes_len(bytes);
    char* copy = n > 0 ? malloc(n) : NULL;
    if (n > 0 && !copy) avra_trap(WORDS("out of memory keeping the bytes a terminal is left with"));
    if (n > 0) memcpy(copy, bytes, n);
    char* old = g_leave_bytes;
    g_leave_len = 0;
    g_leave_bytes = copy;
    g_leave_fd = (int)fd;
    g_leave_len = n;
    free(old);
    if (n > 0) leave_arm();
}
#endif


// A list slot holding fresh text — the list owns the one reference.
static void push_fresh_text(void* arr, const char* s, size_t n) {
    avra_array_push(arr, (int64_t)(uintptr_t)str_owned(s, n));
    AvraArray* a = (AvraArray*)arr;
    mark_put(a, a->len - 1, MARK_OWNED);
}

const char* avra_str_substring(const char* s, int64_t lo, int64_t hi) {
    int64_t n = (int64_t)str_len(s);
    if (lo < 0) lo = 0;
    if (hi > n) hi = n;
    if (lo >= hi) return str_owned("", 0);
    return str_owned(s + lo, (size_t)(hi - lo));
}

// `strstr` reads both sides as C strings, so a needle after a NUL
// was unfindable and a haystack's tail invisible. An EMPTY needle is
// present in everything, which is what `strstr(s, "")` answered too.
int64_t avra_str_contains(const char* s, const char* needle) {
    size_t nl = str_len(needle);
    if (nl == 0) return 1;
    size_t sl = str_len(s);
    return nl <= sl && memmem(s, sl, needle, nl) != NULL;
}

// AT EQUAL LENGTH A PREFIX IS EQUALITY, so this and `avra_streq` are
// answering the same question and may never disagree. `strncmp` made
// them disagree: it stops at a NUL in either side, so two five-byte
// texts that differ only past one read as a prefix while `==` reads
// them as unequal, and a prefix LONGER than the text read as a prefix
// too. The walk is the length's, as its sibling below already had it.
int64_t avra_str_starts_with(const char* s, const char* prefix) {
    size_t m = str_len(prefix);
    return m <= str_len(s) && memcmp(s, prefix, m) == 0;
}

int64_t avra_str_ends_with(const char* s, const char* suffix) {
    size_t n = str_len(s);
    size_t m = str_len(suffix);
    return m <= n && memcmp(s + n - m, suffix, m) == 0;
}

// The first position of `needle`, or -1.
int64_t avra_str_index_of(const char* s, const char* needle) {
    size_t nl = str_len(needle);
    if (nl == 0) return 0;
    size_t sl = str_len(s);
    if (nl > sl) return -1;
    const char* at = (const char*)memmem(s, sl, needle, nl);
    return at ? (int64_t)(at - s) : -1;
}

// UTF-8 characters, not bytes: continuation bytes (10xxxxxx) belong
// to the character before them. What alignment measures.
int64_t avra_str_codepoint_count(const char* s) {
    int64_t n = 0;
    for (const unsigned char* p = (const unsigned char*)s; *p; p++) {
        if ((*p & 0xC0) != 0x80) n++;
    }
    return n;
}

// The byte at `i` as a code — a trap past the text, worded like a
// list's. The bound is the header's length: a scan that reads
// every byte costs one load per byte.
int64_t avra_str_char_code(const char* s, int64_t i) {
    int64_t n = (int64_t)str_len(s);
    if (__builtin_expect(i < 0 || i >= n, 0)) avra_trap_bounds(i, n);
    return (unsigned char)s[i];
}

// THE SAVED LAYOUT'S WRITER, held in C: an answer's octets grown in one buffer and the slots
// its open nodes hold on one stack of words, two a slot (what it holds, then its number or the
// child's position). A node is written whole in one call: its label, its size codes, its slots
// big-endian at their widths, byte for byte as `saved_layout.av`'s reader reads them. A writer
// outlives the answers it writes: `closed` ends an answer, its octets are adopted from
// `octets_at`, and `emptied` readies it for the next.
typedef struct {
    unsigned char* buf; size_t len, cap;
    int64_t* slots; size_t height, slot_cap;
    int64_t open_list;
} SavedWriter;

enum { SW_NUMBER = 0, SW_CHILD = 1, SW_NOTHING = 2, SW_LIST_MARK = 3 };

static void sw_room(SavedWriter* w, size_t more) {
    if (w->len + more <= w->cap) return;
    size_t cap = w->cap ? w->cap : 256;
    while (cap < w->len + more) cap *= 2;
    w->buf = realloc(w->buf, cap);
    if (!w->buf) avra_trap(WORDS("a saved answer's writer could not grow")); // LICENSED traps.process_limit: the allocator ran out of memory
    w->cap = cap;
}

static void sw_big(SavedWriter* w, uint64_t value, int width) {
    sw_room(w, (size_t)width);
    for (int i = width - 1; i >= 0; i--) w->buf[w->len++] = (unsigned char)(value >> (8 * i));
}

static int sw_width(int64_t v) {
    if (v < 0) return 8;
    if (v < 256) return 1;
    if (v < 65536) return 2;
    if (v < 4294967296LL) return 4;
    return 8;
}

static int sw_code(int width) { return width == 1 ? 0 : width == 2 ? 1 : width == 4 ? 2 : 3; }

static int64_t sw_zigzag(int64_t v) { return (int64_t)(((uint64_t)v << 1) ^ (uint64_t)(v >> 63)); }

static int64_t sw_value(const SavedWriter* w, int64_t start, size_t at) {
    int64_t held = w->slots[at];
    if (held == SW_NUMBER) return sw_zigzag(w->slots[at + 1]);
    return held == SW_CHILD ? start - w->slots[at + 1] : 0;
}

static void sw_label(SavedWriter* w, int width, int64_t variant, int64_t length) {
    int64_t vb = variant < 7 ? variant : 7, lb = length < 7 ? length : 7;
    sw_big(w, (uint64_t)((sw_code(width) << 6) | (vb << 3) | lb), 1);
    if (variant >= 7) sw_big(w, (uint64_t)variant, 2);
    if (length >= 7) sw_big(w, (uint64_t)length, 4);
}

void* avra_sw_new(int64_t room) {
    SavedWriter* w = zeroed(1, sizeof *w);
    if (!w) avra_trap(WORDS("a saved answer's writer could not be made")); // LICENSED traps.process_limit: the allocator ran out of memory
    sw_room(w, room > 0 ? (size_t)room : 256);
    return w;
}

int64_t avra_sw_length(void* h) { return (int64_t)((SavedWriter*)h)->len; }

void avra_sw_push(void* h, int64_t held, int64_t word) {
    SavedWriter* w = h;
    if (w->height + 2 > w->slot_cap) {
        size_t cap = w->slot_cap ? w->slot_cap * 2 : 64;
        w->slots = realloc(w->slots, cap * sizeof *w->slots);
        if (!w->slots) avra_trap(WORDS("a saved answer's writer could not grow")); // LICENSED traps.process_limit: the allocator ran out of memory
        w->slot_cap = cap;
    }
    w->slots[w->height++] = held;
    w->slots[w->height++] = word;
}

int64_t avra_sw_record(void* h, int64_t variant, int64_t count) {
    SavedWriter* w = h;
    size_t from = w->height - 2 * (size_t)count;
    w->height = from;
    int64_t start = (int64_t)w->len;
    sw_label(w, 1, variant, count);
    for (int64_t first = 0; first < count; first += 4) {
        int codes = 0;
        for (int64_t slot = first; slot < first + 4; slot++)
            codes = (codes << 2) | (slot < count ? sw_code(sw_width(sw_value(w, start, from + 2 * (size_t)slot))) : 0);
        sw_big(w, (uint64_t)codes, 1);
    }
    for (int64_t slot = 0; slot < count; slot++) {
        int64_t v = sw_value(w, start, from + 2 * (size_t)slot);
        sw_big(w, (uint64_t)v, sw_width(v));
    }
    return start;
}

void avra_sw_list_open(void* h) {
    SavedWriter* w = h;
    avra_sw_push(w, SW_LIST_MARK, w->open_list);
    w->open_list = (int64_t)w->height;
}

int64_t avra_sw_list_close(void* h) {
    SavedWriter* w = h;
    size_t from = (size_t)w->open_list;
    int64_t count = (int64_t)(w->height - from) / 2;
    w->open_list = w->slots[from - 1];
    w->height = from - 2;
    int64_t start = (int64_t)w->len;
    int width = 1;
    for (int64_t slot = 0; slot < count; slot++) {
        int sw = sw_width(sw_value(w, start, from + 2 * (size_t)slot));
        if (sw > width) width = sw;
    }
    sw_label(w, width, 0, count);
    for (int64_t slot = 0; slot < count; slot++) sw_big(w, (uint64_t)sw_value(w, start, from + 2 * (size_t)slot), width);
    return start;
}

void avra_sw_label(void* h, int64_t width, int64_t variant, int64_t length) { sw_label(h, (int)width, variant, length); }

void avra_sw_big(void* h, int64_t value, int64_t width) { sw_big(h, (uint64_t)value, (int)width); }

static int64_t sw_run(SavedWriter* w, const char* octets, size_t n) {
    int64_t start = (int64_t)w->len;
    sw_label(w, 1, 0, (int64_t)n);
    sw_room(w, n);
    memcpy(w->buf + w->len, octets, n);
    w->len += n;
    return start;
}

int64_t avra_sw_octets(void* h, const char* b) { return sw_run(h, b, bytes_len(b)); }

int64_t avra_sw_text(void* h, const char* s) { return sw_run(h, s, str_len(s)); }

int64_t avra_sw_closed(void* h, int64_t root) {
    SavedWriter* w = h;
    sw_big(w, (uint64_t)((int64_t)w->len + 8 - root), 8);
    return (int64_t)w->len;
}

void* avra_sw_octets_at(void* h) { return ((SavedWriter*)h)->buf; }

void avra_sw_emptied(void* h) {
    SavedWriter* w = h;
    w->len = 0;
    w->height = 0;
    w->open_list = 0;
}

// A WHOLE VALUE FOLDED INTO ONE LANE OF A KEY, in one call: its bytes eight to a
// big-endian word, the tail a byte to a word, then its length, each word folded as
// `KeyLane.word` folds it (`h ^ w * prime`, rotated left 29, times `prime`). A text
// and a `Bytes` value share the header, so one loop serves both rows.
static int64_t lane_folded(int64_t h, int64_t prime, const char* s, size_t n) {
    uint64_t x = (uint64_t)h, p = (uint64_t)prime;
    size_t i = 0;
    for (; i + 8 <= n; i += 8) {
        uint64_t w;
        memcpy(&w, s + i, 8);
        w = __builtin_bswap64(w);
        uint64_t m = x ^ (w * p);
        x = ((m << 29) | (m >> 35)) * p;
    }
    for (; i < n; i++) {
        uint64_t m = x ^ ((uint64_t)(unsigned char)s[i] * p);
        x = ((m << 29) | (m >> 35)) * p;
    }
    uint64_t m = x ^ ((uint64_t)n * p);
    return (int64_t)(((m << 29) | (m >> 35)) * p);
}

int64_t avra_lane_text(int64_t h, int64_t prime, const char* s) { return lane_folded(h, prime, s, str_len(s)); }

int64_t avra_lane_octets(int64_t h, int64_t prime, const char* b) { return lane_folded(h, prime, b, bytes_len(b)); }

// EIGHT BYTES AS ONE BIG-ENDIAN WORD — the eight `avra_str_char_code` calls a
// digest word costs, made one. It reads the SAME bytes through the SAME header,
// so a fold that gathers its words here answers the same digest it always did.
//
// THE PROPER FIX IS NOT A FASTER ROW: it is a text byte window the COMPILER
// lowers inline, so no call is needed per byte at all — the backend already
// mirrors `avra_box.h` and static-asserts that the two agree, so it built the box
// and should look inside one. This row is the interim that removes seven calls in
// eight; the lexer still pays one per byte. See the roadmap.
//
// The bound mirrors the byte reader it replaces: the Avra loop this stands in for
// traps at the FIRST index out of range, so a caller that ran off the end hears
// the same words about the same index.
int64_t avra_str_word_at(const char* s, int64_t i) {
    int64_t n = (int64_t)str_len(s);
    if (i < 0 || i + 8 > n) {
        int64_t bad = i < 0 ? i : n;
        char msg[80];
        avra_fmt(msg, sizeof msg, "index %lld is out of bounds (length %lld)",
               (long long)bad, (long long)n);
        avra_trap(msg);
    }
    uint64_t w = 0;
    for (int j = 0; j < 8; j++) w = (w << 8) | (unsigned char)s[i + j];
    return (int64_t)w;
}

// `.length` on text — the header's count, no walk.
int64_t avra_str_len(const char* s) {
    return (int64_t)str_len(s);
}

static int is_blank(char c) {
    return c == ' ' || c == '\t' || c == '\n' || c == '\r';
}

const char* avra_str_trim(const char* s) {
    size_t n = str_len(s);
    size_t lo = 0;
    while (lo < n && is_blank(s[lo])) lo++;
    while (n > lo && is_blank(s[n - 1])) n--;
    return str_owned(s + lo, n - lo);
}

// Every occurrence of `from` becomes `to`; an empty `from` changes
// nothing.
const char* avra_str_replace(const char* s, const char* from, const char* to) {
    size_t n = str_len(s);
    size_t fl = str_len(from);
    size_t tl = str_len(to);
    if (fl == 0) return str_owned(s, n);
    const char* end = s + n;
    size_t count = 0;
    for (const char* p = s;;) {
        const char* q = (const char*)memmem(p, (size_t)(end - p), from, fl);
        if (q == NULL) break;
        count++;
        p = q + fl;
    }
    size_t out = n + count * tl - count * fl;
    char* buf = sized_box(out, KIND_STR);
    char* w = buf;
    const char* r = s;
    for (const char* p; (p = (const char*)memmem(r, (size_t)(end - r), from, fl)) != NULL;) {
        memcpy(w, r, (size_t)(p - r));
        w += p - r;
        memcpy(w, to, tl);
        w += tl;
        r = p + fl;
    }
    // `sized_box` mints n+1 and writes no terminator — that is the
    // CALLERS' convention, and `strcpy` was quietly keeping it here.
    memcpy(w, r, (size_t)(end - r));
    buf[out] = '\0';
    return buf;
}

// The pieces between separators: a leading empty piece stays, one
// trailing empty piece is dropped, and empty text splits to
// nothing. An empty separator keeps the text whole. Owned, holding
// owned pieces.
// A trailing empty segment is DROPPED and a leading one KEPT, which
// the length walk preserves exactly: the tail is pushed only when it
// is not empty, and an empty first segment is a real push.
void* avra_str_split(const char* s, const char* sep) {
    void* out = avra_array_new();
    size_t n = str_len(s), sl = str_len(sep);
    if (n == 0) return out;
    if (sl == 0) {
        push_fresh_text(out, s, n);
        return out;
    }
    const char* r = s;
    const char* end = s + n;
    for (;;) {
        const char* p = (const char*)memmem(r, (size_t)(end - r), sep, sl);
        if (p == NULL) {
            if (r != end) push_fresh_text(out, r, (size_t)(end - r));
            return out;
        }
        push_fresh_text(out, r, (size_t)(p - r));
        r = p + sl;
    }
}

// `a + b` on text — one fresh string, or an empty side's other
// side, shared. Owned.
const char* avra_str_concat(const char* a, const char* b) {
    size_t n = str_len(a);
    size_t m = str_len(b);
    if (m == 0 && hdr((void*)a)) return shared(a);
    if (n == 0 && hdr((void*)b)) return shared(b);
    char* buf = sized_box(n + m, KIND_STR);
    memcpy(buf, a, n);
    memcpy(buf + n, b, m + 1);
    return buf;
}

const char* avra_str_concat_reusing(const char* a, const char* b) {
    size_t m = str_len(b);
    if (m == 0 && hdr((void*)a)) return a;
    if (a == b || !sole_sized(a)) {
        const char* out = avra_str_concat(a, b);
        avra_rc_release((void*)a);
        return out;
    }
    return appended(a, b, m);
}

// ── The host: what a program declares `extern` and the CLI leans on ──
// Each answers as the CLI reads it: files as text ("" when unreadable),
// verdicts and statuses as words, listings as newline-joined names.

#include <sys/stat.h>
#if !defined(__wasm32__)
#include <sys/wait.h>
#include <spawn.h>
#endif
#include <poll.h>
#include <signal.h>
#include <fcntl.h>

#if !defined(__wasm32__)
// A child's cwd bound through a file action: POSIX-2024's name where
// the SDK has it (macOS 26), the `_np` spelling before (Darwin
// 10.15, glibc 2.29); elsewhere — iOS among them — a cwd is refused
// as unsupported.
#if defined(__APPLE__)
#include <Availability.h>
#include <TargetConditionals.h>
#if TARGET_OS_OSX
#if defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000
#define AVRA_ADDCHDIR posix_spawn_file_actions_addchdir
#else
#define AVRA_ADDCHDIR posix_spawn_file_actions_addchdir_np
#endif
#endif
#elif defined(__GLIBC__)
#if __GLIBC_PREREQ(2, 29)
#define AVRA_ADDCHDIR posix_spawn_file_actions_addchdir_np
#endif
#endif
extern char** environ;

// The cwd `dir` bound to a child's file actions: nonzero where the
// platform binds none.
static int cwd_bound(posix_spawn_file_actions_t* acts, const char* dir) {
#if defined(AVRA_ADDCHDIR)
    return AVRA_ADDCHDIR(acts, dir);
#else
    (void)acts;
    (void)dir;
    return -1;
#endif
}
#endif
#include <dirent.h>
#include <time.h>
#include <unistd.h>

void println(const char* s) {
    put_line(s);
}

void eprintln(const char* s) {
    fputs(s, stderr);
    fputc('\n', stderr);
}

// THE PROGRAM'S ARGUMENTS. The emitted `main` hands the C pair over
// once, before any statement runs; each argument is copied into an
// immortal box, so a program reads text that carries a header and
// never owns it.
static int64_t g_argc = 0;
static const char** g_argv = NULL;

void avra_args_init(int64_t argc, char** argv) {
    g_argc = argc;
    g_argv = (const char**)malloc((size_t)(argc > 0 ? argc : 1) * sizeof(char*));
    avra_census_quiet(1);
    for (int64_t i = 0; i < argc; i++) g_argv[i] = str_static(argv[i]);
    avra_census_quiet(0);
    // A write to a closed pipe is an EPIPE the writer sees, never a
    // signal that kills the program mid-sentence; every child spawned
    // here gets the default back (posix_spawn's SETSIGDEF).
    signal(SIGPIPE, SIG_IGN);
    avra_stack_watched();
}

int64_t avra_selfhost_argc(void) {
    return g_argc;
}

const char* avra_selfhost_get_arg_cstr(int64_t i) {
    if (i < 0 || i >= g_argc || g_argv == NULL) return str_static("");
    return g_argv[i];
}

// An environment variable's value, or "" — what a manifest's link
// flags expand so a machine's own paths stay out of the tree.
// Immortal: the environment is the invoker's, never the program's.
const char* avra_host_env(const char* name) {
    const char* v = getenv(name);
    return str_static(v ? v : "");
}

// ── The clock ───────────────────────────────────────────────────

AvraClock avra_clock;
void (*avra_clock_turned_hook)(void) = NULL;
void (*avra_clock_spun_hook)(const char* words) = NULL;
static int64_t g_clock_jumps = 0;

static int64_t clock_real(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + (int64_t)ts.tv_nsec;
}

// A FROZEN CLOCK MOVES ONLY WHEN EVERY TASK WAITS, so a task that reads
// it again and again without waiting between is waiting on a time that
// cannot come: a hang, and a hang is spoken. The count is each task's
// own and begins again when that task waits. HOW MANY READS IS A
// SETTING, `AVRA_CLOCK_ASKS`, read once when a clock first freezes; 0
// never traps. It is a watchdog, not a law: a task that reads the clock
// that often while working, and never waits, is told the same.
#define CLOCK_ASKS_SETTING AVRA_SET_CLOCK_ASKS
enum { CLOCK_ASKS_UNSET = -1, CLOCK_ASKS_DEFAULT = 1 << 24 };
static int64_t g_clock_asks_most = CLOCK_ASKS_UNSET;

static void clock_asks_settled(void) {
    if (g_clock_asks_most != CLOCK_ASKS_UNSET) return;
    const char* said = getenv(CLOCK_ASKS_SETTING);
    g_clock_asks_most = CLOCK_ASKS_DEFAULT;
    if (!said || !*said) return;
    char* end = NULL;
    long long n = strtoll(said, &end, 10);
    if (*end != 0 || n < 0) avra_trap(CLOCK_ASKS_SETTING " takes a whole number of reads, or 0 for never");
    g_clock_asks_most = n;
}

// The state follows `virtual` and `held`, the reading kept across it.
static void clock_settled(void) {
    int frozen = avra_clock.virtual && avra_clock.held == 0;
    if (frozen == avra_clock.frozen) return;
    if (frozen) {
        clock_asks_settled();
        avra_clock.at = clock_real() + avra_clock.skew;
    } else avra_clock.skew = avra_clock.at - clock_real();
    avra_clock.frozen = frozen;
}

__attribute__((noinline, cold, noreturn))
static void clock_never_comes(void) {
    char words[240];
    avra_fmt(words, sizeof words, "a task is waiting on the clock without sleeping — the clock is virtual and moves only when every task waits (task %lld read it %lld times with no wait between; " CLOCK_ASKS_SETTING " sets how many, 0 for never)", (long long)avra_task_local->id, (long long)g_clock_asks_most);
    if (avra_clock_spun_hook) avra_clock_spun_hook(words);
    avra_trap(words);
    abort();
}

__attribute__((noinline, cold))
static int64_t clock_asked(void) {
    if (g_clock_asks_most > 0 && ++avra_task_local->clock_asks > g_clock_asks_most) clock_never_comes();
    return avra_clock.at;
}

int64_t avra_now_ns(void) {
    if (__builtin_expect(avra_clock.frozen, 0)) return clock_asked();
    return clock_real() + avra_clock.skew;
}

// THE PROCESS'S OWN CPU TIME, in nanoseconds: user plus system, never the wall.
// A phase's wall time moves with the host (I/O stalls, other runs), its CPU time
// with the work, so a budget over a phase is read from this one.
// A target with no process CPU clock answers -1: a negative is ABSENCE, never a time,
// and a caller reads it as "no CPU clock here" rather than as a wall reading in disguise.
int64_t avra_cpu_ns(void) {
#ifdef CLOCK_PROCESS_CPUTIME_ID
    struct timespec ts;
    clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + (int64_t)ts.tv_nsec;
#else
    return -1;
#endif
}

// A FILE'S MODIFICATION TIME SET TO NOW: 0 for done, else the negated errno. The runtime
// carries it so a build can mark every kept object it will link as in use; wasm has no
// filesystem clock here, so its body only refuses (`wasm: false`).
#ifndef __wasm32__
#include <sys/time.h>
int64_t avra_file_touch(const char* path) {
    return utimes(path, NULL) == 0 ? 0 : -errno;
}
#else
int64_t avra_file_touch(const char* path) {
    (void)path;
    return -ENOSYS;
}
#endif

void avra_clock_virtual(int64_t on) {
    avra_clock.virtual = on != 0;
    clock_settled();
    if (avra_clock_turned_hook) avra_clock_turned_hook();
}

int64_t avra_clock_jumped(int64_t at) {
    if (!avra_clock.frozen) return 0;
    if (at > avra_clock.at) avra_clock.at = at;
    g_clock_jumps++;
    return 1;
}

void avra_clock_hold(int64_t by) {
    avra_clock.held += (int32_t)by;
    avra_task_local->clock_holds += by;
    if (by < 0) avra_task_local->clock_asks = 0;
    if (avra_clock.held < 0) avra_trap(WORDS("the world was let go more often than it was held — a hold on the clock is a count"));
    clock_settled();
}

void avra_clock_holds_let_go(int64_t n) {
    if (n <= 0) return;
    avra_clock.held -= (int32_t)n;
    if (avra_clock.held < 0) avra_trap(WORDS("defect: abandoned tasks were charged more holds on the world than stand"));
    clock_settled();
}

int64_t avra_clock_holds_dropped(void) {
    int64_t held = avra_clock.held;
    avra_clock.held = 0;
    clock_settled();
    return held;
}

// A run inside a run keeps the outer clock whole, to put it back, and
// the count of reads its host had made.
static AvraClock* g_clock_outer = NULL;
static size_t g_clock_runs = 0;
static size_t g_clock_runs_cap = 0;

static void clock_run_turned(void) {
    avra_task_local->clock_asks = 0;
    if (avra_clock_turned_hook) avra_clock_turned_hook();
}

void avra_clock_run_begins(void) {
    if (g_clock_runs == g_clock_runs_cap) {
        g_clock_runs_cap = g_clock_runs_cap ? g_clock_runs_cap * 2 : 8;
        g_clock_outer = realloc(g_clock_outer, g_clock_runs_cap * sizeof(AvraClock));
        if (!g_clock_outer) avra_trap(WORDS("the runtime ran out of memory for a run's clock"));
    }
    g_clock_outer[g_clock_runs++] = avra_clock;
    avra_clock.held = 0;
    clock_settled();
    clock_run_turned();
}

int64_t avra_clock_run_depth(void) { return (int64_t)g_clock_runs; }

void avra_clock_run_ends(void) {
    if (g_clock_runs == 0) avra_trap(WORDS("defect: a run's clock ended that never began"));
    avra_clock = g_clock_outer[--g_clock_runs];
    clock_run_turned();
}

int64_t avra_clock_jumps(void) { return g_clock_jumps; }

void avra_process_exit(int64_t code) {
    exit((int)code); // LICENSED traps.ended: the program asked its process to end
}

int64_t avra_selfhost_file_exists(const char* path) {
    struct stat st;
    return stat(path, &st) == 0;
}

int64_t avra_host_is_dir(const char* path) {
    struct stat st;
    return stat(path, &st) == 0 && S_ISDIR(st.st_mode);
}

// An open file read to its end, as owned text.
static const char* read_whole(FILE* f) {
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (size < 0) size = 0;
    char* buf = sized_box((size_t)size, KIND_STR);
    size_t got = fread(buf, 1, (size_t)size, f);
    buf[got] = '\0';
    if (got == (size_t)size) return buf;
    // the file shrank between its size and its read: the box is made
    // again at the length it holds, never relabelled
    const char* exact = str_owned(buf, got);
    box_free(buf);
    return exact;
}

// The whole file as text; "" when it cannot be read. Owned.
const char* avra_selfhost_read_file(const char* path) {
    FILE* f = fopen(path, "rb");
    if (!f) return str_owned("", 0);
    const char* text = read_whole(f);
    fclose(f);
    return text;
}

// The text written whole, through a sibling temp file named for
// this process and a rename, so a reader never sees a half-written
// file and two writers never share a temp. 0 done, -errno refused.
static int64_t write_whole(const char* path, const char* content) {
    size_t n = strlen(path);
    char* tmp = (char*)malloc(n + 32);
    memcpy(tmp, path, n);
    avra_fmt(tmp + n, 32, ".tmpav%010lld", (long long)getpid());
    FILE* f = fopen(tmp, "wb");
    if (!f) { int64_t e = -errno; free(tmp); return e; }
    // the HEADER's length, never strlen: a text may hold NUL bytes, and
    // a write that stopped at the first one would truncate in silence
    size_t len = str_len(content);
    int64_t status = fwrite(content, 1, len, f) == len ? 0 : -EIO;
    if (fclose(f) != 0 && status == 0) status = -errno;
    if (status == 0 && rename(tmp, path) != 0) status = -errno;
    if (status != 0) remove(tmp);
    free(tmp);
    return status;
}

int64_t avra_selfhost_write_file(const char* path, const char* content) {
    return write_whole(path, content) == 0;
}

// ── Streams, and the ONE directory listing ──────────────────────
// What is left of the io substrate after @std/io took its own C. A
// package opens, stats, makes and removes; only LISTING stays, because
// a directory entry's name is text that flows through no descriptor
// and nothing but the runtime may mint a box. RECORDED TRIGGER: the
// adoption row of docs/2026_09_06_FOREIGN_TEXT_ADOPTION.md, which is
// the owner's to export — the day it lands this leaves too.

// A line to stderr keeps the program's order against stdout's buffer.
void avra_eputs(const char* s) {
    fflush(stdout);
    if (s) fwrite(s, 1, str_len(s), stderr);
    fputc('\n', stderr);
    fflush(stderr);
}

static int g_debug_lines = 0;
static int g_qtrace_lines = 0;

// Settled at load: a malformed switch stops the program there, and a
// line's row is a flag read.
__attribute__((constructor))
static void trace_lines_settled(void) {
    g_debug_lines = avra_set_debug();
    g_qtrace_lines = avra_set_qtrace();
}

// A DEBUG LINE, only under AVRA_DEBUG — the compiler's own instrument.
// A no-op otherwise, so a probe can stand in any pass without breaking
// the self-compile, whose environment has no such flag.
void avra_debug(const char* s) {
    if (s && g_debug_lines) fputs(s, stderr);
}

// A QUERY-KERNEL TRACE LINE, only under AVRA_QTRACE — its own flag,
// separate from AVRA_DEBUG, for a gen-N vs gen-N+1 differential
// (CLAUDE.md, Working discipline). A no-op otherwise.
void avra_qtrace(const char* s) {
    if (s && g_qtrace_lines) fputs(s, stderr);
}

/* `embed` is answered by the compiler, at compile time, under the
   const's own directory; a program that reaches this body called it
   outside a const. */
const char* avra_embed(const char* path) {
    (void)path;
    avra_trap(WORDS("`embed` reads a file at compile time, into a const — this program reached it at run time"));
    return "";
}

/* `embed_octets` is `embed`'s twin for a file of any octets: answered
   by the compiler, at compile time, under the const's own directory. */
const char* avra_embed_octets(const char* path) {
    (void)path;
    avra_trap(WORDS("`embed_octets` reads a file at compile time, into a const — this program reached it at run time"));
    return "";
}

/* `embed_digest` is the BLAKE3 of the file `embed_octets` reads, answered by
   the compiler at compile time; a program that reaches this body called it
   outside a const. */
const char* avra_embed_digest(const char* path) {
    (void)path;
    avra_trap(WORDS("`embed_digest` reads a file at compile time, into a const — this program reached it at run time"));
    return "";
}

/* ── Change tracking ─────────────────────────────────────────────
   A site that reads a box OBSERVES it, and an observed box is HELD: observing
   takes a reference and unobserving gives it back, so a box cannot die while
   a site still names it, and no header is ever written after it was freed.
   A write to an observed box that has not been written this turn stamps it
   and files its key in the change log, once; the turn takes the log and
   re-renders only what read those boxes. A box is logged when a slot of it is
   written in place; a length change or a map write is not a slot write. A KEY
   names a box by its address and opens nothing. One thread runs the loop, so the log is a plain array. */
uint32_t avra_turn_word = AVRA_STAMP_ONE;

static int64_t* g_changes;
static size_t g_changes_len, g_changes_cap;

__attribute__((noinline, cold))
void avra_box_changed(void* payload) {
    Header* h = (Header*)payload - 1;
    h->kind_word = (int32_t)(((uint32_t)h->kind_word & ~AVRA_STAMP_MASK) | avra_turn_word);
    if (g_changes_len == g_changes_cap) {
        g_changes_cap = g_changes_cap ? g_changes_cap * 2 : 64;
        g_changes = (int64_t*)realloc(g_changes, g_changes_cap * sizeof(int64_t));
        if (g_changes == NULL) avra_trap(WORDS("out of memory logging a change")); // LICENSED traps.process_limit: out of memory is a limit of the process
    }
    g_changes[g_changes_len++] = (int64_t)(uintptr_t)payload;
}

/* A box's key: its address, as a number. */
int64_t avra_box_key(void* p) {
    return avra_hdr(p) ? (int64_t)(uintptr_t)p : 0;
}

/* Whether a box can be observed: a counted box, or one that lives for the
   process (a `once` answer, which a top-level state's cell is), whose header
   is the runtime's own to write. A box the backend laid out as data carries
   every flag set, and its header may sit in read-only memory. */
static int observable(Header* h) {
    return ((uint32_t)h->kind_word & AVRA_FLAGS_MASK) != AVRA_FLAGS_MASK && avra_kind(h) != KIND_DEAD;
}

/* A box a site reads: held and observed from now, and stamped as not yet
   written this turn, so its first write files it. Observing a box already
   observed only stamps it again, so it is held once. A pointer that is not
   a counted box answers 0. */
int64_t avra_box_observe(void* p) {
    Header* h = avra_hdr(p);
    if (h == NULL || !observable(h)) return 0;
    uint32_t stale = (avra_turn_word - AVRA_STAMP_ONE) & AVRA_STAMP_MASK;
    int held = ((uint32_t)h->kind_word & AVRA_FLAGS_MASK) == AVRA_OBSERVED;
    h->kind_word = (int32_t)(((uint32_t)h->kind_word & 0xFFu) | AVRA_OBSERVED | stale);
    if (!held) avra_rc_retain(p);
    return 1;
}

/* A box no site reads any more: let go. A box that was not observed is left
   alone. */
int64_t avra_box_unobserve(void* p) {
    Header* h = avra_hdr(p);
    if (h == NULL) return 0;
    if (((uint32_t)h->kind_word & AVRA_FLAGS_MASK) != AVRA_OBSERVED) return 0;
    h->kind_word = (int32_t)((uint32_t)h->kind_word & 0xFFu);
    avra_rc_release(p);
    return 1;
}

/* A turn begins: the stamp moves on. Answers 1 when it wrapped, which means
   every observed box must be observed again, since a box stamped 65536 turns
   ago would read as already written this turn. */
int64_t avra_turn_next(void) {
    avra_turn_word += AVRA_STAMP_ONE;
    if (avra_turn_word == 0) { avra_turn_word = AVRA_STAMP_ONE; return 1; }
    return 0;
}

/* The keys of the boxes written this turn, once each, in the order they were
   first written, as a list the caller owns; the log starts empty again. */
void* avra_changes_take(void) {
    void* out = avra_array_new();
    for (size_t i = 0; i < g_changes_len; i++) avra_array_push(out, g_changes[i]);
    g_changes_len = 0;
    return out;
}

/* The types a program was given to answer `type_named` by: a list of
   `@std.meta` `Type` records, each naming itself in its first field and
   its module in its seventh. */
static const AvraArray* g_types_given = NULL;

/* Keeps `types` as the program's declaration table: a generator's tool
   is handed the types its site reaches, there being no compiler to ask. */
void avra_types_given(void* types) {
    avra_rc_retain(types);
    if (g_types_given) avra_rc_release((void*)g_types_given);
    g_types_given = (const AvraArray*)types;
}

/* `type_named` is answered by the compiler's own declaration table in a
   compile-time run (the interpreter's arm), and by the table a program
   was given at run time; with none it traps. */
void* avra_type_named(const char* name) {
    if (!g_types_given) {
        avra_trap(WORDS("`type_named` resolves a declaration at compile time — this program reached it at run time"));
        return NULL;
    }
    const char* dot = strrchr(name, '.');
    size_t prefix = dot ? (size_t)(dot - name) : 0;
    for (int64_t i = 0; i < g_types_given->len; i++) {
        const AvraArray* t = (const AvraArray*)(uintptr_t)g_types_given->data[i];
        if (t->len == 0) continue;
        const char* named = (const char*)(uintptr_t)t->data[0];
        if (avra_streq(named, name)) {
            avra_rc_retain((void*)t);
            return (void*)t;
        }
        if (dot && t->len > 6 && avra_streq(named, dot + 1)) {
            const char* module = (const char*)(uintptr_t)t->data[6];
            if (strlen(module) == prefix && strncmp(module, name, prefix) == 0) {
                avra_rc_retain((void*)t);
                return (void*)t;
            }
        }
    }
    return NULL;
}

/* The fns a program was given to answer `decl` by: `@std.meta` `Fn` records,
   each beside the identity of the declaration it is, at one place in two lists. */
static const AvraArray* g_fn_keys = NULL;
static const AvraArray* g_fns_given = NULL;

/* Keeps `fns` as the program's fn table, each under its key in `keys`: a
   generator's tool is handed the fn each annotation of its site names, there
   being no compiler to ask. */
void avra_fns_given(void* keys, void* fns) {
    avra_rc_retain(keys);
    avra_rc_retain(fns);
    if (g_fn_keys) avra_rc_release((void*)g_fn_keys);
    if (g_fns_given) avra_rc_release((void*)g_fns_given);
    g_fn_keys = (const AvraArray*)keys;
    g_fns_given = (const AvraArray*)fns;
}

/* `decl` is answered by the compiler's declaration table in a compile-time run
   (the interpreter's arm), and by the table a program was given at run time;
   absent for a key the table holds none under, and with no table it traps. */
void* avra_fn_declared(const char* key) {
    if (!g_fns_given) {
        avra_trap(WORDS("`decl` reads a declaration at compile time — this program reached it at run time"));
        return NULL;
    }
    for (int64_t i = 0; i < g_fn_keys->len && i < g_fns_given->len; i++) {
        if (avra_streq((const char*)(uintptr_t)g_fn_keys->data[i], key)) {
            void* f = (void*)(uintptr_t)g_fns_given->data[i];
            avra_rc_retain(f);
            return f;
        }
    }
    return NULL;
}

static int by_text(const void* a, const void* b) {
    return strcmp((const char*)(uintptr_t)*(const int64_t*)a, (const char*)(uintptr_t)*(const int64_t*)b);
}

// The directory's entries in byte order, joined on `/` — the one byte
// no name can hold — landed in the task's slot, however many they are;
// `.` and `..` never among them. Answers the TOKEN avra_fd_taken takes
// them by, once. A directory that stops answering midway is its errno,
// never the names read so far.
int64_t avra_io_list(const char* path) {
    DIR* d = opendir(path);
    if (!d) return -errno;
    void* names = avra_array_new();
    struct dirent* e;
    while (errno = 0, (e = readdir(d)) != NULL) {
        if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
        push_fresh_text(names, e->d_name, strlen(e->d_name));
    }
    int stopped = errno;
    closedir(d);
    if (stopped) { avra_rc_release(names); return -stopped; }
    AvraArray* a = (AvraArray*)names;
    qsort(a->data, (size_t)a->len, sizeof(int64_t), by_text);
    const char* joined = avra_str_join(names, "/");
    avra_rc_release(names);
    size_t n = str_len(joined);
    int64_t token = fd_landed(joined, (int64_t)n);
    avra_rc_release((void*)joined);
    return token;
}

// Every directory along the path made; one already standing is fine,
// a FILE standing where a directory must is -ENOTDIR.
static int64_t mkdir_all(const char* path) {
    size_t n = strlen(path);
    if (n == 0) return -ENOENT;
    if (n >= 4096) return -ENAMETOOLONG;
    char buf[4096];
    memcpy(buf, path, n + 1);
    for (size_t i = 1; i <= n; i++) {
        if (buf[i] != '/' && buf[i] != '\0') continue;
        char saved = buf[i];
        buf[i] = '\0';
        if (mkdir(buf, 0755) != 0) {
            if (errno != EEXIST) return -errno;
            struct stat st;
            if (stat(buf, &st) != 0) return -errno;
            if (!S_ISDIR(st.st_mode)) return -ENOTDIR;
        }
        buf[i] = saved;
    }
    return 0;
}

// ── The process's own life ──────────────────────────────────────
// What was the PROCESS section is @std/process's own C now
// (packages/std-process/src/c/std_process.c): the spawn table, the
// pipes, the signals and the reaping are a package's, answering ints,
// and a child's streams are DESCRIPTORS the language reads through
// the rows above. What stays here is what only this process can say
// about ITSELF.

// AN ADDRESS AS A POINTER. Making one is inert IN THE LANGUAGE:
// Avra has no dereference, so a `ptr` can be held, compared to null
// and handed on, and nothing reads through it. Zero answers the null
// pointer, so `ptr?`'s niche carries absence with no extra word and
// a C sentinel of 0 (SQLITE_STATIC) arrives as null on its own.
// NOT A CAST: the only direction is int -> ptr, and no seat widens
// implicitly, so a transposed argument stays a compile error.
//
// THE ROWS DEREFERENCE WHAT THEY ARE HANDED, and that is where the
// danger lives — not here. `avra_array_push` casts its argument to
// an array and writes through it with no header check, because it
// cannot afford one; the extern seam accepts any linked symbol at
// check time; so a program that declares both composes an arbitrary
// WRITE out of two safe-looking parts. That is the FFI's property,
// not this function's, and it holds with or without this door — but
// it must be said HERE, because this comment is what a later
// capability will be graded against.
void* avra_ptr_at(int64_t address) {
    return (void*)(intptr_t)address;
}

// A code point as the UTF-8 bytes that spell it; one that no
// sequence can carry (past U+10FFFF, or a surrogate) is U+FFFD.
const char* avra_str_from_codepoint(int64_t code) {
    if (code < 0 || code > 0x10FFFF || (code >= 0xD800 && code <= 0xDFFF)) code = 0xFFFD;
    char b[4];
    size_t n;
    if (code < 0x80) { b[0] = (char)code; n = 1; }
    else if (code < 0x800) { b[0] = (char)(0xC0 | (code >> 6)); b[1] = (char)(0x80 | (code & 0x3F)); n = 2; }
    else if (code < 0x10000) { b[0] = (char)(0xE0 | (code >> 12)); b[1] = (char)(0x80 | ((code >> 6) & 0x3F)); b[2] = (char)(0x80 | (code & 0x3F)); n = 3; }
    else { b[0] = (char)(0xF0 | (code >> 18)); b[1] = (char)(0x80 | ((code >> 12) & 0x3F)); b[2] = (char)(0x80 | ((code >> 6) & 0x3F)); b[3] = (char)(0x80 | (code & 0x3F)); n = 4; }
    return str_owned(b, n);
}

// An errno's words, either sign — the process and io libraries share it.
const char* avra_errno_text(int64_t err) {
    return str_static(strerror((int)(err < 0 ? -err : err)));
}

#if defined(__wasm32__)

// A WebAssembly module has no processes: spawning, replacing the
// image and capturing a child are refused the way a refused cwd is,
// rather than linked.
int64_t avra_spawn_status(const char* prog, void* args) { return 127; }
int64_t avra_spawn_in(const char* dir, const char* prog, void* args) { return 127; }
const char* avra_self_dir(void) { return str_static(""); }
const char* avra_self_path(void) { return str_static(""); }
int64_t avra_exec_self(void* args) { return 127; }

#else

// THE SEED'S SHIM: the seed that predates @std/process links this;
// nothing in Avra declares it. Deleted once a refreshed seed has
// landed (ROADMAP, lane B slice C).
int64_t avra_spawn_status(const char* prog, void* args) {
    AvraArray* a = (AvraArray*)args;
    char** argv = (char**)malloc((size_t)(a->len + 2) * sizeof(char*));
    argv[0] = (char*)prog;
    /* EVERY WORD IS CHECKED, because the host RESOLVES each one and
       the seam's per-SEAT check cannot see inside a list: the seat is
       a pointer to a box, so a NUL in a word would cross unexamined.
       That is why neither row is `inert` — the flag says a NUL is data
       to the body, and to these bodies it is two words. */
    for (int64_t i = 0; i < a->len; i++)
        argv[i + 1] = (char*)(uintptr_t)avra_str_crossing((const char*)(uintptr_t)a->data[i]);
    argv[a->len + 1] = NULL;
    // what this program printed comes out before the child's words:
    // a buffered stdout is flushed at the seam, or a pipe reorders
    fflush(NULL);
    pid_t pid;
    avra_mem_settle();
    int started = posix_spawnp(&pid, prog, NULL, NULL, argv, environ);
    free(argv);
    if (started != 0) return 127;
    int status;
    avra_clock_hold(1);
    pid_t waited = waitpid(pid, &status, 0);
    avra_clock_hold(-1);
    if (waited < 0) return 127;
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    return (int64_t)WEXITSTATUS(status);
}

/* THE SAME, RUN IN A DIRECTORY — because a CHILD'S OUTPUT PATHS ARE RELATIVE TO WHERE IT
   STARTS, and that is not a detail a caller can work around: an invocation handed many
   inputs (which is what makes a batch cheap) writes each output beside its own working
   directory rather than beside its input. The chdir happens IN THE CHILD, between fork and
   exec, so the compiler's own working directory never moves — a process that chdir'd
   would change the meaning of every relative path it touched afterwards. */
int64_t avra_spawn_in(const char* dir, const char* prog, void* args) {
    AvraArray* a = (AvraArray*)args;
    char** argv = (char**)malloc((size_t)(a->len + 2) * sizeof(char*));
    argv[0] = (char*)prog;
    for (int64_t i = 0; i < a->len; i++)
        argv[i + 1] = (char*)(uintptr_t)avra_str_crossing((const char*)(uintptr_t)a->data[i]);
    argv[a->len + 1] = NULL;
    fflush(NULL);
    posix_spawn_file_actions_t acts;
    if (posix_spawn_file_actions_init(&acts) != 0) { free(argv); return 127; }
    if (cwd_bound(&acts, dir) != 0) { posix_spawn_file_actions_destroy(&acts); free(argv); return 127; }
    pid_t pid;
    avra_mem_settle();
    int started = posix_spawnp(&pid, prog, &acts, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&acts);
    free(argv);
    if (started != 0) return 127;
    int status;
    avra_clock_hold(1);
    pid_t waited = waitpid(pid, &status, 0);
    avra_clock_hold(-1);
    if (waited < 0) return 127;
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    return (int64_t)WEXITSTATUS(status);
}

// THIS PROGRAM AGAIN, with new words: the image is replaced, so the
// memory the program held is gone — how a heavy phase hands the
// light one a fresh process. Answers only when it cannot: 127.
static int self_path(char* buf, size_t cap) {
#ifdef __APPLE__
    // the path the image was started by, which may be a link: resolved, as /proc/self/exe is, so
    // the file named is the image's own whatever led to it
    char started[4096];
    uint32_t n = (uint32_t)sizeof started;
    if (_NSGetExecutablePath(started, &n) != 0) return 0;
    char resolved[PATH_MAX];
    if (!realpath(started, resolved) || strlen(resolved) >= cap) return 0;
    strcpy(buf, resolved);
    return 1;
#else
    ssize_t n = readlink("/proc/self/exe", buf, cap - 1);
    if (n < 0) return 0;
    buf[n] = 0;
    return 1;
#endif
}

// The file this image was started from, its links resolved — immortal, minted once; "" where the
// host can't say.
const char* avra_self_path(void) {
    static const char* path = NULL;
    if (path) return path;
    char self[4096];
    if (!self_path(self, sizeof self)) return str_static("");
    path = str_static(self);
    return path;
}

// The directory this image stands in — immortal, minted once.
const char* avra_self_dir(void) {
    static const char* dir = NULL;
    if (dir) return dir;
    char self[4096];
    if (!self_path(self, sizeof self)) return str_static("");
    char* slash = strrchr(self, '/');
    if (slash) *slash = 0;
    dir = str_static(self);
    return dir;
}

int64_t avra_exec_self(void* args) {
    AvraArray* a = (AvraArray*)args;
    char self[4096];
    if (!self_path(self, sizeof self)) return 127;
    char** argv = (char**)malloc((size_t)(a->len + 2) * sizeof(char*));
    argv[0] = self;
    /* EVERY WORD IS CHECKED, because the host RESOLVES each one and
       the seam's per-SEAT check cannot see inside a list: the seat is
       a pointer to a box, so a NUL in a word would cross unexamined.
       That is why neither row is `inert` — the flag says a NUL is data
       to the body, and to these bodies it is two words. */
    for (int64_t i = 0; i < a->len; i++)
        argv[i + 1] = (char*)(uintptr_t)avra_str_crossing((const char*)(uintptr_t)a->data[i]);
    argv[a->len + 1] = NULL;
    if (accounting()) acc_report();
    fflush(NULL);
    execv(self, argv);
    free(argv);
    return 127;
}

#endif

// Every directory along the path made, 1 when the whole path stands.
int64_t avra_mkdir_p(const char* path) {
    return mkdir_all(path) == 0;
}

// The directory's entries, newline-joined, in the order the host
// lists them; "" for a directory that cannot be read. Owned.
const char* avra_host_list_dir(const char* path) {
    DIR* d = opendir(path);
    if (!d) return str_owned("", 0);
    void* names = avra_array_new();
    struct dirent* e;
    while ((e = readdir(d)) != NULL) {
        if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
        push_fresh_text(names, e->d_name, strlen(e->d_name));
    }
    closedir(d);
    const char* joined = avra_str_join(names, "\n");
    avra_rc_release(names);
    return joined;
}

// THE CAPTURE: between avra_capture_begin and avra_capture_end, fd 1
// is a temp file — a child process's output lands there too — and
// the end answers the text written, its final newline dropped.
static int g_cap_saved = -1;
static int g_cap_file = -1;

#if defined(__wasm32__)

// A wasm module has one process and no descriptor table to redirect.
void avra_capture_begin(void) { avra_trap(WORDS("capture is not available on wasm32")); }
const char* avra_capture_end(void) { avra_trap(WORDS("capture is not available on wasm32")); }

#else

void avra_capture_begin(void) {
    if (g_cap_file >= 0) avra_trap(WORDS("capture: begun twice"));
    fflush(stdout);
    char path[] = "/tmp/avra-capture-XXXXXX";
    g_cap_file = mkstemp(path);
    if (g_cap_file < 0) avra_trap(WORDS("capture: no temp file"));
    unlink(path);
    g_cap_saved = dup(1);
    dup2(g_cap_file, 1);
}

const char* avra_capture_end(void) {
    if (g_cap_file < 0) avra_trap(WORDS("capture: ended before it began"));
    fflush(stdout);
    dup2(g_cap_saved, 1);
    close(g_cap_saved);
    g_cap_saved = -1;
    off_t size = lseek(g_cap_file, 0, SEEK_END);
    lseek(g_cap_file, 0, SEEK_SET);
    char* buf = (char*)malloc((size_t)size + 1);
    size_t got = 0;
    while (got < (size_t)size) {
        // the clock: a regular file of this process's own, read back whole
        ssize_t n = read(g_cap_file, buf + got, (size_t)size - got);
        if (n <= 0) break;
        got += (size_t)n;
    }
    close(g_cap_file);
    g_cap_file = -1;
    if (got > 0 && buf[got - 1] == '\n') got--;
    const char* out = str_owned(buf, got);
    free(buf);
    return out;
}

#endif

// WHAT A CORE FORGETS: the descriptors the process's leave-behind and its
// capture name belong to the process that armed them, and a core closes
// every descriptor it was not given, so each number goes before the close
// frees it for the core's own files. A wasm module has no leave-behind and
// no terminal, so it forgets its capture alone.
void avra_descriptors_forgotten(void) {
#if !defined(__wasm32__)
    g_leave_fd = -1;
    g_leave_len = 0;
    g_tty_fd = -1;
    g_tty_saved = 0;
#endif
    g_cap_file = -1;
    g_cap_saved = -1;
}

#include "avra_unwind.h"
#include "avra_fiber.h"
#include "avra_cores.h"

// ── The frames an unwind passed ──────────────────────────────────

static AvraUnwind g_main_unwind;
AvraUnwind* (*avra_unwind_running)(void) = 0;

AvraUnwind* avra_unwind_main(void) { return &g_main_unwind; }

static AvraUnwind* running_unwind(void) { return avra_unwind_running ? avra_unwind_running() : &g_main_unwind; } // LICENSED calls.no_unwind: the hook is the runtime's own C

void avra_unwind_clear(void) { memset(running_unwind(), 0, sizeof(AvraUnwind)); }

// One frame the unwind passed: appended, or — full — the middle dropped
// and counted, the newest kept in the last slot.
void avra_unwind_push(void* frame) {
    AvraUnwind* held = running_unwind();
    if (held->n < AVRA_UNWIND_CAP) {
        held->frames[held->n++] = (int64_t)(uintptr_t)frame;
        return;
    }
    memmove(
        &held->frames[AVRA_UNWIND_CAP / 2],
        &held->frames[AVRA_UNWIND_CAP / 2 + 1],
        (AVRA_UNWIND_CAP / 2 - 1) * sizeof(int64_t));
    held->frames[AVRA_UNWIND_CAP - 1] = (int64_t)(uintptr_t)frame;
    held->dropped = held->dropped + 1;
}

int64_t avra_unwind_count(void) { return running_unwind()->n; }

void* avra_unwind_at(int64_t i) {
    AvraUnwind* held = running_unwind();
    if (i < 0 || i >= held->n) return NULL;
    return (void*)(uintptr_t)held->frames[i];
}

// How many frames a full list has dropped; the landing says so.
int64_t avra_unwind_dropped(void) { return running_unwind()->dropped; }

// ── The shield a cold exit raises ─────────────────────────────────

void (*avra_shield_entered)(void) = 0;
void (*avra_shield_left)(void) = 0;

void avra_fiber_shield_enter(void) { if (avra_shield_entered) avra_shield_entered(); } // LICENSED calls.no_unwind: the hook is the runtime's own C

void avra_fiber_shield_leave(void) { if (avra_shield_left) avra_shield_left(); } // LICENSED calls.no_unwind: the hook is the runtime's own C

// COMPACT REGIONS: a value graph carried between processes. Every box says its kind and every
// array cell whether it holds a box, so the graph a value reaches describes itself, and nothing
// per type is needed to copy it. `avra_compacted` writes the boxes in the order they are reached,
// a box's reference to another as that box's number; `avra_adopted` lays them out again as the
// binary's own data — immortal, with the static flags — so the reader owes them nothing and an
// open copies one before a write. A shared box stays shared. A handle, a fn value and a map
// keyed by a descriptor stand for something in one process alone, and are refused.

// "AVRAREGN": the word a region begins with.
#define REGION_MAGIC 0x4E47455241525641ll

// Each box reached, by its address, numbered in the order it was reached.
typedef struct { uintptr_t* keys; int64_t* vals; size_t cap; size_t used; } Numbered;

static int64_t numbered_get(const Numbered* n, uintptr_t p) {
    if (n->cap == 0) return -1;
    size_t i = (size_t)((p >> 4) * 11400714819323198485ull) & (n->cap - 1);
    while (n->keys[i]) {
        if (n->keys[i] == p) return n->vals[i];
        i = (i + 1) & (n->cap - 1);
    }
    return -1;
}

static void numbered_put(Numbered* n, uintptr_t p, int64_t v) {
    if ((n->used + 1) * 2 > n->cap) {
        Numbered grown = { zeroed(n->cap ? n->cap * 2 : 256, sizeof(uintptr_t)), zeroed(n->cap ? n->cap * 2 : 256, sizeof(int64_t)), n->cap ? n->cap * 2 : 256, 0 };
        for (size_t i = 0; i < n->cap; i++) if (n->keys[i]) numbered_put(&grown, n->keys[i], n->vals[i]);
        free(n->keys);
        free(n->vals);
        *n = grown;
    }
    size_t i = (size_t)((p >> 4) * 11400714819323198485ull) & (n->cap - 1);
    while (n->keys[i]) i = (i + 1) & (n->cap - 1);
    n->keys[i] = p;
    n->vals[i] = v;
    n->used++;
}

// A growing run of words: what a region is written into.
typedef struct { int64_t* at; size_t len; size_t cap; } WordRun;

static void run_push(WordRun* r, int64_t w) {
    if (r->len == r->cap) {
        r->cap = r->cap ? r->cap * 2 : 256;
        r->at = realloc(r->at, r->cap * sizeof(int64_t));
        if (r->at == NULL) avra_trap(WORDS("out of memory compacting a value"));
    }
    r->at[r->len++] = w;
}

// `n` bytes at `p`, padded to whole words.
static void run_octets(WordRun* r, const void* p, size_t n) {
    for (size_t i = 0; i < n; i += 8) {
        int64_t w = 0;
        memcpy(&w, (const char*)p + i, n - i < 8 ? n - i : 8);
        run_push(r, w);
    }
}

// The kind a box crosses as: text, octets, a list or a map; anything else is refused.
static int32_t crossing_kind(const Header* h) {
    int32_t k = avra_kind(h);
    if (k == KIND_STATIC) return KIND_STR;
    switch (KIND_SHAPE(k)) {
        case KIND_STR: return KIND_STR;
        case KIND_BYTES: return KIND_BYTES;
        case KIND_ARRAY: return KIND_ARRAY;
        case KIND_MAP: return KIND_MAP;
        case KIND_PLAIN: avra_trap(WORDS("a fn value stands for code in one process, so it cannot cross to another"));
        case KIND_HANDLE: avra_trap(WORDS("a handle stands for a resource one process holds, so it cannot cross to another"));
        default: avra_trap(WORDS("a box of no kind a region carries reached a compacted value"));
    }
}

// The number of the box at `p`, numbering it and queueing it where it is new.
static int64_t box_numbered(Numbered* n, Pending* q, uintptr_t p) {
    int64_t at = numbered_get(n, p);
    if (at >= 0) return at;
    at = (int64_t)q->len;
    numbered_put(n, p, at);
    pending_push(q, p);
    return at;
}

// The box at `p` written to `r`, each box it holds by its number.
static void box_written(WordRun* r, Numbered* n, Pending* q, uintptr_t p) {
    Header* h = (Header*)p - 1;
    int32_t kind = crossing_kind(h);
    run_push(r, kind);
    switch (kind) {
        case KIND_STR:
        case KIND_BYTES:
            run_push(r, (int64_t)h->len);
            run_octets(r, (const void*)p, h->len);
            break;
        case KIND_ARRAY: {
            AvraArray* a = (AvraArray*)p;
            run_push(r, a->len);
            run_push(r, avra_packed(a));
            for (int64_t i = 0; i < a->len; i++) {
                int owned = (avra_mark_at(a, i) & MARK_OWNED) != 0;
                run_push(r, owned ? box_numbered(n, q, (uintptr_t)a->data[i]) : a->data[i]);
            }
            if (!avra_packed(a)) run_octets(r, a->marks, (size_t)a->len);
            break;
        }
        case KIND_MAP: {
            AvraMap* m = (AvraMap*)p;
            if (map_described(m))
                avra_trap(WORDS("a map keyed by a record, an enum or a list hashes by code in one process, so it cannot cross to another"));
            run_push(r, m->key_class);
            run_push(r, box_numbered(n, q, (uintptr_t)m->keys));
            run_push(r, m->vals ? box_numbered(n, q, (uintptr_t)m->vals) : -1);
            break;
        }
    }
}

// The region the value at `v` reaches, as octets: its boxes in the order they were reached, `v` first.
void* avra_compacted(void* v) {
    if (hdr(v) == NULL) avra_trap(WORDS("only a value a program holds as a box can be compacted"));
    Numbered n = { 0 };
    Pending q = { 0 };
    WordRun r = { 0 };
    run_push(&r, REGION_MAGIC);
    run_push(&r, 0);
    box_numbered(&n, &q, (uintptr_t)v);
    for (size_t i = 0; i < q.len; i++) box_written(&r, &n, &q, q.items[i]);
    r.at[1] = (int64_t)q.len;
    void* out = (void*)bytes_owned(r.at, r.len * sizeof(int64_t));
    free(r.at);
    free(q.items);
    free(n.keys);
    free(n.vals);
    return out;
}

// A fresh static box of `payload` bytes and kind `kind`: the binary's own data, as the backend lays it out.
static void* static_laid(size_t payload, int32_t kind) {
    Header* h = calloc(1, sizeof(Header) + payload + 1);
    if (h == NULL) avra_trap(WORDS("out of memory adopting a value"));
    h->tag = AVRA_TAG;
    h->kind_word = (int32_t)(((uint32_t)kind & 0xFFu) | 0xFF00u);
    h->rc = 1;
    h->len = (uint32_t)payload;
    return h + 1;
}

// Where a region's word `at` stands past its end, refused.
static void region_bounded(int64_t at, int64_t words) {
    if (at > words) avra_trap(WORDS("a region ends before what it says it holds"));
}

// The region `bytes` as values of this process: its first box, laid out as the binary's own data.
void* avra_adopted(void* bytes) {
    const int64_t* w = (const int64_t*)bytes;
    int64_t words = (int64_t)(bytes_len(bytes) / sizeof(int64_t));
    if (words < 2 || w[0] != REGION_MAGIC) avra_trap(WORDS("octets that are no region cannot be adopted"));
    int64_t count = w[1];
    if (count < 1 || count > words) avra_trap(WORDS("a region says it holds more boxes than its octets can"));
    void** boxes = calloc((size_t)count, sizeof(void*));
    int64_t* starts = calloc((size_t)count, sizeof(int64_t));
    int64_t at = 2;
    for (int64_t b = 0; b < count; b++) {
        region_bounded(at + 2, words);
        starts[b] = at;
        int64_t kind = w[at];
        if (kind == KIND_STR || kind == KIND_BYTES) {
            int64_t n = w[at + 1];
            int64_t span = (n + 7) / 8;
            region_bounded(at + 2 + span, words);
            char* box = static_laid((size_t)n, kind == KIND_STR ? KIND_STATIC : KIND_IMMORTAL(KIND_BYTES));
            memcpy(box, &w[at + 2], (size_t)n);
            boxes[b] = box;
            at += 2 + span;
        } else if (kind == KIND_ARRAY) {
            int64_t len = w[at + 1];
            int packed = w[at + 2] != 0;
            int64_t span = len + (packed ? 0 : (len + 7) / 8);
            region_bounded(at + 3 + span, words);
            size_t payload = sizeof(AvraArray) + (size_t)len * sizeof(int64_t) + (packed ? 0 : (size_t)len);
            AvraArray* a = static_laid(payload, KIND_IMMORTAL(KIND_ARRAY));
            a->cap = len;
            a->len = len;
            a->data = (int64_t*)(a + 1);
            a->marks = packed ? NULL : (uint8_t*)(a->data + len);
            if (!packed) memcpy(a->marks, &w[at + 3 + len], (size_t)len);
            boxes[b] = a;
            at += 3 + span;
        } else if (kind == KIND_MAP) {
            region_bounded(at + 4, words);
            AvraMap* m = static_laid(sizeof(AvraMap), KIND_IMMORTAL(KIND_MAP));
            m->key_class = w[at + 1];
            boxes[b] = m;
            at += 4;
        } else {
            avra_trap(WORDS("a region holds a box of no kind it carries"));
        }
    }
    for (int64_t b = 0; b < count; b++) {
        int64_t s = starts[b];
        if (w[s] == KIND_ARRAY) {
            AvraArray* a = boxes[b];
            for (int64_t i = 0; i < a->len; i++) {
                int64_t cell = w[s + 3 + i];
                int owned = a->marks != NULL && (a->marks[i] & MARK_OWNED);
                if (owned && (cell < 0 || cell >= count)) avra_trap(WORDS("a region's cell names a box it does not hold"));
                a->data[i] = owned ? (int64_t)(uintptr_t)boxes[cell] : cell;
            }
        } else if (w[s] == KIND_MAP) {
            AvraMap* m = boxes[b];
            int64_t keys = w[s + 2], vals = w[s + 3];
            if (keys < 0 || keys >= count || vals >= count) avra_trap(WORDS("a region's map names a box it does not hold"));
            m->keys = boxes[keys];
            m->vals = vals < 0 ? NULL : boxes[vals];
        }
    }
    void* root = boxes[0];
    free(boxes);
    free(starts);
    return root;
}

// THE ROWS CLAIM THE RUNTIME. `runtime/avra_rt.h` is generated from
// `rt_sigs()` and asserts, in the C compiler, that every body answers
// the width its row names and takes the seats it names — the bodies
// above, and the other objects' through their headers, which their
// own definitions must match. Included LAST, so all are declared.
#include "avra_rt.h"
