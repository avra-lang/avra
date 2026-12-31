// A child ends with the program that began it from the moment it runs: a signal that lands after the system started it and before
// it is written down ends both. The start here is the test's own: the system's, then the signal, then a rest that any gap would
// show in. The signal reaches the thread that starts the child, or another; the program had begun no child before.
#include <errno.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <spawn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>
int64_t avra_proc_stage(void);
int64_t avra_proc_word(int64_t token, const char* word);
int64_t avra_proc_spawn(int64_t token, const char* file, const char* cwd, int64_t flags, int64_t from_h);

enum { NULL_IN = 0x10, INHERIT_OUT = 0x100, NULL_ERR = 0x40, OWN_GROUP = 0x400, INHERIT_ENV = 0x2000 };

static int g_sig, g_from_another;

static void* told(void* none) { raise(g_sig); return none; }

int posix_spawn(pid_t* pid, const char* file, const posix_spawn_file_actions_t* fa, const posix_spawnattr_t* at, char* const argv[], char* const envp[]) {
    int rc = posix_spawnp(pid, file, fa, at, argv, envp);
    pthread_t t;
    if (!g_from_another) raise(g_sig);
    else if (pthread_create(&t, NULL, told, NULL) == 0) pthread_join(t, NULL);
    // LICENSED waits_law: the rest is the gap under test, and nothing is judged by how long it lasts
    usleep(50000);
    return rc;
}

// Whether a program told `sig` in the middle of its first start ends by it, and its child with it: the child holds the pipe
// open as long as it runs.
static int both_end(int sig, int from_another) {
    int held[2];
    if (pipe(held) != 0) return 0;
    fflush(NULL);
    pid_t program = fork();
    if (program == 0) {
        g_sig = sig;
        g_from_another = from_another;
        dup2(held[1], 1);
        close(held[0]);
        close(held[1]);
        int64_t token = avra_proc_stage();
        avra_proc_word(token, "20");
        avra_proc_spawn(token, "/bin/sleep", "", NULL_IN | INHERIT_OUT | NULL_ERR | OWN_GROUP | INHERIT_ENV, -1);
        _exit(3);
    }
    close(held[1]);
    int status = 0;
    while (waitpid(program, &status, 0) < 0 && errno == EINTR) {}
    struct pollfd end = { held[0], POLLIN, 0 };
    int gone = poll(&end, 1, 5000) == 1;
    close(held[0]);
    int by_it = WIFSIGNALED(status) && WTERMSIG(status) == sig;
    if (!gone || !by_it) printf("  signal %d%s: %s, its child %s\n", sig, from_another ? " to another thread" : "", by_it ? "ended by it" : "not ended by it", gone ? "ended" : "runs on");
    return gone && by_it;
}

int main(void) {
    int sigs[] = { SIGHUP, SIGINT, SIGQUIT, SIGTERM }, clean = 1;
    for (int i = 0; i < 4; i++) {
        signal(sigs[i], SIG_DFL);
        for (int another = 0; another < 2; another++) clean &= both_end(sigs[i], another);
    }
    printf("ends_as_it_starts_test: %s — a child ends with its program, told in the middle of the start\n", clean ? "passed" : "FAILED");
    return clean ? 0 : 1;
}
