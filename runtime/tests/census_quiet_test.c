// WHAT RUNS UNDER THE MARK MOVES NO COUNT, AND A QUIET BOX'S BYTES, PEAK AND DEATH ARE NEVER THE
// RUN'S. Built over a census runtime (-DAVRA_CENSUS), the same work runs in four children: PLAIN, the
// work alone; UNDER, the work and a list whose whole life runs under the mark; QUIET, the work and a
// large list made under the mark, then written, read, retained, released and freed with the mark
// closed; LOUD, the same extra life with no mark. UNDER reports what PLAIN does, every line. QUIET's
// bytes, peak and deaths read as PLAIN's, while its counts — the ops run with the mark closed — do
// not: a count is gated by the mark's depth alone. LOUD differs in both, which proves each
// comparison can fail.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/wait.h>

#include "../avra_runtime.h"

void* avra_array_new(void);
void avra_array_push(void* arr, int64_t v);
int64_t avra_array_get(void* arr, int64_t i);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "census_quiet_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

#define EXTRA_CELLS 600000

static void work(void) {
    void* xs = avra_array_new();
    int64_t sum = 0;
    for (int64_t i = 0; i < 1000; i++) avra_array_push(xs, i);
    for (int64_t i = 0; i < 1000; i++) sum += avra_array_get(xs, i);
    avra_rc_release(xs);
    if (sum != 499500) exit(4);
}

// The extra life, run whole under the mark.
static void under(void) {
    avra_census_quiet(1);
    void* q = avra_array_new();
    for (int64_t i = 0; i < EXTRA_CELLS; i++) avra_array_push(q, i);
    avra_rc_retain(q);
    avra_rc_release(q);
    avra_rc_release(q);
    avra_census_quiet(0);
}

// The extra life: a list made under the mark when `marked`, its whole life after with the mark closed.
static void extra(int marked) {
    if (marked) avra_census_quiet(1);
    void* q = avra_array_new();
    if (marked) avra_census_quiet(0);
    for (int64_t i = 0; i < EXTRA_CELLS; i++) avra_array_push(q, i);
    int64_t sum = 0;
    for (int64_t i = 0; i < EXTRA_CELLS; i += 1000) sum += avra_array_get(q, i);
    avra_rc_retain(q);
    avra_rc_release(q);
    // a plain box's life entirely under the mark counts nothing either
    if (marked) avra_census_quiet(1);
    void* p = avra_array_new();
    avra_array_push(p, sum);
    avra_rc_retain(p);
    avra_rc_release(p);
    avra_rc_release(p);
    if (marked) avra_census_quiet(0);
    avra_rc_release(q);
}

// A line of the counts (`counts` 1) or of the bytes, peak and deaths (`counts` 0).
static int counted_line(const char* line, int counts) {
    static const char* tallies[] = {"rc:", "alloc:", "once:", "size:"};
    static const char* held[] = {"mem: peak", "mem:   ", "death", "deadlist", "cascade"};
    const char** kept = counts ? tallies : held;
    size_t n = counts ? sizeof tallies / sizeof tallies[0] : sizeof held / sizeof held[0];
    for (size_t k = 0; k < n; k++)
        if (strncmp(line, kept[k], strlen(kept[k])) == 0) return 1;
    return 0;
}

// What a child running `mode` reported, its count lines (`counts` 1) or its byte lines alone; NULL
// where it did not run clean.
static char* reported(const char* self, const char* mode, int counts) {
    int fds[2];
    if (pipe(fds) != 0) return NULL;
    pid_t pid = fork();
    if (pid == 0) {
        dup2(fds[1], STDERR_FILENO);
        close(fds[0]);
        close(fds[1]);
        setenv("AVRA_MEM_STATS", "1", 1);
        setenv("AVRA_CENSUS_DEATHS", "1", 1);
        unsetenv("AVRA_CENSUS_SITES");
        execl(self, self, mode, (char*)NULL);
        _exit(127);
    }
    close(fds[1]);
    FILE* in = fdopen(fds[0], "r");
    size_t cap = 1 << 16, len = 0;
    char* out = malloc(cap);
    char line[512];
    out[0] = '\0';
    while (fgets(line, sizeof line, in)) {
        if (!counted_line(line, counts)) continue;
        size_t n = strlen(line);
        if (len + n + 1 > cap) { cap *= 2; out = realloc(out, cap); }
        memcpy(out + len, line, n + 1);
        len += n;
    }
    fclose(in);
    int status = 0;
    waitpid(pid, &status, 0);
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) { free(out); return NULL; }
    return out;
}

static int has(const char* report, const char* text) { return report && strstr(report, text) != NULL; }

int main(int argc, char** argv) {
    if (argc == 2) {
        work();
        if (strcmp(argv[1], "under") == 0) under();
        if (strcmp(argv[1], "quiet") == 0) extra(1);
        if (strcmp(argv[1], "loud") == 0) extra(0);
        return 0;
    }
    char* plain = reported(argv[0], "plain", 1);
    char* plain_held = reported(argv[0], "plain", 0);
    char* under_counts = reported(argv[0], "under", 1);
    char* under_held = reported(argv[0], "under", 0);
    char* quiet = reported(argv[0], "quiet", 1);
    char* quiet_held = reported(argv[0], "quiet", 0);
    char* loud = reported(argv[0], "loud", 1);
    char* loud_held = reported(argv[0], "loud", 0);
    CHECK(plain && under_counts && quiet && loud && plain_held && under_held && quiet_held && loud_held, "every child ran clean");
    CHECK(has(plain, "rc: ") && has(plain_held, "mem: peak ") && has(plain_held, "death: "), "the census reported its counts, peak and deaths");
    CHECK(plain && under_counts && strcmp(plain, under_counts) == 0, "a life run under the mark moved no count");
    CHECK(plain_held && under_held && strcmp(plain_held, under_held) == 0, "a life run under the mark moved no peak and no death");
    CHECK(plain_held && quiet_held && strcmp(plain_held, quiet_held) == 0, "a quiet box's life after its mark moved no peak and no death");
    CHECK(plain && quiet && strcmp(plain, quiet) != 0, "the ops a quiet box ran after its mark closed were counted");
    CHECK(plain && loud && strcmp(plain, loud) != 0, "the same life unmarked moved the counts");
    CHECK(loud_held && !has(loud_held, "mem: peak 0 MB"), "the same life unmarked moved the peak");
    if (plain_held && quiet_held && strcmp(plain_held, quiet_held) != 0) fprintf(stderr, "--- plain\n%s--- quiet\n%s", plain_held, quiet_held);
    if (g_fails) return 1;
    printf("census_quiet_test: %d checks passed\n", g_checks);
    return 0;
}
