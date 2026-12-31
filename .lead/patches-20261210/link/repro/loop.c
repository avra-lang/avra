// loop: <mode> <children> <ms between>: one process forks children one after another while the system's log settings move; how many
// children ended by a signal. Modes: "first" the child asks, its parent never did; "asked" the parent asked once, the child asks again;
// "each" the parent asks before every fork, the child asks again; "kept" the parent asked once and kept the words, the child reads
// those; "none" neither asks.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <sys/wait.h>
static char kept[1024];
static void ask(void) { confstr(_CS_DARWIN_USER_TEMP_DIR, kept, sizeof kept); }
static void* idle(void* u) { for (;;) pause(); return u; }
int main(int n, char** v) {
    const char* m = v[1]; int each = !strcmp(m, "each"), child_asks = each || !strcmp(m, "first") || !strcmp(m, "asked"), ended = 0, sig = 0, first = -1;
    pthread_t t; pthread_create(&t, NULL, idle, NULL);
    if (!strcmp(m, "asked") || !strcmp(m, "kept")) ask();
    for (int i = 0; i < atoi(v[2]); i++) {
        if (each) ask();
        pid_t p = fork();
        if (!p) { alarm(10); if (child_asks) ask(); else if (!strcmp(m, "kept") && !kept[0]) _exit(3); _exit(0); }
        int s; waitpid(p, &s, 0);
        if (WIFSIGNALED(s)) { if (!ended++) first = i; sig = WTERMSIG(s); }
        usleep(atoi(v[3]) * 1000);
    }
    printf("%-6s %d of %s children ended by a signal (%d), the first at %d\n", m, ended, v[2], sig, first);
}
