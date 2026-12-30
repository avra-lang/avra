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
    uint32_t bare;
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

// A PAGE OF SURVIVORS GIVES BACK WHAT LIES FREE BETWEEN THEM: each of the system's pages in it that no block in use touches,
// a bit each in `bare`. The free blocks that touch one are on no list till the page is empty and begins anew.
static size_t g_slab_grain = 0;

// The system's pages that the block at `at` in `pg` touches, a bit each.
static uint32_t slab_touches(const SlabPage* pg, uint32_t at) {
    return 1u << (at / g_slab_grain) | 1u << ((at + pg->size - 1) / g_slab_grain);
}

// `bare` is what `pg` gave back from now on.
static void slab_bared(SlabPage* pg, uint32_t bare) {
    g_slab_held += (int64_t)g_slab_grain * (__builtin_popcount(pg->bare) - __builtin_popcount(bare));
    pg->bare = bare;
}

static void slab_page_holes_given(SlabPage* pg) {
    unsigned char lies_free[SLAB_PAGE / 16] = {0};
    for (void* b = pg->free; b; b = *(void**)b) lies_free[((char*)b - (char*)pg) >> 4] = 1;
    // the first holds the page's own head
    uint32_t bare = (uint32_t)((1ull << (SLAB_PAGE / g_slab_grain)) - 2);
    for (uint32_t at = SLAB_HEAD; at + pg->size <= SLAB_PAGE; at += pg->size) {
        if (at >= pg->bump || slab_touches(pg, at) & pg->bare) lies_free[at >> 4] = 1;
        if (!lies_free[at >> 4]) bare &= ~slab_touches(pg, at);
    }
    if (bare == pg->bare) return;
    pg->free = NULL;
    for (uint32_t at = SLAB_HEAD; at + pg->size <= SLAB_PAGE; at += pg->size) {
        if (!lies_free[at >> 4] || slab_touches(pg, at) & bare) continue;
        *(void**)((char*)pg + at) = pg->free;
        pg->free = (char*)pg + at;
    }
    pg->bump = SLAB_PAGE;
    for (size_t i = 0; i < SLAB_PAGE / g_slab_grain; i++) {
        if ((bare & ~pg->bare) >> i & 1) madvise((char*)pg + i * g_slab_grain, g_slab_grain, MADV_DONTNEED);
    }
    slab_bared(pg, bare);
}

static void slab_holes_given(void) {
    g_slab_grain = (size_t)sysconf(_SC_PAGESIZE);
    if (g_slab_grain >= SLAB_PAGE) return;
    for (size_t idx = 0; idx < SLAB_SIZES; idx++) for (SlabPage* pg = g_slab_open[idx]; pg; pg = pg->next) slab_page_holes_given(pg);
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
    pg->bare = 0;
    return pg;
}

// A page with no block in use, pooled; past the pool's keep, its memory goes back first.
static void slab_pooled(SlabPage* pg) {
    slab_bared(pg, 0);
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
static inline void slab_holes_given(void) {}
#endif
