/* Which system call the slowest opens wait on, in builders that run beside sweeps: each call inside an open is timed, and
   an open over 4 ms prints its longest calls by name, with the process's own time on a core. */
#include <dirent.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
static int64_t clk(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000000 + t.tv_nsec / 1000; }
enum { OPEN, FLOCK, MMAP, MUNMAP, RENAME, GONE, READDIR, CLOSE, STAT, LINK, WRITE, KINDS };
static const char* kind[] = { "open", "flock", "mmap", "munmap", "rename", "unlink", "readdir", "close", "fstat", "readlink", "write" };
static int64_t spent_us[KINDS], most_us[KINDS], calls_of[KINDS];
#define TIMED(k, type, call) ({ int64_t took_ = clk(); type r_ = call; took_ = clk() - took_; spent_us[k] += took_; calls_of[k]++; if (took_ > most_us[k]) most_us[k] = took_; r_; })
#define open(...) TIMED(OPEN, int, open(__VA_ARGS__))
#define flock(a, b) TIMED(FLOCK, int, flock(a, b))
#define mmap(...) TIMED(MMAP, void*, mmap(__VA_ARGS__))
#define munmap(a, b) TIMED(MUNMAP, int, munmap(a, b))
#define rename(a, b) TIMED(RENAME, int, rename(a, b))
#define unlink(a) TIMED(GONE, int, unlink(a))
#define readdir(a) TIMED(READDIR, struct dirent*, readdir(a))
#define close(a) TIMED(CLOSE, int, close(a))
#define fstat(a, b) TIMED(STAT, int, fstat(a, b))
#define readlink(a, b, c) TIMED(LINK, ssize_t, readlink(a, b, c))
#include SRC
#undef open
#undef flock
#undef mmap
#undef munmap
#undef rename
#undef unlink
#undef readdir
#undef close
#undef fstat
#undef readlink
static int64_t mix(int64_t x) { uint64_t z = (uint64_t)x + 0x9e3779b97f4a7c15u; z = (z ^ z >> 30) * 0xbf58476d1ce4e5b9u; return (int64_t)(z ^ z >> 31); }
static int64_t cpu(void) { struct rusage r; getrusage(RUSAGE_SELF, &r); return (int64_t)(r.ru_utime.tv_sec + r.ru_stime.tv_sec) * 1000000 + r.ru_utime.tv_usec + r.ru_stime.tv_usec; }
int main(int c, char** v) {
    (void)c;
    int64_t until = clk() + atoi(v[2]) * 1000000ll, n = 0, slow = 0, sum = 0;
    static uint8_t b[70000];
    while (clk() < until) {
        memset(spent_us, 0, sizeof spent_us); memset(most_us, 0, sizeof most_us); memset(calls_of, 0, sizeof calls_of);
        int64_t a = clk(), p = cpu();
        Store* s = avra_engine_store_open(v[1]);
        a = clk() - a; p = cpu() - p;
        sum += a;
        if (a > 4000 && ++slow < 14) {
            printf("open %lld us, %lld on a core, %lld scanned:", (long long)a, (long long)p, (long long)s->fresh.used);
            for (int k = 0; k < KINDS; k++) if (spent_us[k] > a / 10) printf(" %s x%lld %lld us (longest %lld)", kind[k], (long long)calls_of[k], (long long)spent_us[k], (long long)most_us[k]);
            printf("\n");
        }
        for (int k = 0; k < 40; k++) { int64_t w = (int64_t)getpid() << 32 | (n * 50 + k); avra_engine_store_put(s, mix(w), mix(w + 1), (uint8_t*)&w, 8, 65536); }
        int64_t w = (int64_t)getpid() << 32 | (n * 50 + 45);
        memcpy(b, &w, 8);
        avra_engine_store_put(s, mix(w), mix(w + 1), b, sizeof b, 65536);
        avra_engine_store_close(s);
        n++;
    }
    printf("%lld opens, mean %lld us, %lld over 4 ms\n", (long long)n, (long long)(sum / n), (long long)slow);
    return 0;
}
