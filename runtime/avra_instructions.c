// THE INSTRUCTIONS A PROCESS RAN. Darwin counts them by process and keeps no sum for the children, so a child's are
// read after it ended and before it is reaped: none can be asked for later.
#include "avra_instructions.h"
#include <errno.h>
#ifndef __wasm__
#include <sys/wait.h>
#endif
#ifdef __APPLE__
#include <TargetConditionals.h>
#if TARGET_OS_OSX
#define AVRA_COUNTS_INSTRUCTIONS
#include <libproc.h>
#include <sys/resource.h>
#include <unistd.h>
#endif
#endif

static _Atomic int64_t g_children = 0;

int64_t avra_instructions_of_children(void) { return g_children; }
void avra_instructions_joined(int64_t children) { g_children += children; }
void avra_instructions_forked(void) { g_children = 0; }

#ifdef AVRA_COUNTS_INSTRUCTIONS
static int64_t run_by(pid_t pid) {
    struct rusage_info_v4 u;
    return proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t*)&u) == 0 ? (int64_t)u.ri_instructions : -1;
}

// Whether `pid` has ended, counted if so, and left to be reaped; one that is no child is told by `waitpid`.
static int counted(pid_t pid, int options) {
    siginfo_t ended = {0};
    while (waitid(P_PID, (id_t)pid, &ended, WEXITED | WNOWAIT | (options & WNOHANG)) < 0) {
        if (errno != EINTR) return 1;
    }
    if (ended.si_pid != pid) return 0;
    int64_t n = run_by(pid);
    if (n > 0) g_children += n;
    return 1;
}

int64_t avra_instructions_run(void) {
    int64_t own = run_by(getpid());
    return own < 0 ? -1 : own + g_children;
}
#else
int64_t avra_instructions_run(void) { return -1; }
#endif

#ifndef __wasm__
pid_t avra_reaped(pid_t pid, int* status, int options) {
#ifdef AVRA_COUNTS_INSTRUCTIONS
    if (!counted(pid, options)) return 0;
#endif
    pid_t got;
    while ((got = waitpid(pid, status, options)) < 0 && errno == EINTR) {}
    return got;
}
#endif
