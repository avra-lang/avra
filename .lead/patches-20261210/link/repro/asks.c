// asks: each call our forked children reach, asked by a child of a process that did (1) or did not (0) ask it first; how each child ended.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <pwd.h>
#include <grp.h>
#include <time.h>
#include <locale.h>
#include <dlfcn.h>
#include <netdb.h>
#include <limits.h>
#include <spawn.h>
#include <sys/wait.h>
#include <execinfo.h>
#include <os/log.h>
extern char** environ;
static char b[4096];
static void a_confstr(void) { confstr(_CS_DARWIN_USER_DIR, b, sizeof b); }
static void a_temp(void) { confstr(_CS_DARWIN_USER_TEMP_DIR, b, sizeof b); }
static void a_name(void) { struct addrinfo* o; if (!getaddrinfo("localhost", "80", NULL, &o)) freeaddrinfo(o); }
static void a_far(void) { struct addrinfo* o; if (!getaddrinfo("example.com", "80", NULL, &o)) freeaddrinfo(o); }
static void a_number(void) { struct addrinfo h = {.ai_flags = AI_NUMERICHOST}, *o; if (!getaddrinfo("127.0.0.1", "80", &h, &o)) freeaddrinfo(o); }
static void a_user(void) { getpwuid(getuid()); }
static void a_zone(void) { time_t t = 1; struct tm m; localtime_r(&t, &m); }
static void a_locale(void) { setlocale(LC_ALL, ""); }
static void a_load(void) { dlopen("/usr/lib/libsqlite3.dylib", RTLD_NOW | RTLD_LOCAL); }
static void a_random(void) { arc4random_buf(b, 16); }
static void a_mkstemp(void) { char p[] = "/tmp/asksXXXXXX"; int f = mkstemp(p); unlink(p); close(f); }
static void a_trace(void) { void* at[8]; backtrace_symbols(at, backtrace(at, 8)); }
static void a_spawn(void) { char* v[] = {"true", NULL}; pid_t p; if (!posix_spawnp(&p, "true", NULL, NULL, v, environ)) waitpid(p, NULL, 0); }
static void a_log(void) { os_log_debug(OS_LOG_DEFAULT, "asked"); }
static const struct { const char* name; void (*ask)(void); } asks[] = {
    {"confstr user dir", a_confstr}, {"confstr temp dir", a_temp}, {"getaddrinfo localhost", a_name}, {"getaddrinfo a far name", a_far},
    {"getaddrinfo a number", a_number}, {"getpwuid", a_user}, {"localtime_r", a_zone}, {"setlocale", a_locale}, {"dlopen", a_load},
    {"arc4random_buf", a_random}, {"mkstemp", a_mkstemp}, {"backtrace", a_trace}, {"posix_spawnp", a_spawn}, {"os_log", a_log}};
static void* idle(void* u) { for (;;) pause(); return u; }
int main(int n, char** v) {
    if (n == 3) {  // one ask, in a process that asked nothing else
        int i = atoi(v[1]), first = atoi(v[2]);
        pthread_t t; pthread_create(&t, NULL, idle, NULL);
        if (first) asks[i].ask();
        pid_t p = fork();
        if (!p) { alarm(8); asks[i].ask(); _exit(0); }
        int s; waitpid(p, &s, 0);
        return WIFSIGNALED(s) ? WTERMSIG(s) : 0;
    }
    if (n == 4) {  // the same, forked `v[3]` seconds after this process wrote to the log itself
        int i = atoi(v[1]); pthread_t t; pthread_create(&t, NULL, idle, NULL);
        if (atoi(v[2])) os_log_debug(OS_LOG_DEFAULT, "before");
        sleep(atoi(v[3]));
        pid_t p = fork();
        if (!p) { alarm(8); asks[i].ask(); _exit(0); }
        int s; waitpid(p, &s, 0);
        printf("%s, forked %s s on, the parent %s: %s %d\n", asks[i].name, v[3], atoi(v[2]) ? "had logged" : "never logged", WIFSIGNALED(s) ? "ended by signal" : "lived", WIFSIGNALED(s) ? WTERMSIG(s) : 0);
        return 0;
    }
    int turns = n > 1 ? atoi(v[1]) : 5;
    for (int i = 0; i < (int)(sizeof asks / sizeof *asks); i++) {
        printf("%-24s", asks[i].name);
        for (int first = 0; first < 2; first++) {
            int bad = 0, sig = 0;
            for (int k = 0; k < turns; k++) {
                char c[600]; snprintf(c, sizeof c, "%s %d %d", v[0], i, first);
                int s = system(c), e = WIFEXITED(s) ? WEXITSTATUS(s) : WTERMSIG(s);
                if (e) bad++, sig = e;
            }
            printf("  %s: %d of %d ended%s%d", first ? "asked before" : "child first", bad, turns, bad ? " by signal " : " ", sig);
        }
        printf("\n"); fflush(stdout);
    }
}
