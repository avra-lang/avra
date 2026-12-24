// A list's release as a join point: `avra_tasks_release` joins each running
// member the list alone holds, when the list is released by its last handle,
// each cancelled first where it says so. Driven as compiled code drives it.
#include <stdio.h>
#include <stdlib.h>

#include "../avra_box.h"
#include "../avra_fiber.h"
#include "../avra_runtime.h"

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "task_release_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

typedef void* (*Code)(void*);

static void* answer(int64_t v) {
    void* r = avra_array_sized(1);
    avra_array_push(r, v);
    return r;
}

static int g_ran = 0;

// A body that yields twice before it ends, so it is running when its spawner releases.
static void* lingers(void* self) {
    (void)self;
    avra_fiber_yield();
    avra_fiber_yield();
    g_ran++;
    return answer(7);
}

// A body still running long after `lingers` ended.
static void* stays(void* self) {
    (void)self;
    for (int i = 0; i < 100; i++) avra_fiber_yield();
    return answer(9);
}

static int g_cut = 0;

// A body that runs until it is cancelled, which its turn tells it.
static void* ends_cut(void* self) {
    (void)self;
    while (!avra_unwinding) avra_fiber_sleep(1);
    g_cut++;
    return NULL;
}

static void* spawned_of(Code code) {
    void* body = avra_array_sized(1);
    avra_array_push(body, (int64_t)(uintptr_t)code);
    void* task = avra_task_spawn(body);
    avra_rc_release(body);
    return task;
}

static void* spawned(void) { return spawned_of(lingers); }

// A task the list alone holds: the push takes a reference of its own, and the spawner's goes.
static void push_spawned(void* list) {
    void* task = spawned();
    avra_tasks_push(list, task);
    avra_rc_release(task);
}

static int32_t rc_of(void* p) { return ((const Header*)p - 1)->rc; }

int main(void) {
    // a list released by its last handle joins each member
    g_ran = 0;
    void* list = avra_array_sized(2);
    push_spawned(list);
    push_spawned(list);
    avra_tasks_release(list, 0);
    CHECK(g_ran == 2, "a list's last release joined both members");
    avra_rc_release(list);

    // a list with another handle joins nothing
    g_ran = 0;
    void* held = avra_array_sized(2);
    push_spawned(held);
    avra_rc_retain(held);
    avra_tasks_release(held, 0);
    CHECK(g_ran == 0, "a list that is not released by its last handle joins nothing");
    avra_rc_release(held);
    avra_tasks_release(held, 0);
    CHECK(g_ran == 1, "the last release of the list joined its member");
    avra_rc_release(held);

    // a member a name also holds is that name's to join
    g_ran = 0;
    void* some = avra_array_sized(2);
    void* named = spawned_of(stays);
    push_spawned(some);
    avra_tasks_push(some, named);
    avra_tasks_release(some, 0);
    CHECK(g_ran == 1 && !avra_task_done(named), "a list's last release joins the member it alone holds, and leaves the named one running");
    avra_rc_release(some);
    avra_task_settle(named);
    CHECK(avra_task_done(named), "its own frame joins it");
    avra_rc_release(named);

    // cancelled: a member the list alone holds, and not the named one
    void* cut = avra_array_sized(2);
    void* kept = spawned_of(stays);
    void* gone = spawned_of(ends_cut);
    avra_tasks_push(cut, kept);
    avra_tasks_push(cut, gone);
    avra_rc_release(gone);
    g_cut = 0;
    avra_tasks_release(cut, 1);
    CHECK(g_cut == 1 && !avra_task_done(kept), "the member the list alone holds is cancelled and joined, the named one neither");
    avra_rc_release(cut);
    void* r = avra_task_join(kept);
    CHECK(r && ((const AvraArray*)r)->data[0] == 9, "the named one ran to its end");
    avra_rc_release(r);
    avra_rc_release(kept);

    // null is nothing
    avra_tasks_release(NULL, 0);
    CHECK(1, "a null release is ignored");

    if (g_fails) {
        fprintf(stderr, "task_release_test: %d of %d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("task_release_test: %d checks hold\n", g_checks);
    return 0;
}
