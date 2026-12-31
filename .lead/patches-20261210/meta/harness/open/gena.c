/* Attacks on a store's generations. Every link, rename, unlink and symlink the store makes is counted, and a process may
   be told to die at any of them. */
#include <unistd.h>
#include <stdio.h>
#include <sys/wait.h>
#include <signal.h>
static long calls, die_at = -1, stop_at = -1;
static void step(void) { calls++; if (calls == die_at) _exit(9); if (calls == stop_at) raise(SIGSTOP); }
static int h_link(const char* a, const char* b) { step(); return link(a, b); }
static int h_rename(const char* a, const char* b) { step(); return rename(a, b); }
static int h_unlink(const char* a) { step(); return unlink(a); }
static int h_symlink(const char* a, const char* b) { step(); return symlink(a, b); }
static ssize_t h_readlink(const char* a, char* b, size_t n) { step(); return readlink(a, b, n); }
static ssize_t h_write(int fd, const void* b, size_t n) { step(); return write(fd, b, n); }
#define link h_link
#define rename h_rename
#define unlink h_unlink
#define symlink h_symlink
#define readlink h_readlink
#define write h_write
#include SRC
#undef link
#undef rename
#undef unlink
#undef symlink
#undef readlink
#undef write
#define main old_main
#include "attg.c"
#undef main

static void bigput(Store* s, int64_t k) {
    static uint8_t b[70000];
    memset(b, (int)(k & 255), sizeof b);
    memcpy(b, &k, 8);
    avra_engine_store_put(s, mix(k), mix(k + 1), b, sizeof b, 65536);
}
static int bighas(Store* s, int64_t k) {
    const uint8_t* b = avra_engine_store_got(s, mix(k), mix(k + 1));
    int r = b && *(const int64_t*)b == k && b[69999] == (k & 255);
    if (b) munmap((void*)b, 70000);
    return r;
}
static int sweep(Store* s, int64_t from, int64_t to) {
    if (!avra_engine_store_sweeping(s)) return 0;
    for (;;) {
        for (int64_t k = from; k < to; k++) avra_engine_store_kept_anew(s, mix(k), mix(k + 1));
        int64_t r = avra_engine_store_swept(s);
        if (r == SWEPT) return 1;
        if (r != MOVED) return (int)-r - 10;
    }
}
static int isdir(int g) { char p[1100]; snprintf(p, sizeof p, "%s/g%d", D, g); return access(p, F_OK) == 0; }
static void setup(const char* B, const char* w) {
    fresh_dir(B, w);
    mkdir(D, 0755);
    for (int g = 0; g < 6; g++) {
        Store* s = avra_engine_store_open(D);
        for (int k = 0; k < 200; k++) put(s, g * 200 + k);
        bigput(s, 5000 + g);
        avra_engine_store_close(s);
    }
}
static int holds(Store* s, int64_t from, int64_t to) { int r = 1; for (int64_t k = from; k < to; k++) r &= has(s, k); return r; }
static int bigs(Store* s, int64_t from, int64_t to) { int r = 1; for (int64_t k = from; k < to; k++) r &= bighas(s, k); return r; }

/* A sweep beside a live writer, killed at each step it takes: all stands, and the next opens and sweep go on. */
static int killed(const char* B, int from, int every) {
    int n = 0, wrong = 0;
    for (int at = from;; at += every) {
        setup(B, "kill");
        Store* w = avra_engine_store_open(D);
        for (int k = 9000; k < 9050; k++) put(w, k);
        bigput(w, 6000);
        pid_t p = fork();
        if (!p) { Store* s = avra_engine_store_open(D); calls = 0; die_at = at; sweep(s, 100, 1200); _exit(0); }
        bigput(w, 6001);
        for (int k = 9050; k < 9060; k++) put(w, k);
        int st;
        waitpid(p, &st, 0);
        bigput(w, 6002);
        int r = 1;
        for (int q = 0; q < 2; q++) {
            Store* o = avra_engine_store_open(D);
            r &= holds(o, 100, 1200) && holds(o, 9000, 9060) && bigs(o, 6000, 6003) && !avra_engine_store_files_lost(o);
            avra_engine_store_close(o);
        }
        r &= holds(w, 9000, 9060);
        avra_engine_store_close(w);
        Store* s = avra_engine_store_open(D);
        int swept = sweep(s, 100, 1200), dirs = 0;
        r &= holds(s, 100, 1200);
        for (int g = 1; g < 9; g++) dirs += isdir(g);
        avra_engine_store_close(s);
        if (!r || swept != 1 || dirs != 1) { wrong++; printf("      killed at step %d: wrong (held %d, swept %d, %d generations)\n", at, r, swept, dirs); }
        n++;
        if (WIFEXITED(st) && WEXITSTATUS(st) == 0) { printf("killed at %d steps to the end, %d: %d wrong\n", n - 1, at, wrong); break; }
    }
    return wrong != 0;
}

/* A writer held still at each step it takes while a whole sweep runs, then a sweep held still at each of its own while
   writers run whole: every blob a writer said it kept is found by the open after. */
static void write_some(Store* s, int64_t k) { put(s, k); bigput(s, k + 1); put(s, k + 2); bigput(s, k + 3); }
static int wrote_some(Store* s, int64_t k) { return has(s, k) && bighas(s, k + 1) && has(s, k + 2) && bighas(s, k + 3); }

static int held_still(const char* B) {
    int wrong = 0, ended[2] = { 0, 0 };
    for (int who = 0; who < 2; who++) for (int at = 1; at < 400 && !ended[who]; at++) {
        setup(B, "still");
        Store* w = avra_engine_store_open(D);
        write_some(w, 9000);
        int st;
        pid_t p = fork();
        if (!p) {
            /* The writer opens before the sweep, and so writes in the generation it lets go of. */
            Store* s = avra_engine_store_open(D);
            calls = 0;
            stop_at = at;
            if (who) _exit(sweep(s, 0, 7200) != 1);
            write_some(s, 7000);
            write_some(s, 7100);
            _exit(0);
        }
        waitpid(p, &st, WUNTRACED);
        int stopped = WIFSTOPPED(st);
        if (!stopped) ended[who] = at - 1;
        if (who) {
            write_some(w, 7000);
            Store* l = avra_engine_store_open(D);
            write_some(l, 7100);
            avra_engine_store_close(l);
        } else for (int k = 0; k < 2; k++) {
            Store* s = avra_engine_store_open(D);
            if (sweep(s, 0, 1200) != 1) printf("      at %d no sweep\n", at);
            avra_engine_store_close(s);
        }
        if (stopped) { kill(p, SIGCONT); waitpid(p, &st, 0); }
        Store* x = avra_engine_store_open(D);
        int r = !stopped || st == 0 && wrote_some(x, 7000) && wrote_some(x, 7100) && wrote_some(x, 9000) && holds(x, 0, 1200) && !avra_engine_store_files_lost(x);
        if (!r) { wrong++; printf("      %s held at %d: wrong (ended %d, the writes %d %d %d, lost %lld)\n", who ? "sweep" : "writer", at, st, wrote_some(x, 7000), wrote_some(x, 7100), wrote_some(x, 9000), (long long)avra_engine_store_files_lost(x)); }
        avra_engine_store_close(x);
        avra_engine_store_close(w);
    }
    printf("a writer held at each of %d steps, a sweep at each of %d: %d wrong\n", ended[0], ended[1], wrong);
    return wrong != 0 || !ended[0] || !ended[1];
}

/* One builder: opens, writes, places, closes, then must find all it wrote these last rounds. */
static int builder(int p, int64_t until) {
    srandom((unsigned)p + 1);
    int64_t r = 0, miss = 0, gone = 0, slow = 0;
    while (now_us() < until) {
        int64_t b = (p + 1) * 1000000ll + r * 100, t = now_us();
        Store* s = avra_engine_store_open(D);
        t = now_us() - t;
        if (t > slow) slow = t;
        for (int k = 0; k < 40; k++) put(s, b + k);
        bigput(s, b + 50);
        if (random() % 3 == 0) usleep((unsigned)(random() % 3000));
        bigput(s, b + 51);
        char f[1200];
        int64_t placed = avra_engine_store_placed(s, mix(b + 1), mix(b + 2));
        blob_path(s, mix(b + 1), mix(b + 2), f, sizeof f);
        usleep((unsigned)(random() % 2000));
        gone += placed != 0 || access(f, F_OK) != 0;
        avra_engine_store_close(s);
        s = avra_engine_store_open(D);
        for (int64_t q = r > 4 ? r - 4 : 0; q <= r; q++) {
            int64_t x = (p + 1) * 1000000ll + q * 100;
            miss += !holds(s, x, x + 40) + !bighas(s, x + 50) + !bighas(s, x + 51);
        }
        miss += avra_engine_store_files_lost(s);
        avra_engine_store_close(s);
        r++;
    }
    printf("builder %d: %lld rounds, lost %lld, placed files gone %lld, slowest open %lld us\n", p, (long long)r, (long long)miss, (long long)gone, (long long)slow);
    fflush(stdout);
    return miss || gone;
}

/* Sweeps without rest, keeping each builder's last 30 rounds. */
static int sweeper(int procs, int64_t until) {
    int64_t n = 0, not = 0, went = 0, longest = 0;
    while (now_us() < until) {
        Store* s = avra_engine_store_open(D);
        int64_t t = now_us(), res = STANDS;
        if (avra_engine_store_sweeping(s)) do {
            for (int p = 0; p < procs; p++) {
                int64_t at = (p + 1) * 1000000ll, hi = 0;
                Slot v;
                for (int64_t q = 0; q < 9000; q++) if (found(s, mix(at + q * 100), mix(at + q * 100 + 1), &v)) hi = q;
                for (int64_t q = hi > 30 ? hi - 30 : 0; q <= hi + 1; q++)
                    for (int k = 0; k < 52; k++) avra_engine_store_kept_anew(s, mix(at + q * 100 + k), mix(at + q * 100 + k + 1));
            }
            res = avra_engine_store_swept(s);
        } while (res == MOVED);
        if (res == SWEPT) { n++; went += avra_engine_store_went(s); } else not++;
        t = now_us() - t;
        if (t > longest) longest = t;
        avra_engine_store_close(s);
    }
    printf("sweeps %lld, not %lld, files gone %lld, longest %lld us\n", (long long)n, (long long)not, (long long)went, (long long)longest);
    fflush(stdout);
    return n == 0;
}

static int raced(const char* B, int procs, int sweepers, int secs) {
    fresh_dir(B, "race");
    mkdir(D, 0755);
    int64_t until = now_us() + secs * 1000000ll;
    for (int p = 0; p < procs; p++) if (!fork()) _exit(builder(p, until));
    for (int p = 0; p < sweepers; p++) if (!fork()) _exit(sweeper(procs, until));
    int st, w = 0;
    while (wait(&st) > 0) w += st != 0;
    int dirs = 0;
    for (int g = 1; g < 100000; g++) dirs += isdir(g);
    printf("race: %d processes wrong, %d generations stand\n", w, dirs);
    return w != 0;
}

/* The store in `D` put back as one from before generations lies. */
static void made_old(void) {
    const char* parts[] = { "segments", "tiers", "blobs", "standing" };
    char a[1200], b[1200];
    for (int i = 0; i < 4; i++) {
        snprintf(a, sizeof a, "%s/g1/%s", D, parts[i]);
        snprintf(b, sizeof b, "%s/%s", D, parts[i]);
        if (rename(a, b)) printf("      could not move %s\n", parts[i]);
    }
    snprintf(a, sizeof a, "%s/current", D);
    unlink(a);
    snprintf(a, sizeof a, "%s/g1", D);
    rmdir(a);
}

/* The first swap over an old store killed at each step: the next open finds all. */
static int first_killed(const char* B) {
    int wrong = 0;
    for (int at = 1;; at++) {
        setup(B, "first");
        made_old();
        pid_t p = fork();
        if (!p) { Store* s = avra_engine_store_open(D); calls = 0; die_at = at; sweep(s, 0, 5006); _exit(0); }
        int st;
        waitpid(p, &st, 0);
        Store* x = avra_engine_store_open(D);
        int r = holds(x, 0, 1200) && bigs(x, 5000, 5006);
        put(x, 1200);
        int q = sweep(x, 0, 5006);
        r &= q == 1 && holds(x, 0, 1201);
        avra_engine_store_close(x);
        if (!r) { wrong++; printf("      first swap killed at %d: wrong (swept %d)\n", at, q); }
        if (WIFEXITED(st) && WEXITSTATUS(st) == 0) { printf("the first swap killed at each of %d steps: %d wrong\n", at - 1, wrong); return wrong != 0 || at < 4; }
    }
}

static int one_by_one(const char* B) {
    char f[1200], a[1200];
    setup(B, "gen");
    Store* r = avra_engine_store_open(D);
    ok("a new store stands in its first generation", r->generation == 1 && isdir(1));
    avra_engine_store_placed(r, mix(150), mix(151));
    blob_path(r, mix(150), mix(151), f, sizeof f);
    Store* w = avra_engine_store_open(D);
    for (int k = 9000; k < 9010; k++) put(w, k);
    bigput(w, 6000);
    Store* s = avra_engine_store_open(D);
    ok("a sweep ends beside stores that stand", sweep(s, 1000, 1200) == 1 && s->generation == 2);
    ok("the one before stands while a reader does", isdir(1) && access(f, F_OK) == 0 && has(r, 3));
    bigput(w, 6001);
    put(w, 9011);
    Store* n = avra_engine_store_open(D);
    ok("what it kept stands", holds(n, 1000, 1200));
    ok("what it did not is gone", !has(n, 3) && !bighas(n, 5000));
    ok("a writer of the one before writes in both", has(n, 9011) && has(n, 9000) && bigs(n, 6000, 6002));
    ok("no file lost, none stray", !avra_engine_store_files_lost(n) && !avra_engine_store_files_stray(n));
    avra_engine_store_close(n);
    ok("another sweep is refused while one runs", avra_engine_store_sweeping(s) && !avra_engine_store_sweeping(r));
    avra_engine_store_close(s);
    avra_engine_store_refreshed(r);
    ok("a refresh stands in the current one, the file handed out stands still", r->generation == 2 && access(f, F_OK) == 0 && isdir(1));
    avra_engine_store_released(r);
    avra_engine_store_close(w);
    w = avra_engine_store_open(D);
    ok("let go, the one before goes", sweep(w, 1000, 1200) == 1 && !isdir(1) && access(f, F_OK) != 0);
    avra_engine_store_refreshed(r);
    ok("a store open through two sweeps finds what they kept", has(r, 1001) && !has(r, 3));
    avra_engine_store_close(r);
    avra_engine_store_close(w);
    s = avra_engine_store_open(D);
    ok("one stands at the end", sweep(s, 1000, 1200) == 1 && !isdir(2) && !isdir(3) && isdir(4));
    avra_engine_store_close(s);

    Store* pa = avra_engine_store_open(D);
    int go[2], up[2], st;
    char b;
    if (pipe(go) || pipe(up)) return 1;
    pid_t k = fork();
    if (!k) {
        avra_engine_store_forked(pa);
        if (write(up[1], "x", 1) != 1 || read(go[0], &b, 1) != 1) _exit(2);
        int held = isdir(4) && has(pa, 1001);
        put(pa, 9100);
        avra_engine_store_close(pa);
        _exit(!held);
    }
    if (read(up[0], &b, 1) != 1) return 1;
    avra_engine_store_close(pa);
    s = avra_engine_store_open(D);
    int swept = sweep(s, 1000, 1200), stood = isdir(4);
    if (write(go[1], "x", 1) != 1) return 1;
    waitpid(k, &st, 0);
    avra_engine_store_refreshed(s);
    ok("a forked child holds its generation when its parent is gone", swept == 1 && stood && st == 0 && has(s, 9100));
    avra_engine_store_close(s);

    setup(B, "old");
    made_old();
    Store* x = avra_engine_store_open(D);
    ok("a store from before stands as it is", x->generation == 0 && has(x, 3) && bighas(x, 5003));
    put(x, 1200);
    Store* y = avra_engine_store_open(D);
    ok("its first swap waits for all that stand", sweep(y, 0, 1201) != 1 && y->generation == 0);
    avra_engine_store_close(x);
    ok("and is made once none does", sweep(y, 0, 1201) == 1 && y->generation == 1);
    snprintf(a, sizeof a, "%s/segments", D);
    ok("holding all", holds(y, 0, 1201) && access(a, F_OK) != 0);
    avra_engine_store_close(y);
    printf("%s\n", bad ? "FAILED" : "all ok");
    return bad != 0;
}

int main(int c, char** v) {
    alarm(18);
    if (c < 3) return 2;
    if (!strcmp(v[1], "one")) return one_by_one(v[2]);
    if (!strcmp(v[1], "kill")) return killed(v[2], atoi(v[3]), atoi(v[4]));
    if (!strcmp(v[1], "s3")) return held_still(v[2]);
    if (!strcmp(v[1], "first")) return first_killed(v[2]);
    if (!strcmp(v[1], "race")) return raced(v[2], atoi(v[3]), atoi(v[4]), atoi(v[5]));
    return old_main(c, v);
}
