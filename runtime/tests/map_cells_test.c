// A MAP OF WIDE VALUES ANSWERS WHAT A PLAIN MODEL ANSWERS: each value its
// three cells in the values array, written after a claim and read at its slot
// times three. A seeded walk of claims, overwrites and removes by a slot's
// word, on maps of six keys (the small index), of twenty and of three
// hundred (through holes and their closing up); every few steps each live
// key's three cells are read back, and the values list answers every live
// value's cells in insertion order. One cell of each value is a box the map
// owns, so a lost or doubled release shows as live memory at the end.
#include <stdio.h>
#include <stdlib.h>

#include "../avra_runtime.h"
#include "../avra_box.h"

void* avra_map_w_new(void);
int64_t avra_map_w_slot(void* map, int64_t key);
int64_t avra_map_len(void* map);
int64_t avra_map_w_claim(void* map, int64_t key, int64_t k);
void avra_map_w_remove_cells_at(void* map, int64_t key, int64_t token, int64_t k);
void* avra_map_cells(void* map);
void* avra_map_vals_cells(void* map, int64_t k);
void* avra_map_keys(void* map);
int64_t avra_array_len(void* arr);
int64_t avra_array_get(void* arr, int64_t i);
void avra_slot_put(void* arr, int64_t i, int64_t v);
void avra_slot_put_owned(void* arr, int64_t i, void* v);
void* avra_array_sized_words(int64_t n);
void avra_array_push(void* arr, int64_t v);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what, step) do { g_checks++; if (!(cond)) { if (g_fails++ < 10) fprintf(stderr, "map_cells_test: FAILED %s at step %ld (%s:%d)\n", what, (long)(step), __FILE__, __LINE__); } } while (0)

enum { K = 3, KEYS = 300, STEPS = 20000 };

typedef struct { int live[KEYS]; int64_t a[KEYS]; int64_t order[KEYS]; int n; } Model;

static uint64_t g_seed = 0x9e3779b97f4a7c15ull;
static uint64_t next(void) { g_seed ^= g_seed << 13; g_seed ^= g_seed >> 7; g_seed ^= g_seed << 17; return g_seed; }

// A box holding the word `v`, the value's owned cell.
static void* boxed(int64_t v) {
    void* b = avra_array_sized_words(0);
    avra_array_push(b, v);
    return b;
}

// `v`'s three cells written under `key`: `v`, a box of `-v`, `v * 7`.
static void written(void* m, int64_t key, int64_t v) {
    int64_t at = avra_map_w_claim(m, key, K);
    void* cells = avra_map_cells(m);
    void* b = boxed(-v);
    avra_slot_put(cells, at, v);
    avra_slot_put_owned(cells, at + 1, b);
    avra_slot_put(cells, at + 2, v * 7);
    avra_rc_release(b);
    avra_rc_release(cells);
}

static int cells_hold(void* cells, int64_t at, int64_t v) {
    return avra_array_get(cells, at) == v &&
        avra_array_get((void*)(uintptr_t)avra_array_get(cells, at + 1), 0) == -v &&
        avra_array_get(cells, at + 2) == v * 7;
}

static void model_dropped(Model* o, int k) {
    int j = 0;
    for (int i = 0; i < o->n; i++) if (o->order[i] != k) o->order[j++] = o->order[i];
    o->n = j;
}

static void read_whole(void* m, Model* o, int keys, int64_t step) {
    CHECK(avra_map_len(m) == o->n, "length", step);
    void* cells = avra_map_cells(m);
    for (int k = 0; k < keys; k++) {
        int64_t s = avra_map_w_slot(m, k);
        CHECK((s >= 0) == o->live[k], "presence", step);
        if (s >= 0 && o->live[k]) CHECK(cells_hold(cells, s * K, o->a[k]), "cells", step);
    }
    avra_rc_release(cells);
    void* vals = avra_map_vals_cells(m, K);
    CHECK(avra_array_len(vals) == o->n * K, "values' cells", step);
    for (int i = 0; i < o->n && avra_array_len(vals) == o->n * K; i++) {
        CHECK(cells_hold(vals, i * K, o->a[o->order[i]]), "values in order", step);
    }
    avra_rc_release(vals);
}

static void walked(int keys) {
    void* m = avra_map_w_new();
    static Model o;
    for (int k = 0; k < KEYS; k++) o.live[k] = 0;
    o.n = 0;
    for (int64_t step = 0; step < STEPS; step++) {
        int k = (int)(next() % (uint64_t)keys);
        if (next() % 3 == 0) {
            int64_t s = avra_map_w_slot(m, k);
            avra_map_w_remove_cells_at(m, k, s, K);
            if (o.live[k]) model_dropped(&o, k);
            o.live[k] = 0;
        } else {
            int64_t v = (int64_t)(next() % 100000) + 1;
            written(m, k, v);
            if (!o.live[k]) o.order[o.n++] = k;
            o.live[k] = 1;
            o.a[k] = v;
        }
        if (step % 97 == 0) read_whole(m, &o, keys, step);
    }
    read_whole(m, &o, keys, STEPS);
    avra_rc_release(m);
}

int main(void) {
    int64_t live = avra_mem_live();
    walked(6);
    walked(20);
    walked(KEYS);
    CHECK(avra_mem_live() == live, "every owned cell released", 0);
    printf("map cells: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}
