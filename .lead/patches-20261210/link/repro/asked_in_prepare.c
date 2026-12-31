#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include <spawn.h>
#include <pthread.h>
#include <execinfo.h>
#include <signal.h>
#include <sys/wait.h>
extern char** environ;
static int asked, ran;
static void ask(void) { char b[1024]; confstr(_CS_DARWIN_USER_DIR, b, sizeof b); }
static void prepare(void) { ran++; ask(); asked++; }
static void died(int s) { void* at[30]; backtrace_symbols_fd(at, backtrace(at, 30), 2); _exit(99); }
int main(int n, char** v) {
    if (v[1][0] == 't') { for (int i = 0; i < 3; i++) { unsigned long long a = clock_gettime_nsec_np(CLOCK_UPTIME_RAW); ask(); printf("ask %d: %llu us\n", i, (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - a) / 1000); } return 0; }
    signal(SIGSEGV, died); signal(SIGBUS, died); signal(SIGILL, died); signal(SIGTRAP, died); signal(SIGABRT, died);
    if (v[1][0] == 'a') ask();          // asked first, before the handler stands
    pthread_atfork(prepare, NULL, NULL);
    if (v[1][0] == 's') { char* w[] = {"true", NULL}; pid_t p; posix_spawnp(&p, "true", NULL, NULL, w, environ); waitpid(p, NULL, 0); printf("posix_spawn: handler ran %d times\n", ran); return 0; }
    pid_t p = fork();
    if (!p) { ask(); _exit(0); }
    int s; waitpid(p, &s, 0); printf("%s: the parent lives, handler ran %d; child %s %d\n", v[1], ran, WIFSIGNALED(s) ? "signal" : "exit", WIFSIGNALED(s) ? WTERMSIG(s) : WEXITSTATUS(s));
}
