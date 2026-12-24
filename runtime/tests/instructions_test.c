// The instructions counted: a child's once it is reaped, and those a core's own child ran, which its supervisor never
// waited for. Where the system counts none, nothing is said.
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>

#include "../avra_cores.h"
#include "../avra_instructions.h"
#include "awaited.h"

static int g_fails = 0;

#define CHECK(cond, what) do { if (!(cond)) { g_fails++; fprintf(stderr, "instructions_test: FAILED %s\n", what); } } while (0)

// More than anything else here runs: what each child is told by.
enum { TURNS = 100000000 };

static void busy(void) { for (volatile int i = 0; i < TURNS; i++) {} }

// What reaping a child that was busy adds to the count.
static int64_t added(void) {
    int64_t before = avra_instructions_run();
    pid_t child = fork();
    if (child == 0) { busy(); _exit(0); }
    int status = 1;
    CHECK(avra_reaped(child, &status, 0) == child && status == 0, "the child is reaped with its status");
    return avra_instructions_run() - before;
}

int main(void) {
    int64_t before = avra_instructions_run();
    if (before < 0) return 0;
    int64_t once = added();
    CHECK(once > TURNS, "a child's are counted once it is reaped");
    int status = 0;
    CHECK(avra_reaped(getpid(), &status, WNOHANG) < 0, "what is no child is refused, never waited for");

    before = avra_instructions_run();
    int64_t group = avra_cores_group(1);
    int64_t core = avra_cores_fork(group, -1);
    if (core == 0) {
        CHECK(avra_instructions_of_children() == 0, "a core begins with no child's");
        CHECK(added() > TURNS, "a core counts its own child's");
        avra_cores_leave(group, core, 0, g_fails);
    }
    AWAIT(avra_cores_heard(group, 0) == 0, "the core to end");
    CHECK(avra_cores_finished(group) == 1, "the core held its checks");
    int64_t all = avra_instructions_run() - before;
    CHECK(all > once - once / 4, "a core's child's are counted by the core's supervisor");
    CHECK(all < once + once / 4, "and once");
    return g_fails != 0;
}
