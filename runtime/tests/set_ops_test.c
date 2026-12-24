// A SET ANSWERS WHAT A PLAIN MODEL ANSWERS, under text, word and composite
// keys: a seeded walk of adds and removes over a few sets, each add's and
// remove's answer, every key's presence, the length, and the keys in
// insertion order after every step — removes enough to close the holes up.
// A set keeps no value under its keys, so nothing but its keys stands.
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "../avra_runtime.h"
#include "../avra_box.h"

const char* avra_bytes_adopted(const char* b, int64_t n);
const char* avra_str_of_bytes(const char* b);
void* avra_set_new(void);
void* avra_set_w_new(void);
void* avra_set_g_new(const void* ops);
int64_t avra_set_add(void* set, const char* key);
int64_t avra_set_w_add(void* set, int64_t key);
int64_t avra_set_g_add(void* set, void* key);
int64_t avra_set_remove(void* set, const char* key);
int64_t avra_set_w_remove(void* set, int64_t key);
int64_t avra_set_g_remove(void* set, void* key);
int64_t avra_map_has(void* map, const char* key);
int64_t avra_map_w_has(void* map, int64_t key);
int64_t avra_map_g_has(void* map, void* key);
int64_t avra_map_len(void* map);
void* avra_map_keys(void* map);
void* avra_map_walk_keys(void* map);
int64_t avra_array_len(void* arr);
int64_t avra_array_get(void* arr, int64_t i);
void* avra_array_sized_words(int64_t n);
void avra_array_push(void* arr, int64_t v);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what, step) do { g_checks++; if (!(cond)) { if (g_fails++ < 10) fprintf(stderr, "set_ops_test: FAILED %s at step %ld (%s:%d)\n", what, (long)(step), __FILE__, __LINE__); } } while (0)

enum { KEYS = 300, SETS = 3, STEPS = 40000 };
enum { TEXT, WORDS, COMPOSITE, CLASSES };
static int g_class;
static const char* g_keys[KEYS];
static void* g_boxes[KEYS];
static void* g_twins[KEYS];
static void* g_ops;

static int64_t box_word(int64_t key, int i) { return avra_array_get((void*)(uintptr_t)key, i); }
static uint64_t pair_hash(int64_t key, uint64_t s0, uint64_t s1) {
    uint64_t h = ((uint64_t)box_word(key, 0) ^ s0) * 0x9e3779b97f4a7c15ull;
    return (h ^ (h >> 29) ^ (uint64_t)box_word(key, 1) ^ s1) * 0xbf58476d1ce4e5b9ull;
}
static int64_t pair_same(int64_t a, int64_t b) { return box_word(a, 0) == box_word(b, 0) && box_word(a, 1) == box_word(b, 1); }

static int64_t key_word(int k) { return (int64_t)k - 150; }
static int64_t key_of(int k) {
    if (g_class == WORDS) return key_word(k);
    if (g_class == COMPOSITE) return (int64_t)(uintptr_t)g_boxes[k];
    return (int64_t)(uintptr_t)g_keys[k];
}
static void* made(void) {
    if (g_class == WORDS) return avra_set_w_new();
    if (g_class == COMPOSITE) return avra_set_g_new(g_ops);
    return avra_set_new();
}
static int64_t add(void* s, int k) {
    if (g_class == WORDS) return avra_set_w_add(s, key_word(k));
    if (g_class == COMPOSITE) return avra_set_g_add(s, g_boxes[k]);
    return avra_set_add(s, g_keys[k]);
}
static int64_t taken(void* s, int k) {
    if (g_class == WORDS) return avra_set_w_remove(s, key_word(k));
    if (g_class == COMPOSITE) return avra_set_g_remove(s, g_twins[k]);
    return avra_set_remove(s, g_keys[k]);
}
static int64_t has(void* s, int k) {
    if (g_class == WORDS) return avra_map_w_has(s, key_word(k));
    if (g_class == COMPOSITE) return avra_map_g_has(s, g_twins[k]);
    return avra_map_has(s, g_keys[k]);
}

typedef struct { int n; int key[KEYS]; } Model;
static int model_find(const Model* o, int k) {
    for (int i = 0; i < o->n; i++) if (o->key[i] == k) return i;
    return -1;
}

static int keys_are(void* ks, const Model* o) {
    if (avra_array_len(ks) != o->n) return 0;
    for (int i = 0; i < o->n; i++) if (avra_array_get(ks, i) != key_of(o->key[i])) return 0;
    return 1;
}

static uint64_t g_seed = 0x2545f4914f6cdd1dull;
static uint32_t next(void) {
    g_seed ^= g_seed << 13;
    g_seed ^= g_seed >> 7;
    g_seed ^= g_seed << 17;
    return (uint32_t)g_seed;
}

static void walked(void) {
    void* sets[SETS];
    Model models[SETS];
    for (int j = 0; j < SETS; j++) { sets[j] = made(); models[j].n = 0; }
    for (long step = 0; step < STEPS; step++) {
        int j = (int)(next() % SETS);
        int k = (int)(next() % KEYS);
        Model* o = &models[j];
        int i = model_find(o, k);
        if (next() % 3) {
            CHECK(add(sets[j], k) == (i < 0), "an add answers whether the key was new", step);
            if (i < 0) o->key[o->n++] = k;
        } else {
            CHECK(taken(sets[j], k) == (i >= 0), "a remove answers whether the set held the key", step);
            if (i >= 0) { memmove(o->key + i, o->key + i + 1, (size_t)(o->n - i - 1) * sizeof(int)); o->n--; }
        }
        if (step % 97 == 0) {
            CHECK(avra_map_len(sets[j]) == o->n, "the length is the model's", step);
            void* ks = avra_map_keys(sets[j]);
            CHECK(keys_are(ks, o), "the keys read back in insertion order", step);
            avra_rc_release(ks);
            ks = avra_map_walk_keys(sets[j]);
            CHECK(keys_are(ks, o), "a walk reads the keys in insertion order", step);
            avra_rc_release(ks);
            for (int q = 0; q < KEYS; q += 11) CHECK(has(sets[j], q) == (model_find(o, q) >= 0), "a lookup answers the model", step);
        }
    }
    for (int j = 0; j < SETS; j++) avra_rc_release(sets[j]);
}

static void* pair_box(int k) {
    void* p = avra_array_sized_words(0);
    avra_array_push(p, k % 7);
    avra_array_push(p, k);
    return p;
}

int main(void) {
    for (int i = 0; i < KEYS; i++) {
        char buf[16];
        int len = snprintf(buf, sizeof buf, "s%d", i);
        const char* b = avra_bytes_adopted(buf, len);
        g_keys[i] = avra_str_of_bytes(b);
        avra_rc_release((void*)b);
        g_boxes[i] = pair_box(i);
        g_twins[i] = pair_box(i);
    }
    g_ops = avra_array_sized_words(0);
    avra_array_push(g_ops, (int64_t)(uintptr_t)(AvraKeyHash)pair_hash);
    avra_array_push(g_ops, (int64_t)(uintptr_t)(AvraKeySame)pair_same);
    for (g_class = 0; g_class < CLASSES; g_class++) walked();
    for (int i = 0; i < KEYS; i++) {
        avra_rc_release((void*)g_keys[i]);
        avra_rc_release(g_boxes[i]);
        avra_rc_release(g_twins[i]);
    }
    avra_rc_release(g_ops);
    printf("set ops: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}
