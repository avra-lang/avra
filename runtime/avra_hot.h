// THE HOT LEAVES' CONTRACT. runtime/avra_hot.c holds the runtime's
// hottest fns — a count, a release, a slot read — compiled into the
// library AND to bitcode the backend links into every module, so a
// program inlines them. Everything they reach is here: the header
// test (inline, pure), and what avra_runtime.c exports for them — the
// guard flag and the cold paths. The hot file owns NO state: a copy
// linked into a module would be a second copy of it.
#ifndef AVRA_HOT_H
#define AVRA_HOT_H

#include <stdint.h>
#include "avra_box.h"
#include "avra_platform.h"

// A LEAF THE CENSUS INLINES NAMES NO SITE: inlined, its own return address is its caller's caller.
// The runtime's instrument it calls reads its own return address instead, which is inside the
// fn the leaf was inlined into (`note_retain`, avra_runtime.c).
#ifdef AVRA_CENSUS_INLINED
#undef AVRA_CALLER
#define AVRA_CALLER() ((void*)0)
#endif

#ifdef AVRA_CENSUS
#define CENSUS(x) x
extern int64_t g_rc_retains, g_rc_releases, g_rc_frees, g_list_gets, g_list_pushes;
// A CENSUS THAT NAMES NO SITE PAYS NO CALL: each count's site is noted only where the site tables are
// on (AVRA_CENSUS_SITES), asked inline. The noting fn reads its own return address for a NULL site.
extern int g_sites_census;
void note_retain_at(void* box, void* site);
void note_release_at(void* box, void* site);
void note_push_at(void* site);
static inline void note_retain(void* box, void* site) { if (g_sites_census) note_retain_at(box, site); }
static inline void note_release(void* box, void* site) { if (g_sites_census) note_release_at(box, site); }
static inline void note_push(void* site) { if (g_sites_census) note_push_at(site); }
// THE QUIET MARK: while it is open, and for the whole life of a box made under it, the census
// counts nothing — an instrument's own work is never the work it measures.
extern int64_t g_census_quiet_depth, g_census_quiet_boxes, g_quiet_far_n;
extern uint64_t* g_quiet_bits;
extern const char *g_quiet_lo, *g_quiet_hi;
// The quiet boxes past the slabs, by header, probed linearly from a box's slot.
#define QUIET_FAR (1 << 16)
extern const Header* g_quiet_far[QUIET_FAR];
__attribute__((always_inline)) static inline int avra_census_quieted(const void* payload);
// A COUNT IS GATED BY THE MARK'S DEPTH ALONE: what runs under the mark moves no count, whatever box
// it touches. A quiet box's bytes, peak and death stay its own
// (`avra_census_quieted`).
#define COUNTED(box, x) do { (void)(box); if (g_census_quiet_depth == 0) { x; } } while (0)
#else
#define CENSUS(x)
#define COUNTED(box, x)
#endif

// The lowest address a box may have: the page no mapping ever gets.
#define AVRA_NULL_PAGE 0x10000ull

// The payload's header. NULL for a pointer that is not a box: the
// null pointer, an unaligned address or one in the null page (a box
// is sixteen-aligned and never there — a small scalar mistaken for
// one is refused before anything is read), or a header without the
// tag. Where the loader puts the image and the heap decides nothing.
static inline Header* avra_hdr(void* p) {
    uintptr_t a = (uintptr_t)p;
    if ((a & 15) != 0 || a < AVRA_NULL_PAGE) return 0;
    Header* h = (Header*)p - 1;
    return h->tag == AVRA_TAG ? h : 0;
}

#ifdef AVRA_CENSUS
// Where a quiet box past the slabs is filed first in the far table.
static inline uint64_t avra_quiet_far_slot(const Header* h) {
    return (((uint64_t)(uintptr_t)h >> 4) * 0x9E3779B97F4A7C15ull >> 48) & (QUIET_FAR - 1);
}

// A quiet box's slot in the far table, or -1 where it holds none.
__attribute__((noinline)) static int64_t avra_quiet_far_find(const Header* h) {
    for (uint64_t i = avra_quiet_far_slot(h), step = 0; step < QUIET_FAR; i = (i + 1) & (QUIET_FAR - 1), step++) {
        if (g_quiet_far[i] == h) return (int64_t)i;
        if (g_quiet_far[i] == 0) return -1;
    }
    return -1;
}

// Whether the box at header `h` was made under the mark, while some quiet box lives: a slab box's
// bit read in place, a box past the slabs probed in the far table while it holds one.
__attribute__((always_inline)) static inline int avra_quiet_header(const Header* h) {
    const char* at_h = (const char*)h;
    if (at_h >= g_quiet_lo && at_h < g_quiet_hi) {
        uint64_t at = (uint64_t)(at_h - g_quiet_lo) >> 4;
        return (int)((g_quiet_bits[at >> 6] >> (at & 63)) & 1);
    }
    return g_quiet_far_n > 0 && avra_quiet_far_find(h) >= 0;
}

// Whether the census keeps quiet about `payload`: the mark is open, or the box was made under it. A
// slab box's mark is a bit read here, every counted leaf reading it inline; only a box past the slabs
// probes the far table, and only while that table holds one.
__attribute__((always_inline)) static inline int avra_census_quieted(const void* payload) {
    if (g_census_quiet_depth > 0) return 1;
    if (g_census_quiet_boxes == 0) return 0;
    const Header* h = avra_hdr((void*)payload);
    return h != 0 && avra_quiet_header(h);
}
#endif

// A box's flags byte: 0 for a box no site observed, OBSERVED for one a
// site did, every bit for the binary's own data (runtime/avra_box.h).
static inline uint8_t avra_box_flags(const void* payload) {
    return ((const uint8_t*)((const Header*)payload - 1))[AVRA_FLAGS_AT];
}
// The leaves themselves (avra_hot.c).
void avra_rc_retain(void* p);
void avra_rc_release(void* p);
// A row of releases, each as `avra_rc_release` releases it, in order.
void avra_rc_release2(void* a, void* b);
void avra_rc_release3(void* a, void* b, void* c);
void avra_rc_release4(void* a, void* b, void* c, void* d);
void avra_rc_retain_tagged(int64_t word, int64_t tag, int64_t counted);
void avra_rc_release_tagged(int64_t word, int64_t tag, int64_t counted);
int64_t avra_array_get(void* arr, int64_t i);
void* avra_array_get_owned(void* arr, int64_t i);
int64_t avra_slot_get(void* box, int64_t i);
void* avra_slot_get_owned(void* box, int64_t i);
int64_t avra_array_len(void* arr);
int64_t avra_stride_len(void* arr, int64_t k);
int64_t avra_stride_at(void* arr, int64_t i, int64_t k);
void* avra_box_thawed(void* p);
void* avra_seat_opened(void* p);
void avra_array_push(void* arr, int64_t v);
void avra_array_push_owned(void* arr, void* v);
void avra_array_push_moved(void* arr, void* v);
void avra_slot_put(void* arr, int64_t i, int64_t v);
void avra_slot_set(void* arr, int64_t i, int64_t v);
void* avra_slot_unique(void* arr, int64_t i);
int64_t avra_int_shl(int64_t a, int64_t b);
int64_t avra_int_shr(int64_t a, int64_t b);
int64_t avra_bytes_at(const char* b, int64_t i);

// AVRA_RC_GUARD, settled at load.
#if AVRA_INSTRUMENTS
extern int avra_rc_guard_on;
#else
enum { avra_rc_guard_on = 0 };
#endif

// Each guarded tail is WHOLE: the fast path hands over live values
// only (a pointer, a header already in hand) and computes nothing for
// the call — the return address and the increment are the callee's
// to make, out of line, so a hot leaf's guarded branch costs the fast
// path a single untaken test and nothing else.
void avra_retain_noted(void* p, Header* h);
void avra_release_guarded(void* p, Header* h);
void avra_release_dead(void* p, int32_t kind);
int64_t avra_get_guarded(void* arr, int64_t i);
void avra_stride_checked(void* arr, int64_t k);
void* avra_get_owned_guarded(void* arr, int64_t i);
__attribute__((noreturn)) void avra_trap_bounds(int64_t i, int64_t len);
__attribute__((noreturn)) void avra_trap(const char* msg);
void* avra_box_thawed_cloned(void* p, void* ra);
__attribute__((noreturn)) void avra_seat_static(void);
// The writes' whole rows, for every case but the fast one.
void avra_push_grown(void* arr, int64_t v);
void avra_push_owned_grown(void* arr, void* v);
void avra_push_moved_grown(void* arr, void* v);
void avra_slot_put_logged(void* arr, int64_t i, int64_t v);
void avra_slot_put_flagged(void* arr, int64_t i, int64_t v);
void avra_slot_set_guarded(void* arr, int64_t i, int64_t v);
void* avra_slot_opened(void* arr, int64_t i);

#endif
