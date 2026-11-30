// A BOX STORED INTO THE SLOT THAT ALREADY OWNS IT MOVES NO COUNT: the slot's one reference stands. A
// box stored into a slot holding it unowned takes a reference and the slot owns it; a different box
// stored over an owned one takes its reference and releases the one it replaced. Every box, released,
// leaves the live count where it began.
#include <stdint.h>
#include <stdio.h>

#include "../avra_runtime.h"
#include "../avra_box.h"

const char* avra_int_text(int64_t v);
void* avra_array_new(void);
int64_t avra_array_get(void* arr, int64_t i);
void avra_array_push(void* arr, int64_t v);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "self_store_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

static int32_t rc_of(const void* p) { return ((const Header*)p - 1)->rc; }

static uint8_t mark_of(void* arr, int64_t i) { return avra_mark_at((const AvraArray*)arr, i); }

int main(void) {
    int64_t live = avra_mem_live();
    void* a = (void*)avra_int_text(4100);
    void* b = (void*)avra_int_text(4200);

    void* owned = avra_array_new();
    avra_array_push_owned(owned, a);
    int32_t before = rc_of(a);
    avra_slot_put_owned(owned, 0, a);
    CHECK(rc_of(a) == before, "a box stored into the slot that owns it keeps its count");
    CHECK((void*)(uintptr_t)avra_array_get(owned, 0) == a, "the slot still holds the box");
    CHECK(mark_of(owned, 0) & MARK_OWNED, "the slot still owns the box");

    void* plain = avra_array_new();
    avra_array_push(plain, (int64_t)(uintptr_t)b);
    int32_t held = rc_of(b);
    avra_slot_put_owned(plain, 0, b);
    CHECK(rc_of(b) == held + 1, "a box stored into a slot holding it unowned takes a reference");
    CHECK(mark_of(plain, 0) & MARK_OWNED, "and the slot owns it");

    int32_t a_was = rc_of(a);
    int32_t b_was = rc_of(b);
    avra_slot_put_owned(owned, 0, b);
    CHECK(rc_of(b) == b_was + 1, "a different box stored over an owned one takes its reference");
    CHECK(rc_of(a) == a_was - 1, "and the box it replaced is released");

    avra_rc_release(plain);
    avra_rc_release(owned);
    avra_rc_release(a);
    avra_rc_release(b);
    CHECK(avra_mem_live() == live, "every box, released, leaves the live count where it began");

    fprintf(stderr, "self_store_test: %d/%d checks passed\n", g_checks - g_fails, g_checks);
    return g_fails == 0 ? 0 : 1;
}
