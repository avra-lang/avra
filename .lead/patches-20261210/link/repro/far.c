// far: a child of a process of two threads looks up a far name first; the parent before it: nothing, localhost, a number, the far name, getpwuid, confstr. <before> <threads> <depth>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <pthread.h>
#include <netdb.h>
#include <pwd.h>
#include <sys/wait.h>
static void look(const char* n, int f) { struct addrinfo h = {.ai_flags = f}, *o; if (!getaddrinfo(n, "80", &h, &o)) freeaddrinfo(o); }
static void* idle(void* u) { for (;;) pause(); return u; }
static char b[1024];
int main(int n, char** v) {
    int before = atoi(v[1]), depth = atoi(v[3]);
    if (atoi(v[2])) { pthread_t t; pthread_create(&t, NULL, idle, NULL); }
    if (before == 1) look("localhost", 0); if (before == 2) look("127.0.0.1", AI_NUMERICHOST); if (before == 3) look("example.com", 0);
    if (before == 4) getpwuid(getuid()); if (before == 5) confstr(_CS_DARWIN_USER_DIR, b, sizeof b); if (before == 6) look("no-such-name.invalid", 0);
    int s = 0; pid_t p = fork();
    if (!p) {
        if (depth == 2) { p = fork(); if (p) { waitpid(p, &s, 0); _exit(WIFSIGNALED(s) ? WTERMSIG(s) : 0); } }
        alarm(10); look("example.org", 0); _exit(0);
    }
    waitpid(p, &s, 0);
    static const char* words[] = {"nothing", "localhost", "a number", "a far name", "getpwuid", "confstr", "a name that is not"};
    printf("before: %-20s threads %s, depth %d: %s %d\n", words[before], v[2], depth, WIFSIGNALED(s) ? "ended by signal" : "ended", WIFSIGNALED(s) ? WTERMSIG(s) : WEXITSTATUS(s));
}
