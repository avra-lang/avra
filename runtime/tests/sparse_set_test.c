// A SPARSE SET WITH STAMPS: the empty level holds nothing, a member noted twice is held once, a child level closing
// gives its parent back (whose next note of a member the child took is held once more), a universe past the first
// growth of a level's list holds every member, and two levels of the same members carry one key in any order.
#include <stdio.h>
#include <stdlib.h>

#include "../avra_sparse_set.h"

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "sparse_set_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

int main(void) {
    AvraSparseSet s = { 0 };
    avra_sparse_set_sized(&s, 1000);

    avra_sparse_set_note(&s, 3);
    CHECK(s.level == 0, "outside every level nothing is noted");

    avra_sparse_set_open(&s);
    CHECK(avra_sparse_set_closed(&s, 0) == 0, "an empty level holds nothing");
    CHECK(avra_sparse_set_key_high(&s) == 0 && avra_sparse_set_key_low(&s) == 0, "an empty level's key is zero");

    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 7);
    avra_sparse_set_note(&s, 7);
    CHECK(avra_sparse_set_closed(&s, 0) == 1 && avra_sparse_set_member(&s, 0) == 7, "a member noted twice is held once");

    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 1);
    avra_sparse_set_note(&s, 2);
    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 2);
    avra_sparse_set_note(&s, 9);
    CHECK(avra_sparse_set_closed(&s, 1) == 2, "a child level holds its own members");
    uint64_t child_high = avra_sparse_set_key_high(&s), child_low = avra_sparse_set_key_low(&s);
    avra_sparse_set_note(&s, 2);
    avra_sparse_set_note(&s, 2);
    avra_sparse_set_note(&s, 1);
    CHECK(avra_sparse_set_closed(&s, 0) == 3, "the parent, given back, holds a member its child took once more");

    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 9);
    avra_sparse_set_note(&s, 2);
    avra_sparse_set_closed(&s, 0);
    CHECK(avra_sparse_set_key_high(&s) == child_high && avra_sparse_set_key_low(&s) == child_low, "one set in another order carries one key");

    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 2);
    avra_sparse_set_closed(&s, 0);
    CHECK(avra_sparse_set_key_high(&s) != child_high || avra_sparse_set_key_low(&s) != child_low, "another set carries another key");

    avra_sparse_set_open(&s);
    for (uint32_t x = 1; x <= 1000; x++) avra_sparse_set_note(&s, x);
    int64_t n = avra_sparse_set_closed(&s, 0);
    int whole = n == 1000;
    for (int64_t i = 0; whole && i < n; i++) whole = avra_sparse_set_member(&s, i) == (uint32_t)(i + 1);
    CHECK(whole, "a level past its list's first size holds every member, in the order noted");

    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 4);
    uint32_t was = avra_sparse_set_paused(&s);
    avra_sparse_set_note(&s, 5);
    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 6);
    CHECK(avra_sparse_set_closed(&s, 1) == 1 && s.level == 0, "a level opened while the set is paused holds its own, and gives the pause back");
    avra_sparse_set_note(&s, 5);
    avra_sparse_set_resumed(&s, was);
    avra_sparse_set_note(&s, 8);
    CHECK(avra_sparse_set_closed(&s, 0) == 2 && avra_sparse_set_member(&s, 1) == 8, "what is noted while paused is held by no level");

    avra_sparse_set_open(&s);
    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 11);
    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 12);
    CHECK(avra_sparse_set_closed(&s, 0) == 2 && s.depth == 0 && s.level == 0, "a level closes what was left open in it, and holds what that held");

    avra_sparse_set_open(&s);
    avra_sparse_set_note(&s, 13);
    avra_sparse_set_sized(&s, 9000);
    avra_sparse_set_note(&s, 13);
    avra_sparse_set_note(&s, 9000);
    CHECK(avra_sparse_set_closed(&s, 0) == 2, "a universe grown under an open level leaves what that holds");

    if (g_fails) { fprintf(stderr, "sparse_set_test: %d of %d failed\n", g_fails, g_checks); return 1; }
    printf("sparse_set_test: %d checks passed\n", g_checks);
    return 0;
}
