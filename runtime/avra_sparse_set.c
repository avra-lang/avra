#include "avra_sparse_set.h"
#include <stdlib.h>
#include <string.h>

void avra_word_keyed(int64_t k, uint64_t out[2]);

void avra_sparse_set_sized(AvraSparseSet* s, int64_t universe) {
    int64_t was = s->stamp ? s->universe + 1 : 0;
    s->stamp = realloc(s->stamp, (size_t)(universe + 1) * sizeof(uint32_t));
    if (!s->stamp) abort();
    memset(s->stamp + was, 0, (size_t)(universe + 1 - was) * sizeof(uint32_t));
    s->universe = universe;
}

int64_t avra_sparse_set_open(AvraSparseSet* s) {
    if (s->depth == s->room) {
        int64_t was = s->room;
        s->room = s->room ? s->room * 2 : 16;
        s->levels = realloc(s->levels, (size_t)s->room * sizeof(AvraSparseLevel));
        if (!s->levels) abort();
        memset(s->levels + was, 0, (size_t)(s->room - was) * sizeof(AvraSparseLevel));
    }
    AvraSparseLevel* l = &s->levels[s->depth++];
    l->number = ++s->numbered;
    l->outer = s->level;
    l->count = 0;
    l->high = 0;
    l->low = 0;
    s->level = l->number;
    return s->depth - 1;
}

__attribute__((noinline, cold)) void avra_sparse_set_noted(AvraSparseSet* s, uint32_t x) {
    AvraSparseLevel* l = &s->levels[s->depth - 1];
    s->stamp[x] = l->number;
    if (l->count == l->cap) {
        l->cap = l->cap ? l->cap * 2 : 64;
        l->members = realloc(l->members, (size_t)l->cap * sizeof(uint32_t));
        if (!l->members) abort();
    }
    l->members[l->count++] = x;
    uint64_t h[2];
    avra_word_keyed((int64_t)x, h);
    uint64_t low = l->low + h[1];
    l->high += h[0] + (low < l->low);
    l->low = low;
}

int64_t avra_sparse_set_closed(AvraSparseSet* s, int64_t at) {
    if (at < 0 || at >= s->depth) return 0;
    AvraSparseLevel* l = &s->levels[at];
    while (s->depth > at + 1) {
        AvraSparseLevel* left = &s->levels[--s->depth];
        s->level = s->levels[s->depth - 1].number;
        for (int64_t i = 0; i < left->count; i++) avra_sparse_set_note(s, left->members[i]);
    }
    s->depth = at;
    s->level = l->outer;
    return l->count;
}

uint32_t avra_sparse_set_member(const AvraSparseSet* s, int64_t at) { return s->levels[s->depth].members[at]; }
uint64_t avra_sparse_set_key_high(const AvraSparseSet* s) { return s->levels[s->depth].high; }
uint64_t avra_sparse_set_key_low(const AvraSparseSet* s) { return s->levels[s->depth].low; }
