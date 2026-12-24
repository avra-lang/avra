// THE CODE A QUESTION RAN: a sparse set of unit ids (avra_sparse_set.h), a level open for each question being worked
// out. A unit takes the next id as its name is first read here, and a body's cell holds that id from then on
// (avra_hot.c's `avra_unit_ran`); where a unit stands among its image's is the engine's to find, by its name. Outside
// every question, and in an image that tells no unit, nothing is noted.
#include "avra_hot.h"
#include <stdlib.h>
#include <string.h>

AvraSparseSet avra_units = { 0 };

const char* avra_unit_chunk(int64_t at);

// Each unit named so far, by its id, and the ids by name, open addressing over the name's bytes, half of it free.
static const char** named = 0;
static uint32_t* ids_named = 0;
static int64_t units = 0, room = 0;
static int played = 0;

static int64_t name_spot(const char* s) {
    uint64_t h = 1469598103934665603ull;
    for (const char* p = s; *p; p++) h = (h ^ (uint8_t)*p) * 1099511628211ull;
    int64_t i = (int64_t)(h & (uint64_t)(room - 1));
    while (ids_named[i] && strcmp(named[ids_named[i]], s) != 0) i = (i + 1) & (room - 1);
    return i;
}

static void room_made(void) {
    room = room ? room * 2 : 4096;
    free(ids_named);
    ids_named = calloc((size_t)room, sizeof(uint32_t));
    named = realloc(named, (size_t)(room / 2 + 1) * sizeof(char*));
    if (!ids_named || !named) abort();
    for (int64_t id = 1; id <= units; id++) ids_named[name_spot(named[id])] = (uint32_t)id;
    avra_sparse_set_sized(&avra_units, room / 2);
}

static uint32_t unit_id(const char* name) {
    if (units == room / 2) room_made();
    int64_t at = name_spot(name);
    if (!ids_named[at]) {
        named[++units] = name;
        ids_named[at] = (uint32_t)units;
    }
    return ids_named[at];
}

// The name of the unit `id`.
const char* avra_units_name(int64_t id) { return named[id]; }

// The id of the unit named `name`, its cell set to it, and noted.
__attribute__((noinline, cold)) void avra_units_named(uint32_t* cell, const char* name) {
    *cell = unit_id(name);
    avra_sparse_set_note(&avra_units, *cell);
}

// A level opened for the question now worked out, and what it is closed by: -1 where the image tells no unit.
int64_t avra_units_open(void) { return played || avra_unit_chunk(0) ? avra_sparse_set_open(&avra_units) : -1; }

// The level opened as `at` closed: how many ids it holds.
int64_t avra_units_closed(int64_t at) { return avra_sparse_set_closed(&avra_units, at); }

// Nothing noted till `avra_units_resumed` is told what this answers: an engine at work for the question asking is no code
// of that question.
int64_t avra_units_paused(void) { return avra_sparse_set_paused(&avra_units); }
void avra_units_resumed(int64_t was) { avra_sparse_set_resumed(&avra_units, (uint32_t)was); }

// WHAT MADE A VALUE THE PROCESS KEEPS — a `once fn`'s, a const's, a context's default, an entry's named instance: it is
// worked out in a level of its own, and what that level held is kept by the id of its unit, whose name the value's ends
// with after its kind. Whatever reads the value notes that id (std-native ran.av), so a question that reads it reads what
// made it, whoever asked first (`avra_units_whole`).
typedef struct Made { uint32_t* ids; int64_t count; const char* name; } Made;
static Made* made = 0;
static int64_t made_room = 0;

// One being made: the level it is made in, by its place and its number, its unit's id, and whether it is let go as it ends.
typedef struct Making { const char* name; int64_t at; uint32_t number; int64_t id; int unkept; } Making;
static Making* makings = 0;
static int64_t making_count = 0, making_room = 0;

// The id of the unit whose value is kept under `name`.
static int64_t kept_id(const char* name) {
    const char* kind = strchr(name, ' ');
    return unit_id(kind ? kind + 1 : name);
}

// The value the process keeps under `name` is worked out from here on.
void avra_units_making(const char* name) {
    int64_t at = avra_units_open();
    if (at < 0) return;
    if (making_count == making_room) {
        making_room = making_room ? making_room * 2 : 16;
        makings = realloc(makings, (size_t)making_room * sizeof(Making));
        if (!makings) abort();
    }
    makings[making_count++] = (Making){ name, at, avra_units.levels[at].number, kept_id(name), 0 };
}

// The making whose level is the innermost one open: none where a question is worked out within it, or it was unwound.
static Making* making_now(void) {
    if (making_count == 0) return 0;
    Making* m = &makings[making_count - 1];
    return m->at == avra_units.depth - 1 && avra_units.levels[m->at].number == m->number ? m : 0;
}

// The id of the unit of the value being made here, 0 where none is: what is asked now is asked by that value.
int64_t avra_units_making_now(void) {
    Making* m = making_now();
    return m ? m->id : 0;
}

// Which making it is that is going on here, of all there were: 0 where none is.
int64_t avra_units_making_serial(void) {
    Making* m = making_now();
    return m ? m->number : 0;
}

// The value being made here is its asker's alone: the process does not keep it.
void avra_units_unkept(void) {
    Making* m = making_now();
    if (m) m->unkept = 1;
}

// The value under `name` worked out: one begun after it and never ended was unwound. What ran is the asker's,
// as if it had been open throughout, where the value is not kept: whether it is.
int avra_units_made(const char* name) {
    int64_t i = making_count - 1;
    while (i >= 0 && strcmp(makings[i].name, name) != 0) i--;
    if (i < 0) return 1;
    making_count = i;
    int64_t id = makings[i].id;
    int unkept = makings[i].unkept;
    int64_t count = avra_units_closed(makings[i].at);
    uint32_t* ids = malloc((size_t)(count + 1) * sizeof(uint32_t));
    if (!ids) abort();
    for (int64_t k = 0; k < count; k++) ids[k] = avra_sparse_set_member(&avra_units, k);
    if (unkept) {
        for (int64_t k = 0; k < count; k++) avra_sparse_set_note(&avra_units, ids[k]);
        free(ids);
        return !unkept;
    }
    if (id >= made_room) {
        int64_t was = made_room;
        made_room = room;
        made = realloc(made, (size_t)made_room * sizeof(Made));
        if (!made) abort();
        memset(made + was, 0, (size_t)(made_room - was) * sizeof(Made));
    }
    free(made[id].ids);
    made[id] = (Made){ ids, count, name };
    return 1;
}

// Whether `id` is the unit of a value the process keeps or kept.
int64_t avra_units_is_made(int64_t id) { return id < made_room && made[id].ids != 0; }

static int holds(const uint32_t* ids, int64_t count, int64_t id) {
    for (int64_t k = 0; k < count; k++) if (ids[k] == id) return 1;
    return 0;
}

// The first value kept past the unit `after` whose making read the one of the unit `id`: its unit, 0 where none did.
int64_t avra_units_made_of(int64_t id, int64_t after) {
    for (int64_t j = after + 1; j < made_room; j++) if (j != id && made[j].ids && holds(made[j].ids, made[j].count, id)) return j;
    return 0;
}

// Whether the level open as `at` holds `id`, or a value whose making did.
int64_t avra_units_read_in(int64_t at, int64_t id) {
    if (at < 0 || at >= avra_units.depth) return 0;
    AvraSparseLevel* l = &avra_units.levels[at];
    for (int64_t k = 0; k < l->count; k++) {
        uint32_t x = l->members[k];
        if (x == id || (x < made_room && holds(made[x].ids, made[x].count, id))) return 1;
    }
    return 0;
}

// The value of the unit `id` let go, so whoever reads it next makes it anew: whether the process let it.
int64_t avra_units_forgotten(int64_t id) { return avra_units_is_made(id) && avra_once_forgotten(made[id].name); }

// The level closed last with what made each value kept that it read, and what made each that read: how many ids it holds then.
int64_t avra_units_whole(int64_t count) {
    uint32_t* ids = malloc((size_t)(count + 1) * sizeof(uint32_t));
    if (!ids) abort();
    for (int64_t k = 0; k < count; k++) ids[k] = avra_sparse_set_member(&avra_units, k);
    int64_t at = avra_sparse_set_open(&avra_units);
    for (int64_t k = 0; k < count; k++) avra_sparse_set_note(&avra_units, ids[k]);
    free(ids);
    AvraSparseLevel* l = &avra_units.levels[at];
    for (int64_t k = 0; k < l->count; k++) {
        uint32_t id = l->members[k];
        if (id >= made_room) continue;
        for (int64_t j = 0; j < made[id].count; j++) avra_sparse_set_note(&avra_units, made[id].ids[j]);
    }
    return avra_units_closed(at);
}

// The `at`th id of the level closed last, and its key's two words.
int64_t avra_units_id(int64_t at) { return avra_sparse_set_member(&avra_units, at); }
int64_t avra_units_high(void) { return (int64_t)avra_sparse_set_key_high(&avra_units); }
int64_t avra_units_low(void) { return (int64_t)avra_sparse_set_key_low(&avra_units); }

// From here on what runs is noted, as a spec plays the code it says runs, whatever the image tells.
void avra_units_played(void) { played = 1; }

// The `at`th chunk of what names each unit an image links and the print of the code each is, octets the engine reads: none
// past the last, nor in an image no compiler laid them in, whose units note nothing.
__attribute__((weak)) const char* avra_unit_chunk(int64_t at) { return 0; }
