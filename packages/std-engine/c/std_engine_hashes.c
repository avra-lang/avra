/* A SET OF HASHES: 16-byte slots under open addressing, grown at half full. An all-zero slot is empty, so the
   all-zero hash is held by a flag of its own and walked at index `cap`. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct { uint64_t* slots; int64_t cap, count, zero; } Hashes;

static int64_t spot(const Hashes* m, uint64_t high, uint64_t low) {
    int64_t i = (int64_t)((low ^ (high * 0x9E3779B97F4A7C15ull)) & (uint64_t)(m->cap - 1));
    while (m->slots[2 * i] | m->slots[2 * i + 1]) {
        if (m->slots[2 * i] == high && m->slots[2 * i + 1] == low) return i;
        i = (i + 1) & (m->cap - 1);
    }
    return i;
}

static void grown(Hashes* m) {
    Hashes next = { calloc((size_t)m->cap * 4, sizeof(uint64_t)), m->cap * 2, m->count, m->zero };
    if (!next.slots) abort();
    for (int64_t i = 0; i < m->cap; i++) {
        uint64_t h = m->slots[2 * i], l = m->slots[2 * i + 1];
        if (!(h | l)) continue;
        int64_t at = spot(&next, h, l);
        next.slots[2 * at] = h;
        next.slots[2 * at + 1] = l;
    }
    free(m->slots);
    *m = next;
}

void* avra_engine_hashes_new(void) {
    Hashes* m = malloc(sizeof *m);
    if (!m) abort();
    *m = (Hashes){ calloc(2048, sizeof(uint64_t)), 1024, 0, 0 };
    if (!m->slots) abort();
    return m;
}

/* (high, low) marked: 1 where it was not before. */
int64_t avra_engine_hashes_add(void* p, int64_t high, int64_t low) {
    Hashes* m = p;
    if (!(high | low)) {
        int64_t was = m->zero;
        m->zero = 1;
        return !was;
    }
    if (2 * (m->count + 1) > m->cap) grown(m);
    int64_t at = spot(m, (uint64_t)high, (uint64_t)low);
    if (m->slots[2 * at] | m->slots[2 * at + 1]) return 0;
    m->slots[2 * at] = (uint64_t)high;
    m->slots[2 * at + 1] = (uint64_t)low;
    m->count++;
    return 1;
}

/* Every mark let go of, the set empty. */
void avra_engine_hashes_cleared(void* p) {
    Hashes* m = p;
    memset(m->slots, 0, (size_t)m->cap * 2 * sizeof(uint64_t));
    m->count = m->zero = 0;
}

int64_t avra_engine_hashes_has(void* p, int64_t high, int64_t low) {
    Hashes* m = p;
    if (!(high | low)) return m->zero;
    int64_t at = spot(m, (uint64_t)high, (uint64_t)low);
    return (m->slots[2 * at] | m->slots[2 * at + 1]) != 0;
}

int64_t avra_engine_hashes_count(void* p) {
    Hashes* m = p;
    return m->count + m->zero;
}

/* The first index at or past `i` holding a mark, `cap` for the all-zero hash; -1 past the last. */
int64_t avra_engine_hashes_next(void* p, int64_t i) {
    Hashes* m = p;
    for (; i < m->cap; i++) if (m->slots[2 * i] | m->slots[2 * i + 1]) return i;
    return i == m->cap && m->zero ? m->cap : -1;
}

int64_t avra_engine_hashes_high(void* p, int64_t i) {
    Hashes* m = p;
    return i == m->cap ? 0 : (int64_t)m->slots[2 * i];
}

int64_t avra_engine_hashes_low(void* p, int64_t i) {
    Hashes* m = p;
    return i == m->cap ? 0 : (int64_t)m->slots[2 * i + 1];
}

void avra_engine_hashes_freed(void* p) {
    Hashes* m = p;
    free(m->slots);
    free(m);
}

/* The pair (a, b) as one hash, mixed so that neither half names the other alone. */
static void paired(int64_t ah, int64_t al, int64_t bh, int64_t bl, int64_t* h, int64_t* l) {
    *h = (int64_t)((uint64_t)ah ^ ((uint64_t)bl * 0x9E3779B97F4A7C15ull));
    *l = (int64_t)((uint64_t)al ^ ((uint64_t)bh * 0xC2B2AE3D27D4EB4Full));
}

int64_t avra_engine_hashes_add_pair(void* p, int64_t ah, int64_t al, int64_t bh, int64_t bl) {
    int64_t h, l;
    paired(ah, al, bh, bl, &h, &l);
    return avra_engine_hashes_add(p, h, l);
}

int64_t avra_engine_hashes_has_pair(void* p, int64_t ah, int64_t al, int64_t bh, int64_t bl) {
    int64_t h, l;
    paired(ah, al, bh, bl, &h, &l);
    return avra_engine_hashes_has(p, h, l);
}
