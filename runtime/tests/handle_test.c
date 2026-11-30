// A HANDLE'S LAST RELEASE RUNS ITS CLOSER, ONCE: every copy is a counted
// reference to one box, an early close leaves the last release nothing to
// do, a read after a close traps naming the closer, a handle is never
// cloned, and the count of open handles by resource says what a run left
// open — and what a test run left open past where it began. Under
// AVRA_RC_GUARD, where a dead box is kept, the closer still runs once.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include "../avra_runtime.h"

void* avra_handle_made(int64_t raw, const char* closer, const char* resource, int64_t absent_at_zero);
void avra_closer_set(const char* closer, void (*call)(void* ctx, int64_t raw), void* ctx);
int64_t avra_handle_raw(void* h);
void avra_handle_close(void* h);
int64_t avra_handles_open(const char* resource);
int avra_handles_marked(int64_t* open, int cap);
int avra_handles_left_open(const int64_t* before, int kinds, FILE* to, const char* lead);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "handle_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

static int64_t g_closed = 0;
static int64_t g_closed_raw_sum = 0;

static void counting_close(void* ctx, int64_t raw) {
    g_closed++;
    g_closed_raw_sum += raw;
    (*(int64_t*)ctx)++;
}

// What the counting closer's table entry counts through its own `ctx`.
static int64_t g_through_ctx = 0;

// The closers here, each counting through the one closer.
static const char* const CLOSERS[] = { "probe_close", "kept_close", "guarded_close" };

// The run a child makes: `what` ends it, and its status says how.
static int child_status(void (*what)(void)) {
    fflush(stdout);
    fflush(stderr);
    pid_t pid = fork();
    if (pid == 0) {
        what();
        _exit(0);
    }
    int st = 0;
    waitpid(pid, &st, 0);
    return WIFEXITED(st) ? WEXITSTATUS(st) : -1;
}

static void read_after_close(void) {
    void* h = avra_handle_made(7, "probe_close", "Probe", 0);
    avra_handle_close(h);
    (void)avra_handle_raw(h);
}

static void unslotted(void) { (void)avra_handle_made(1, "orphan_close", "Orphan", 0); }

// The guarded leg, run in a process of its own because the guard is read at start.
static int guarded(void) {
    g_closed = 0;
    for (int64_t i = 0; i < 10; i++) {
        void* h = avra_handle_made(i, "guarded_close", "Guarded", 0);
        avra_rc_retain(h);
        avra_rc_release(h);
        avra_rc_release(h);
    }
    CHECK(g_closed == 10, "under the guard, each handle's closer still runs exactly once");
    CHECK(avra_handles_open("Guarded") == 0, "under the guard, no handle is left open");
    return g_fails == 0 ? 0 : 1;
}

int main(int argc, char** argv) {
    for (int i = 0; i < 3; i++) avra_closer_set(CLOSERS[i], counting_close, &g_through_ctx);
    if (argc > 1 && strcmp(argv[1], "guarded") == 0) return guarded();

    for (int64_t i = 1; i <= 50; i++) {
        void* h = avra_handle_made(i, "probe_close", "Probe", 0);
        avra_rc_retain(h);
        CHECK(avra_handle_raw(h) == i, "a handle answers what its resource answered");
        avra_rc_release(h);
        CHECK(avra_handles_open("Probe") == 1, "a handle with a reference left stays open");
        avra_rc_release(h);
    }
    CHECK(g_closed == 50, "fifty handles dropped run their closer fifty times");
    CHECK(g_closed_raw_sum == 50 * 51 / 2, "each closer is handed its own handle's raw value");
    CHECK(avra_handles_open("Probe") == 0, "fifty handles dropped leave none open");
    CHECK(g_through_ctx == 50, "each close is called through its table entry's own context");

    g_closed = 0;
    void* early = avra_handle_made(99, "probe_close", "Probe", 0);
    avra_handle_close(early);
    CHECK(g_closed == 1, "an early close runs the closer now");
    avra_handle_close(early);
    CHECK(g_closed == 1, "a second close is no second release");
    avra_rc_release(early);
    CHECK(g_closed == 1, "the last release of a closed handle closes nothing");

    CHECK(avra_handle_made(0, "kept_close", "Kept", 1) == NULL, "a zero the C answers as its null pointer is no handle");
    CHECK(avra_handles_open("Kept") == 0, "and opens nothing");
    void* zero = avra_handle_made(0, "kept_close", "Kept", 0);
    CHECK(zero != NULL && avra_handle_raw(zero) == 0, "a word resource's zero is a real word, and wrapped");
    avra_rc_release(zero);
    void* kept = avra_handle_made(5, "kept_close", "Kept", 0);
    CHECK(avra_handles_open("Kept") == 1, "a held handle counts as open under its resource");
    CHECK(avra_handles_open("") == 1, "the empty name counts every resource");
    avra_rc_release(kept);
    CHECK(avra_handles_open("") == 0, "released, it counts no more");

    int64_t before[64];
    int kinds = avra_handles_marked(before, 64);
    CHECK(!avra_handles_left_open(before, kinds, NULL, ""), "a run that opened nothing left nothing open");
    void* held = avra_handle_made(6, "kept_close", "Kept", 0);
    void* leaked = avra_handle_made(7, "probe_close", "Leaked", 0);
    CHECK(avra_handles_left_open(before, kinds, NULL, ""), "a run that ends holding more than it began with says so");
    char* said = NULL;
    size_t said_len = 0;
    FILE* to = open_memstream(&said, &said_len);
    avra_handles_left_open(before, kinds, to, "  ");
    fclose(to);
    CHECK(strcmp(said, "  handles left open: Kept 1 (kept_close), Leaked 1 (probe_close)\n") == 0, "each resource left open is named with its count and its closer");
    free(said);
    avra_rc_release(held);
    avra_rc_release(leaked);
    CHECK(!avra_handles_left_open(before, kinds, NULL, ""), "released, the run ends where it began");

    CHECK(child_status(read_after_close) == 2, "a read after a close traps");
    CHECK(child_status(unslotted) == 2, "a handle whose closer the table does not hold traps at its open, naming its closer and resource");

    const char* guard_env = getenv("AVRA_RC_GUARD");
    if (guard_env == NULL) {
        fflush(stderr);
        pid_t pid = fork();
        if (pid == 0) {
            setenv("AVRA_RC_GUARD", "1", 1);
            execl(argv[0], argv[0], "guarded", (char*)NULL);
            _exit(127);
        }
        int st = 0;
        waitpid(pid, &st, 0);
        CHECK(WIFEXITED(st) && WEXITSTATUS(st) == 0, "the guarded leg closes each handle once");
    }

    if (g_fails) {
        fprintf(stderr, "handle_test: %d of %d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("handle_test: %d checks passed\n", g_checks);
    return 0;
}
