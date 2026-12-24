// A QUIET BOX'S LIFE MOVES NO COUNT AND NO PEAK. Built over a census runtime (-DAVRA_CENSUS), the
// same work runs in three children: PLAIN, the work alone; QUIET, the work and a large list made
// under the mark, then written, read, retained, released and freed with the mark closed; LOUD, the
// same extra life with no mark. Every count and peak the census reports must read the same in PLAIN
// and QUIET, and must differ in LOUD, which proves the comparison can fail.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/wait.h>

#include "../../avra_runtime.h"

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

static int counted_line(const char* line) {
    static const char* kept[] = {"rc:", "alloc:", "once:", "mem: peak", "mem:   ", "death", "deadlist", "cascade", "size:"};
    for (size_t k = 0; k < sizeof kept / sizeof kept[0]; k++)
        if (strncmp(line, kept[k], strlen(kept[k])) == 0) return 1;
    return 0;
}

// What a child running `mode` reported, its counted lines alone; NULL where it did not run clean.
static char* reported(const char* self, const char* mode) {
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
        if (!counted_line(line)) continue;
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
        if (strcmp(argv[1], "quiet") == 0) extra(1);
        if (strcmp(argv[1], "loud") == 0) extra(0);
        return 0;
    }
    char* plain = reported(argv[0], "plain");
    char* quiet = reported(argv[0], "quiet");
    char* loud = reported(argv[0], "loud");
    CHECK(plain && quiet && loud, "every child ran clean");
    CHECK(has(plain, "rc: ") && has(plain, "mem: peak ") && has(plain, "death: "), "the census reported its counts, peak and deaths");
    CHECK(plain && quiet && strcmp(plain, quiet) == 0, "a quiet box's life moved no count and no peak");
    CHECK(plain && loud && strcmp(plain, loud) != 0, "the same life unmarked moved the counts");
    CHECK(loud && !has(loud, "mem: peak 0 MB"), "the same life unmarked moved the peak");
    if (plain && quiet && strcmp(plain, quiet) != 0) fprintf(stderr, "--- plain\n%s--- quiet\n%s", plain, quiet);
    if (g_fails) return 1;
    printf("census_quiet_test: %d checks passed\n", g_checks);
    return 0;
}
