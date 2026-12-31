// parents: <mode> <parents> <children each> [logs]: many parents one after another, each forking its children while the system's log
// settings move; how many parents lost a child to a signal. Modes as in loop.c; with `logs` each parent has asked the log before it forks.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <os/log.h>
#include <sys/wait.h>
static char kept[1024];
static void ask(void) { confstr(_CS_DARWIN_USER_TEMP_DIR, kept, sizeof kept); }
static void* idle(void* u) { for (;;) pause(); return u; }
static int is(const char* a, const char* b) { return !strcmp(a, b); }
int main(int n, char** v) {
    const char* m = v[1];
    if (is(v[2], "one")) {
        int each = is(m, "each"), child = each || is(m, "first") || is(m, "asked"), ended = 0;
        pthread_t t; pthread_create(&t, NULL, idle, NULL);
        if (n > 4) os_log_type_enabled(OS_LOG_DEFAULT, OS_LOG_TYPE_DEBUG);
        if (is(m, "asked") || is(m, "kept")) ask();
        for (int i = 0; i < atoi(v[3]); i++) {
            usleep(60000);
            if (each) ask();
            pid_t p = fork();
            if (!p) { alarm(10); if (child) ask(); _exit(0); }
            int s; waitpid(p, &s, 0);
            if (WIFSIGNALED(s)) ended++;
        }
        return ended;
    }
    int bad = 0, kids = 0, dead = 0;
    for (int i = 0; i < atoi(v[2]); i++) {
        pid_t p = fork();
        if (!p) { execl(v[0], v[0], m, "one", v[3], n > 4 ? v[4] : NULL, NULL); _exit(99); }
        int s; waitpid(p, &s, 0);
        if (!WIFEXITED(s) || WEXITSTATUS(s) == 99) dead++; else if (WEXITSTATUS(s)) { bad++; kids += WEXITSTATUS(s); }
    }
    printf("%-6s%-5s %d of %s parents lost children (%d of %d children); %d parents ended themselves\n", m, n > 4 ? " logs" : "", bad, v[2], kids, atoi(v[2]) * atoi(v[3]), dead);
}
