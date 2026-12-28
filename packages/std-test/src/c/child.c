// A copy of this process, running one thing: what it says, what it tells, and how it ends.
// glibc declares `nftw` only under a feature macro, which precedes the first include; Darwin needs none.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <ftw.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "avra_runtime.h"

typedef struct { char* at; size_t len, room; } Text;
typedef struct Kid {
    struct Kid* next;
    int64_t id, began, micros, limit, status;
    pid_t pid;
    int said_fd, told_fd, errs_fd, leaf, slow, leaked, over;
    Text said, told, errs;
    char* scratch;  // a leaf's own TMPDIR, none for any other
} Kid;

// How a child ended, past a status: it left a process behind, or ran out of time.
enum { LEAKED = 1000, SLOW = 1001 };

// The scheduler of a copy made its own: the descriptors it watches and the poller it watches them by are the process it was
// copied from's until it is told, and where they are shared a wake meant for one is another's.
void avra_fiber_forked(void);

// A CASE RUNS ON THE VIRTUAL CLOCK unless the setting says the wall's: a sleep in it takes no time, and a wait on the world
// still takes the world's. A clock of its own begins with the case's process.
int64_t avra_case_clock_virtual(void);
void avra_clock_run_begins(void);
void avra_clock_virtual(int64_t on);

static Kid* kids;
static int64_t made;
static int tell_fd = -1;
static int seats[2] = {-1, -1};  // a seat for each leaf that may run at once, one octet each

// A LEAF'S OWN SCRATCH: cases run beside each other, in one run and in runs beside it, so a temporary directory shared
// by name crosses between them. Each leaf runs with a directory `mkdtemp` makes under TMPDIR, unique whatever process
// made it, as its TMPDIR — the processes it starts inherit it — and the directory is let go when the leaf ends. A case
// that cannot have one does not run.
void avra_trap(const char* msg) __attribute__((noreturn));

static char* scratch_made(void) {
    const char* base = getenv("TMPDIR");
    char at[1024];
    snprintf(at, sizeof at, "%s/avra-case-XXXXXX", base && *base ? base : "/tmp");
    if (mkdtemp(at)) {
        char* made = strdup(at);
        if (made) return made;
        int lost = errno;
        rmdir(at);
        errno = lost;
    }
    char why[1200];
    snprintf(why, sizeof why, "a case runs with a scratch directory of its own, and none could be made as %s: %s", at,
             strerror(errno));
    avra_trap(why);
}

static int removed(const char* path, const struct stat* s, int flag, struct FTW* at) {
    (void)s, (void)flag, (void)at;
    return remove(path);
}

static void scratch_gone(Kid* k) {
    if (!k->scratch) return;
    nftw(k->scratch, removed, 16, FTW_DEPTH | FTW_PHYS);
    free(k->scratch);
    k->scratch = NULL;
}

static int64_t micros_now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000LL + t.tv_nsec / 1000;
}

static Kid* kid_of(int64_t id) {
    for (Kid* k = kids; k; k = k->next) if (k->id == id) return k;
    return NULL;
}

static void added(Text* t, const char* from, size_t n) {
    if (t->len + n + 1 > t->room) t->at = realloc(t->at, t->room = (t->len + n + 1) * 2);
    memcpy(t->at + t->len, from, n);
    t->len += n;
}

// What stands in a pipe now; whether it may still say more.
static int drained(int fd, Text* into) {
    static char held[65536];
    for (;;) {
        ssize_t n = read(fd, held, sizeof held);
        if (n > 0) added(into, held, (size_t)n);
        else if (n == 0) return 0;
        else if (errno != EINTR) return errno == EAGAIN;
    }
}

// A child ends with the process that made it, and so does all it made, whose seats another may take.
static void ended_by(int sig) {
    for (Kid* k = kids; k; k = k->next) {
        if (k->over) continue;
        kill(k->leaf ? -k->pid : k->pid, k->leaf ? SIGKILL : sig);
        if (k->leaf && seats[1] >= 0 && write(seats[1], "s", 1) < 0) continue;
    }
    _exit(128 + sig);
}

// How long the output of a leaf that ended may stay open with nobody left to write to it, in microseconds.
enum { CLOSED_WITHIN = 100000 };

static void settled(Kid* k, int status) {
    k->micros = micros_now() - k->began;
    k->over = 1;
    int open = drained(k->said_fd, &k->said);
    drained(k->told_fd, &k->told);
    if (k->errs_fd >= 0) drained(k->errs_fd, &k->errs), close(k->errs_fd);
    if (k->leaf && kill(-k->pid, SIGKILL) == 0) k->leaked = 1;
    // the kernel may close what a process held a moment after that process is reaped; one left running holds it on
    struct pollfd said = {k->said_fd, POLLIN, 0};
    for (int64_t by = micros_now() + CLOSED_WITHIN; k->leaf && open && micros_now() < by;) {
        poll(&said, 1, 10);
        open = drained(k->said_fd, &k->said);
    }
    if (k->leaf && open) k->leaked = 1;
    scratch_gone(k);
    close(k->said_fd);
    close(k->told_fd);
    if (k->leaf && seats[1] >= 0) while (write(seats[1], "s", 1) < 0 && errno == EINTR) {}
    k->status = k->slow ? SLOW : k->leaked ? LEAKED : WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}

// Reads what every child says until one ends, or `also` may be read: the child, or none.
static Kid* waited(int also) {
    for (;;) {
        if (tell_fd >= 0 && getppid() == 1) ended_by(SIGTERM);
        struct pollfd fds[512];
        int n = 0;
        if (also >= 0) fds[n++] = (struct pollfd){also, POLLIN, 0};
        for (Kid* k = kids; k; k = k->next) {
            if (k->over) continue;
            int status;
            if (waitpid(k->pid, &status, WNOHANG) == k->pid) { settled(k, status); return k; }
            if (k->limit && !k->slow && (k->leaf || !k->told.len) && micros_now() - k->began > k->limit) {
                k->slow = 1;
                kill(k->leaf ? -k->pid : k->pid, k->leaf ? SIGKILL : SIGTERM);
            }
            if (n + 3 > 512) continue;
            if (drained(k->said_fd, &k->said)) fds[n++] = (struct pollfd){k->said_fd, POLLIN, 0};
            if (drained(k->told_fd, &k->told)) fds[n++] = (struct pollfd){k->told_fd, POLLIN, 0};
            if (k->errs_fd >= 0 && drained(k->errs_fd, &k->errs)) fds[n++] = (struct pollfd){k->errs_fd, POLLIN, 0};
        }
        if (also < 0 && !kids) return NULL;
        poll(fds, (nfds_t)n, n > (also >= 0) ? 2 : 1);
        if (also >= 0 && (fds[0].revents & POLLIN)) return NULL;
    }
}

// How many leaves may run at once, of this process and every copy of it.
void avra_test_seats(int64_t n) {
    if (seats[0] >= 0 || pipe(seats)) return;
    fcntl(seats[0], F_SETFL, O_NONBLOCK);
    fcntl(seats[0], F_SETFD, FD_CLOEXEC);
    fcntl(seats[1], F_SETFD, FD_CLOEXEC);
    for (int64_t i = 0; i < n; i++) if (write(seats[1], "s", 1) < 0) return;
}

// Another process: 0 in the copy, its id here, -1 where none can be made. A leaf takes a seat first, stands in
// a group of its own, and is stopped once it has run `limit` microseconds, whoever made it gone or not; any other,
// once it has told nothing in them. Where `apart`, what it writes to its standard error is kept apart from what it
// prints.
int64_t avra_test_forked(int64_t leaf, int64_t limit, int64_t apart) {
    char seat;
    while (leaf && seats[0] >= 0 && read(seats[0], &seat, 1) != 1) waited(seats[0]);
    int said[2], told[2], errs[2] = {-1, -1};
    if (pipe(said) || pipe(told) || (apart && pipe(errs))) return -1;
    char* scratch = leaf ? scratch_made() : NULL;
    fflush(NULL);
    pid_t pid = fork();
    if (pid < 0) {
        if (scratch) rmdir(scratch), free(scratch);
        return -1;
    }
    if (pid == 0) {
        avra_fiber_forked();
        if (leaf && limit) alarm((unsigned)(limit / 1000000) + 2);
        if (leaf) setpgid(0, 0);
        if (scratch) setenv("TMPDIR", scratch, 1);
        signal(SIGTERM, leaf ? SIG_DFL : ended_by);
        signal(SIGINT, leaf ? SIG_DFL : ended_by);
        kids = NULL;
        if (leaf) seats[0] = seats[1] = -1;
        if (leaf && avra_case_clock_virtual()) avra_clock_run_begins(), avra_clock_virtual(1);
        dup2(open("/dev/null", O_RDONLY), 0);
        dup2(said[1], 1);
        dup2(apart ? errs[1] : said[1], 2);
        close(said[0]), close(said[1]), close(told[0]);
        if (apart) close(errs[0]), close(errs[1]);
        tell_fd = told[1];
        fcntl(tell_fd, F_SETFD, FD_CLOEXEC);
        return 0;
    }
    if (leaf) setpgid(pid, pid);
    else signal(SIGINT, ended_by), signal(SIGTERM, ended_by);
    close(said[1]), close(told[1]);
    if (apart) close(errs[1]), fcntl(errs[0], F_SETFL, O_NONBLOCK), fcntl(errs[0], F_SETFD, FD_CLOEXEC);
    Kid* k = calloc(1, sizeof *k);
    *k = (Kid){kids, ++made, micros_now(), 0, limit, 0, pid, said[0], told[0], errs[0], (int)leaf, 0, 0, 0, {0}, {0}, {0}, scratch};
    fcntl(said[0], F_SETFL, O_NONBLOCK), fcntl(told[0], F_SETFL, O_NONBLOCK);
    fcntl(said[0], F_SETFD, FD_CLOEXEC), fcntl(told[0], F_SETFD, FD_CLOEXEC);
    kids = k;
    return k->id;
}

// The next child to end: its id, or 0 where none is left.
int64_t avra_test_ended(void) {
    for (Kid* k = kids; k; k = k->next) if (k->over == 1) return k->over = 2, k->id;
    int left = 0;
    for (Kid* k = kids; k; k = k->next) left |= !k->over;
    if (!left) return 0;
    Kid* k = waited(-1);
    k->over = 2;
    return k->id;
}

void avra_test_tell(const char* text) {
    size_t n = strlen(text);
    while (n) {
        ssize_t w = write(tell_fd, text, n);
        if (w < 0 && errno != EINTR) return;
        if (w > 0) text += w, n -= (size_t)w;
    }
}

int64_t avra_test_told_to(void) { return tell_fd; }
void avra_test_tells(int64_t fd) { tell_fd = (int)fd; }
void avra_test_leaves(int64_t status) { fflush(NULL); _exit((int)status); }
int64_t avra_test_status(int64_t id) { return kid_of(id)->status; }
int64_t avra_test_micros(int64_t id) { return kid_of(id)->micros; }

// What a child printed (0), told (1), or wrote to its standard error where kept apart (2).
static const Text* text_of(Kid* k, int64_t which) { return which == 2 ? &k->errs : which ? &k->told : &k->said; }
int64_t avra_test_length(int64_t id, int64_t which) { return (int64_t)text_of(kid_of(id), which)->len; }
const void* avra_test_text(int64_t id, int64_t which) { return text_of(kid_of(id), which)->at; }

// What a child that ended said and told is let go.
void avra_test_done(int64_t id) {
    for (Kid** at = &kids; *at; at = &(*at)->next) {
        if ((*at)->id != id) continue;
        Kid* k = *at;
        *at = k->next;
        free(k->said.at), free(k->told.at), free(k->errs.at), free(k);
        return;
    }
}

// Text with no line's end, on the screen when this returns.
void avra_test_write(const char* text) { fputs(text, stdout), fflush(stdout); }

// Whether this process's host links Mach-O objects, else ELF.
int64_t avra_host_macho(void) {
#ifdef __APPLE__
    return 1;
#else
    return 0;
#endif
}
