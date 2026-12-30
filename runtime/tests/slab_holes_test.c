// WHAT LIES FREE BETWEEN BLOCKS IN USE GOES BACK, AND COMES AGAIN: rounds of texts and small lists of many sizes are made, all but a
// few let go in runs, and the free memory given back. After each round every survivor reads as it was written, the
// blocks made next are none that is in use, and at the end nothing is left.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "../avra_runtime.h"

const char* avra_int_text(int64_t v);
void* avra_array_new(void);
void avra_mem_let_go(void);
int64_t avra_array_get(void* arr, int64_t i);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "slab_holes_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

enum { MOST = 400000, ROUNDS = 6 };

// A list of `n` numbers told by `v`: its cells are a block of their own size.
static void* listed(int64_t v, int n) {
    void* xs = avra_array_new();
    for (int i = 0; i < n; i++) avra_array_push(xs, v * 31 + i);
    return xs;
}

typedef struct { void* box; int64_t v; int n; } Kept;

static Kept made(int64_t v) {
    int n = v % 3 ? 0 : (int)(v % 120) + 1;
    return (Kept){ n ? listed(v, n) : (void*)avra_int_text(v), v, n };
}

static int reads(const Kept* k) {
    char text[32];
    if (k->n == 0) {
        snprintf(text, sizeof text, "%lld", (long long)k->v);
        return strcmp((const char*)k->box, text) == 0;
    }
    for (int i = 0; i < k->n; i++) if (avra_array_get(k->box, i) != k->v * 31 + i) return 0;
    return 1;
}

// The octets of memory this process holds of its own; 0 where they are not read.
static long long own(void) {
    long long whole = 0, held = 0, shared = 0;
    FILE* f = fopen("/proc/self/statm", "r");
    if (!f) return 0;
    int n = fscanf(f, "%lld %lld %lld", &whole, &held, &shared);
    fclose(f);
    return n == 3 ? (held - shared) * sysconf(_SC_PAGESIZE) : 0;
}

int main(void) {
    int64_t before = avra_mem_live();
    static Kept kept[MOST];
    int64_t count = 0, next = 1;
    for (int round = 0; round < ROUNDS; round++) {
        while (count < MOST) kept[count++] = made(next++);
        int whole = 1;
        for (int64_t i = 0; i < count; i++) whole &= reads(&kept[i]);
        CHECK(whole, "every block reads as written once the round's are made");
        // one run of a thousand in eight stays, and one block in seven hundred of the rest
        int64_t stay = 0;
        for (int64_t i = 0; i < count; i++) {
            if ((i / 1000 + round) % 8 == 0 || i % 700 == round) kept[stay++] = kept[i]; else avra_rc_release(kept[i].box);
        }
        count = stay;
        long long held = own();
        avra_mem_let_go();
        long long after = own();
#ifdef __linux__
        CHECK(after < held - held / 3, "a third and more of what was held goes back");
#endif
        avra_mem_let_go();
        CHECK(own() <= after + (1 << 20), "asked again at once, it takes nothing");
        whole = 1;
        for (int64_t i = 0; i < count; i++) whole &= reads(&kept[i]);
        CHECK(whole, "every survivor reads as written after the memory went back");
    }
    for (int64_t i = 0; i < count; i++) avra_rc_release(kept[i].box);
    CHECK(avra_mem_live() == before, "every byte freed");
    printf("slab_holes_test: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}
