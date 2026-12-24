// A COMPACT REGION CARRIES A VALUE GRAPH WHOLE: text, nested lists, absent cells, a shared box kept shared,
// a text-keyed map and the empty value of each read back equal from octets alone, as immortal static data.
// Octets that are no region, or that end early, are refused by name.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include "../avra_runtime.h"

void* avra_compacted(void* v);
void* avra_adopted(void* bytes);
void* avra_array_sized(int64_t n);
void avra_array_push_maybe(void* arr, int64_t present, int64_t v);
void avra_array_push_maybe_owned(void* arr, int64_t present, void* v);
int64_t avra_array_len(void* arr);
int64_t avra_array_get(void* arr, int64_t i);
const char* avra_int_text(int64_t v);
int64_t avra_str_len(const char* s);
void* avra_map_new(void);
void avra_map_set(void* map, const char* key, int64_t v);
int64_t avra_map_get(void* map, const char* key);
int64_t avra_map_has(void* map, const char* key);
void* avra_map_w_new(void);
void avra_map_w_set(void* map, int64_t key, int64_t v);
int64_t avra_map_w_get(void* map, int64_t key);
void* avra_array_new(void);
int64_t avra_map_len(void* map);

// Whether `act` traps (exit 2) in a child: a refusal, never a crash and never a pass.
static int refused(void (*act)(void)) {
    pid_t p = fork();
    if (p == 0) { freopen("/dev/null", "w", stderr); act(); _exit(0); }
    int st = 0;
    waitpid(p, &st, 0);
    return WIFEXITED(st) && WEXITSTATUS(st) == 2;
}

static void no_region(void) { avra_adopted((void*)avra_int_text(123456789)); }
static void cut_short(void) {
    void* r = avra_compacted((void*)avra_int_text(42));
    ((uint32_t*)r)[-1] = 24;
    avra_adopted(r);
}
static void too_many(void) {
    void* r = avra_compacted((void*)avra_int_text(42));
    ((int64_t*)r)[1] = 1000;
    avra_adopted(r);
}

static int g_checks = 0;
static int g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "compact_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

// The value at `v` carried through a region and laid out again.
static void* crossed(void* v) { return avra_adopted(avra_compacted(v)); }

// The kind word's kind of the box at `p`.
static int32_t kind_of(void* p) { return (int8_t)(((int32_t*)p)[-3]); }

int main(void) {
    const char* t = avra_int_text(12345);
    const char* t2 = crossed((void*)t);
    CHECK(avra_str_len(t2) == 5 && memcmp(t2, "12345", 5) == 0, "text reads back");
    CHECK(kind_of((void*)t2) < 0, "text is adopted immortal");

    const char* empty = avra_int_text(0);
    void* none = avra_array_sized(0);
    CHECK(avra_array_len(crossed(none)) == 0, "an empty list reads back empty");

    void* inner = avra_array_sized(0);
    avra_array_push_maybe(inner, 1, 7);
    avra_array_push_maybe(inner, 0, 0);
    avra_array_push_maybe_owned(inner, 1, (void*)t);
    void* outer = avra_array_sized(0);
    avra_array_push_maybe_owned(outer, 1, inner);
    avra_array_push_maybe_owned(outer, 1, inner);
    avra_array_push_maybe_owned(outer, 1, (void*)empty);
    void* o2 = crossed(outer);
    void* i2 = (void*)(uintptr_t)avra_array_get(o2, 0);
    CHECK(avra_array_len(o2) == 3 && avra_array_len(i2) == 3, "nested lengths read back");
    CHECK(avra_array_get(i2, 0) == 7, "a word cell reads back");
    CHECK(memcmp((const char*)(uintptr_t)avra_array_get(i2, 2), "12345", 5) == 0, "a box cell reads back");
    CHECK(avra_array_get(o2, 1) == avra_array_get(o2, 0), "a shared box stays shared");

    void* m = avra_map_new();
    avra_map_set(m, avra_int_text(1), 1);
    avra_map_set(m, avra_int_text(2), 2);
    void* m2 = crossed(m);
    CHECK(avra_map_has(m2, "2") && avra_map_get(m2, "2") == 2 && !avra_map_has(m2, "3"), "a text map reads back");

    CHECK(avra_str_len(crossed((void*)avra_int_text(0))) == 1, "a one-character text reads back");
    void* w = avra_map_w_new();
    avra_map_w_set(w, 7, 70);
    avra_map_w_set(w, -1, 10);
    void* w2 = crossed(w);
    CHECK(avra_map_w_get(w2, 7) == 70 && avra_map_w_get(w2, -1) == 10, "a word map reads back");
    CHECK(avra_map_len(crossed(avra_map_new())) == 0, "an empty map reads back empty");
    void* chain = avra_array_sized(0);
    for (int i = 0; i < 100000; i++) {
        void* up = avra_array_sized(0);
        avra_array_push_maybe_owned(up, 1, chain);
        chain = up;
    }
    void* c2 = crossed(chain);
    int depth = 0;
    while (avra_array_len(c2) == 1) { c2 = (void*)(uintptr_t)avra_array_get(c2, 0); depth++; }
    CHECK(depth == 100000, "a chain 100000 deep reads back whole, with no recursion");
    CHECK(refused(no_region), "octets that are no region are refused");
    CHECK(refused(cut_short), "a region cut short is refused");
    CHECK(refused(too_many), "a region claiming more boxes than it holds is refused");

    if (g_fails) {
        fprintf(stderr, "compact_test: %d of %d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("compact_test: %d checks\n", g_checks);
    return 0;
}
