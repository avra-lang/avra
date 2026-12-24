// WHAT A C TEST WAITS FOR, AND FOR HOW LONG. A verdict rests on the thing itself — the answer, the wake, which of two
// events came first — and never on how long it took: a busy machine is no finding. What never comes is met a bound later,
// far past anything slow, and named.
#ifndef AVRA_TESTS_AWAITED_H
#define AVRA_TESTS_AWAITED_H

#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>
#ifdef __APPLE__
#include <libproc.h>
#endif

// One wait's bound, and a whole test's, which outlasts it, so that the wait that hangs is the one that says so.
enum { HANG_S = 120, HANG_MS = HANG_S * 1000, WHOLE_S = 2 * HANG_S };

#define AWAITED_FN __attribute__((unused)) static

AWAITED_FN int64_t awaited_now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

AWAITED_FN void awaited_nap(void) {
    struct timespec nap = { 0, 1000000 };
    nanosleep(&nap, NULL);
}

// Whether the bound of a wait begun at `began` has passed.
AWAITED_FN int awaited_hung(int64_t began) { return awaited_now() - began > (int64_t)HANG_S * 1000000000; }

__attribute__((unused, noreturn)) static void awaited_never(const char* what) {
    fprintf(stderr, "waited %d s for: %s\n", HANG_S, what);
    _exit(1);
}

// Goes on once `seen` holds, taking a `turn` between two looks.
#define AWAIT_BY(turn, seen, what) \
    do { \
        int64_t began_ = awaited_now(); \
        while (!(seen)) { \
            if (awaited_hung(began_)) awaited_never(what); \
            turn; \
        } \
    } while (0)
#define AWAIT(seen, what) AWAIT_BY(awaited_nap(), seen, what)

static const char* g_awaited = "";
static int g_awaited_s = 0;

AWAITED_FN void awaited_alarm(int sig) {
    char said[256];
    int n = snprintf(said, sizeof said, "waited %d s for: %s\n", g_awaited_s, g_awaited);
    ssize_t w = write(2, said, n < (int)sizeof said ? (size_t)n : sizeof said - 1);
    (void)w;
    raise(sig);
}

// This process ends by SIGALRM `seconds` from here, saying `what` it waited for. A fork carries no alarm: a child says its own.
AWAITED_FN void hang_watched(int seconds, const char* what) {
    g_awaited = what;
    g_awaited_s = seconds;
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = awaited_alarm;
    sa.sa_flags = (int)(SA_RESETHAND | SA_ONSTACK);
    sigemptyset(&sa.sa_mask);
    sigaction(SIGALRM, &sa, NULL);
    alarm((unsigned)seconds);
}

// Whether `pid` sleeps in the kernel: off its core and waiting, never merely kept from one.
AWAITED_FN int asleep(pid_t pid) {
#ifdef __APPLE__
    struct proc_taskinfo t;
    return proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &t, sizeof t) == (int)sizeof t && t.pti_numrunning == 0;
#else
    char path[64], said[512];
    snprintf(path, sizeof path, "/proc/%d/stat", (int)pid);
    FILE* f = fopen(path, "r");
    if (!f) return 0;
    size_t n = fread(said, 1, sizeof said - 1, f);
    fclose(f);
    said[n] = 0;
    const char* named = strrchr(said, ')');
    return named && named[1] == ' ' && named[2] == 'S';
#endif
}

#endif
