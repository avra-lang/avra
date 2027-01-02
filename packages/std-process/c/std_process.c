/* @std/process's OWN C. Every entry point answers an int: a token, a
   count, a handle, a descriptor, a tagged status, or a NEGATIVE
   errno. No text and no bytes cross here — a child's output rides the
   runtime's descriptor rows, which are the only door that mints a
   managed box (docs/2026_09_07_PACKAGE_C_STANDARD.md §2.5).  */

// An older glibc names `posix_spawn_file_actions_addchdir_np` to GNU source alone.
#define _GNU_SOURCE
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <unistd.h>
#include <sys/stat.h>
#include <stdio.h>

/* ── The stage ────────────────────────────────────────────────────
   THE WORDS FOR THE NEXT SPAWN, LANDED ONE AT A TIME. A spawn used to
   take `List<string>` argv and envp, which works only while it is a
   runtime ROW: the evaluator holds a list as a HANDLE into its own
   table, never as a box, so a package's extern could not be handed
   one and `corpus/process` would have lost its second engine. Landing
   the words is this tree's land-then-act idiom a fourth time — after
   the descriptor scratch, the io listing and the extern frame's own
   slots.

   TWO PROPERTIES ARE STRUCTURAL HERE, NOT CHECKED, because a stage
   that can be written wrong will be:

   SPARSE IS UNSPELLABLE. There is no index in this API. `word`
   APPENDS and answers the new count, so there is no way to write the
   third word without having written the second — an index-keyed
   `word(i, text)` could be called with 0 and 2 and leave a hole that
   reads as an empty argument.

   STALE IS REFUSED. Every stage carries a GENERATION, and a token
   from an abandoned one is refused by every verb that takes it. A
   caller who stages words and then fails before spawning cannot have
   those words picked up by the next spawn — which is the failure a
   plain "clear on spawn" leaves open, since the abandoned stage is
   never reached by a spawn at all.

   THE EMPTY CASE IS THE FIRST CASE: a stage opened and spawned with
   NO words and NO variables is a child run with argv holding only its
   own name, which is a legitimate spawn and not an error.  */

enum { PROC_WORDS = 4096, PROC_STAGE_BYTES = 1 << 20 };

static char* g_words[PROC_WORDS];
static char* g_vars[PROC_WORDS];
static int64_t g_nwords, g_nvars, g_stage_bytes;

/* 0 means NO STAGE IS OPEN. It only ever rises, so a token from an
   abandoned or spent stage can never name a later one. */
static int64_t g_stage_gen;

static void stage_freed(void) {
    for (int64_t i = 0; i < g_nwords; i++) free(g_words[i]);
    for (int64_t i = 0; i < g_nvars; i++) free(g_vars[i]);
    g_nwords = 0;
    g_nvars = 0;
    g_stage_bytes = 0;
}

/* A stage opened, and any stage still standing abandoned with it — a
   caller who failed between staging and spawning leaves nothing the
   next caller can spend. Answers the token every other verb carries. */
int64_t avra_proc_stage(void) {
    stage_freed();
    return ++g_stage_gen;
}

/* The stage let go without spawning. Idempotent: a token that is
   already spent names no stage and there is nothing to abandon. */
int64_t avra_proc_unstage(int64_t token) {
    if (token != g_stage_gen || g_stage_gen == 0) return 0;
    stage_freed();
    g_stage_gen++;
    return 0;
}

static int64_t staged(int64_t token, char** into, int64_t* n, const char* text) {
    if (token != g_stage_gen || g_stage_gen == 0) return -EINVAL;
    if (*n >= PROC_WORDS) return -E2BIG;
    size_t len = strlen(text);
    if (g_stage_bytes + (int64_t)len + 1 > PROC_STAGE_BYTES) return -E2BIG;
    char* copy = (char*)malloc(len + 1);
    if (!copy) return -ENOMEM;
    memcpy(copy, text, len + 1);
    into[*n] = copy;
    g_stage_bytes += (int64_t)len + 1;
    return ++(*n);
}

/* One argument appended; the new count, or -EINVAL for a token that
   names no open stage. */
int64_t avra_proc_word(int64_t token, const char* text) {
    return staged(token, g_words, &g_nwords, text);
}

/* One `NAME=VALUE` appended. An entry with no `=` names nothing the
   host can set, and neither does one whose NAME is empty — `=V` and
   `=` alone both have their separator and no name at all. Refused
   HERE rather than at the spawn, so the caller learns which entry was
   wrong while it still knows which one it was.

   The package's Avra face refuses an empty name too, and that is the
   door a program meets. This is not the same check twice: the C is a
   public seam its own corpus calls directly, so it owes the refusal
   on its own account. */
int64_t avra_proc_var(int64_t token, const char* text) {
    if (text[0] == '=' || !strchr(text, '=')) return -EINVAL;
    return staged(token, g_vars, &g_nvars, text);
}

/* What the stage holds — the words, or the variables when `which` is
   1. For a caller that wants to check its own staging. */
int64_t avra_proc_staged(int64_t token, int64_t which) {
    if (token != g_stage_gen || g_stage_gen == 0) return -EINVAL;
    return which == 1 ? g_nvars : g_nwords;
}

/* ── Standing facts ───────────────────────────────────────────────*/

/* Whether the path names a file this process may execute: 0 yes,
   -errno otherwise. The `which` search is the LANGUAGE's to walk —
   this answers the one question C can answer and no more, the same
   split as @std/io's environment predicate. */
int64_t avra_proc_executable(const char* path) {
    struct stat st;
    if (stat(path, &st) != 0) return -errno;
    if (!S_ISREG(st.st_mode)) return -EACCES;
    return access(path, X_OK) == 0 ? 0 : -errno;
}

/* ── The children ─────────────────────────────────────────────────
   A HANDLE IS A GENERATION OVER AN INDEX, so a closed slot's handle
   never names the slot's next tenant.

   WHAT IS NOT HERE IS THE POINT: no growth buffers, no pending stdin,
   no pump. A child's streams are DESCRIPTORS and the language reads
   and writes them through the runtime's descriptor rows — the only
   door that mints a managed box. This C opens, signals, reaps and
   reports readiness; what flows is not its business.  */

#include <dirent.h>
#include <fcntl.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <signal.h>
#include <spawn.h>
#include <stdatomic.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <time.h>
#if defined(__APPLE__)
#include <sys/event.h>
#elif defined(__linux__)
#include <sys/syscall.h>
#endif

/* A child's cwd bound through a file action: POSIX-2024's name where
   the SDK has it (macOS 26), the `_np` spelling before (Darwin 10.15,
   glibc 2.29); elsewhere a cwd is refused as unsupported. */
#if defined(__APPLE__)
#include <Availability.h>
#if defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000
#define AVRA_ADDCHDIR posix_spawn_file_actions_addchdir
#else
#define AVRA_ADDCHDIR posix_spawn_file_actions_addchdir_np
#endif
#elif defined(__GLIBC__)
#if __GLIBC_PREREQ(2, 29)
#define AVRA_ADDCHDIR posix_spawn_file_actions_addchdir_np
#endif
#endif

extern char** environ;

// The runtime's: a blocking call here holds the world, so a virtual
// clock flows at wall rate across it.
void avra_clock_hold(int64_t by);

/* The runtime's wait for a child, which counts its instructions, and the count (runtime/avra_instructions.h). */
pid_t avra_reaped(pid_t pid, int* status, int options);
int64_t avra_instructions_run(void);
void avra_mem_settle(void);
void avra_mem_let_go(void);
// A descriptor about to close: whoever the scheduler has parked on it
// is woken, and its watch is forgotten before the number is reused.
void avra_fiber_fd_closing(int64_t fd);
void avra_cores_leave_hook(void (*leave)(void));
int64_t avra_proc_signal(int64_t h, int64_t sig, int64_t to_group);

enum {
    PROC_PIPE_IN = 0x1, PROC_PIPE_OUT = 0x2, PROC_PIPE_ERR = 0x4, PROC_MERGE_ERR = 0x8,
    PROC_NULL_IN = 0x10, PROC_NULL_OUT = 0x20, PROC_NULL_ERR = 0x40,
    PROC_INHERIT_IN = 0x80, PROC_INHERIT_OUT = 0x100, PROC_INHERIT_ERR = 0x200,
    PROC_NEW_PGROUP = 0x400, PROC_NEW_SESSION = 0x800, PROC_INHERIT_ENV = 0x2000, PROC_OUTLIVES = 0x4000
};

/* A status is a TAGGED word — never a small code, so an exit of 0 and
   a signal of 0 can never read alike. */
enum { EXIT_CODE = 1, EXIT_SIGNAL = 2 };

/* What `ready` reports. Bits, because more than one can be true. */
enum { READY_OUT = 1, READY_ERR = 2, READY_IN = 4, READY_GONE = 8 };

typedef struct {
    int live;
    int64_t gen;
    pid_t pid;
    int pgid;
    int group;
    int group_gone;         /* the group has been observed EMPTY once */
    pid_t ends_with;        /* the process it ends with; 0 where it outlives the one that began it */
    int in_fd, out_fd, err_fd;
    int in_gone, out_gone, err_gone; /* observed HUP/ERR with nothing left to drain */
    int exit_fd;            /* readable once the child has ended; -1 where none could be opened */
    int64_t status;         /* the tagged word; 0 while running */
} Proc;

static Proc* g_procs = NULL;
static int64_t g_nprocs = 0;

static Proc* proc_at(int64_t h) {
    if (h < 0) return NULL;
    int64_t idx = h & 0xffffffffLL, gen = h >> 32;
    if (idx >= g_nprocs || !g_procs[idx].live || g_procs[idx].gen != gen) return NULL;
    return &g_procs[idx];
}

static int64_t proc_slot(void) {
    for (int64_t i = 0; i < g_nprocs; i++) if (!g_procs[i].live) return i;
    int64_t n = g_nprocs ? g_nprocs * 2 : 16;
    /* a signal's handler may be reading the table that was: it stays */
    Proc* grown = (Proc*)calloc((size_t)n, sizeof(Proc));
    if (g_nprocs) memcpy(grown, g_procs, (size_t)g_nprocs * sizeof(Proc));
    for (int64_t i = g_nprocs; i < n; i++) grown[i].gen = 1;
    int64_t at = g_nprocs;
    g_procs = grown;
    g_nprocs = n;
    return at;
}

/* A CHILD ENDS WITH THE PROCESS THAT BEGAN IT: as that one exits, or is
   ended by a signal nobody in it waits for, TERM goes to the tree of
   each child still standing. A fork holds a copy of this table and none
   of its children, so each names the process it ends with. Only kill(2)
   is called: a signal's handler runs it. */
static void children_ended(void) {
    pid_t own = getpid();
    Proc* all = g_procs;
    for (int64_t i = 0; i < g_nprocs; i++)
        if (all[i].live && all[i].ends_with == own && all[i].pid > 0) (void)avra_proc_signal((all[i].gen << 32) | i, SIGTERM, 1);
}

static const int g_ending[] = { SIGHUP, SIGINT, SIGQUIT, SIGTERM };
static struct sigaction g_ending_prior[sizeof g_ending / sizeof g_ending[0]];

/* How many starts are under way, and the signal this process was told to
   end by, 0 where none. A start is counted before it reads the signal,
   and a signal noted before it reads the count, so on whatever threads
   the two meet, one of them sees the other. */
static atomic_int g_starting, g_told;

/* The signal ends this process as it would have, its children told: at
   once, or where a child is being started, once that one is listed. */
static void ended_by(int sig) {
    atomic_store(&g_told, sig);
    if (atomic_load(&g_starting)) return;
    children_ended();
    for (size_t i = 0; i < sizeof g_ending / sizeof g_ending[0]; i++)
        if (g_ending[i] == sig) sigaction(sig, &g_ending_prior[i], NULL);
    raise(sig);
    atomic_store(&g_told, 0);
}

/* Armed at each start: a signal that is ignored or already heard so is
   left as it is, one that a wait held then is armed by a later start. */
static void ending_watched(void) {
    static int leaves = 0;
    if (!leaves) { leaves = 1; atexit(children_ended); avra_cores_leave_hook(children_ended); }
    for (size_t i = 0; i < sizeof g_ending / sizeof g_ending[0]; i++) {
        struct sigaction now, mine;
        if (sigaction(g_ending[i], NULL, &now) != 0 || now.sa_handler == SIG_IGN || now.sa_handler == ended_by) continue;
        memset(&mine, 0, sizeof mine);
        mine.sa_handler = ended_by;
        mine.sa_flags = SA_ONSTACK | SA_NODEFER;
        sigemptyset(&mine.sa_mask);
        g_ending_prior[i] = now;
        sigaction(g_ending[i], &mine, NULL);
    }
}

/* The child being started is listed, or never ran. */
static void start_over(void) {
    atomic_fetch_sub(&g_starting, 1);
    int told = atomic_load(&g_told);
    if (told) ended_by(told);
}

/* No child is started once this process was told to end. */
static void start_begun(void) {
    ending_watched();
    while (atomic_fetch_add(&g_starting, 1), atomic_load(&g_told)) start_over();
}

static void close_fd(int* fd) {
    if (*fd >= 0) { avra_fiber_fd_closing(*fd); close(*fd); }
    *fd = -1;
}

/* A pipe's ends kept clear of 0, 1 and 2, so a child's dup2 can never
   land on an end we still hold. */
static int raised(int fd) {
    while (fd >= 0 && fd <= 2) {
        int d = fcntl(fd, F_DUPFD_CLOEXEC, 3);
        close(fd);
        fd = d;
    }
    if (fd >= 0) fcntl(fd, F_SETFD, FD_CLOEXEC);
    return fd;
}

/* A DESCRIPTOR THAT TURNS READABLE WHEN THE CHILD ENDS, so its exit is
   an event a poll hears beside its pipes: a pidfd on Linux, a kqueue
   watching NOTE_EXIT on Darwin. -1 where neither opens (an older
   kernel, a child already gone); a wait then turns on `exit_turn_ms`. */
static int exit_fd_of(pid_t pid) {
#if defined(__linux__) && defined(SYS_pidfd_open)
    int fd = (int)syscall(SYS_pidfd_open, pid, 0);
    return fd >= 0 ? raised(fd) : -1;
#elif defined(__APPLE__)
    int kq = kqueue();
    if (kq < 0) return -1;
    struct kevent ev;
    EV_SET(&ev, (uintptr_t)pid, EVFILT_PROC, EV_ADD | EV_ONESHOT, NOTE_EXIT, 0, NULL);
    // the clock: not a wait on time — a kevent that asks for no event answers at once
    if (kevent(kq, &ev, 1, NULL, 0, NULL) != 0) { close(kq); return -1; }
    return raised(kq);
#else
    (void)pid;
    return -1;
#endif
}

static int make_pipe(int p[2]) {
    if (pipe(p) != 0) return -errno;
    p[0] = raised(p[0]);
    p[1] = raised(p[1]);
    return (p[0] < 0 || p[1] < 0) ? -EMFILE : 0;
}

/* Exactly one of a group of flags, so a caller cannot ask for a pipe
   AND /dev/null on the same stream and get whichever the code tests
   first. */
static int one_of(int64_t flags, int64_t a, int64_t b, int64_t c, int64_t d) {
    return !!(flags & a) + !!(flags & b) + !!(flags & c) + !!(flags & d) == 1;
}

/* The staged words as C's argv: the file's own name first, then what
   was landed, NULL-terminated. The caller frees. */
static char** argv_of(const char* file) {
    char** out = (char**)malloc((size_t)(g_nwords + 2) * sizeof(char*));
    if (!out) return NULL;
    out[0] = (char*)file;
    for (int64_t i = 0; i < g_nwords; i++) out[i + 1] = g_words[i];
    out[g_nwords + 1] = NULL;
    return out;
}

/* The length of an entry's NAME: up to its `=`, or the whole entry. */
static size_t name_len(const char* entry) {
    const char* eq = strchr(entry, '=');
    return eq ? (size_t)(eq - entry) : strlen(entry);
}

/* Whether a staged variable carries the entry's name. */
static int restaged(const char* entry) {
    size_t n = name_len(entry);
    for (int64_t i = 0; i < g_nvars; i++)
        if (name_len(g_vars[i]) == n && memcmp(g_vars[i], entry, n) == 0) return 1;
    return 0;
}

/* The staged variables as C's envp, laid over `base` when there is one:
   a base entry whose name a staged variable carries gives way, so each
   name appears once. The caller frees. */
static char** envp_of(char** base) {
    int64_t nbase = 0;
    while (base && base[nbase]) nbase++;
    char** out = (char**)malloc((size_t)(nbase + g_nvars + 1) * sizeof(char*));
    if (!out) return NULL;
    int64_t k = 0;
    for (int64_t i = 0; i < nbase; i++)
        if (!restaged(base[i])) out[k++] = base[i];
    for (int64_t i = 0; i < g_nvars; i++) out[k++] = g_vars[i];
    out[k] = NULL;
    return out;
}

/* A child up, or -errno. The path is ALREADY RESOLVED — the PATH
   search is the language's walk over `executable`, so nothing here
   guesses which program a bare name meant.

   THE STAGE IS SPENT WHETHER OR NOT THE SPAWN SUCCEEDS, which is what
   makes a failed spawn's words unable to reach the next one. */
int64_t avra_proc_spawn(int64_t token, const char* file, const char* cwd, int64_t flags, int64_t from_h) {
    if (token != g_stage_gen || g_stage_gen == 0) return -EINVAL;
    Proc* from = from_h >= 0 ? proc_at(from_h) : NULL;
    if (from_h >= 0 && (!from || from->out_fd < 0)) { avra_proc_unstage(token); return -EBADF; }
    if (from) flags = (flags & ~(int64_t)(PROC_NULL_IN | PROC_INHERIT_IN)) | PROC_PIPE_IN;

    int64_t rc = 0;
    if (!one_of(flags, PROC_PIPE_IN, PROC_NULL_IN, PROC_INHERIT_IN, 0)) rc = -EINVAL;
    else if (!one_of(flags, PROC_PIPE_OUT, PROC_NULL_OUT, PROC_INHERIT_OUT, 0)) rc = -EINVAL;
    else if (!one_of(flags, PROC_PIPE_ERR, PROC_NULL_ERR, PROC_INHERIT_ERR, PROC_MERGE_ERR)) rc = -EINVAL;
    else if ((flags & PROC_MERGE_ERR) && !(flags & PROC_PIPE_OUT)) rc = -EINVAL;
    if (rc == 0 && cwd && cwd[0]) {
        struct stat st;
        if (stat(cwd, &st) != 0 || !S_ISDIR(st.st_mode)) rc = -ENOTDIR;
    }
    if (rc != 0) { avra_proc_unstage(token); return rc; }

    int in[2] = { -1, -1 }, out[2] = { -1, -1 }, err[2] = { -1, -1 };
    if (from) {
        /* the upstream's read end was ours to poll — non-blocking; the
           child that inherits it reads as a child does */
        in[0] = from->out_fd;
        fcntl(in[0], F_SETFL, 0);
    } else if ((flags & PROC_PIPE_IN) && (rc = make_pipe(in)) != 0) goto fail;
    if ((flags & PROC_PIPE_OUT) && (rc = make_pipe(out)) != 0) goto fail;
    if ((flags & PROC_PIPE_ERR) && (rc = make_pipe(err)) != 0) goto fail;

    posix_spawn_file_actions_t fa;
    posix_spawn_file_actions_init(&fa);
    if (flags & PROC_PIPE_IN) posix_spawn_file_actions_adddup2(&fa, in[0], 0);
    if (flags & PROC_NULL_IN) posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0);
    if (flags & PROC_PIPE_OUT) posix_spawn_file_actions_adddup2(&fa, out[1], 1);
    if (flags & PROC_NULL_OUT) posix_spawn_file_actions_addopen(&fa, 1, "/dev/null", O_WRONLY, 0);
    if (flags & PROC_PIPE_ERR) posix_spawn_file_actions_adddup2(&fa, err[1], 2);
    if (flags & PROC_MERGE_ERR) posix_spawn_file_actions_adddup2(&fa, out[1], 2);
    if (flags & PROC_NULL_ERR) posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
#ifdef POSIX_SPAWN_CLOEXEC_DEFAULT
    /* Darwin closes every fd the actions do not name — so the three a
       child inherits are named. */
    if (flags & PROC_INHERIT_IN) posix_spawn_file_actions_addinherit_np(&fa, 0);
    if (flags & PROC_INHERIT_OUT) posix_spawn_file_actions_addinherit_np(&fa, 1);
    if (flags & PROC_INHERIT_ERR) posix_spawn_file_actions_addinherit_np(&fa, 2);
#endif
    if (cwd && cwd[0]) {
#ifdef AVRA_ADDCHDIR
        AVRA_ADDCHDIR(&fa, cwd);
#else
        posix_spawn_file_actions_destroy(&fa);
        rc = -ENOTSUP;
        goto fail;
#endif
    }
    posix_spawnattr_t at;
    posix_spawnattr_init(&at);
    short af = POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF;
    sigset_t none, all;
    sigemptyset(&none);
    sigfillset(&all);
    sigdelset(&all, SIGKILL);
    sigdelset(&all, SIGSTOP);
    posix_spawnattr_setsigmask(&at, &none);
    posix_spawnattr_setsigdefault(&at, &all);
    if (flags & PROC_NEW_PGROUP) { af |= POSIX_SPAWN_SETPGROUP; posix_spawnattr_setpgroup(&at, 0); }
#ifdef POSIX_SPAWN_SETSID
    if (flags & PROC_NEW_SESSION) af |= POSIX_SPAWN_SETSID;
#endif
#ifdef POSIX_SPAWN_CLOEXEC_DEFAULT
    af |= POSIX_SPAWN_CLOEXEC_DEFAULT;
#endif
    posix_spawnattr_setflags(&at, af);

    char** cargv = argv_of(file);
    char** cenvp = envp_of((flags & PROC_INHERIT_ENV) ? environ : NULL);
    /* what this program printed comes out before the child's words */
    fflush(NULL);
    pid_t pid = -1;
    avra_mem_settle();
    int ends_with_us = !(flags & PROC_OUTLIVES);
    if (ends_with_us) start_begun();
    int started = (cargv && cenvp) ? posix_spawn(&pid, file, &fa, &at, cargv, cenvp) : ENOMEM;
    posix_spawn_file_actions_destroy(&fa);
    posix_spawnattr_destroy(&at);
    free(cargv);
    free(cenvp);
    avra_proc_unstage(token);
    /* the upstream's read end is the child's now; we stop reading it */
    if (from) { in[0] = -1; close_fd(&from->out_fd); }
    close_fd(&in[0]);
    close_fd(&out[1]);
    close_fd(&err[1]);
    if (started != 0) {
        if (ends_with_us) start_over();
        rc = -started;
        goto fail;
    }
    if (in[1] >= 0) fcntl(in[1], F_SETFL, O_NONBLOCK);
    if (out[0] >= 0) fcntl(out[0], F_SETFL, O_NONBLOCK);
    if (err[0] >= 0) fcntl(err[0], F_SETFL, O_NONBLOCK);

    int64_t idx = proc_slot();
    Proc* p = &g_procs[idx];
    int64_t gen = p->gen;
    memset(p, 0, sizeof(Proc));
    p->gen = gen;
    p->live = 1;
    p->pid = pid;
    p->pgid = pid;
    p->group = (flags & (PROC_NEW_PGROUP | PROC_NEW_SESSION)) != 0;
    p->in_fd = in[1];
    p->out_fd = out[0];
    p->err_fd = err[0];
    p->exit_fd = exit_fd_of(pid);
    if (ends_with_us) { p->ends_with = getpid(); start_over(); }
    return (gen << 32) | idx;

fail:
    avra_proc_unstage(token);
    if (from) in[0] = -1;
    close_fd(&in[0]); close_fd(&in[1]);
    close_fd(&out[0]); close_fd(&out[1]);
    close_fd(&err[0]); close_fd(&err[1]);
    return rc;
}
/* THIS PROCESS BECOMES `file`, run with the staged words and variables:
   its id, its parent, its terminal and its streams stay, and every
   signal reaches the program. No other descriptor goes along: one that
   holds a lock would hold it as long as the program runs. It leaves as
   any process does first, what it owed at its end done, and the last
   thing of its leaving is the new program. Answers only -errno, where
   that could not be tried. */
static char** g_becomes_words = NULL;
static char** g_becomes_vars = NULL;

static void becomes(void) {
    if (!g_becomes_words) return;
    sigset_t none;
    sigemptyset(&none);
    signal(SIGPIPE, SIG_DFL);
    sigprocmask(SIG_SETMASK, &none, NULL);
    fflush(NULL);
    DIR* open_now = opendir("/dev/fd");
    for (struct dirent* e; open_now && (e = readdir(open_now));)
        if (atoi(e->d_name) > 2) fcntl(atoi(e->d_name), F_SETFD, FD_CLOEXEC);
    execve(g_becomes_words[0], g_becomes_words, g_becomes_vars);
    fprintf(stderr, "avra: %s could not be run: %s\n", g_becomes_words[0], strerror(errno));
    _exit(127);
}

/* the first registered is the last run */
__attribute__((constructor)) static void becomes_ready(void) { atexit(becomes); }

int64_t avra_proc_becomes(int64_t token, const char* file, int64_t flags) {
    if (token != g_stage_gen || g_stage_gen == 0) return -EINVAL;
    char* named = strdup(file);
    g_becomes_vars = envp_of((flags & PROC_INHERIT_ENV) ? environ : NULL);
    g_becomes_words = named ? argv_of(named) : NULL;
    if (!g_becomes_words || !g_becomes_vars) { g_becomes_words = NULL; return -ENOMEM; }
    exit(0);
}

/* One of the child's streams as a DESCRIPTOR — 0 its stdin, 1 its
   stdout, 2 its stderr — for the runtime's read and write rows. A
   stream that was never a pipe, or whose end we have already let go,
   is -EBADF: absence is a refusal here and not a sentinel the caller
   might read as a descriptor. */
int64_t avra_proc_fd(int64_t h, int64_t stream) {
    Proc* p = proc_at(h);
    if (!p) return -EBADF;
    int fd = stream == 0 ? p->in_fd : stream == 1 ? p->out_fd : stream == 2 ? p->err_fd : -1;
    return fd >= 0 ? fd : -EBADF;
}

/* Our end of one stream let go. Closing the child's stdin is how it
   learns there is no more input; closing a read end stops us reading
   what we no longer want. Idempotent — a stream already let go is 0,
   because a caller unwinding should not have to remember. */
int64_t avra_proc_shut(int64_t h, int64_t stream) {
    Proc* p = proc_at(h);
    if (!p) return -EBADF;
    if (stream == 0) close_fd(&p->in_fd);
    else if (stream == 1) close_fd(&p->out_fd);
    else if (stream == 2) close_fd(&p->err_fd);
    else return -EINVAL;
    return 0;
}

/* THIS PROCESS'S CONSUMED CPU, in milliseconds — user plus system, the
   whole tree of it. A WAIT AND A SPIN TAKE THE SAME WALL TIME, so only
   this tells them apart: the pump's own suite asserts that a grace
   window costs elapsed time and almost no CPU. Nothing in the language
   needs it; the row exists so the law is testable. */
int64_t avra_proc_cpu_ms(void) {
    struct rusage self, kids;
    if (getrusage(RUSAGE_SELF, &self) != 0 || getrusage(RUSAGE_CHILDREN, &kids) != 0) return -1;
    int64_t ms = 0;
    ms += (int64_t)self.ru_utime.tv_sec * 1000 + self.ru_utime.tv_usec / 1000;
    ms += (int64_t)self.ru_stime.tv_sec * 1000 + self.ru_stime.tv_usec / 1000;
    return ms;
}

/* WHAT A PROCESS SPENT, one fact a call: `who` 0 is this process, 1 its
   reaped children together (a child counts once it is waited for); `what`
   0 is user CPU and 1 system CPU, in milliseconds, and 2 the peak resident
   set in KB — the largest child's for the children (Darwin counts it in
   bytes, Linux in KB). -1 for a word it does not know or a kernel that
   does not answer. */
int64_t avra_proc_usage(int64_t who, int64_t what) {
    struct rusage u;
    if ((who != 0 && who != 1) || getrusage(who == 0 ? RUSAGE_SELF : RUSAGE_CHILDREN, &u) != 0) return -1;
    if (what == 0) return (int64_t)u.ru_utime.tv_sec * 1000 + u.ru_utime.tv_usec / 1000;
    if (what == 1) return (int64_t)u.ru_stime.tv_sec * 1000 + u.ru_stime.tv_usec / 1000;
#ifdef __APPLE__
    if (what == 2) return (int64_t)u.ru_maxrss / 1024;
#else
    if (what == 2) return (int64_t)u.ru_maxrss;
#endif
    return -1;
}

/* HOW MANY PROCESSES THE MACHINE'S MEMORY POOL HOLDS AT ONCE, by the pool's own rule
   (runtime/avra_pool_size.c): its slots, each the allowance a process takes before it asks for
   more, so that many children grow no further than the pool between them. 0 when the pool is
   turned off. */
int64_t avra_pool_slots_sized(void);

int64_t avra_proc_memory_slots(void) { return avra_pool_slots_sized(); }

/* A READ END REPORTING HUP WITH NOTHING LEFT TO READ IS DONE FOREVER —
   POLLHUP is sticky, so leaving it in the poll set makes every later
   call answer at once regardless of its timeout, the SAME spin the
   grace law below already names for an empty set. A read end still
   carrying data is not done: the caller has not drained it yet, and
   excluding it here would lose that data's readiness.
   WHETHER DATA REMAINS IS NOT POLLIN'S TO ANSWER: Linux sets POLLHUP
   alone once a pipe is truly empty, but Darwin sets POLLIN alongside
   POLLHUP the whole time the peer is gone, empty or not — measured
   here, both engines, the same source. `FIONREAD` asks the byte count
   directly, without consuming it, and agrees with itself on both. A
   write end has no such middle case — POLLERR or POLLHUP on it means
   the reader is gone and no later write will ever succeed, so it
   retires the moment either appears. */
static int read_end_gone(int fd, short revents) {
    if (!(revents & POLLHUP)) return 0;
    int avail = 0;
    if (ioctl(fd, FIONREAD, &avail) != 0) return 1;
    return avail == 0;
}
static int write_end_gone(short revents) { return (revents & (POLLERR | POLLHUP)) != 0; }

/* HOW LONG A WAIT MAY RUN WHILE THE CHILD'S END CANNOT BE HEARD — no
   exit descriptor opened, so only a reap notices it. Every other wait
   ends at an event or at the caller's deadline. */
enum { exit_turn_ms = 20 };

/* The waits this process has taken: what a wait costs is counted in
   these, and a child asleep for a second costs a handful, never one per
   slice of the clock. */
static int64_t g_turns = 0;
int64_t avra_proc_turns(void) { return g_turns; }

/* A DESCRIPTOR WHOSE EVENT CAN END A WAIT, for a task to park on in
   the scheduler: 0 the child's stdin (an event when writable), 1 its
   stdout, 2 its stderr, 3 its end (readable once it has ended). -1 for
   one that is not watched — never a pipe, let go, or done for good. */
int64_t avra_proc_watched(int64_t h, int64_t which) {
    Proc* p = proc_at(h);
    if (!p) return -1;
    int fd = which == 0 ? (p->in_gone ? -1 : p->in_fd)
           : which == 1 ? (p->out_gone ? -1 : p->out_fd)
           : which == 2 ? (p->err_gone ? -1 : p->err_fd)
           : which == 3 ? (p->pid >= 0 ? p->exit_fd : -1)
           : -1;
    return fd >= 0 ? fd : -1;
}

/* 1 while the child lives and its end is no event — no exit descriptor
   opened — so only a reap can notice it; 0 otherwise. */
int64_t avra_proc_unheard(int64_t h) {
    Proc* p = proc_at(h);
    return p && p->pid >= 0 && p->exit_fd < 0 ? 1 : 0;
}

/* WHAT IS READY, waiting at most timeout_ms — a negative waits until
   something is. The answer is BITS, because more than one can be
   true at once, and 0 means the wait expired with nothing ready.

   THE CHILD'S EXIT IS A BIT LIKE ANY OTHER (READY_GONE), so a pump
   never has to reap to find out whether to keep going — and its ending
   WAKES the wait as a pipe does (`exit_fd`), so a wait asked to run to
   a deadline ends at the first event, never at a slice. An interrupted
   wait answers 0 rather than an error: the caller's own deadline is
   the authority on whether to wait again. */
int64_t avra_proc_ready(int64_t h, int64_t timeout_ms) {
    Proc* p = proc_at(h);
    if (!p) return -EBADF;
    g_turns++;
    if (p->pid >= 0 && p->exit_fd < 0 && (timeout_ms < 0 || timeout_ms > exit_turn_ms)) timeout_ms = exit_turn_ms;
    struct pollfd fds[4];
    int n = 0, slot_out = -1, slot_err = -1, slot_in = -1;
    if (p->pid >= 0 && p->exit_fd >= 0) { fds[n].fd = p->exit_fd; fds[n].events = POLLIN; n++; }
    if (p->out_fd >= 0 && !p->out_gone) { fds[n].fd = p->out_fd; fds[n].events = POLLIN; slot_out = n++; }
    if (p->err_fd >= 0 && !p->err_gone) { fds[n].fd = p->err_fd; fds[n].events = POLLIN; slot_err = n++; }
    if (p->in_fd >= 0 && !p->in_gone) { fds[n].fd = p->in_fd; fds[n].events = POLLOUT; slot_in = n++; }
    int64_t ev = 0;
    if (n > 0) {
        avra_clock_hold(1);
        int r = poll(fds, (nfds_t)n, timeout_ms < 0 ? -1 : (int)timeout_ms);
        avra_clock_hold(-1);
        if (r < 0 && errno != EINTR) return -errno;
        if (r > 0) {
            if (slot_out >= 0 && fds[slot_out].revents) {
                ev |= READY_OUT;
                if (read_end_gone(p->out_fd, fds[slot_out].revents)) p->out_gone = 1;
            }
            if (slot_err >= 0 && fds[slot_err].revents) {
                ev |= READY_ERR;
                if (read_end_gone(p->err_fd, fds[slot_err].revents)) p->err_gone = 1;
            }
            if (slot_in >= 0 && (fds[slot_in].revents & (POLLOUT | POLLERR | POLLHUP))) {
                ev |= READY_IN;
                if (write_end_gone(fds[slot_in].revents)) p->in_gone = 1;
            }
        }
    } else if (timeout_ms > 0) {
        /* NOTHING TO WATCH IS STILL A WAIT. A caller that asks for
           `timeout_ms` gets it whether or not the child is alive:
           polling no descriptors returns at once, so a driver that
           waits a grace OUT (`grace`, after the child is reaped and
           both pipes are closed) turned this row into a spin — a core
           burned for the whole grace, two seconds per command by
           default. The row answers "nothing became ready", after the
           wait it was asked for. A stream retired above for being
           permanently done reaches this same branch once every
           watched descriptor is exhausted, without a second mechanism. */
        struct timespec ts = { timeout_ms / 1000, (timeout_ms % 1000) * 1000000L };
        avra_clock_hold(1);
        nanosleep(&ts, NULL);
        avra_clock_hold(-1);
    }
    if (p->pid < 0) ev |= READY_GONE;
    return ev;
}

/* The child reaped if it has ended, without waiting: 0 while it runs,
   else its TAGGED status — the tag says whether the payload is an exit
   code or a signal, so an exit of 0 and a signal of 0 never read
   alike. Reaped once; the status stands for every later ask. */
int64_t avra_proc_reap(int64_t h) {
    Proc* p = proc_at(h);
    if (!p) return -EBADF;
    if (p->pid < 0) return p->status;
    int st = 0;
    // the clock: not a wait on time — WNOHANG answers at once
    pid_t r = avra_reaped(p->pid, &st, WNOHANG);
    if (r == 0) return 0;
    if (r < 0) return -errno;
    p->pid = -1;
    close_fd(&p->exit_fd);
    if (WIFEXITED(st)) p->status = ((int64_t)EXIT_CODE << 32) | (int64_t)WEXITSTATUS(st);
    else {
        int64_t payload = WTERMSIG(st);
#ifdef WCOREDUMP
        if (WCOREDUMP(st)) payload |= 0x100;
#endif
        p->status = ((int64_t)EXIT_SIGNAL << 32) | payload;
    }
    return p->status;
}

/* A signal to the child, or to its whole group when it leads one and
   the caller asks — a tree is what a shell leaves behind, and killing
   only the leader leaves the grandchildren running. A child already
   reaped is 0, not an error: signalling the dead is a no-op the
   caller should not have to guard. */
int64_t avra_proc_signal(int64_t h, int64_t sig, int64_t to_group) {
    Proc* p = proc_at(h);
    if (!p) return -EBADF;
    /* A GROUP OUTLIVES ITS LEADER. The child may already be reaped
       while a grandchild it left behind still holds the group — and
       that grandchild is exactly who a caller signalling the TREE
       means to reach. Testing the child's own life first would make
       the signal a no-op precisely when it matters.

       AND THE SAME REASONING BOUNDS IT. A group is safe to signal
       only while some member exists; once it is genuinely EMPTY the
       OS may recycle the pgid, and a late signal lands on an
       UNRELATED group. The pgid is a raw OS number and no generation
       of ours can guard it — so the slot records the first emptiness
       it ever observes, and from then on the syscall is not made at
       all. That bounds the stale window to "never yet observed
       empty", which is as tight as this gets without the kernel's
       help. `avra_proc_close` fences a closed handle; this is the
       one still open. */
    if (to_group && p->group && p->pgid > 0) {
        if (p->group_gone) return -ESRCH;
        if (kill(-p->pgid, (int)sig) == 0) return 0;
        if (errno != ESRCH) return -errno;
        p->group_gone = 1;
        return -ESRCH;
    }
    if (p->pid < 0) return 0;
    int rc = kill(p->pid, (int)sig);
    return rc == 0 || errno == ESRCH ? 0 : -errno;
}

int64_t avra_sig_number(int64_t kind);

/* A signal RELAYED to the child: the one this process was sent, named by
   its kind in @std/task's `Sig` and sent as this system's number for it,
   so a parent standing in front of a child is no wall between the child
   and whoever signalled. 0, or what `avra_proc_signal` answers. */
int64_t avra_proc_relay(int64_t h, int64_t kind) {
    return avra_proc_signal(h, avra_sig_number(kind), 0);
}

/* THIS PROCESS ENDS AS ITS CHILD DID: signal `sig`, its default action
   restored and unblocked, raised on itself, so whoever waits on this
   process sees the death the child died, never a code standing in for
   it. Answers only when the signal's default is not to end the process,
   and then 128 + `sig`, the status a shell gives that death. */
int64_t avra_proc_reraised(int64_t sig) {
    signal((int)sig, SIG_DFL);
    sigset_t one;
    sigemptyset(&one);
    sigaddset(&one, (int)sig);
    sigprocmask(SIG_UNBLOCK, &one, NULL);
    fflush(NULL);
    raise((int)sig);
    return 128 + sig;
}

int64_t avra_proc_pid(int64_t h) {
    Proc* p = proc_at(h);
    return p ? (p->pid < 0 ? -ESRCH : p->pid) : -EBADF;
}

/* The handle let go: every end closed, and the child gone — killed if it
   still runs, and reaped either way, so no closed handle leaves a zombie
   behind it. A killed child answers `waitpid` at once; the wait is never
   on the child's own pace. A caller that wants the child's verdict reaps
   it first, and this then has nothing left to wait for. */
int64_t avra_proc_close(int64_t h) {
    Proc* p = proc_at(h);
    if (!p) return -EBADF;
    close_fd(&p->in_fd);
    close_fd(&p->out_fd);
    close_fd(&p->err_fd);
    close_fd(&p->exit_fd);
    if (p->pid >= 0) {
        int st = 0;
        // the clock: not a wait on time — WNOHANG answers at once
        if (avra_reaped(p->pid, &st, WNOHANG) == 0) {
            (void)kill(p->pid, SIGKILL);
            // the clock: not a wait on time — a child killed by SIGKILL answers at once
            (void)avra_reaped(p->pid, &st, 0);
        }
        p->pid = -1;
    }
    p->live = 0;
    p->gen++;
    return 0;
}

/* A PROCESS NAMED BY ITS NUMBER, signalled — one this process did not
   start, and never a general kill: the signal is named by its place in
   @std/process's closed `Signal`, since the numbers differ by system —
   0 urgent (SIGURG, ignored unless asked for). A number of 0 or below
   names a group and is refused, and so is one past what a process
   number holds: `kill` takes 32 bits, so 2^32 would arrive as 0 (this
   process's group) and 2^32 - 1 as -1 (every process the user may
   signal) — -ERANGE, before anything is sent. This process's own number
   answers -1000, as @std/process names it. 0, or -errno: ESRCH no such
   process, EPERM not this user's. */
int64_t avra_proc_signal_pid(int64_t pid, int64_t which) {
    static const int signals[] = { SIGURG };
    if ((int64_t)(pid_t)pid != pid) return -ERANGE;
    if (pid <= 0 || which < 0 || which >= (int64_t)(sizeof signals / sizeof signals[0])) return -EINVAL;
    if ((pid_t)pid == getpid()) return -1000;
    return kill((pid_t)pid, signals[which]) == 0 ? 0 : -errno;
}

/* ── The machine's jobs ───────────────────────────────────────────
   ONE BUDGET FOR EVERY PROCESS A BUILD RUNS, however they nest, kept
   as make's jobserver keeps it: a pipe holding one token (a byte) for
   each process beyond the first that may run at once, named to every
   child by AVRA_JOBS. A process runs one more process only holding a
   token and gives it back once that process ends; a process waiting on
   a child lends the child its own turn. The first process to ask,
   finding no pool named, makes one of `width - 1` tokens in TMPDIR,
   named by its own id, and names it in its own environment, so every
   child inherits it; it unlinks the pipe as it exits, its forks never.
   NOTHING EVER WAITS ON THE POOL: a take answers at once with what is
   free, 0 meaning "run alone", so a process that died holding tokens
   shrinks its build's pool and can never stall one. A named pool that
   no longer stands (its maker gone) is replaced by a pool of this
   process's own, so a stale name never serializes a build. */

static int g_jobs_fd = -1;
/* The process `g_jobs_fd` was opened in: a fork closes what it was not given, so a number its parent opened names
   whatever the fork opened since, and the fork opens the pool again by its name. */
static pid_t g_jobs_opener = 0;
static char g_jobs_made[1024];
static pid_t g_jobs_maker = 0;

static void jobs_unlinked(void) {
    if (g_jobs_made[0] && getpid() == g_jobs_maker) unlink(g_jobs_made);
}

/* The pool's descriptor: the named one opened, else one made of
   `width - 1` tokens; -1 where none opens. */
static int jobs_fd(int64_t width) {
    if (g_jobs_fd >= 0 && g_jobs_opener == getpid()) return g_jobs_fd;
    g_jobs_fd = -1;
    g_jobs_opener = getpid();
    const char* named = getenv("AVRA_JOBS");
    if (named && *named) {
        struct stat st;
        if (stat(named, &st) == 0 && S_ISFIFO(st.st_mode)) g_jobs_fd = open(named, O_RDWR | O_NONBLOCK | O_CLOEXEC);
        if (g_jobs_fd >= 0) return g_jobs_fd;
    }
    const char* tmp = getenv("TMPDIR");
    char path[sizeof g_jobs_made];
    snprintf(path, sizeof path, "%s/avra-jobs-%lld", tmp && *tmp ? tmp : "/tmp", (long long)getpid());
    unlink(path);
    if (mkfifo(path, 0600) != 0) return -1;
    int fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) { unlink(path); return -1; }
    char tokens[256];
    memset(tokens, '+', sizeof tokens);
    for (int64_t left = width - 1; left > 0;) {
        ssize_t n = write(fd, tokens, (size_t)(left < (int64_t)sizeof tokens ? left : (int64_t)sizeof tokens));
        if (n <= 0) break;
        left -= n;
    }
    memcpy(g_jobs_made, path, sizeof path);
    g_jobs_maker = getpid();
    atexit(jobs_unlinked);
    setenv("AVRA_JOBS", path, 1);
    g_jobs_fd = fd;
    return fd;
}

/* Up to `want` tokens taken from the machine's pool, made of `width`
   where none is named yet: how many, 0 where none is free. */
int64_t avra_proc_jobs_taken(int64_t want, int64_t width) {
    if (want < 1) return 0;
    int fd = jobs_fd(width);
    if (fd < 0) return 0;
    char got[256];
    ssize_t n = read(fd, got, (size_t)(want < (int64_t)sizeof got ? want : (int64_t)sizeof got));
    return n > 0 ? (int64_t)n : 0;
}

/* `count` tokens given back to the machine's pool: how many went back. */
int64_t avra_proc_jobs_given(int64_t count) {
    if (count < 1 || g_jobs_fd < 0 || jobs_fd(1) < 0) return 0;
    char tokens[256];
    memset(tokens, '+', sizeof tokens);
    int64_t given = 0;
    while (given < count) {
        int64_t chunk = count - given < (int64_t)sizeof tokens ? count - given : (int64_t)sizeof tokens;
        ssize_t n = write(g_jobs_fd, tokens, (size_t)chunk);
        if (n <= 0) break;
        given += n;
    }
    return given;
}

/* ── This process ─────────────────────────────────────────────────
   How long ago the system started it, in microseconds — so the time before its first statement counts — and how many
   octets of memory are its own now. 0 where the system does not say. */
#if defined(__APPLE__)
#include <libproc.h>
#include <mach/mach.h>
#include <sys/time.h>

int64_t avra_proc_self_age_micros(void) {
    struct proc_bsdinfo b;
    struct timeval now;
    if (proc_pidinfo(getpid(), PROC_PIDTBSDINFO, 0, &b, sizeof b) != (int)sizeof b || gettimeofday(&now, NULL) != 0) return 0;
    return ((int64_t)now.tv_sec - (int64_t)b.pbi_start_tvsec) * 1000000 + ((int64_t)now.tv_usec - (int64_t)b.pbi_start_tvusec);
}

int64_t avra_proc_self_octets(void) {
    task_vm_info_data_t v;
    mach_msg_type_number_t n = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&v, &n) != KERN_SUCCESS) return 0;
    return (int64_t)v.phys_footprint;
}
#else
#include <time.h>

int64_t avra_proc_self_age_micros(void) {
    long long started = 0;
    char line[1024];
    FILE* f = fopen("/proc/self/stat", "r");
    if (!f) return 0;
    size_t n = fread(line, 1, sizeof line - 1, f);
    fclose(f);
    line[n] = 0;
    /* the name may hold any character, so the fields are counted from its last `)`: the start is the 20th after it */
    const char* at = strrchr(line, ')');
    for (int field = 0; at && field < 20; field++) at = strchr(at + 1, ' ');
    struct timespec up;
    if (!at || sscanf(at, "%lld", &started) != 1 || clock_gettime(CLOCK_BOOTTIME, &up) != 0) return 0;
    return (int64_t)up.tv_sec * 1000000 + up.tv_nsec / 1000 - (int64_t)started * 1000000 / sysconf(_SC_CLK_TCK);
}

int64_t avra_proc_self_octets(void) {
    long long whole = 0, held = 0, shared = 0;
    FILE* f = fopen("/proc/self/statm", "r");
    if (!f) return 0;
    int read = fscanf(f, "%lld %lld %lld", &whole, &held, &shared);
    fclose(f);
    return read == 3 ? (int64_t)(held - shared) * sysconf(_SC_PAGESIZE) : 0;
}
#endif
