// THE MACHINE'S MEMORY POOL: what every Avra process on this machine may hold together, shared out
// in slots. Past a small allowance, a process holds one slot for each SLOT_BYTES it uses, by an
// exclusive flock on a slot file in the user's own directory. The kernel drops a flock when the
// process that took it ends, however it ends, so no slot outlives its holder. With each process's
// own ceiling, the processes on a machine never hold more than the pool between them: too many at
// once wait for each other instead of taking the machine.
//
// A PROCESS WITH A HOLDER AMONG ITS ANCESTORS NEVER WAITS: the holder may be waiting for it, and to
// hold and wait is what makes a deadlock. It takes the slots that are free, so they are counted, and
// goes on without the rest. A holder tells whatever it starts or forks while it holds; one started
// before that, or with an environment of its own, is told nothing and waits as any other.
//
// Any other process waits for a slot as long as a run that holds one works, however long that is.
//
// A WAITER NEVER HOLDS A PARTIAL CLAIM: a growth that needs several slots takes all of them or none,
// and gives back what it took before it waits, so two runs each needing most of the pool never sit
// on half of it each. A slot file holds its holder's process id, so a wait can say who holds what.
//
// A POOL WHOSE EVERY HOLDER WAITS IS STALLED, and one run goes past it: a wait marks the waiter's slots,
// so where no slot held is without the mark, the run holding the most takes what slot is left, then the
// slot after the pool's last, and no other goes past while it holds that. It takes one at a time, each
// past the pool while the machine has it to spare; where it has not, the run holding the least refuses.
// What is acted on is seen again a nap later, and longer than any nap before a run is ended for it, so
// one that has a slot to wake to is never taken for stalled.
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <mach-o/dyld.h>
#include <mach/mach.h>
#endif
#include "avra_cores.h"
#include "avra_door.h"
#include "avra_settings.h"
#include "avra_platform.h"
#include "avra_runtime.h"

#if AVRA_MEASURES_MEMORY && !defined(__wasm32__)

#include <sys/resource.h>

enum { SLOT_BYTES = AVRA_POOL_SLOT_BYTES, MOST_SLOTS = AVRA_POOL_MOST_SLOTS, PATH_BYTES = 4096 };

// What a process may use before it holds any slot.
static const int64_t FREE_BYTES = (int64_t)SLOT_BYTES;

// How long a wait goes on before it is said, wherever it is said to.
static const int64_t UNSAID_MS = 5000;

static int g_slot_count = -1;
static int g_held[MOST_SLOTS];
static int g_held_count = 0;
static char g_dir[PATH_BYTES];

// THE FLOOR: what this process holds the pool for whatever its allocator counts — the peak its
// compile was measured at, LLVM's memory and its forks' among it. 0 for a process never admitted.
static int64_t g_floor = 0;
// The compile this process was admitted as, its peak recorded under it at exit; empty for none.
static char g_key[PATH_BYTES];
// Whether this process is a fork of an admitted one, its peak recorded as that compile's child's.
static int g_child = 0;
// Whether this process has forked a group of cores.
static int64_t g_cores = 0;
// What a fork owned as it began: what it shares of its parent, which its own peak never
// counts as its own.
static int64_t g_forked_at = 0;

// AN ADMITTED COMPILE'S TREE, shared by the compile and every fork of it: what the group forked
// last has grown past its forks, each fork adding its own growth as it ends. A group's peak is the
// compile's own bytes as it forked the group beside its forks' growth, and the tree's is the
// heaviest group's — never one process's peak beside another's from another moment.
typedef struct {
    _Atomic int64_t group_grown;
} Tree;
static Tree* g_tree = NULL;
// What the compile owned as it forked the group now standing; -1 before any group.
static int64_t g_group_at = -1;
// The heaviest group this compile has forked: what it owned then beside its forks' growth.
static int64_t g_groups_peak = 0;
// Whether this process is inside an admitted compile — forked from it, or started by a compile
// holding its slot: its memory is among that compile's, held by it, so it asks the pool nothing.
static int g_inside = 0;
// Whether a process above this one held slots, or a lock, as it started or forked the one below it.
static int g_beneath = 0;
// What `AVRA_COMPILE_SLOT` says to a process beneath a holder; any other word says it is inside an admitted compile.
static const char HELD_ABOVE[] = "held";

// A forked child holds none of its parent's slots: its memory is its own, and the parent's copy
// of each descriptor keeps the parent's lock. The child asks this itself, first, while the
// numbers are still the slots'.
static int64_t peak_of(int who);

// The bytes this process owns now — its anonymous memory, never the clean file pages it maps,
// which the system takes back at will; 0 where they can't be read.
static int64_t owned_now(void) {
#if defined(__APPLE__)
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS) return 0;
    return (int64_t)info.phys_footprint;
#else
    int fd = open("/proc/self/statm", O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    char text[96] = {0};
    // the clock: the kernel answers this process's own statm at once
    ssize_t got = read(fd, text, sizeof text - 1);
    close(fd);
    if (got <= 0) return 0;
    long long pages = 0, resident = 0, shared = 0;
    if (sscanf(text, "%lld %lld %lld", &pages, &resident, &shared) != 3 || resident < shared) return 0;
    return (int64_t)(resident - shared) * sysconf(_SC_PAGESIZE);
#endif
}

// The most this process has owned at any moment it was asked.
static int64_t g_owned_peak = 0;

// What this process owns now, kept as its peak where it is the most yet.
static int64_t owned_sampled(void) {
    int64_t now = owned_now();
    if (now > g_owned_peak) g_owned_peak = now;
    return now;
}

static void pool_forked(void) {
    if (g_held_count > 0 || avra_locks_held() > 0) g_beneath = 1;
    for (int i = 0; i < g_held_count; i++) close(g_held[i]);
    g_held_count = 0;
    if (g_floor > 0) g_inside = 1;
    g_floor = 0;
    g_child = 1;
    g_cores = 0;
    g_group_at = -1;
    g_groups_peak = 0;
    g_owned_peak = 0;
    g_forked_at = owned_now();
}

// The pool's size and directory, settled on first use. No pool when it's turned off, sized to
// nothing, or its directory can't be made or is not this user's alone.
static void pool_settled(void) {
    if (g_slot_count >= 0) return;
    g_slot_count = 0;
    int64_t slots = avra_pool_slots_sized();
    if (slots <= 0) return;
    const char* placed = getenv(AVRA_SET_MEM_POOL_DIR);
    if (placed && *placed) {
        snprintf(g_dir, sizeof g_dir, "%s", placed);
    } else {
        char base[PATH_BYTES];
        avra_user_dir(base, sizeof base);
        int dfd = avra_dir_own(base);
        if (dfd < 0) return;
        close(dfd);
        snprintf(g_dir, sizeof g_dir, "%s/avra-pool", base);
    }
    if (mkdir(g_dir, 0700) != 0 && errno != EEXIST) return;
    g_slot_count = (int)slots;
}

// A held slot's file, marked as used now: macOS sweeps from /tmp what nothing used for three days.
static void slot_kept(int fd) { futimens(fd, NULL); }

// One free slot of those from `from` up to `to` taken, its file naming this process, or -1 when every one is held.
static int slot_taken(int from, int to) {
    for (int i = from; i < to; i++) {
        char path[PATH_BYTES];
        snprintf(path, sizeof path, "%s/slot-%d", g_dir, i);
        int fd = open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
        if (fd < 0) continue;
        // the clock: LOCK_NB answers at once, taken or not
        if (flock(fd, LOCK_EX | LOCK_NB) == 0) {
            char pid[24];
            int n = snprintf(pid, sizeof pid, "%d\n", (int)getpid());
            if (ftruncate(fd, 0) == 0) { ssize_t w = pwrite(fd, pid, (size_t)n, 0); (void)w; }
            return fd;
        }
        slot_kept(fd);
        close(fd);
    }
    return -1;
}

// The slots this process holds, kept. One whose file was swept all the same holds nothing — who asks next makes the file
// anew and locks that — so it is let go of, and the claim that follows takes another.
static void held_kept(void) {
    int kept = 0;
    for (int i = 0; i < g_held_count; i++) {
        struct stat st;
        if (fstat(g_held[i], &st) == 0 && st.st_nlink == 0) { close(g_held[i]); continue; }
        slot_kept(g_held[i]);
        g_held[kept++] = g_held[i];
    }
    g_held_count = kept;
}

// Each slot this process holds marked as waiting, or as not.
static void held_marked(int waiting) {
    char text[32];
    int n = snprintf(text, sizeof text, waiting ? "%d w\n" : "%d\n", (int)getpid());
    for (int i = 0; i < g_held_count; i++) {
        if (ftruncate(g_held[i], 0) == 0) { ssize_t w = pwrite(g_held[i], text, (size_t)n, 0); (void)w; }
    }
}

// The process holding slot `i`, 0 while it is free; one held by a run that does not wait is counted into `works`.
static int slot_holder(int i, int* works) {
    char path[PATH_BYTES], text[32] = {0};
    snprintf(path, sizeof path, "%s/slot-%d", g_dir, i);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    // the clock: LOCK_NB answers at once, taken or not
    if (flock(fd, LOCK_SH | LOCK_NB) != 0 && pread(fd, text, sizeof text - 1, 0) >= 0) *works += strchr(text, 'w') == NULL;
    close(fd);
    return atoi(text);
}

// Each process holding slots of the pool and its count of them: how many processes.
static int holders_read(int* pids, int* counts, int* works) {
    int distinct = 0;
    for (int i = 0; i < g_slot_count; i++) {
        int pid = slot_holder(i, works), at = 0;
        if (pid == 0) continue;
        while (at < distinct && pids[at] != pid) at++;
        if (at == distinct) { pids[distinct] = pid; counts[distinct++] = 0; }
        counts[at]++;
    }
    return distinct;
}

// What this run does about a stall: 0 where there is none or it is another's to end; how many slots past the pool it may
// look for one in, as the run past it already or the one holding the most; -3 where it ends, as the one holding the
// least, no slot left and one more leaving the machine less than a growing step is ended under (AVRA_WATCH_FREE_MB).
static int stall_ended_by(void) {
    int pids[MOST_SLOTS], counts[MOST_SLOTS], works = 0, one = 0, left = g_slot_count;
    int distinct = holders_read(pids, counts, &works), past = slot_holder(g_slot_count, &works);
    if (works || distinct == 0) return 0;
    for (int at = 0; at < distinct; at++) left -= counts[at];
    const char* kept = getenv(AVRA_SET_WATCH_FREE_MB);
    int room = left > 0 || avra_memory_available_mb() - (SLOT_BYTES >> 20) >= (kept && *kept ? atoll(kept) : 1500);
    for (int at = 1; at < distinct; at++)
        if ((counts[at] != counts[one] ? counts[at] > counts[one] : pids[at] < pids[one]) == room) one = at;
    return (room && past ? past : pids[one]) != (int)getpid() ? 0 : !room ? -3 : past ? g_slot_count : 1;
}

// `need` slots of the first `of` taken together, or none: what was taken goes back when not all of them could be.
static int whole_claim_taken(int need, int of) {
    int taken = 0;
    while (taken < need) {
        int fd = slot_taken(0, of);
        if (fd < 0) {
            while (taken > 0) close(g_held[g_held_count + --taken]);
            return 0;
        }
        g_held[g_held_count + taken++] = fd;
    }
    g_held_count += need;
    return 1;
}

// Who holds the pool's slots besides this process, each by its process id and its count, written into `out`.
static void holders_said(char* out, size_t room) {
    int pids[MOST_SLOTS], counts[MOST_SLOTS], works = 0, distinct = holders_read(pids, counts, &works);
    size_t used = 0;
    for (int at = 0; at < distinct && used + 32 < room; at++) {
        if (pids[at] == (int)getpid()) continue;
        used += (size_t)snprintf(out + used, room - used, "%s%d slot(s) by pid %d", used ? ", " : "", counts[at], pids[at]);
    }
    if (used == 0) snprintf(out, room, "no holder named");
}

// Tells what this process starts from here on whether it stands beneath a holder, as its first slot comes and its last goes.
static void held_told(void) {
    static int told = 0;
    int holds = g_held_count > 0 || avra_locks_held() > 0;
    if (g_beneath || g_key[0] || told == holds) return;
    told = holds;
    if (holds) setenv(AVRA_SET_COMPILE_SLOT, HELD_ABOVE, 1);
    else unsetenv(AVRA_SET_COMPILE_SLOT);
}

static void napped(int64_t ms) {
    struct timespec t = { (time_t)(ms / 1000), (long)(ms % 1000) * 1000000L };
    // A HOLD WOULD BE WRONG HERE: it would move a virtual clock by however long another process kept
    // its memory, and give every growth a path to the clock's own traps.
    // the clock: a wait for another process's memory, timed by its own naps
    nanosleep(&t, NULL);
}

// What this process may use before it asks again, having reserved slots to cover `in_use`: -1 when
// it needs more than the whole pool, -3 when it ends a stall. With no pool, everything.
int64_t avra_pool_allowed(int64_t in_use) {
    pool_settled();
    owned_sampled();
    if (g_slot_count <= 0 || g_inside) return INT64_MAX;
    held_kept();
    if (in_use < g_floor) in_use = g_floor;
    int64_t covered = FREE_BYTES + (int64_t)g_held_count * SLOT_BYTES;
    int64_t short_by = in_use + SLOT_BYTES / 2 - covered;
    if (short_by <= 0) return covered;
    int need = (int)((short_by + SLOT_BYTES - 1) / SLOT_BYTES);
    if (g_held_count + need > g_slot_count) return -1;
    int waits = !g_beneath && avra_locks_held() == 0;
    int64_t waited = 0, nap = 200;
    int marked = 0, said = 0, stalled = 0;
    while (!whole_claim_taken(need, waits ? g_slot_count : MOST_SLOTS)) {
        if (!waits) return in_use + SLOT_BYTES;
        if (g_held_count > 0) {
            if (!marked) held_marked(1);
            marked = 1;
            int by = stall_ended_by();
            stalled = by ? stalled + 1 : 0;
            // six looks are longer apart than the longest nap
            if (by < 0 && stalled >= 6) return by;
            if (by > 0 && stalled >= 2) {
                held_marked(0);
                marked = 0;
                if ((g_held[g_held_count] = slot_taken(0, g_slot_count + by)) >= 0) { g_held_count++; need--; continue; }
            }
        }
        // a wait is the compiler's own chatter: said at once to a terminal, and elsewhere where it lasts
        if (!said && (waited >= UNSAID_MS || isatty(STDERR_FILENO))) {
            said = 1;
            char who[512];
            holders_said(who, sizeof who);
            fprintf(stderr, "avra: waiting for memory: this run holds %d slot(s) and needs %d more of the pool's %d; held: %s\n",
                    g_held_count, need, g_slot_count, who);
        }
        // a nap that grows, and differs by process, so two waiters do not retry in step
        napped(nap + (int64_t)(getpid() % 97));
        waited += nap;
        if (nap < 2000) nap *= 2;
    }
    if (marked) held_marked(0);
    held_told();
    return FREE_BYTES + (int64_t)g_held_count * SLOT_BYTES;
}

// The use at or under which this process holds a slot it does not fill: one slot gone still
// leaves a whole slot of room, twice the half `avra_pool_allowed` asks for, so a run hovering at
// a boundary neither takes nor gives back on every look. INT64_MIN while it holds none, or while
// the floor it was admitted at fills the slot: no use under the floor gives a slot back.
int64_t avra_pool_spare_at(void) {
    if (g_held_count <= 0) return INT64_MIN;
    int64_t spare = FREE_BYTES + (int64_t)(g_held_count - 2) * SLOT_BYTES;
    return spare < g_floor ? INT64_MIN : spare;
}

// The slots this process holds that `in_use` does not fill, given back to the machine; what it
// may use before it asks again.
int64_t avra_pool_let_go(int64_t in_use) {
    pool_settled();
    owned_sampled();
    if (g_slot_count <= 0 || g_inside) return INT64_MAX;
    held_kept();
    if (in_use < g_floor) in_use = g_floor;
    while (in_use <= avra_pool_spare_at()) close(g_held[--g_held_count]);
    held_told();
    return FREE_BYTES + (int64_t)g_held_count * SLOT_BYTES;
}

// How many slots this process holds.
int64_t avra_pool_held(void) { return g_held_count; }

// What a process may use before it first asks the pool.
int64_t avra_pool_free_bytes(void) { return FREE_BYTES; }

// A compile is admitted by the peak it was measured at, held before it starts: what its allocator
// counts as it grows misses every fork's memory, and what each process owns — its anonymous
// memory, never a clean file page it maps — holds it. Each compile's peak is a file under the
// pool's directory, named by its key's hash: its tree's heaviest moment, as its heaviest group
// measured it. A file keeps the heaviest it was measured at, so a warm run never shrinks what a
// cold one needs.

// The FNV-1a hash of `key`, as the file name its peaks stand under.
static void peak_name(char* out, size_t room, const char* key, const char* suffix) {
    uint64_t h = 14695981039346656037ull;
    for (const char* c = key; *c; c++) h = (h ^ (uint8_t)*c) * 1099511628211ull;
    snprintf(out, room, "%s/peaks/%016llx%s", g_dir, (unsigned long long)h, suffix);
}

// The bytes a peak file holds; 0 where none stands.
static int64_t peak_read(const char* path) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    char text[32] = {0};
    ssize_t got = pread(fd, text, sizeof text - 1, 0);
    close(fd);
    return got > 0 ? (int64_t)atoll(text) : 0;
}

// `bytes` kept at `path` where it is heavier than what stands there: written beside it, then
// renamed on, so a reader meets the old peak or the new one.
static void peak_kept(const char* path, int64_t bytes) {
    if (bytes <= peak_read(path)) return;
    char staged[PATH_BYTES + 32];
    snprintf(staged, sizeof staged, "%s.%d.tmp", path, (int)getpid());
    int fd = open(staged, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd < 0) return;
    char text[32];
    int n = snprintf(text, sizeof text, "%lld\n", (long long)bytes);
    int whole = write(fd, text, (size_t)n) == n;
    close(fd);
    if (!whole || rename(staged, path) != 0) unlink(staged);
}

// The resident high-water mark of `who` (`RUSAGE_SELF`, or `RUSAGE_CHILDREN`: the largest child
// waited for, a tool it ran among them), in bytes.
static int64_t peak_of(int who) {
    struct rusage u;
    if (getrusage(who, &u) != 0) return 0;
#if defined(__APPLE__)
    return (int64_t)u.ru_maxrss;
#else
    return (int64_t)u.ru_maxrss * 1024;
#endif
}

// The group standing, if any, folded into the heaviest: what the compile owned as it forked
// the group beside every fork's growth, which each fork added as it ended.
static void group_folded(void) {
    if (!g_tree || g_group_at < 0) return;
    int64_t group = g_group_at + atomic_exchange(&g_tree->group_grown, 0);
    if (group > g_groups_peak) g_groups_peak = group;
    g_group_at = -1;
}

// The peak this process reached, kept under its compile's key: a fork's growth past what it shared
// of its parent added to its group's, a compile's as its tree — the most it owned when asked or its
// heaviest group, whichever is heavier, and where it forked no group, its own beside the largest
// tool it ran.
static void peak_recorded(void) {
    if (!g_key[0]) return;
    if (g_child) {
        owned_sampled();
        int64_t grown = g_owned_peak - g_forked_at;
        if (g_tree && grown > 0) atomic_fetch_add(&g_tree->group_grown, grown);
        return;
    }
    group_folded();
    char path[PATH_BYTES + 64];
    peak_name(path, sizeof path, g_key, "");
    owned_sampled();
    int64_t own = g_owned_peak;
    int64_t tree = own > g_groups_peak ? own : g_groups_peak;
    int64_t tools = g_cores > 0 ? 0 : own + peak_of(RUSAGE_CHILDREN);
    peak_kept(path, tree > tools ? tree : tools);
}

int64_t avra_selfhost_argc(void);
const char* avra_selfhost_get_arg_cstr(int64_t i);

// Admitted as the compile its command word and `where` name, by this compiler: the floor set at its
// measured tree peak — or, never measured, at half the pool — never past the pool, and the slots
// that cover it taken, waiting in turn while the pool cannot give them. What it holds. A compiler is
// named by its own binary's size and time, so a new one measures afresh.
static int64_t pool_admitted(const char* where) {
    pool_settled();
    if (g_inside || g_slot_count <= 0 || !where || !*where) return 0;
    if (g_key[0]) return FREE_BYTES + (int64_t)g_held_count * SLOT_BYTES;
    const char* word = avra_selfhost_argc() > 1 ? avra_selfhost_get_arg_cstr(1) : "";
    char exe[PATH_BYTES] = "/proc/self/exe";
#if defined(__APPLE__)
    uint32_t room = sizeof exe;
    if (_NSGetExecutablePath(exe, &room) != 0) exe[0] = 0;
#endif
    struct stat self;
    long long size = 0, at = 0;
    if (exe[0] && stat(exe, &self) == 0) { size = (long long)self.st_size; at = (long long)self.st_mtime; }
    char key[PATH_BYTES];
    snprintf(key, sizeof key, "%s %s %lld-%lld", word ? word : "", where, size, at);
    char dir[PATH_BYTES + 8];
    snprintf(dir, sizeof dir, "%s/peaks", g_dir);
    if (mkdir(dir, 0700) != 0 && errno != EEXIST) return 0;
    snprintf(g_key, sizeof g_key, "%s", key);
    atexit(peak_recorded);
#if AVRA_CORES
    avra_cores_leave_hook(peak_recorded);
#endif
    void* tree = mmap(NULL, sizeof(Tree), PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    if (tree != MAP_FAILED) g_tree = (Tree*)tree;
    char path[PATH_BYTES + 64];
    peak_name(path, sizeof path, key, "");
    int64_t pool_bytes = (int64_t)g_slot_count * SLOT_BYTES;
    int64_t peak = peak_read(path);
    if (peak <= 0) peak = pool_bytes / 2;
    g_floor = peak < pool_bytes ? peak : pool_bytes - SLOT_BYTES;
    int64_t held = avra_pool_allowed(0);
    setenv(AVRA_SET_COMPILE_SLOT, "admitted", 1);
    return held < 0 ? 0 : held;
}

// A group of `n` cores about to be forked. In the compile itself the group before it is folded
// into the heaviest and this one stands from what the compile owns now; a fork's own groups
// grow its group.
static void pool_cores(int64_t n) {
    if (n > g_cores) g_cores = n;
    if (g_child) return;
    group_folded();
    g_group_at = owned_sampled();
}

static const char* pool_refused(int64_t code) {
    if (code == -1) return "this run needs more than the machine's whole memory pool: %lld MB in use (AVRA_MEM_POOL_MB)";
    return "the machine's memory pool is held wholly by runs waiting for more, it has no memory to spare past it, and this run holds the least: %lld MB in use";
}

static const AvraPool pool = {
    .allowed = avra_pool_allowed,
    .let_go = avra_pool_let_go,
    .spare_at = avra_pool_spare_at,
    .held = avra_pool_held,
    .free_bytes = avra_pool_free_bytes,
    .forked = pool_forked,
    .admitted = pool_admitted,
    .cores = pool_cores,
    .locks = held_told,
    .refused = pool_refused,
};

__attribute__((constructor))
static void pool_installed(void) {
    const char* slot = getenv(AVRA_SET_COMPILE_SLOT);
    g_beneath = slot && strcmp(slot, HELD_ABOVE) == 0;
    g_inside = slot && *slot && !g_beneath;
    avra_pool_install(&pool);
}

#endif

// What a build names (`-u avra_pool_linked`) to link the pool: nothing in the runtime reaches this
// member, so a build that does not name it carries no pool.
const int avra_pool_linked = 1;
