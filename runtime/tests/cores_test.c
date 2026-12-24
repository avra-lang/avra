// The cores, attacked. A group is real processes, so every attack runs
// its supervisor in a child of this test with a deadline: a crash it
// must report, and a hang it must not have, end that child and never
// this one.
#if defined(__linux__)
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "../avra_box.h"
#include "../avra_cores.h"
#include "../avra_fiber.h"
#include "../avra_runtime.h"
#include "../avra_platform.h"
#include <sys/stat.h>
#include <termios.h>

#include "awaited.h"

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "cores_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

// A supervisor run in a child: its exit status, its stdout and its
// stderr, and whether it hung. The supervisor leads a process group of
// its own, so what ends a hung one ends its cores too — an alarm is not
// inherited across a fork, and a hung core would hold the pipes open
// forever.
typedef struct { int status; int hung; char out[512]; char err[512]; } Outcome;

// Both pipes read to their ends, or 0 when that hung.
static int drained(int out, int err, Outcome* o) {
    struct pollfd fds[2] = { { .fd = out, .events = POLLIN }, { .fd = err, .events = POLLIN } };
    char* into[2] = { o->out, o->err };
    size_t got[2] = { 0, 0 };
    int64_t began = awaited_now();
    for (int open = 2; open > 0;) {
        if (awaited_hung(began) || poll(fds, 2, HANG_MS) <= 0) return 0;
        for (int i = 0; i < 2; i++) {
            if (fds[i].fd < 0 || !fds[i].revents) continue;
            char scratch[256];
            size_t room = sizeof o->out - 1 - got[i];
            ssize_t n = read(fds[i].fd, room ? into[i] + got[i] : scratch, room ? room : sizeof scratch);
            if (n > 0 && room) got[i] += (size_t)n;
            if (n <= 0) { fds[i].fd = -1; open--; }
        }
    }
    return 1;
}

#define supervised(body) supervised_as(#body, body)
static Outcome supervised_as(const char* name, void (*body)(void)) {
    Outcome o = {0};
    int out[2], err[2];
    if (pipe(out) != 0 || pipe(err) != 0) { perror("pipe"); exit(1); }
    pid_t pid = fork();
    if (pid == 0) {
        setpgid(0, 0);
        dup2(out[1], 1);
        dup2(err[1], 2);
        close(out[0]);
        close(err[0]);
        body();
        exit(0);
    }
    setpgid(pid, pid);
    close(out[1]);
    close(err[1]);
    o.hung = !drained(out[0], err[0], &o);
    if (o.hung) {
        fprintf(stderr, "cores_test: waited %d s for: the supervisor and the cores of `%s` to end\n", HANG_S, name);
        kill(-pid, SIGKILL);
    }
    close(out[0]);
    close(err[0]);
    waitpid(pid, &o.status, 0);
    return o;
}

static int exited(Outcome o, int code) { return WIFEXITED(o.status) && WEXITSTATUS(o.status) == code; }

// Parks the calling task until core `core` of `g` has ended.
static void awaited(int64_t g, int64_t core) {
    while (avra_cores_heard(g, core) != 0) avra_fiber_park_fd(avra_cores_end_fd(g, core), 0, -1);
}

static void awaited_all(int64_t g, int64_t n) {
    for (int64_t i = 0; i < n; i++) awaited(g, i);
}

// Parks a core until its group stops.
static void until_stopped(int64_t g) {
    while (!avra_cores_stopped(g)) avra_fiber_park_fd(avra_cores_stop_fd(g), 0, -1);
}

// ── bodies: each a supervisor, its cores forked inside ──────────

// Three cores leave with 1, 2 and 3 accepted: the answer is their sum.
static void sums(void) {
    int64_t g = avra_cores_group(3);
    int64_t core = avra_cores_fork(g, -1);
    if (core < 3) avra_cores_leave(g, core, core + 1, 0);
    awaited_all(g, 3);
    printf("%lld", (long long)avra_cores_result(g));
}

// A package's prepare hook, asked once before the first fork: this one counts its asks and answers as told.
static int g_hook_asked = 0, g_hook_refuses = 0;
static int counting_hook(const char** why) {
    g_hook_asked++;
    if (g_hook_refuses) { *why = "a package holds state that cannot cross a fork"; return 1; }
    return 0;
}

// The hook is asked once for a group of three, and the cores fork as usual.
static void hook_asked_once(void) {
    avra_fork_hook(counting_hook);
    int64_t g = avra_cores_group(3);
    int64_t core = avra_cores_fork(g, -1);
    if (core < 3) avra_cores_leave(g, core, 1, 0);
    awaited_all(g, 3);
    printf("%d %lld", g_hook_asked, (long long)avra_cores_result(g));
}

// A hook that refuses stops the fork: it answers -EBUSY, forks nothing, and says why on stderr.
static void hook_refuses(void) {
    avra_fork_hook(counting_hook);
    g_hook_refuses = 1;
    int64_t g = avra_cores_group(3);
    printf("%lld %d", (long long)avra_cores_fork(g, -1), g_hook_asked);
}

// Core 1 of 2 traps; core 0 waits to be told to stop.
static void one_traps(void) {
    int64_t g = avra_cores_group(2);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 1) avra_trap("a handler's defect");
    if (core == 0) { until_stopped(g); avra_cores_leave(g, core, 0, 0); }
    awaited(g, 1);
    avra_cores_stop(g);
    awaited(g, 0);
    avra_cores_result(g);
}

// Core 0 of 2 is killed.
static void one_killed(void) {
    int64_t g = avra_cores_group(2);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 0) { raise(SIGKILL); }
    if (core == 1) { until_stopped(g); avra_cores_leave(g, core, 0, 0); }
    awaited(g, 0);
    avra_cores_stop(g);
    awaited(g, 1);
    avra_cores_result(g);
}

// A core's own exit, not a leave, is a crash too.
static void one_exits(void) {
    int64_t g = avra_cores_group(1);
    if (avra_cores_fork(g, -1) == 0) exit(0 + 7);
    awaited(g, 0);
    avra_cores_result(g);
}

// A core that leaves with an errno: the answer is that errno, negated.
static void one_fails(void) {
    int64_t g = avra_cores_group(2);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 0) avra_cores_leave(g, core, 5, EBADF);
    if (core == 1) { until_stopped(g); avra_cores_leave(g, core, 4, 0); }
    awaited(g, 0);
    avra_cores_stop(g);
    awaited(g, 1);
    printf("%lld", (long long)avra_cores_result(g));
}

// Stop reaches every core, and each counts its connections for the sum.
static void stop_reaches_all(void) {
    int64_t g = avra_cores_group(4);
    int64_t core = avra_cores_fork(g, -1);
    if (core < 4) {
        avra_cores_count(g, core, 10);
        until_stopped(g);
        avra_cores_leave(g, core, 1, 0);
    }
    // the counts land before any core parks: wait for all four
    AWAIT(avra_cores_live(g) == 40, "four cores to count their connections");
    printf("%lld ", (long long)avra_cores_live(g));
    avra_cores_stop(g);
    awaited_all(g, 4);
    printf("%lld", (long long)avra_cores_result(g));
}

// The supervisor dies without a word: every core reads the stop, and
// reports it on a pipe the test holds.
static int g_report[2];
static void supervisor_dies(void) {
    int64_t g = avra_cores_group(2);
    int64_t core = avra_cores_fork(g, g_report[1]);
    if (core < 2) {
        until_stopped(g);
        char c = 'a' + (char)core;
        (void)!write(g_report[1], &c, 1);
        avra_cores_leave(g, core, 0, 0);
    }
    _exit(0);
}

// Whether any descriptor this process holds is the file `st` describes,
// opened for `mode` (`O_RDONLY`, `O_WRONLY`, or -1 for either): a number is
// no witness, since a core may open its own under it, and an inode alone is
// not one either — Linux gives both ends of a pipe one inode.
static struct stat strays[3];
static const int stray_modes[3] = {O_RDONLY, O_WRONLY, O_RDONLY};
static int holds(const struct stat* st, int mode) {
    for (int fd = 0; fd < 256; fd++) {
        struct stat here;
        if (fstat(fd, &here) != 0 || here.st_dev != st->st_dev || here.st_ino != st->st_ino) continue;
        if (mode < 0 || (fcntl(fd, F_GETFL) & O_ACCMODE) == mode) return 1;
    }
    return 0;
}

// A descriptor open before the fork is closed in every core but the one
// it serves; a core reports what it found through the served one.
static void descriptors_stay(void) {
    int stray[2];
    if (pipe(stray) != 0) exit(3);
    int report[2];
    if (pipe(report) != 0) exit(3);
    fstat(stray[0], &strays[0]);
    fstat(stray[1], &strays[1]);
    fstat(report[0], &strays[2]);
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, report[1]);
    if (core == 0) {
        char c = !holds(&strays[0], stray_modes[0]) && !holds(&strays[1], stray_modes[1]) && !holds(&strays[2], stray_modes[2]) ? 'y' : 'n';
        (void)!write(report[1], &c, 1);
        avra_cores_leave(g, core, 0, 0);
    }
    close(report[1]);
    char c = '?';
    (void)!read(report[0], &c, 1);
    awaited(g, 0);
    avra_cores_result(g);
    printf("%c", c);
}

// THE TICK FORGETS ITS PIPE ACROSS A FORK: a core's descriptors are
// closed, so the numbers its tick's wake pipe had are free for the core's
// own files, and the tick must read none of them.
static void tick_forgets_its_pipe(void) {
    char path[] = "/tmp/avra-cores-tick-XXXXXX";
    int made = mkstemp(path);
    if (made < 0) exit(3);
    char text[4096];
    memset(text, 'a', sizeof text);
    (void)!write(made, text, sizeof text);
    close(made);
    avra_tick_armed();
    int report[2];
    if (pipe(report) != 0) exit(3);
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, report[1]);
    if (core == 0) {
        enum { FILES = 16 };
        int fds[FILES];
        for (int i = 0; i < FILES; i++) fds[i] = open(path, O_RDONLY);
        // a tick set is a turn of its source done, its pipe read: a few of them
        avra_tick_wanted = 1;
        avra_tick_armed();
        for (int turn = 0; turn < 3; turn++) {
            __atomic_store_n(&avra_tick, 0, __ATOMIC_SEQ_CST);
            AWAIT(__atomic_load_n(&avra_tick, __ATOMIC_SEQ_CST), "a core's own tick");
        }
        int whole = 1;
        for (int i = 0; i < FILES; i++) {
            char got[sizeof text];
            if (fds[i] < 0 || read(fds[i], got, sizeof got) != (ssize_t)sizeof got) whole = 0;
        }
        char c = whole ? 'y' : 'n';
        (void)!write(report[1], &c, 1);
        avra_cores_leave(g, core, 0, 0);
    }
    close(report[1]);
    char c = '?';
    (void)!read(report[0], &c, 1);
    awaited(g, 0);
    avra_cores_result(g);
    unlink(path);
    printf("%c", c);
}

void avra_fd_exit_writes(int64_t fd, const char* bytes);
const char* avra_int_text(int64_t v);
void avra_capture_begin(void);
const char* avra_capture_end(void);

// An empty file at a fresh path, and the path.
static void made_empty(char* path) {
    int fd = mkstemp(path);
    if (fd < 0) exit(3);
    close(fd);
}

// `count` descriptors on `path`, opened for writing as well as reading, so a stray write lands.
static void opened_on(const char* path, int* fds, int count) {
    for (int i = 0; i < count; i++) fds[i] = open(path, O_RDWR);
}

// How many bytes the file at `path` holds.
static long long size_of(const char* path) {
    struct stat st;
    return stat(path, &st) == 0 ? (long long)st.st_size : -1;
}

// THE LEAVE-BEHIND IS ITS ARMER'S: bytes a process asked to leave on a
// descriptor at exit are never written by a core, whose own files may hold
// that number once the core's descriptors are closed.
static void leave_forgets_its_descriptor(void) {
    char left[] = "/tmp/avra-cores-left-XXXXXX";
    char mine[] = "/tmp/avra-cores-mine-XXXXXX";
    made_empty(left);
    made_empty(mine);
    int held = open(left, O_RDWR);
    dup2(held, 40);
    close(held);
    avra_fd_exit_writes(40, avra_int_text(4242));
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 0) {
        int fds[64];
        opened_on(mine, fds, 64);
        avra_cores_leave(g, core, 0, 0);
    }
    awaited(g, 0);
    avra_cores_result(g);
    printf("%lld", size_of(mine));
    unlink(left);
    unlink(mine);
}

int64_t avra_fd_tty_raw(int64_t fd, int64_t mode);

// A pseudo-terminal's far end, opened; its near end stays open so the terminal stands.
static int far_end(void) {
    int near = posix_openpt(O_RDWR | O_NOCTTY);
    if (near < 0 || grantpt(near) != 0 || unlockpt(near) != 0) exit(3);
    int far = open(ptsname(near), O_RDWR | O_NOCTTY);
    if (far < 0) exit(3);
    return far;
}

// THE TERMINAL'S MODE IS ITS SETTER'S: a core never puts back a mode on a
// terminal of its own that took the number the setter's terminal had.
static void tty_forgets_its_descriptor(void) {
    int set = far_end();
    dup2(set, 41);
    close(set);
    if (avra_fd_tty_raw(41, 1) != 1) exit(3);
    int other = far_end();
    struct termios raw;
    tcgetattr(other, &raw);
    cfmakeraw(&raw);
    tcsetattr(other, TCSANOW, &raw);
    char path[64];
    snprintf(path, sizeof path, "%s", ttyname(other));
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 0) {
        int fds[64];
        for (int i = 0; i < 64; i++) fds[i] = open(path, O_RDWR | O_NOCTTY);
        avra_cores_leave(g, core, 0, 0);
    }
    awaited(g, 0);
    avra_cores_result(g);
    struct termios after;
    tcgetattr(other, &after);
    printf("%s", (after.c_lflag & ICANON) ? "put back" : "raw");
    avra_fd_tty_raw(41, 0);
}

// THE CAPTURE IS ITS BEGINNER'S: a core never ends a capture it did not
// begin, and never reads a file of its own as the captured text.
static void capture_forgets_its_file(void) {
    char mine[] = "/tmp/avra-cores-cap-XXXXXX";
    made_empty(mine);
    int seed = open(mine, O_WRONLY);
    (void)!write(seed, "mine", 4);
    close(seed);
    avra_capture_begin();
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, -1);
    if (core == 0) {
        int fds[16];
        opened_on(mine, fds, 16);
        avra_capture_end();
        avra_cores_leave(g, core, 0, 0);
    }
    awaited(g, 0);
    avra_capture_end();
    unlink(mine);
    avra_cores_result(g);
}

// Whether any descriptor this process holds is the file at `path`.
static int holds_file(const char* path) {
    struct stat st;
    return stat(path, &st) == 0 && holds(&st, -1);
}

// THE FLOW TRACE KEEPS ITS FILE in a core: the descriptor it writes is the
// trace's file there too, never a number the core's own files may take. Run
// in a process of its own, since the trace's file is settled when it loads.
static int trace_keeps_its_file(void) {
    int report[2];
    if (pipe(report) != 0) return 3;
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, report[1]);
    if (core == 0) {
        // LICENSED compiler.setting_read_by_hand: a runtime test reading back the variable it set for its child
        char c = holds_file(getenv("AVRA_FLOW_TRACE")) ? 'y' : 'n';
        (void)!write(report[1], &c, 1);
        avra_cores_leave(g, core, 0, 0);
    }
    close(report[1]);
    char c = '?';
    (void)!read(report[0], &c, 1);
    awaited(g, 0);
    avra_cores_result(g);
    return c == 'y' ? 0 : 1;
}

// Text written before the fork and not yet flushed reaches the output
// once — never once per core.
static void flushed_once(void) {
    printf("once");
    int64_t g = avra_cores_group(3);
    int64_t core = avra_cores_fork(g, -1);
    if (core < 3) avra_cores_leave(g, core, 0, 0);
    awaited_all(g, 3);
    avra_cores_result(g);
}

// A task spawned before the fork never runs in a core: one already
// parked on its timer, one only ready. Only the supervisor's copies
// write their marks. A core sleeps on the virtual clock, so that a copy
// of either would be due, and write, before the core's own sleep ends.
static int g_marks[2];
static void* marks(void* self) {
    avra_fiber_sleep(20);
    char c = (char)((AvraArray*)self)->data[1];
    (void)!write(g_marks[1], &c, 1);
    return NULL;
}
static void* marking(char c) {
    void* body = avra_array_sized(2);
    avra_array_push(body, (int64_t)(uintptr_t)marks);
    avra_array_push(body, c);
    void* t = avra_task_spawn(body);
    avra_rc_release(body);
    return t;
}
static void tasks_stay(void) {
    void* parked = marking('p');
    avra_fiber_yield();
    void* ready = marking('r');
    int64_t g = avra_cores_group(2);
    int64_t core = avra_cores_fork(g, g_marks[1]);
    if (core < 2) {
        avra_clock_virtual(1);
        avra_fiber_sleep(80);
        avra_cores_leave(g, core, 0, 0);
    }
    awaited_all(g, 2);
    avra_cores_result(g);
    avra_task_settle(parked);
    avra_task_settle(ready);
    avra_rc_release(parked);
    avra_rc_release(ready);
}

// One pipe read to its end, which comes when the last process that holds it is gone.
static void read_all(int fd, char* into, size_t cap, const char* what) {
    size_t got = 0;
    for (ssize_t n = 1; got < cap - 1 && n > 0; got += n > 0 ? (size_t)n : 0) {
        struct pollfd said = { .fd = fd, .events = POLLIN };
        if (poll(&said, 1, HANG_MS) <= 0) awaited_never(what);
        n = read(fd, into + got, cap - 1 - got);
    }
    into[got] = 0;
}

// A TIMER TASK MADE BEFORE A FORK IS THE CHILD'S TOO: the heap keeps it,
// so cancelling one is no crash and waiting on one still ends.
static void* waits_on(void* self) {
    void* task = (void*)(uintptr_t)((AvraArray*)self)->data[1];
    avra_wait_task(task, 2, 0);
    void* r = avra_array_sized(1);
    avra_array_push(r, avra_wait_park() >> 32);
    return r;
}

static int64_t forked_with_timer_tasks(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    int64_t at = (int64_t)now.tv_sec * 1000000000 + now.tv_nsec;
    void* far = avra_task_at(at + 60000000000);
    void* farther = avra_task_at(at + 70000000000);
    void* near = avra_task_at(at + 20000000);
    pid_t pid = fork();
    if (pid == 0) {
        hang_watched(HANG_S, "a forked child to wait on a timer task made before the fork");
        avra_fiber_forked();
        if (avra_sched_timers() != 3) _exit(11);
        avra_task_cancel(farther);
        if (avra_sched_timers() != 2) _exit(12);
        avra_task_cancel(far);
        if (avra_sched_timers() != 1) _exit(13);
        void* body = avra_array_sized(2);
        avra_array_push(body, (int64_t)(uintptr_t)waits_on);
        avra_array_push(body, (int64_t)(uintptr_t)near);
        void* r = avra_task_join(avra_task_spawn(body));
        _exit(((AvraArray*)r)->data[0] == 2 && avra_sched_timers() == 0 ? 0 : 14);
    }
    int status = 0;
    waitpid(pid, &status, 0);
    avra_task_cancel(far);
    avra_task_cancel(farther);
    avra_task_cancel(near);
    avra_rc_release(far);
    avra_rc_release(farther);
    avra_rc_release(near);
    return WIFEXITED(status) ? WEXITSTATUS(status) : -WTERMSIG(status);
}

int64_t avra_pool_allowed(int64_t in_use);
int64_t avra_pool_held(void);
int64_t avra_pool_free_bytes(void);

// A CORE HOLDS NONE OF ITS SUPERVISOR'S MEMORY SLOTS: its memory is its
// own. Run in a process of its own, over a pool directory of its own.
static int pool_slots_stay(void) {
    if (avra_pool_allowed(avra_pool_free_bytes() + 1) < 0 || avra_pool_held() < 1) return 3;
    int report[2];
    if (pipe(report) != 0) return 3;
    int64_t g = avra_cores_group(1);
    int64_t core = avra_cores_fork(g, report[1]);
    if (core == 0) {
        char c = avra_pool_held() == 0 ? 'y' : 'n';
        (void)!write(report[1], &c, 1);
        avra_cores_leave(g, core, 0, 0);
    }
    close(report[1]);
    char c = '?';
    (void)!read(report[0], &c, 1);
    awaited(g, 0);
    avra_cores_result(g);
    return c == 'y' ? 0 : 1;
}

static const char* g_self = "";

int main(int argc, char** argv) {
    g_self = argv[0];
    if (argc > 1 && !strcmp(argv[1], "trace-case")) return trace_keeps_its_file();
    if (argc > 1 && !strcmp(argv[1], "pool-case")) return pool_slots_stay();
    hang_watched(WHOLE_S, "the whole test to end");
    // ── sizes ───────────────────────────────────────────────────
    CHECK(avra_cores_group(0) == -EINVAL, "no cores is refused");
    CHECK(avra_cores_group(-3) == -EINVAL, "a negative count is refused");
    CHECK(avra_cores_group(5000) == -EINVAL, "a count past the ceiling is refused");
    CHECK(avra_cores_online() >= 1, "this process may run on a core");

    // ── answers ─────────────────────────────────────────────────
    {
        Outcome o = supervised(sums);
        CHECK(exited(o, 0) && !strcmp(o.out, "6"), "the cores' accepted counts sum");
    }
    {
        Outcome o = supervised(one_fails);
        char want[16];
        snprintf(want, sizeof want, "%d", -EBADF);
        CHECK(exited(o, 0) && !strcmp(o.out, want), "a core's errno is the group's answer");
    }
    {
        Outcome o = supervised(stop_reaches_all);
        CHECK(exited(o, 0) && !strcmp(o.out, "40 4"), "stop reaches every core, and the live counts sum");
    }

    // ── a package's fork hook ───────────────────────────────────
    {
        Outcome o = supervised(hook_asked_once);
        CHECK(exited(o, 0) && !strcmp(o.out, "1 3"), "a fork hook is asked once, and the cores fork");
    }
    {
        Outcome o = supervised(hook_refuses);
        char want[32];
        snprintf(want, sizeof want, "%d 1", -EBUSY);
        CHECK(exited(o, 0) && !strcmp(o.out, want), "a hook that refuses stops the fork with -EBUSY");
        CHECK(strstr(o.err, "a package holds state that cannot cross a fork") != NULL, "and says why on stderr");
    }

    // ── crashes trap the supervisor, naming the core ────────────
    {
        Outcome o = supervised(one_traps);
        CHECK(!o.hung && exited(o, 2), "a core that traps traps the supervisor");
        CHECK(strstr(o.err, "a handler's defect") != NULL, "the core's own words reach stderr");
        CHECK(strstr(o.err, "core 1 of 2 ended with status 2") != NULL, "the supervisor names the core that trapped");
    }
    {
        Outcome o = supervised(one_killed);
        CHECK(!o.hung && exited(o, 2), "a core that is killed traps the supervisor");
        CHECK(strstr(o.err, "core 0 of 2 was killed by signal 9") != NULL, "the supervisor names the core and the signal");
    }
    {
        Outcome o = supervised(one_exits);
        CHECK(!o.hung && exited(o, 2) && strstr(o.err, "core 0 of 1 ended with status 7") != NULL, "a core's own exit is a crash");
    }

    // ── a dead supervisor stops its cores ───────────────────────
    {
        if (pipe(g_report) != 0) return 1;
        Outcome o = supervised(supervisor_dies);
        close(g_report[1]);
        char got[4] = {0};
        read_all(g_report[0], got, sizeof got, "every core whose supervisor died to end");
        close(g_report[0]);
        CHECK(exited(o, 0), "the supervisor ends");
        CHECK(strlen(got) == 2 && strchr(got, 'a') && strchr(got, 'b'), "every core reads its supervisor's death as a stop");
        CHECK(!o.hung, "no core outlives its supervisor");
    }

    // ── nothing crosses into a core ─────────────────────────────
    {
        Outcome o = supervised(descriptors_stay);
        CHECK(exited(o, 0) && !strcmp(o.out, "y"), "a core holds no descriptor it was not given");
    }
    {
        Outcome o = supervised(tick_forgets_its_pipe);
        CHECK(exited(o, 0) && !strcmp(o.out, "y"), "a core's tick reads none of the core's own files");
    }
    {
        Outcome o = supervised(leave_forgets_its_descriptor);
        CHECK(exited(o, 0) && !strcmp(o.out, "0"), "a core leaves no bytes on a descriptor its armer named");
    }
    {
        Outcome o = supervised(tty_forgets_its_descriptor);
        CHECK(exited(o, 0) && !strcmp(o.out, "raw"), "a core puts back no terminal mode its setter saved");
    }
    {
        Outcome o = supervised(capture_forgets_its_file);
        CHECK(!o.hung && strstr(o.err, "capture: ended before it began") != NULL, "a core never ends a capture it did not begin");
    }
    {
        char trace[] = "/tmp/avra-cores-trace-XXXXXX";
        made_empty(trace);
        pid_t pid = fork();
        if (pid == 0) {
            setenv("AVRA_FLOW_TRACE", trace, 1);
            execl(g_self, g_self, "trace-case", (char*)NULL);
            _exit(3);
        }
        int status = 0;
        waitpid(pid, &status, 0);
        CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a core's flow trace writes its own file, never the core's");
        unlink(trace);
    }
    {
        char pool[] = "/tmp/avra-cores-pool-XXXXXX";
        if (!mkdtemp(pool)) return 1;
        pid_t pid = fork();
        if (pid == 0) {
            setenv("AVRA_MEM_POOL_DIR", pool, 1);
            setenv("AVRA_MEM_POOL_MB", "1024", 1);
            execl(g_self, g_self, "pool-case", (char*)NULL);
            _exit(3);
        }
        int status = 0;
        waitpid(pid, &status, 0);
        CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a core holds none of its supervisor's memory slots");
    }
    {
        Outcome o = supervised(flushed_once);
        CHECK(exited(o, 0) && !strcmp(o.out, "once"), "unflushed output reaches the page once");
    }
    {
        if (pipe(g_marks) != 0) return 1;
        Outcome o = supervised(tasks_stay);
        close(g_marks[1]);
        char got[8] = {0};
        read_all(g_marks[0], got, sizeof got, "every process that could write a mark to end");
        close(g_marks[0]);
        CHECK(exited(o, 0) && strlen(got) == 2 && strchr(got, 'p') && strchr(got, 'r'), "a task spawned before the fork runs in the supervisor alone");
    }

    CHECK(forked_with_timer_tasks() == 0, "a forked child cancels and waits on timer tasks made before the fork");

    printf("cores: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}
