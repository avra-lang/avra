// THE LISTING AND ITS DOOR: `avra_tasks_listed` names every live task —
// where it was spawned and what it waits on — and a process that has
// spawned answers an ask file plus SIGURG with it at its next switch.
// Each scene runs as a child of this test, which asks it as
// `avra3 trace --pid <pid>` would.
//
// NO VERDICT RESTS ON A TIME. Two signals sent before the first is
// delivered are one, and a program kept from its core has not switched,
// so an asker who only waits a while cannot tell what its ask met. A
// scene therefore says what became of it: `h` for each signal its
// handler has seen through, `t` once it has switched since. One that
// sleeps in the poller is asked again only once it is seen asleep.
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dirent.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "../avra_box.h"
#include "../avra_fiber.h"
#include "../avra_runtime.h"
#include "awaited.h"

// Text the binary carries, laid as the backend lays a literal: a STATIC header, sixteen-aligned, its
// length beside it. A bare C literal is no box, and whatever sits sixteen bytes before it is read
// as its header.
#define SITE(text) (__extension__({ static _Alignas(16) const struct { Header h; char s[sizeof(text)]; } site_ = { { AVRA_TAG, -1, 0, sizeof(text) - 1 }, text }; site_.s; }))

static int g_checks = 0;
static int g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "tasks_door_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

typedef void* (*Code)(void*);
static void* spawn1(Code code, void* a) {
    void* body = avra_array_sized(2);
    avra_array_push(body, (int64_t)(uintptr_t)code);
    avra_array_push(body, (int64_t)(uintptr_t)a);
    void* task = avra_task_spawn(body);
    avra_rc_release(body);
    return task;
}
static void* cap(void* box) { return (void*)(uintptr_t)((AvraArray*)box)->data[1]; }

// How long a task that sleeps in a scene sleeps: past any run of it.
enum { ASLEEP_MS = 3600 * 1000 };

static int g_said_fd = -1;
static void said(char what) {
    ssize_t w = write(g_said_fd, &what, 1);
    (void)w;
}
// The scene has spawned and filed its waits: the asker may ask this process.
static void ready(void) {
    char line[24];
    int n = snprintf(line, sizeof line, "r%d\n", (int)getpid());
    ssize_t w = write(g_said_fd, line, (size_t)n);
    (void)w;
}
// The program's own handler, which the door calls once its own work is done.
static volatile sig_atomic_t g_heard;
static void says_heard(int sig) {
    (void)sig;
    g_heard = 1;
    said('h');
}

// THE DOOR'S DIRECTORY for every scene: `AVRA_TASKS_DIR`, a 0700
// directory of this test's own, made fresh under one made by `mkdtemp`
// — never a shared name, and never `chmod`, which follows a link.
static char g_root[128];
static char g_dir[200];
static const char* door_dir(void) {
    // LICENSED compiler.setting_read_by_hand: a runtime test reading back the variable it set for its child
    const char* set = getenv("AVRA_TASKS_DIR");
    snprintf(g_dir, sizeof g_dir, "%s/", set ? set : "");
    return g_dir;
}

// A directory of this test's, emptied and removed.
static void gone(const char* name) {
    char dir[200];
    snprintf(dir, sizeof dir, "%s/%s", g_root, name);
    DIR* d = opendir(dir);
    for (struct dirent* e; d && (e = readdir(d));) {
        if (e->d_name[0] == '.' && (!e->d_name[1] || (e->d_name[1] == '.' && !e->d_name[2]))) continue;
        char file[400];
        snprintf(file, sizeof file, "%s/%s", dir, e->d_name);
        unlink(file);
    }
    if (d) closedir(d);
    rmdir(dir);
}

// The door's directory a scene is told, made here, 0700.
static void door_at(const char* name, mode_t mode) {
    char dir[200];
    snprintf(dir, sizeof dir, "%s/%s", g_root, name);
    mkdir(dir, mode);
    setenv("AVRA_TASKS_DIR", dir, 1);
}

// ── the scenes, each run alone in a child ───────────────────────

static void* on_gate(void* self) {
    avra_wait_gate(cap(self), 0, 0);
    avra_wait_park();
    return NULL;
}
static void* on_fd(void* self) {
    avra_fiber_park_fd((int64_t)(intptr_t)cap(self), 0, -1);
    return NULL;
}
static void* on_time(void* self) {
    (void)self;
    avra_fiber_sleep(ASLEEP_MS);
    return NULL;
}
static void* joins(void* self) {
    avra_rc_release(avra_task_join(cap(self)));
    return NULL;
}
static void* yields(void* self) {
    (void)self;
    for (;;) {
        avra_fiber_yield();
        if (!g_heard) continue;
        g_heard = 0;
        avra_fiber_yield();
        said('t');
    }
}
__attribute__((noreturn)) static void spins_on(void) {
    for (volatile int64_t turn = 0;; turn++) {}
}
static void* spins(void* self) {
    (void)self;
    ready();
    spins_on();
}

static void* rests_in_a_scan(void* self) {
    if (avra_wait_enter(SITE("pkg/main.av:12")) != 0) return NULL;
    avra_wait_gate(cap(self), 0, 0);
    avra_wait_until(avra_now_ns() + (int64_t)ASLEEP_MS * 1000000, 1, 0);
    avra_wait_rest();
    return NULL;
}
static void* rests_then_sleeps(void* self) {
    if (avra_wait_enter(SITE("pkg/main.av:20")) != 0) return NULL;
    avra_wait_gate(cap(self), 0, 0);
    avra_wait_rest();
    avra_fiber_sleep(ASLEEP_MS);
    return NULL;
}
static void* parks_on_nothing(void* self) {
    (void)self;
    avra_wait_park();
    return NULL;
}

// A task resting in a scan, one that rested, was claimed and now
// sleeps, and one parked on nothing, listed by a direct call.
static int rested_scene(void) {
    void* rung = avra_gate_new();
    spawn1(rests_in_a_scan, avra_gate_new());
    spawn1(rests_then_sleeps, rung);
    spawn1(parks_on_nothing, NULL);
    avra_fiber_yield();
    avra_gate_claim(rung);
    avra_fiber_yield();
    avra_tasks_listed(stdout);
    fflush(stdout);
    _exit(0);
}

// A task in every state, listed by a direct call.
static int listed_scene(void) {
    int p[2];
    if (pipe(p) != 0) return 9;
    void* gated = spawn1(on_gate, avra_gate_new());
    spawn1(on_fd, (void*)(intptr_t)p[0]);
    spawn1(on_time, NULL);
    spawn1(joins, gated);
    avra_fiber_yield();
    spawn1(on_time, NULL);
    avra_tasks_listed(stdout);
    fflush(stdout);
    _exit(0);
}

// Tasks that only ever yield to each other: no timer, no descriptor —
// the switch's fast path alone, until it is asked.
static int yielding_scene(void) {
    signal(SIGURG, says_heard);
    void* a = spawn1(yields, NULL);
    spawn1(yields, NULL);
    avra_fiber_yield();
    ready();
    avra_rc_release(avra_task_join(a));
    return 0;
}

// The program asleep in the poller with nothing to wake it.
static int polled_scene(void) {
    int p[2];
    if (pipe(p) != 0) return 9;
    signal(SIGURG, says_heard);
    spawn1(on_gate, avra_gate_new());
    avra_fiber_yield();
    ready();
    avra_fiber_park_fd(p[0], 0, -1);
    return 0;
}

// A task that never switches.
static int spinning_scene(void) {
    signal(SIGURG, says_heard);
    void* t = spawn1(spins, NULL);
    avra_rc_release(avra_task_join(t));
    return 0;
}

// A child forked after its parent spawned, asked under its own id: it
// is the one ready, and sleeps in the poller; the parent sleeps too.
static int forked_scene(void) {
    int p[2];
    if (pipe(p) != 0) return 9;
    spawn1(on_gate, avra_gate_new());
    avra_fiber_yield();
    pid_t child = fork();
    if (child == 0) {
        avra_fiber_forked();
        spawn1(on_gate, avra_gate_new());
        avra_fiber_yield();
        alarm(WHOLE_S);
        ready();
        avra_fiber_park_fd(p[0], 0, -1);
        _exit(0);
    }
    avra_fiber_park_fd(p[0], 0, -1);
    return 0;
}

// The program asleep on a pipe the asker fills a byte at a time: it
// wakes, reads, and sleeps again — so an ask lands anywhere around the
// world's sleep.
static int pipeloop_scene(int fd) {
    spawn1(on_gate, avra_gate_new());
    avra_fiber_yield();
    ready();
    for (char b;;) {
        avra_fiber_park_fd(fd, 0, -1);
        ssize_t got = read(fd, &b, 1);
        if (got <= 0) return 0;
    }
}

// Asleep on a pipe; each byte the asker sends moves the door's directory
// to the one named next — as a login's own directory appears to a
// program started outside it — and is answered `t` once it has.
static int rechosen_scene(int fd) {
    spawn1(on_gate, avra_gate_new());
    avra_fiber_yield();
    ready();
    for (char b;;) {
        avra_fiber_park_fd(fd, 0, -1);
        ssize_t got = read(fd, &b, 1);
        if (got <= 0) return 0;
        // LICENSED compiler.setting_read_by_hand: a runtime test's own hand-off between its phases
        setenv("AVRA_TASKS_DIR", getenv("AVRA_TASKS_DIR_NEXT"), 1);
        said('t');
    }
}

// A hundred thousand tasks, so a listing takes long enough to be asked
// again while it is written; the program asleep in the poller.
static int crowded_scene(void) {
    int p[2];
    if (pipe(p) != 0) return 9;
    for (int i = 0; i < 100000; i++) spawn1(on_time, NULL);
    ready();
    avra_fiber_park_fd(p[0], 0, -1);
    return 0;
}

// An evaluated program's task taken from the policy, then spinning:
// the host's own task is not the one running.
static int vspin_scene(void) {
    signal(SIGURG, says_heard);
    int64_t root = avra_vtask_new_at(0, 0);
    int64_t five = avra_vtask_new_at(0, 5);
    (void)root;
    avra_vtask_ready(five);
    if (avra_vtask_next() != five) return 9;
    ready();
    spins_on();
}

// A SIGURG handler the program installed before it spawned: still called.
static char g_prior_mark[256];
static void prior_urg(int sig) {
    (void)sig;
    int fd = open(g_prior_mark, O_WRONLY | O_CREAT, 0600);
    if (fd >= 0) close(fd);
}
static int prior_scene(void) {
    int p[2];
    if (pipe(p) != 0) return 9;
    snprintf(g_prior_mark, sizeof g_prior_mark, "%savra-tasks.%d.prior", door_dir(), (int)getpid());
    signal(SIGURG, prior_urg);
    spawn1(on_gate, avra_gate_new());
    avra_fiber_yield();
    ready();
    avra_fiber_park_fd(p[0], 0, -1);
    return 0;
}

// A task asked while it spins, which forks: the child owes nothing of
// its parent's ask, spins in its turn, and is asked once.
static void* forks_spinning(void* self) {
    (void)self;
    raise(SIGURG);
    pid_t child = fork();
    if (child == 0) {
        avra_fiber_forked();
        alarm(WHOLE_S);
        ready();
        spins_on();
    }
    return NULL;
}
static int forked_asked_scene(void) {
    signal(SIGURG, says_heard);
    void* t = spawn1(forks_spinning, NULL);
    avra_rc_release(avra_task_join(t));
    pause();
    return 0;
}

// A process that never spawned: the signal's own default. It ends well
// once the asker, which has signalled it by then, says so.
static int unspawned_scene(int fd) {
    ready();
    char told;
    return read(fd, &told, 1) == 1 ? 0 : 9;
}

// ── the asker ───────────────────────────────────────────────────

typedef struct { pid_t pid, scene; int said; char ask[256], out[256]; } Child;

// Reads what the child says up to `letter`; a child that hangs or ends before it fails the test, which says `what` it waited for.
static void await_said(const Child* c, char letter, const char* what) {
    for (char b = 0; b != letter;) {
        struct pollfd told = { .fd = c->said, .events = POLLIN };
        if (poll(&told, 1, HANG_MS) <= 0) awaited_never(what);
        if (read(c->said, &b, 1) != 1) {
            fprintf(stderr, "tasks_door_test: the scene ended before %s\n", what);
            exit(1);
        }
    }
}

// The process the scene says to ask, past its `r`.
static pid_t await_named(const Child* c) {
    await_said(c, 'r', "the scene to be ready");
    long long pid = 0;
    for (char b; read(c->said, &b, 1) == 1 && b != '\n';) pid = pid * 10 + (b - '0');
    return (pid_t)pid;
}

static Child scene_with(const char* self, const char* name, int extra) {
    int p[2];
    if (pipe(p) != 0) { perror("pipe"); exit(1); }
    Child c;
    c.scene = fork();
    if (c.scene == 0) {
        close(p[0]);
        char fd[16], more[16];
        snprintf(fd, sizeof fd, "%d", p[1]);
        snprintf(more, sizeof more, "%d", extra);
        execl(self, self, name, fd, more, (char*)NULL);
        _exit(9);
    }
    close(p[1]);
    c.said = p[0];
    c.pid = await_named(&c);
    snprintf(c.ask, sizeof c.ask, "%savra-tasks.%d.ask", door_dir(), (int)c.pid);
    snprintf(c.out, sizeof c.out, "%savra-tasks.%d", door_dir(), (int)c.pid);
    unlink(c.out);
    return c;
}

static Child scene(const char* self, const char* name) { return scene_with(self, name, -1); }

static void asked(const Child* c) {
    int fd = open(c->ask, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (fd >= 0) close(fd);
}

// What the child has answered by now, or "" — read into `buf`.
static const char* answered(const Child* c, char* buf, size_t cap) {
    buf[0] = 0;
    FILE* f = fopen(c->out, "r");
    if (!f) return buf;
    size_t n = fread(buf, 1, cap - 1, f);
    buf[n] = 0;
    fclose(f);
    return buf;
}

// One signal, seen through by the scene's handler: the next is never taken with it.
static void signalled(const Child* c) {
    kill(c->pid, SIGURG);
    await_said(c, 'h', "the scene to handle a signal");
}

// How a scene shows that it has switched since its last signal.
static void await_switched(const Child* c) { await_said(c, 't', "the scene's tasks to switch after a signal"); }
static void await_asleep(const Child* c) { AWAIT(asleep(c->pid), "the scene to sleep in the poller"); }

// ASKED AS `avra3 trace --pid` ASKS: a signal, a while, and again. One signal
// is never the whole ask — a zero the handler stores can be lost to a
// switch it interrupted, and a sleep can begin just past it — and a
// second is sent only to a program that has `rested`, switched or
// asleep, since the first.
static const char* asked_again(const Child* c, void (*rested)(const Child*), char* buf, size_t cap) {
    int64_t began = awaited_now();
    while (!answered(c, buf, cap)[0]) {
        if (awaited_hung(began)) awaited_never("the answer to an ask sent again and again");
        rested(c);
        kill(c->pid, SIGURG);
        for (int nap = 0; nap < 100 && !answered(c, buf, cap)[0]; nap++) awaited_nap();
    }
    return buf;
}

// A sleeper's one signal, and what stands once it sleeps again: the world's path has looked for the ask by then.
static const char* asked_asleep(const Child* c, char* buf, size_t cap) {
    await_asleep(c);
    signalled(c);
    await_asleep(c);
    return answered(c, buf, cap);
}

// Whether the child is writing its listing, whose half stands beside the ask, or has written one.
static int writing(const Child* c) {
    char half[sizeof c->out + 4];
    snprintf(half, sizeof half, "%s.tmp", c->out);
    return access(half, F_OK) == 0 || access(c->out, F_OK) == 0;
}

static int ended(Child* c) {
    kill(c->pid, SIGKILL);
    if (c->scene != c->pid) kill(c->scene, SIGKILL);
    int status = 0;
    waitpid(c->scene, &status, 0);
    close(c->said);
    unlink(c->ask);
    unlink(c->out);
    return status;
}

static int alive(const Child* c) { return kill(c->pid, 0) == 0; }

// Every line `ts=<n> <event> id=<n>…`, as the trace's reader reads one.
static int every_line_traced(const char* buf) {
    for (const char* at = buf; *at; ) {
        const char* end = strchr(at, '\n');
        if (!end) return 0;
        long long ts = 0, id = 0;
        char word[32];
        if (sscanf(at, "ts=%lld %31s id=%lld", &ts, word, &id) != 3) return 0;
        at = end + 1;
    }
    return buf[0] != 0;
}

// The handler's line, as `said` then ` pid=<pid>`.
static int unswitched_by(const char* buf, const char* said, pid_t pid) {
    char want[96];
    snprintf(want, sizeof want, "%s pid=%d\n", said, (int)pid);
    return strstr(buf, want) != NULL;
}

// What `scene` listed, run alone in a child; its status, and its pid.
static int scene_listed(const char* self, const char* scene, char* buf, size_t cap, pid_t* who) {
    int p[2];
    if (pipe(p) != 0) { perror("pipe"); exit(1); }
    pid_t pid = fork();
    if (pid == 0) {
        dup2(p[1], 1);
        close(p[0]);
        execl(self, self, scene, "-1", (char*)NULL);
        _exit(9);
    }
    close(p[1]);
    memset(buf, 0, cap);
    size_t got = 0;
    for (ssize_t n; got < cap - 1 && (n = read(p[0], buf + got, cap - 1 - got)) > 0;) got += (size_t)n;
    close(p[0]);
    int status = 0;
    waitpid(pid, &status, 0);
    *who = pid;
    return status;
}

// Whether the listing holds `prefix` followed by a time still to wait
// that is positive and no more than the span the task asked for: the
// clock between the ask and the listing is the run's, never the test's.
static int due_within(const char* buf, const char* prefix, long long span_ms) {
    const char* at = strstr(buf, prefix);
    if (!at) return 0;
    long long left = strtoll(at + strlen(prefix), NULL, 10);
    return left > 0 && left <= span_ms;
}

// Whether the listing holds `prefix` followed by a rest, its line's end after it, that is no longer than `most_ms`: how long
// the scene itself ran, which no rest in it outlasts however slowly it ran.
static int rested_within(const char* buf, const char* prefix, long long most_ms) {
    const char* at = strstr(buf, prefix);
    if (!at) return 0;
    char* end;
    long long rested = strtoll(at + strlen(prefix), &end, 10);
    return end != at + strlen(prefix) && *end == '\n' && rested >= 0 && rested <= most_ms;
}

static void rested_listing(const char* self) {
    char buf[4096];
    pid_t pid;
    int64_t began = avra_now_ns();
    int status = scene_listed(self, "rested", buf, sizeof buf, &pid);
    long long ran_ms = (long long)((avra_now_ns() - began) / 1000000);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "the rested scene runs");
    CHECK(every_line_traced(buf), "every line of it is a trace's line");
    CHECK(strstr(buf, " park id=1 src=gate:0x") != NULL && due_within(buf, " park id=1 src=at arm=1:0 due_in=", ASLEEP_MS), "a task resting in a scan lists each arm it filed, a time with how long until it is due");
    CHECK(rested_within(buf, " select id=1 site=pkg/main.av:12 for=", ran_ms), "and where its wait was written, and how long it has rested");
    CHECK(strstr(buf, " select id=2 ") == NULL && due_within(buf, " park id=2 src=at arm=0:0 due_in=", ASLEEP_MS), "a task that rested, was claimed and now sleeps rests in no scan");
    CHECK(strstr(buf, " park id=3 src=none arm=0:0\n") != NULL, "a task parked on nothing says so");
    CHECK(strstr(buf, " park id=1 src=none") == NULL && strstr(buf, " park id=2 src=none") == NULL, "and no task that waits on something does");
}

static void listing(const char* self) {
    char buf[4096];
    pid_t pid;
    int status = scene_listed(self, "listed", buf, sizeof buf, &pid);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "the listed scene runs");
    CHECK(every_line_traced(buf), "every line of the listing is a trace's line");
    char whose[64];
    snprintf(whose, sizeof whose, " listing id=0 pid=%d\n", (int)pid);
    CHECK(strstr(buf, whose) != NULL && strstr(buf, whose) == strchr(buf, ' '), "the listing names its process first");
    CHECK(strstr(buf, " spawn id=0") == NULL && strstr(buf, " park id=0 ") == NULL && strstr(buf, " join id=0 ") == NULL, "the program's own run, running, files nothing");
    CHECK(strstr(buf, " spawn id=1\n") != NULL && strstr(buf, " site id=1 0x") != NULL, "a task's spawn and its code, where it carries no line");
    CHECK(strstr(buf, " park id=1 src=gate:0x") != NULL, "a task on a gate");
    CHECK(strstr(buf, " park id=2 src=fd:r:") != NULL, "a task on a descriptor, read");
    CHECK(due_within(buf, " park id=3 src=at arm=0:0 due_in=", ASLEEP_MS), "a task asleep, and how long until its time");
    CHECK(strstr(buf, " select id=") == NULL && strstr(buf, "src=none") == NULL, "no task of these rests in a scan or parks on nothing");
    CHECK(strstr(buf, " join id=4 on=1\n") != NULL && strstr(buf, " park id=4 ") == NULL, "a join names the task it waits for, and its gate is the join's");
    CHECK(strstr(buf, " spawn id=5\n") != NULL && strstr(buf, " park id=5 ") == NULL, "a task that has not run waits on nothing");
    CHECK(strstr(buf, " age id=1 ms=") != NULL, "a task says how long ago it was spawned, at most");
    const char* one = strstr(buf, " spawn id=1\n");
    const char* four = strstr(buf, " spawn id=4\n");
    CHECK(one && four && one < four, "oldest first");
}

static void door(const char* self) {
    char buf[4096];
    // Asked forty times: a signal can land between the countdown's load
    // and store and lose its zero, so the next one must bring the listing
    // — never the line that says no task switched.
    // Each ask is written the moment the last answer is read: the ask is
    // taken before the answer stands, so a new one is never taken with it.
    door_at("door", 0700);
    Child c = scene(self, "yielding");
    int listed_each = 1, never_unswitched = 1;
    for (int turn = 0; turn < 40 && listed_each; turn++) {
        unlink(c.out);
        asked(&c);
        int64_t began = awaited_now();
        do {
            if (awaited_hung(began)) awaited_never("tasks that only yield to answer an ask");
            signalled(&c);
            await_switched(&c);
        } while (!answered(&c, buf, sizeof buf)[0]);
        listed_each &= strstr(buf, " spawn id=1\n") != NULL && strstr(buf, " spawn id=2\n") != NULL;
        never_unswitched &= strstr(buf, "unswitched") == NULL;
    }
    CHECK(listed_each, "tasks that only yield answer at their next switch, every time");
    CHECK(never_unswitched, "and a switching program is never said not to switch");
    CHECK(access(c.ask, F_OK) != 0, "an answered ask is taken away");
    CHECK(alive(&c), "and the program runs on");
    ended(&c);

    c = scene(self, "polled");
    asked(&c);
    asked_again(&c, await_asleep, buf, sizeof buf);
    CHECK(strstr(buf, " park id=0 src=fd:r:") != NULL, "a program asleep in the poller is woken to answer");
    CHECK(alive(&c), "and sleeps on");
    ended(&c);

    c = scene(self, "polled");
    asked_asleep(&c, buf, sizeof buf);
    CHECK(buf[0] == 0, "a signal with no ask answers nothing");
    CHECK(alive(&c), "and harms nothing");
    ended(&c);

    c = scene(self, "polled");
    if (symlink("/dev/null", c.ask) == 0) {
        asked_asleep(&c, buf, sizeof buf);
        CHECK(buf[0] == 0, "an ask that is no plain file of ours answers nothing");
    }
    ended(&c);

    c = scene(self, "spinning");
    asked(&c);
    signalled(&c);
    CHECK(access(c.out, F_OK) != 0, "a task that does not switch answers nothing at the first ask");
    signalled(&c);
    answered(&c, buf, sizeof buf);
    CHECK(strncmp(buf, "ts=", 3) == 0 && strncmp(buf, "ts=0 ", 5) != 0 && unswitched_by(buf, " unswitched id=1", c.pid), "the second ask is answered by the handler itself, stamped with the time and its process");
    ended(&c);

    c = scene(self, "forked");
    char parent[256];
    snprintf(parent, sizeof parent, "%savra-tasks.%d", door_dir(), (int)c.scene);
    unlink(parent);
    asked(&c);
    asked_again(&c, await_asleep, buf, sizeof buf);
    CHECK(strstr(buf, " spawn id=2\n") != NULL && strstr(buf, " spawn id=1\n") == NULL, "a forked child answers under its own id, with its own tasks");
    CHECK(access(parent, F_OK) != 0, "and never under its parent's");
    ended(&c);

    // M1: an ask that lands around the world's sleep is answered, and
    // never by "has not switched" about a process that is asleep.
    int fill[2];
    if (pipe(fill) != 0) { perror("pipe"); exit(1); }
    c = scene_with(self, "pipeloop", fill[0]);
    close(fill[0]);
    int answered_each = 1, never_false = 1;
    for (int trial = 0; trial < 300 && answered_each; trial++) {
        unlink(c.out);
        asked(&c);
        ssize_t w = write(fill[1], "b", 1);
        (void)w;
        for (volatile int spin = 0; spin < (trial * 7919) % 4000; spin++) {}
        kill(c.pid, SIGURG);
        for (int nap = 0; nap < 100 && !answered(&c, buf, sizeof buf)[0]; nap++) awaited_nap();
        asked_again(&c, await_asleep, buf, sizeof buf);
        answered_each &= strstr(buf, "ts=") == buf;
        never_false &= strstr(buf, "unswitched") == NULL;
    }
    CHECK(answered_each, "an ask around the world's sleep is answered with the listing");
    CHECK(never_false, "and a sleeping process is never said not to switch");
    close(fill[1]);
    ended(&c);

    // the door's directory is chosen again at every answer
    char next[200];
    snprintf(next, sizeof next, "%s/next", g_root);
    mkdir(next, 0700);
    setenv("AVRA_TASKS_DIR_NEXT", next, 1);
    int moved[2];
    if (pipe(moved) != 0) { perror("pipe"); exit(1); }
    c = scene_with(self, "rechosen", moved[0]);
    close(moved[0]);
    asked(&c);
    asked_again(&c, await_asleep, buf, sizeof buf);
    int first_here = strstr(buf, "ts=") == buf;
    ssize_t sent = write(moved[1], "m", 1);
    (void)sent;
    await_said(&c, 't', "the scene to move its door");
    snprintf(c.ask, sizeof c.ask, "%s/avra-tasks.%d.ask", next, (int)c.pid);
    snprintf(c.out, sizeof c.out, "%s/avra-tasks.%d", next, (int)c.pid);
    asked(&c);
    asked_again(&c, await_asleep, buf, sizeof buf);
    CHECK(first_here && strstr(buf, "ts=") == buf, "a door's directory that moves is found again at the next answer");
    close(moved[1]);
    ended(&c);
    unsetenv("AVRA_TASKS_DIR_NEXT");

    // M2: asked again while a long listing is written, the listing stands.
    c = scene(self, "crowded");
    asked(&c);
    AWAIT_BY({ await_asleep(&c); kill(c.pid, SIGURG); for (int nap = 0; nap < 100 && !writing(&c); nap++) awaited_nap(); }, writing(&c), "a hundred thousand tasks to begin their listing");
    for (int more = 0; more < 4; more++) {
        kill(c.pid, SIGURG);
        awaited_nap();
    }
    AWAIT(answered(&c, buf, sizeof buf)[0], "a hundred thousand tasks to be listed");
    char tail[256] = {0};
    FILE* whole = fopen(c.out, "r");
    if (whole) {
        fseek(whole, -200, SEEK_END);
        size_t got = fread(tail, 1, sizeof tail - 1, whole);
        tail[got] = 0;
        fclose(whole);
    }
    CHECK(strstr(buf, "ts=") == buf && strstr(tail, " age id=100000 ") != NULL, "asks during a long listing never replace it");
    ended(&c);

    // M3: an evaluated program's spinning task is not named by the host's id.
    c = scene(self, "vspin");
    asked(&c);
    signalled(&c);
    signalled(&c);
    answered(&c, buf, sizeof buf);
    CHECK(strncmp(buf, "ts=", 3) == 0 && unswitched_by(buf, " unswitched id=0 evaluated", c.pid), "an evaluated program that does not switch is said so, with no task named");
    ended(&c);

    // a handler the program set first is still called, and the door answers
    c = scene(self, "prior");
    char mark[256];
    snprintf(mark, sizeof mark, "%savra-tasks.%d.prior", door_dir(), (int)c.pid);
    unlink(mark);
    asked(&c);
    asked_again(&c, await_asleep, buf, sizeof buf);
    CHECK(strstr(buf, "ts=") == buf, "a program with a SIGURG handler of its own still answers");
    CHECK(access(mark, F_OK) == 0, "and its own handler is still called");
    unlink(mark);
    ended(&c);

    // a forked child owes nothing of an ask its parent had not answered
    c = scene(self, "forked-asked");
    asked(&c);
    signalled(&c);
    answered(&c, buf, sizeof buf);
    CHECK(strstr(buf, "unswitched") == NULL, "a child's first ask is never taken for a second");
    signalled(&c);
    answered(&c, buf, sizeof buf);
    CHECK(unswitched_by(buf, " unswitched id=1", c.pid), "and its second, while it has not switched, is answered under its own id");
    ended(&c);

    // M5: a door directory others may write is no door
    door_at("wide", 0755);
    c = scene(self, "polled");
    asked(&c);
    asked_asleep(&c, buf, sizeof buf);
    CHECK(buf[0] == 0, "a door directory that is not the user's alone answers nothing");
    ended(&c);

    // M5: a door directory that is a link — another user's, aimed at a
    // directory of ours — answers nothing and writes nothing there
    char target[200], link[200];
    snprintf(target, sizeof target, "%s/target", g_root);
    snprintf(link, sizeof link, "%s/link", g_root);
    mkdir(target, 0700);
    int linked = symlink(target, link) == 0;
    setenv("AVRA_TASKS_DIR", link, 1);
    c = scene(self, "polled");
    asked(&c);
    asked_asleep(&c, buf, sizeof buf);
    char wrote[256];
    snprintf(wrote, sizeof wrote, "%s/avra-tasks.%d", target, (int)c.pid);
    CHECK(linked && buf[0] == 0, "a door directory that is a link answers nothing");
    CHECK(access(wrote, F_OK) != 0, "and writes nothing where the link points");
    ended(&c);
    door_at("door", 0700);

    // a relative directory is two places — the asker's and the program's —
    // and so no door
    // the program stands where the name would resolve, so only the rule
    // keeps it from answering there
    char here[512];
    char* stood = getcwd(here, sizeof here);
    char whole_self[512];
    snprintf(whole_self, sizeof whole_self, "%s/%s", stood ? here : ".", self);
    setenv("AVRA_TASKS_DIR", "door", 1);
    if (chdir(g_root) != 0) perror("chdir");
    c = scene(self[0] == '/' ? self : whole_self, "polled");
    if (stood && chdir(here) != 0) perror("chdir");
    snprintf(c.ask, sizeof c.ask, "%s/door/avra-tasks.%d.ask", g_root, (int)c.pid);
    snprintf(c.out, sizeof c.out, "%s/door/avra-tasks.%d", g_root, (int)c.pid);
    asked(&c);
    asked_asleep(&c, buf, sizeof buf);
    CHECK(buf[0] == 0, "a relative door directory answers nothing");
    ended(&c);
    door_at("door", 0700);

    // the default directory, with nothing set: the user's own
    unsetenv("AVRA_TASKS_DIR");
    char home[200];
    snprintf(home, sizeof home, "/run/user/%d", (int)geteuid());
    struct stat run;
    if (stat(home, &run) != 0 || run.st_uid != geteuid() || (run.st_mode & 077) != 0) {
        snprintf(home, sizeof home, "/tmp/avra-%d", (int)geteuid());
        mkdir(home, 0700);
    }
    c = scene(self, "polled");
    snprintf(c.ask, sizeof c.ask, "%s/avra-tasks.%d.ask", home, (int)c.pid);
    snprintf(c.out, sizeof c.out, "%s/avra-tasks.%d", home, (int)c.pid);
    asked(&c);
    asked_again(&c, await_asleep, buf, sizeof buf);
    CHECK(strstr(buf, " park id=0 src=fd:r:") != NULL, "with no directory set, the user's own is the door");
    ended(&c);
    door_at("door", 0700);

    int tell[2];
    if (pipe(tell) != 0) { perror("pipe"); exit(1); }
    c = scene_with(self, "unspawned", tell[0]);
    kill(c.pid, SIGURG);
    ssize_t told = write(tell[1], "e", 1);
    (void)told;
    int status = 0;
    waitpid(c.pid, &status, 0);
    close(c.said);
    close(tell[0]);
    close(tell[1]);
    CHECK(WIFEXITED(status) && WEXITSTATUS(status) == 0, "a process that never spawned ignores the signal");
}

int main(int argc, char** argv) {
    if (argc > 2) {
        alarm(WHOLE_S);
        g_said_fd = atoi(argv[2]);
        if (strcmp(argv[1], "listed") == 0) return listed_scene();
        if (strcmp(argv[1], "rested") == 0) return rested_scene();
        if (strcmp(argv[1], "yielding") == 0) return yielding_scene();
        if (strcmp(argv[1], "polled") == 0) return polled_scene();
        if (strcmp(argv[1], "spinning") == 0) return spinning_scene();
        if (strcmp(argv[1], "unspawned") == 0) return unspawned_scene(atoi(argv[3]));
        if (strcmp(argv[1], "forked") == 0) return forked_scene();
        if (strcmp(argv[1], "pipeloop") == 0) return pipeloop_scene(atoi(argv[3]));
        if (strcmp(argv[1], "crowded") == 0) return crowded_scene();
        if (strcmp(argv[1], "rechosen") == 0) return rechosen_scene(atoi(argv[3]));
        if (strcmp(argv[1], "vspin") == 0) return vspin_scene();
        if (strcmp(argv[1], "prior") == 0) return prior_scene();
        if (strcmp(argv[1], "forked-asked") == 0) return forked_asked_scene();
        return 9;
    }
    hang_watched(WHOLE_S, "the whole test to end");
    snprintf(g_root, sizeof g_root, "/tmp/avra-door-test.XXXXXX");
    if (!mkdtemp(g_root)) { perror("mkdtemp"); return 1; }
    door_at("door", 0700);
    listing(argv[0]);
    rested_listing(argv[0]);
    door(argv[0]);
    char link[200];
    snprintf(link, sizeof link, "%s/link", g_root);
    unlink(link);
    gone("door");
    gone("wide");
    gone("target");
    gone("next");
    rmdir(g_root);
    printf("tasks_door: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}
