// A SPARSE SET WITH STAMPS (Briggs & Torczon, "An efficient representation for sparse sets", 1993), over the integers 1
// to a universe that only grows, with LEVELS: one level is open at a time, a level opened inside another takes a
// new number and gives back, when it closes, what was open when it opened. A set may be PAUSED: no level is open until it
// is resumed, and one opened meanwhile gives that back. A member is noted once per level — a stamp per integer says
// which level last noted it — so noting is a load and a compare. Each level keeps its members in the order noted and
// a key: the sum mod 2^128 of a keyed hash of each member (AdHash, Bellare & Micciancio 1997), so two levels holding
// the same members carry the same key, in any order. An integer a child level noted is noted again by its parent at
// most once.
#pragma once
#include <stdint.h>

typedef struct AvraSparseLevel {
    uint32_t number, outer;
    uint32_t* members;
    int64_t count, cap;
    uint64_t high, low;
} AvraSparseLevel;

typedef struct AvraSparseSet {
    uint32_t level;
    uint32_t* stamp;
    int64_t universe;
    AvraSparseLevel* levels;
    int64_t depth, room;
    uint32_t numbered;
} AvraSparseSet;

// The set over 1 to `universe`, never less than it was, what each level holds staying.
void avra_sparse_set_sized(AvraSparseSet* s, int64_t universe);
// A level opened inside the one open now: what `avra_sparse_set_closed` closes it by.
int64_t avra_sparse_set_open(AvraSparseSet* s);
// `x` noted in the open level, where its stamp is not that level's: the out-of-line half of a note.
void avra_sparse_set_noted(AvraSparseSet* s, uint32_t x);
// The level opened as `at` closed: how many members it holds. They stay readable until a level opens at its depth again.
// One opened in it and never closed is closed first, its members this one's.
int64_t avra_sparse_set_closed(AvraSparseSet* s, int64_t at);
// The `at`th member of the level closed last, and its key's two words.
uint32_t avra_sparse_set_member(const AvraSparseSet* s, int64_t at);
uint64_t avra_sparse_set_key_high(const AvraSparseSet* s);
uint64_t avra_sparse_set_key_low(const AvraSparseSet* s);

// The level open now, none open until `avra_sparse_set_resumed` is told it.
static inline uint32_t avra_sparse_set_paused(AvraSparseSet* s) {
    uint32_t was = s->level;
    s->level = 0;
    return was;
}
static inline void avra_sparse_set_resumed(AvraSparseSet* s, uint32_t was) { s->level = was; }

// `x` noted in the open level: none where no level is open.
static inline void avra_sparse_set_note(AvraSparseSet* s, uint32_t x) {
    if (s->level && s->stamp[x] != s->level) avra_sparse_set_noted(s, x);
}
