// The pool's claims, attacked: two runs each needing most of a small pool both finish, one after
// the other, rather than each holding part of it and waiting for the rest; and runs that hold the
// whole pool and each want one more all finish, one at a time past it, or, on a machine with nothing
// to spare, the one holding the least refuses and says why. A run that waits beside one that works waits
// on. And neither a process beneath a holder, however far below it stands, nor one that holds a lock another may sleep on
// ever waits: it goes past the pool, by a slot that says so.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include <sys/file.h>
#include <sys/wait.h>
#include <fcntl.h>
#include <unistd.h>

#include "awaited.h"

int64_t avra_pool_allowed(int64_t in_use);
int64_t avra_pool_let_go(int64_t in_use);
int64_t avra_pool_held(void);
int64_t avra_pool_free_bytes(void);
void avra_pool_forked(void);
void* avra_array_sized_words(int64_t n);
int avra_lock_taken(int fd, int how, int again);
void avra_lock_ended(int fd);
int avra_locks_held(void);

enum { SLOT = 256 << 20, ROUNDS = 10, MOST_RUNS = 3 };

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "pool_claim_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

// A run that waits at `gate`, then asks for three of the pool's four slots at once and holds them
// a moment: 0 when it got them, 1 when it was refused.
static int needs_most(int gate) {
    char go;
    if (read(gate, &go, 1) != 1) return 3;
    int64_t want = avra_pool_free_bytes() + 3 * (int64_t)SLOT - SLOT / 2;
    if (avra_pool_allowed(want) < want) return 1;
    usleep(300 * 1000);
    return 0;
}

// A run that holds `holding` slots, says so on `said`, waits at `gate`, then asks for one more and
// holds it a moment: 0 when it got it, 2 when it ended a stall, 1 when it was refused otherwise.
static int holds_then_grows(int holding, int said, int gate) {
    int64_t held = avra_pool_free_bytes() + holding * (int64_t)SLOT - SLOT / 2;
    if (avra_pool_allowed(held) < held) return 3;
    (void)!write(said, "h", 1);
    char go;
    if (read(gate, &go, 1) != 1) return 3;
    int64_t want = held + SLOT;
    int64_t allowed = avra_pool_allowed(want);
    if (allowed == -3) return 2;
    if (allowed < want) return 1;
    usleep(300 * 1000);
    return 0;
}

// A stall among `n` runs that hold `holding` slots each: each run's exit code.
static void stalled(int n, const int* holding, int* codes) {
    int said[2], gate[2];
    if (pipe(said) != 0 || pipe(gate) != 0) exit(1);
    pid_t runs[MOST_RUNS];
    for (int i = 0; i < n; i++) {
        runs[i] = fork();
        if (runs[i] == 0) { close(said[0]); close(gate[1]); _exit(holds_then_grows(holding[i], said[1], gate[0])); }
    }
    close(said[1]);
    close(gate[0]);
    char held[MOST_RUNS];
    int got = 0;
    while (got < n) {
        ssize_t more = read(said[0], held + got, (size_t)(n - got));
        if (more <= 0) break;
        got += (int)more;
    }
    (void)!write(gate[1], "ggg", (size_t)n);
    close(gate[1]);
    close(said[0]);
    for (int i = 0; i < n; i++) {
        int status = 0;
        waitpid(runs[i], &status, 0);
        codes[i] = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
    }
}

// What a run in use of `slots` slots holds of them once it may go on; -1 where it is refused.
static int held_for(int slots) {
    int64_t want = avra_pool_free_bytes() + slots * (int64_t)SLOT - SLOT / 2;
    return avra_pool_allowed(want) < want ? -1 : (int)avra_pool_held();
}

static int ended(pid_t run) {
    int status = 0;
    waitpid(run, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

// This binary started as `role`: how many slots it held as it went on.
static int started(const char* self, const char* role) {
    pid_t run = fork();
    if (run == 0) { execl(self, self, role, (char*)NULL); _exit(127); }
    return ended(run);
}

// A run told to ask for a slot by `gate`, forked before its parent holds one: what it holds. It writes to `err`.
static pid_t neighbour(int gate, int err) {
    pid_t run = fork();
    if (run != 0) return run;
    char go;
    dup2(err, 2);
    _exit(read(gate, &go, 1) == 1 ? held_for(1) : 99);
}

static void beneath_a_holder(const char* self) {
    int gate[2], err[2], ready[2], go[2][2];
    if (pipe(gate) != 0 || pipe(err) != 0 || pipe(ready) != 0 || pipe(go[0]) != 0 || pipe(go[1]) != 0) exit(1);
    pid_t beside = neighbour(gate[0], err[1]);
    CHECK(held_for(4) == 4, "a run holds the whole pool");
    CHECK(started(self, "asks") == 1, "what it starts goes on, as none is free by one past the pool");
    CHECK(started(self, "starts") == 1, "and so does what that starts");
    (void)!write(gate[1], "g", 1);
    char said[256] = {0};
    (void)!read(err[0], said, sizeof said - 1);
    CHECK(strstr(said, "waiting for memory") && strstr(said, "4 slot(s) by pid"), "a run beside it waits, and a wait that lasts says who holds the pool");
    CHECK(waitpid(beside, NULL, WNOHANG) == 0, "and goes on waiting");
    avra_pool_let_go(0);
    CHECK(ended(beside) == 1, "until the pool is let go, when it holds its slot");
    CHECK(avra_pool_held() == 0 && getenv("AVRA_COMPILE_SLOT") == NULL, "a run that let its slots go is no holder to what it starts");
    CHECK(started(self, "asks") == 1, "which takes a slot of its own");
    pid_t runs[2];
    for (int i = 0; i < 2; i++) {
        runs[i] = fork();
        if (runs[i] != 0) continue;
        char all;
        int half = held_for(2);
        (void)!write(ready[1], "r", 1);
        int free = half == 2 && read(go[0][0], &all, 1) == 1 ? started(self, "asks") : 99;
        (void)!write(ready[1], "r", 1);
        _exit(read(go[1][0], &all, 1) == 1 ? free : 99);
    }
    // each holds its half until both have asked
    char both[2];
    for (int turn = 0; turn < 2; turn++) {
        for (int got = 0; got < 2;) got += (int)read(ready[0], both, 1);
        (void)!write(go[turn][1], "gg", 2);
    }
    CHECK(ended(runs[0]) == 1 && ended(runs[1]) == 1, "two runs that hold half each: what each starts goes on");
}

// Whether slot `i` of the pool in `dir` was ever asked for, and is held by nobody now.
static int let_go_of(const char* dir, int i) {
    char path[256];
    snprintf(path, sizeof path, "%s/slot-%d", dir, i);
    int fd = open(path, O_RDWR);
    int free_now = fd >= 0 && flock(fd, LOCK_EX | LOCK_NB) == 0;
    if (fd >= 0) close(fd);
    return free_now;
}

// A run killed while it is past the pool: the one that waited beside it goes on, and the pool is whole.
static void killed_past(const char* dir) {
    int held[2], go[2], past[2];
    if (pipe(held) != 0 || pipe(go) != 0 || pipe(past) != 0) exit(1);
    pid_t runs[2];
    for (int i = 0; i < 2; i++) {
        runs[i] = fork();
        if (runs[i] != 0) continue;
        char all;
        int first = held_for(i == 0 ? 3 : 1);
        (void)!write(held[1], "h", 1);
        if (first < 0 || read(go[0], &all, 1) != 1) _exit(99);
        int got = held_for(i == 0 ? 4 : 2);
        if (i == 1) _exit(got);
        (void)!write(past[1], got == 4 ? "p" : "n", 1);
        for (hang_watched(HANG_S, "a run that works to be killed");;) pause();
    }
    char both[2], how = 0;
    for (int got = 0; got < 2;) got += (int)read(held[0], both, 1);
    (void)!write(go[1], "gg", 2);
    CHECK(read(past[0], &how, 1) == 1 && how == 'p', "the run holding the most goes past the pool");
    CHECK(!let_go_of(dir, 4), "which its slot past the last says");
    kill(runs[0], SIGKILL);
    waitpid(runs[0], NULL, 0);
    CHECK(ended(runs[1]) == 2, "it is killed there, and the run beside it goes on");
    CHECK(let_go_of(dir, 4) && held_for(4) == 4, "and the pool is whole");
}

// The file two runs lock by turns, opened by itself.
static int turn_file(const char* dir) {
    char path[256];
    snprintf(path, sizeof path, "%s/turn", dir);
    return open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
}

// A run that holds a lock and wants more of a pool held whole, beside one that sleeps on that lock with the rest of it: the
// holder goes past the pool, to its end or, `killed`, its death there, and the sleeper has the lock.
static void holding_a_lock(const char* dir, int killed) {
    int held[2], go[2], past[2];
    if (pipe(held) != 0 || pipe(go) != 0 || pipe(past) != 0) exit(1);
    pid_t runs[2];
    for (int i = 0; i < 2; i++) {
        runs[i] = fork();
        if (runs[i] != 0) continue;
        char all;
        int fd = turn_file(dir);
        if (i == 0) avra_lock_taken(fd, LOCK_EX, 0);
        int first = held_for(i == 0 ? 1 : 3);
        (void)!write(held[1], "h", 1);
        if (first < 0 || (i == 0 && read(go[0], &all, 1) != 1)) _exit(99);
        if (i == 1) _exit(avra_lock_taken(fd, LOCK_EX, 0) == 0 ? (int)avra_pool_held() : 99);
        (void)!write(past[1], held_for(2) == 2 ? "p" : "n", 1);
        for (hang_watched(HANG_S, "a run that works to be killed"); killed;) pause();
        avra_lock_ended(fd);
        _exit(held_for(3));
    }
    char both[2], how = 0;
    for (int got = 0; got < 2;) got += (int)read(held[0], both, 1);
    (void)!write(go[1], "g", 1);
    CHECK(read(past[0], &how, 1) == 1 && how == 'p', "a run that holds a lock another sleeps on goes past the pool");
    if (killed) kill(runs[0], SIGKILL);
    CHECK(ended(runs[1]) == 3, "the one that sleeps on it has it");
    CHECK(ended(runs[0]) == (killed ? -1 : 3), "and the one that let it go waits as any other");
    CHECK(let_go_of(dir, 4), "no slot past the pool is left held");
}

// Who holds a lock: told to what it starts, and never let go of by a fork.
static void locks_told(const char* self, const char* dir) {
    int fd = turn_file(dir), other = turn_file(dir);
    CHECK(avra_lock_taken(fd, LOCK_EX | LOCK_NB, 0) == 0 && avra_lock_taken(other, LOCK_EX | LOCK_NB, 0) != 0, "one at a time holds a lock");
    CHECK(getenv("AVRA_COMPILE_SLOT") != NULL, "what a holder starts is told it stands beneath one");
    CHECK(avra_lock_taken(fd, LOCK_EX | LOCK_NB, 1) == 0 && avra_locks_held() == 1, "a lock taken again counts once");
    pid_t beside = fork();
    if (beside == 0) { avra_pool_forked(); avra_lock_ended(fd); _exit(0); }
    ended(beside);
    CHECK(avra_lock_taken(other, LOCK_EX | LOCK_NB, 0) != 0, "a fork lets go of none of its parent's");
    avra_lock_ended(fd);
    CHECK(getenv("AVRA_COMPILE_SLOT") == NULL && started(self, "asks") == 1, "one that let its lock go is no holder");
    CHECK(avra_lock_taken(other, LOCK_EX | LOCK_NB, 0) == 0, "and the next has it");
    avra_lock_ended(other);
}

// Two runs that each want two slots more where one is left: neither can claim them, and both finish.
static void one_left(void) {
    int held[2], go[2];
    if (pipe(held) != 0 || pipe(go) != 0) exit(1);
    pid_t runs[2];
    for (int i = 0; i < 2; i++) {
        runs[i] = fork();
        if (runs[i] != 0) continue;
        char all;
        int first = held_for(2 - i);
        (void)!write(held[1], "h", 1);
        _exit(first == 2 - i && read(go[0], &all, 1) == 1 ? held_for(4 - i) : 99);
    }
    char both[2];
    for (int got = 0; got < 2;) got += (int)read(held[0], both, 1);
    (void)!write(go[1], "gg", 2);
    CHECK(ended(runs[0]) == 4 && ended(runs[1]) == 3, "two runs that each want more than is left both finish");
}

// Three runs that wait beside one that works, on a machine with nothing to spare: each looks until it says that it waits,
// which is as long as a stall is looked at before a run is ended for it. Then the one that works is killed.
static void beside_one_that_works(void) {
    int err[2], held[2], go[2];
    if (pipe(err) != 0 || pipe(held) != 0 || pipe(go) != 0) exit(1);
    pid_t runs[4];
    for (int i = 0; i < 4; i++) {
        runs[i] = fork();
        if (runs[i] != 0) continue;
        char all;
        if (i < 3) dup2(err[1], 2);
        close(err[1]);
        int first = held_for(1);
        (void)!write(held[1], "h", 1);
        if (i == 3) for (hang_watched(HANG_S, "a run that works to be killed");;) pause();
        _exit(first == 1 && read(go[0], &all, 1) == 1 ? held_for(2) : 99);
    }
    close(err[1]);
    char one;
    for (int got = 0; got < 4;) got += (int)read(held[0], &one, 1);
    (void)!write(go[1], "ggg", 3);
    for (int lines = 0; lines < 3 && read(err[0], &one, 1) == 1;) lines += one == '\n';
    for (int i = 0; i < 3; i++) CHECK(waitpid(runs[i], NULL, WNOHANG) == 0, "a run waits on beside one that works");
    kill(runs[3], SIGKILL);
    waitpid(runs[3], NULL, 0);
    for (int i = 0; i < 3; i++) CHECK(ended(runs[i]) == 2, "and goes on once that one is killed, as its slot is no run's");
}

// What a run says as it ends a stall, the machine having nothing to spare: it holds one slot by its lists and wants more,
// beside one that holds the other three.
static void said_why(char* said, size_t room) {
    int err[2], held[2], full[2];
    if (pipe(err) != 0 || pipe(held) != 0 || pipe(full) != 0) exit(1);
    pid_t least = fork();
    if (least == 0) {
        char go;
        dup2(err[1], 2);
        void* one = avra_array_sized_words(SLOT / 8);
        (void)!write(held[1], one ? "h" : "n", 1);
        _exit(read(full[0], &go, 1) == 1 && avra_array_sized_words(SLOT / 8) ? 0 : 1);
    }
    pid_t most = fork();
    if (most == 0) {
        char go;
        int first = held_for(3);
        (void)!write(full[1], "f", 1);
        _exit(first == 3 && read(held[0], &go, 1) == 1 ? held_for(4) : 99);
    }
    close(err[1]);
    size_t got = 0;
    for (ssize_t n; got + 1 < room && (n = read(err[0], said + got, room - 1 - got)) > 0;) got += (size_t)n;
    CHECK(ended(least) != 0, "the run holding the least is ended");
    CHECK(ended(most) == 4, "and the other finishes");
}

int main(int argc, char** argv) {
    hang_watched(WHOLE_S, "the whole test to end");
    if (argc > 1) _exit(strcmp(argv[1], "asks") == 0 ? held_for(1) : started(argv[0], "asks"));
    char dir[] = "/tmp/avra-pool-claim-XXXXXX";
    if (!mkdtemp(dir)) return 1;
    setenv("AVRA_MEM_POOL_DIR", dir, 1);
    setenv("AVRA_MEM_POOL_MB", "1024", 1);
    int finished = 0;
    for (int round = 0; round < ROUNDS && finished == round; round++) {
        int gate[2];
        if (pipe(gate) != 0) return 1;
        pid_t runs[2];
        for (int i = 0; i < 2; i++) {
            runs[i] = fork();
            if (runs[i] == 0) { close(gate[1]); _exit(needs_most(gate[0])); }
        }
        close(gate[0]);
        (void)!write(gate[1], "gg", 2);
        close(gate[1]);
        int both = 1;
        for (int i = 0; i < 2; i++) {
            int status = 0;
            waitpid(runs[i], &status, 0);
            if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) both = 0;
        }
        finished += both;
    }
    CHECK(finished == ROUNDS, "two runs each needing most of the pool both finish, every round");
    int codes[MOST_RUNS];
    setenv("AVRA_WATCH_FREE_MB", "0", 1);
    for (int most = 0; most < 3; most++) {
        stalled(3, (int[]){ most == 0 ? 2 : 1, most == 1 ? 2 : 1, most == 2 ? 2 : 1 }, codes);
        CHECK(codes[0] == 0 && codes[1] == 0 && codes[2] == 0, "three runs that hold the whole pool and each ask one more all finish");
    }
    stalled(2, (int[]){ 2, 2 }, codes);
    CHECK(codes[0] == 0 && codes[1] == 0, "and so do two that hold half each");
    if (fork() == 0) { one_left(); _exit(g_fails); }
    int status = 0;
    wait(&status);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a slot left that none can use is no wait without end");
    char beyond[256];
    snprintf(beyond, sizeof beyond, "%s/slot-5", dir);
    CHECK(access(beyond, F_OK) != 0, "one slot past the pool at a time");
    if (fork() == 0) { killed_past(dir); _exit(g_fails); }
    wait(&status);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a run killed past the pool leaves it whole");
    setenv("AVRA_WATCH_FREE_MB", "1000000000", 1);
    if (fork() == 0) { beside_one_that_works(); _exit(g_fails); }
    wait(&status);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a run is never ended for waiting beside one that works");
    stalled(2, (int[]){ 2, 2 }, codes);
    CHECK((codes[0] == 0 && codes[1] == 2) || (codes[0] == 2 && codes[1] == 0),
          "on a machine with nothing to spare exactly one of two ends the stall, and the other finishes");
    setenv("AVRA_MEM_POOL_MB", "1280", 1);
    stalled(2, (int[]){ 3, 2 }, codes);
    CHECK(codes[0] == 0 && codes[1] == 2, "the run holding the least is the one that ends it");
    setenv("AVRA_MEM_POOL_MB", "1024", 1);
    char why[512] = {0};
    said_why(why, sizeof why);
    CHECK(strstr(why, "no memory to spare past it") && strstr(why, "this run holds the least"), "and says why");
    if (fork() == 0) { beneath_a_holder(argv[0]); _exit(g_fails); }
    wait(&status);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a process beneath a holder never waits");
    if (fork() == 0) { locks_told(argv[0], dir); holding_a_lock(dir, 0); holding_a_lock(dir, 1); _exit(g_fails); }
    wait(&status);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "nor does one that holds a lock another sleeps on");
    fprintf(stderr, "pool_claim: %d checks, %d failed (%d of %d rounds both finished)\n", g_checks, g_fails, finished, ROUNDS);
    return g_fails == 0 ? 0 : 1;
}
