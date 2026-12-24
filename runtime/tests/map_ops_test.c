// A MAP ANSWERS WHAT A PLAIN MODEL ANSWERS, under text keys and under word
// keys alike (zero and negative words among them), through every operation: a
// seeded walk of writes, removes, fused read-then-writes and
// read-then-removes (a slot's word handed to the write or the remove,
// sometimes across another remove), clones written after,
// walks held across writes, and maps emptied — on a map of six keys (the
// small index), of twenty (small to chunked and back through holes) and
// of three hundred. Every few steps the map is read whole: its length,
// its keys and values in insertion order through both `keys`/`values`
// and the walk's rows, and its lookups. A walk held across a write still
// reads the snapshot it began on.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../avra_runtime.h"
#include "../avra_box.h"

void* avra_map_new(void);
void avra_map_set(void* map, const char* key, int64_t v);
int64_t avra_map_has(void* map, const char* key);
int64_t avra_map_get(void* map, const char* key);
int64_t avra_map_len(void* map);
void avra_map_remove(void* map, const char* key);
int64_t avra_map_slot(void* map, const char* key);
void avra_map_set_at(void* map, const char* key, int64_t token, int64_t v);
void avra_map_remove_at(void* map, const char* key, int64_t token);
void* avra_map_keys(void* map);
void* avra_map_vals(void* map);
void* avra_map_walk_keys(void* map);
void* avra_map_walk_vals(void* map);
void* avra_cell_unique(void* slot);
int64_t avra_array_len(void* arr);
int64_t avra_array_get(void* arr, int64_t i);
const char* avra_bytes_adopted(const void* p, int64_t n);
const char* avra_str_of_bytes(const char* b);
void* avra_map_w_new(void);
void avra_map_w_set(void* map, int64_t key, int64_t v);
int64_t avra_map_w_has(void* map, int64_t key);
int64_t avra_map_w_get(void* map, int64_t key);
void avra_map_w_remove(void* map, int64_t key);
int64_t avra_map_w_slot(void* map, int64_t key);
void avra_map_w_set_at(void* map, int64_t key, int64_t token, int64_t v);
void avra_map_w_remove_at(void* map, int64_t key, int64_t token);
void* avra_map_g_new(const void* ops);
void avra_map_g_set(void* map, void* key, int64_t v);
int64_t avra_map_g_has(void* map, void* key);
int64_t avra_map_g_get(void* map, void* key);
void avra_map_g_remove(void* map, void* key);
int64_t avra_map_g_slot(void* map, void* key);
void avra_map_g_set_at(void* map, void* key, int64_t token, int64_t v);
void avra_map_g_remove_at(void* map, void* key, int64_t token);
void* avra_array_sized_words(int64_t n);
void avra_array_push(void* arr, int64_t v);
void* avra_map_c_new(int64_t k);
int64_t avra_map_c_stage(void* map);
void* avra_map_key_cells(void* map);
void avra_map_c_set(void* map, int64_t key, int64_t v);
int64_t avra_map_c_has(void* map, int64_t key);
int64_t avra_map_c_get(void* map, int64_t key);
void avra_map_c_remove(void* map, int64_t key);
int64_t avra_map_c_slot(void* map, int64_t key);
void avra_map_c_set_at(void* map, int64_t key, int64_t token, int64_t v);
void avra_map_c_remove_at(void* map, int64_t key, int64_t token);
void* avra_map_p_new(int64_t k);
void avra_map_p_set(void* map, int64_t key, int64_t v);
int64_t avra_map_p_has(void* map, int64_t key);
int64_t avra_map_p_get(void* map, int64_t key);
void avra_map_p_remove(void* map, int64_t key);
int64_t avra_map_p_slot(void* map, int64_t key);
void avra_map_p_set_at(void* map, int64_t key, int64_t token, int64_t v);
void avra_map_p_remove_at(void* map, int64_t key, int64_t token);
void avra_slot_put(void* arr, int64_t i, int64_t v);
void avra_slot_put_owned(void* arr, int64_t i, void* v);
void avra_slot_set_maybe(void* arr, int64_t i, int64_t present, int64_t v);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what, step) do { g_checks++; if (!(cond)) { if (g_fails++ < 10) fprintf(stderr, "map_ops_test: FAILED %s at step %ld (%s:%d)\n", what, (long)(step), __FILE__, __LINE__); } } while (0)

enum { KEYS = 300, MAPS = 4, STEPS = 60000 };
static const char* g_keys[KEYS];

// A composite key: a box of two words. Each has a twin box holding the same words, which every
// lookup asks by, so a composite map compares its keys by value, never by address.
static void* g_boxes[KEYS];
static void* g_twins[KEYS];

// Which class of key the walk writes under: text, the word `k - 150`, a composite key hashed by
// its type's fold, one whose hash ignores its seeds and collides everywhere, or a key laid inline
// as CELLED cells: `k % 7`, then `k` — absent where `k % 5` is 0 — then key `k`'s text, which a
// lookup asks by as a fresh box the staged cell alone holds — or a key of the PLAIN words `k % 7`, then
// `k`, handed over where they stand.
enum { TEXT, WORDS, COMPOSITE, COLLIDING, CELLS, PLAIN, CLASSES };
enum { CELLED = 3 };
static int g_class;

static int64_t key_word(int k) { return (int64_t)k - 150; }

static int64_t box_word(int64_t key, int i) { return avra_array_get((void*)(uintptr_t)key, i); }
static uint64_t pair_hash(int64_t key, uint64_t s0, uint64_t s1) {
    uint64_t h = ((uint64_t)box_word(key, 0) ^ s0) * 0x9e3779b97f4a7c15ull;
    return (h ^ (h >> 29) ^ (uint64_t)box_word(key, 1) ^ s1) * 0xbf58476d1ce4e5b9ull;
}
static uint64_t pair_collides(int64_t key, uint64_t s0, uint64_t s1) { (void)key; (void)s0; (void)s1; return 42; }
static int64_t pair_same(int64_t a, int64_t b) { return box_word(a, 0) == box_word(b, 0) && box_word(a, 1) == box_word(b, 1); }
// A descriptor, as the compiler lays one out: a list of the hash's code, then the equality's.
static void* descriptor(AvraKeyHash hash, AvraKeySame same) {
    void* d = avra_array_sized_words(0);
    avra_array_push(d, (int64_t)(uintptr_t)hash);
    avra_array_push(d, (int64_t)(uintptr_t)same);
    return d;
}
static void* g_pair_ops;
static void* g_colliding_ops;

static int composite(void) { return g_class == COMPOSITE || g_class == COLLIDING; }

// Key `k` staged in a celled map: its cells written where the stage answered, its text `text`.
static int64_t staged(void* m, int k, const char* text) {
    int64_t base = avra_map_c_stage(m);
    void* cells = avra_map_key_cells(m);
    avra_slot_put(cells, base, k % 7);
    avra_slot_set_maybe(cells, base + 1, k % 5 != 0, k % 5 != 0 ? k : 0);
    avra_slot_put_owned(cells, base + 2, (void*)text);
    return base;
}

// Key `k` staged for a lookup, its text a fresh box the staged cell alone holds: a row that takes
// the key back out frees it.
static int64_t looked(void* m, int k) {
    char buf[16];
    int len = snprintf(buf, sizeof buf, "k%d", k);
    const char* b = avra_bytes_adopted(buf, len);
    const char* t = avra_str_of_bytes(b);
    avra_rc_release((void*)b);
    int64_t base = staged(m, k, t);
    avra_rc_release((void*)t);
    return base;
}

// The map's own word for key number `k`: its text's address, the word itself, or its box's address.
static int64_t key_of(int k) {
    if (g_class == WORDS) return key_word(k);
    if (composite()) return (int64_t)(uintptr_t)g_boxes[k];
    return (int64_t)(uintptr_t)g_keys[k];
}

static void* made(void) {
    if (g_class == WORDS) return avra_map_w_new();
    if (g_class == COMPOSITE) return avra_map_g_new(g_pair_ops);
    if (g_class == COLLIDING) return avra_map_g_new(g_colliding_ops);
    if (g_class == CELLS) return avra_map_c_new(CELLED);
    if (g_class == PLAIN) return avra_map_p_new(2);
    return avra_map_new();
}
static void set(void* m, int k, int64_t v) {
    if (g_class == WORDS) avra_map_w_set(m, key_word(k), v);
    else if (g_class == CELLS) avra_map_c_set(m, staged(m, k, g_keys[k]), v);
    else if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        avra_map_p_set(m, (int64_t)(uintptr_t)w, v);
    }
    else if (composite()) avra_map_g_set(m, g_boxes[k], v);
    else avra_map_set(m, g_keys[k], v);
}
static int64_t has(void* m, int k) {
    if (g_class == WORDS) return avra_map_w_has(m, key_word(k));
    if (g_class == CELLS) return avra_map_c_has(m, looked(m, k));
    if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        return avra_map_p_has(m, (int64_t)(uintptr_t)w);
    }
    if (composite()) return avra_map_g_has(m, g_twins[k]);
    return avra_map_has(m, g_keys[k]);
}
static int64_t get(void* m, int k) {
    if (g_class == WORDS) return avra_map_w_get(m, key_word(k));
    if (g_class == CELLS) return avra_map_c_get(m, looked(m, k));
    if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        return avra_map_p_get(m, (int64_t)(uintptr_t)w);
    }
    if (composite()) return avra_map_g_get(m, g_twins[k]);
    return avra_map_get(m, g_keys[k]);
}
static void removed(void* m, int k) {
    if (g_class == WORDS) avra_map_w_remove(m, key_word(k));
    else if (g_class == CELLS) avra_map_c_remove(m, looked(m, k));
    else if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        avra_map_p_remove(m, (int64_t)(uintptr_t)w);
    }
    else if (composite()) avra_map_g_remove(m, g_twins[k]);
    else avra_map_remove(m, g_keys[k]);
}
static int64_t slot(void* m, int k) {
    if (g_class == WORDS) return avra_map_w_slot(m, key_word(k));
    if (g_class == CELLS) return avra_map_c_slot(m, looked(m, k));
    if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        return avra_map_p_slot(m, (int64_t)(uintptr_t)w);
    }
    if (composite()) return avra_map_g_slot(m, g_twins[k]);
    return avra_map_slot(m, g_keys[k]);
}
static void set_at(void* m, int k, int64_t token, int64_t v) {
    if (g_class == WORDS) avra_map_w_set_at(m, key_word(k), token, v);
    else if (g_class == CELLS) avra_map_c_set_at(m, staged(m, k, g_keys[k]), token, v);
    else if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        avra_map_p_set_at(m, (int64_t)(uintptr_t)w, token, v);
    }
    else if (composite()) avra_map_g_set_at(m, g_boxes[k], token, v);
    else avra_map_set_at(m, g_keys[k], token, v);
}
static void removed_at(void* m, int k, int64_t token) {
    if (g_class == WORDS) avra_map_w_remove_at(m, key_word(k), token);
    else if (g_class == CELLS) avra_map_c_remove_at(m, looked(m, k), token);
    else if (g_class == PLAIN) {
        int64_t w[2] = { k % 7, k };
        avra_map_p_remove_at(m, (int64_t)(uintptr_t)w, token);
    }
    else if (composite()) avra_map_g_remove_at(m, g_twins[k], token);
    else avra_map_remove_at(m, g_keys[k], token);
}

// A composite key's box: its two words, `k % 7` and `k`.
static void* pair_box(int k) {
    void* p = avra_array_sized_words(0);
    avra_array_push(p, k % 7);
    avra_array_push(p, k);
    return p;
}

// The model: a map's keys and values in insertion order.
typedef struct { int n; int key[KEYS]; int64_t val[KEYS]; } Model;

static int model_find(const Model* o, int k) {
    for (int i = 0; i < o->n; i++) if (o->key[i] == k) return i;
    return -1;
}

static void model_set(Model* o, int k, int64_t v) {
    int i = model_find(o, k);
    if (i >= 0) { o->val[i] = v; return; }
    o->key[o->n] = k;
    o->val[o->n] = v;
    o->n++;
}

static void model_remove(Model* o, int k) {
    int i = model_find(o, k);
    if (i < 0) return;
    memmove(o->key + i, o->key + i + 1, (size_t)(o->n - i - 1) * sizeof(int));
    memmove(o->val + i, o->val + i + 1, (size_t)(o->n - i - 1) * sizeof(int64_t));
    o->n--;
}

// Whether the strided list `ks` holds key `k` at entry `i`, cell by cell.
static int celled_at(void* ks, int i, int k) {
    return avra_array_get(ks, i * CELLED) == k % 7 && avra_array_get(ks, i * CELLED + 1) == (k % 5 != 0 ? k : 0) &&
           avra_array_get(ks, i * CELLED + 2) == (int64_t)(uintptr_t)g_keys[k];
}

// Whether two lists hold the model's keys and values, in its order.
static int lists_are(void* ks, void* vs, const Model* o) {
    if (g_class == PLAIN) {
        if (avra_array_len(ks) != o->n * 2 || avra_array_len(vs) != o->n) return 0;
        for (int i = 0; i < o->n; i++) {
            int k = o->key[i];
            if (avra_array_get(ks, i * 2) != k % 7 || avra_array_get(ks, i * 2 + 1) != k || avra_array_get(vs, i) != o->val[i]) return 0;
        }
        return 1;
    }
    if (g_class == CELLS) {
        if (avra_array_len(ks) != o->n * CELLED || avra_array_len(vs) != o->n) return 0;
        for (int i = 0; i < o->n; i++) {
            if (!celled_at(ks, i, o->key[i]) || avra_array_get(vs, i) != o->val[i]) return 0;
        }
        return 1;
    }
    if (avra_array_len(ks) != o->n || avra_array_len(vs) != o->n) return 0;
    for (int i = 0; i < o->n; i++) {
        if (avra_array_get(ks, i) != key_of(o->key[i]) || avra_array_get(vs, i) != o->val[i]) return 0;
    }
    return 1;
}

static void read_whole(void* m, const Model* o, long step) {
    CHECK(avra_map_len(m) == o->n, "the length is the model's", step);
    void* ks = avra_map_keys(m);
    void* vs = avra_map_vals(m);
    CHECK(lists_are(ks, vs, o), "keys and values read back in insertion order", step);
    avra_rc_release(ks);
    avra_rc_release(vs);
    ks = avra_map_walk_keys(m);
    vs = avra_map_walk_vals(m);
    CHECK(lists_are(ks, vs, o), "a walk reads the keys and values in insertion order", step);
    avra_rc_release(ks);
    avra_rc_release(vs);
    for (int k = 0; k < KEYS; k += 7) {
        int i = model_find(o, k);
        CHECK(has(m, k) == (i >= 0) && (i < 0 || get(m, k) == o->val[i]), "a lookup answers the model", step);
    }
}

// A seeded generator, the same walk on every platform.
static uint64_t g_seed = 0x9e3779b97f4a7c15ull;
static uint32_t next(void) {
    g_seed ^= g_seed << 13;
    g_seed ^= g_seed >> 7;
    g_seed ^= g_seed << 17;
    return (uint32_t)g_seed;
}


// Key `7`, then `0` — present or absent — staged in the celled map `m`.
static int64_t zero_staged(void* m, int present) {
    int64_t base = avra_map_c_stage(m);
    void* cells = avra_map_key_cells(m);
    avra_slot_put(cells, base, 7);
    avra_slot_set_maybe(cells, base + 1, present, 0);
    return base;
}

// Two celled keys apart by one cell's presence alone are two keys.
static void absence_apart(void) {
    void* m = avra_map_c_new(2);
    avra_map_c_set(m, zero_staged(m, 0), 10);
    avra_map_c_set(m, zero_staged(m, 1), 11);
    CHECK(avra_map_len(m) == 2, "a present zero and an absent cell key two entries", 0);
    CHECK(avra_map_c_get(m, zero_staged(m, 0)) == 10, "an absent cell finds its own entry", 0);
    CHECK(avra_map_c_get(m, zero_staged(m, 1)) == 11, "a present zero finds its own entry", 0);
    avra_rc_release(m);
}
static void walked(void);

int main(void) {
    for (int i = 0; i < KEYS; i++) {
        char buf[16];
        int len = snprintf(buf, sizeof buf, "k%d", i);
        const char* b = avra_bytes_adopted(buf, len);
        g_keys[i] = avra_str_of_bytes(b);
        avra_rc_release((void*)b);
    }
    for (int i = 0; i < KEYS; i++) {
        g_boxes[i] = pair_box(i);
        g_twins[i] = pair_box(i);
    }
    g_pair_ops = descriptor(pair_hash, pair_same);
    g_colliding_ops = descriptor(pair_collides, pair_same);
    for (g_class = 0; g_class < CLASSES; g_class++) walked();
    absence_apart();
    avra_rc_release(g_pair_ops);
    avra_rc_release(g_colliding_ops);
    for (int i = 0; i < KEYS; i++) {
        avra_rc_release((void*)g_keys[i]);
        avra_rc_release(g_boxes[i]);
        avra_rc_release(g_twins[i]);
    }
    printf("map ops: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}

// One seeded walk of every operation over MAPS maps of the walk's key class.
static void walked(void) {
    int64_t live = avra_mem_live();
    void* m[MAPS];
    static Model o[MAPS];
    memset(o, 0, sizeof o);
    for (int i = 0; i < MAPS; i++) m[i] = made();
    for (long s = 0; s < STEPS; s++) {
        int j = (int)(next() % MAPS);
        int span = j == 0 ? 6 : j == 1 ? 20 : KEYS;
        int k = (int)(next() % (uint32_t)span);
        int op = (int)(next() % 100);
        int64_t v = next();
        if (op < 40) {
            set(m[j], k, v);
            model_set(&o[j], k, v);
        } else if (op < 65) {
            removed(m[j], k);
            model_remove(&o[j], k);
        } else if (op < 75) {
            // a read's word, handed to the write — sometimes across a remove
            int64_t token = slot(m[j], k);
            if (next() % 3 == 0) {
                int gone = (int)(next() % (uint32_t)span);
                removed(m[j], gone);
                model_remove(&o[j], gone);
            }
            set_at(m[j], k, token, v);
            model_set(&o[j], k, v);
        } else if (op < 78) {
            // a read's word, handed to the remove — sometimes across another remove
            int64_t token = slot(m[j], k);
            if (next() % 3 == 0) {
                int gone = (int)(next() % (uint32_t)span);
                removed(m[j], gone);
                model_remove(&o[j], gone);
            }
            removed_at(m[j], k, token);
            model_remove(&o[j], k);
        } else if (op < 82) {
            // a clone, written after: neither sees the other's writes
            int d = (int)(next() % MAPS);
            if (d == j) continue;
            avra_rc_release(m[d]);
            avra_rc_retain(m[j]);
            void* cell = m[j];
            m[d] = avra_cell_unique(&cell);
            o[d] = o[j];
        } else if (op < 85) {
            // a walk held across a write and a remove reads its snapshot
            Model before = o[j];
            void* ks = avra_map_walk_keys(m[j]);
            void* vs = avra_map_walk_vals(m[j]);
            set(m[j], k, v);
            model_set(&o[j], k, v);
            int gone = (int)(next() % (uint32_t)span);
            removed(m[j], gone);
            model_remove(&o[j], gone);
            CHECK(lists_are(ks, vs, &before), "a walk held across writes reads the snapshot it began on", s);
            avra_rc_release(ks);
            avra_rc_release(vs);
        } else if (op < 86) {
            while (o[j].n) {
                int first = o[j].key[0];
                removed(m[j], first);
                model_remove(&o[j], first);
            }
        } else {
            read_whole(m[j], &o[j], s);
        }
    }
    for (int i = 0; i < MAPS; i++) {
        read_whole(m[i], &o[i], STEPS);
        avra_rc_release(m[i]);
    }
    CHECK(avra_mem_live() == live, "every map, released, leaves the live count where it began", STEPS);
}
