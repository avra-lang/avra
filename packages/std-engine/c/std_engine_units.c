/* THE CODE A QUESTION RAN, as the engine reads it: the runtime's level of unit ids (runtime/avra_units.c) opened for a
   question worked out, closed into its ids and their sum, paused while the engine works for the question asking, and the
   image's units, what names each and its print, as its compiler laid them. */
#include <stdint.h>
#include <string.h>

int64_t avra_units_open(void);
int64_t avra_units_closed(int64_t at);
int64_t avra_units_whole(int64_t count);
int64_t avra_units_id(int64_t at);
int64_t avra_units_high(void);
int64_t avra_units_low(void);
int64_t avra_units_paused(void);
void avra_units_resumed(int64_t was);
void avra_units_played(void);
const char* avra_units_name(int64_t id);
const char* avra_unit_chunk(int64_t at);
void avra_unit_ran(uint32_t* cell, const char* name);
int64_t avra_units_making_now(void);
int64_t avra_units_making_serial(void);
void avra_units_unkept(void);
int64_t avra_units_is_made(int64_t id);
int64_t avra_units_made_of(int64_t id, int64_t after);
int64_t avra_units_read_in(int64_t at, int64_t id);
int64_t avra_units_forgotten(int64_t id);

int64_t avra_engine_units_open(void) { return avra_units_open(); }
int64_t avra_engine_units_closed(int64_t at) { return avra_units_closed(at); }
int64_t avra_engine_units_whole(int64_t count) { return avra_units_whole(count); }
int64_t avra_engine_units_id(int64_t at) { return avra_units_id(at); }
int64_t avra_engine_units_high(void) { return avra_units_high(); }
int64_t avra_engine_units_low(void) { return avra_units_low(); }
int64_t avra_engine_units_paused(void) { return avra_units_paused(); }
void avra_engine_units_resumed(int64_t was) { avra_units_resumed(was); }
void avra_engine_units_played(void) { avra_units_played(); }
const char* avra_engine_unit_name(int64_t id) { return avra_units_name(id); }
int64_t avra_engine_unit_name_length(int64_t id) { return (int64_t)strlen(avra_units_name(id)); }
const char* avra_engine_unit_chunk(int64_t at) { return avra_unit_chunk(at); }
int64_t avra_engine_units_making_now(void) { return avra_units_making_now(); }
int64_t avra_engine_units_making_serial(void) { return avra_units_making_serial(); }
void avra_engine_units_unkept(void) { avra_units_unkept(); }
int64_t avra_engine_units_is_made(int64_t id) { return avra_units_is_made(id); }
int64_t avra_engine_units_made_of(int64_t id, int64_t after) { return avra_units_made_of(id, after); }
int64_t avra_engine_units_read_in(int64_t at, int64_t id) { return avra_units_read_in(at, id); }
int64_t avra_engine_units_forgotten(int64_t id) { return avra_units_forgotten(id); }

/* A unit a spec's played code says it runs, by its name, kept as the runtime keeps one: one cell per call, so it is named each time. */
void avra_engine_unit_ran(const char* name) {
    uint32_t cell = 0;
    avra_unit_ran(&cell, strdup(name));
}
