// THE MACHINE'S MEMORY POOL: what every Avra process on this machine may hold together, shared out
// in slots. Past a small allowance, a process holds one slot for each SLOT_BYTES it uses, by an
// exclusive flock on a slot file in the user's own directory. The kernel drops a flock when the
// process that took it ends, however it ends, so no slot outlives its holder. With each process's
// own ceiling, the processes on a machine never hold more than the pool between them: too many at
// once wait for each other instead of taking the machine.
//
// A process holding nothing waits for its first slot as long as it takes. One that holds slots and
// can't get another waits a bounded time and then refuses, since two growing processes waiting on
// each other would otherwise wait forever: one run is lost, never the machine.
//
// A WAITER NEVER HOLDS A PARTIAL CLAIM: a growth that needs several slots takes all of them or none,
// and gives back what it took before it waits, so two runs each needing most of the pool never sit
// on half of it each. A slot file holds its holder's process id, so a wait can say who holds what.
//
// A POOL HELD WHOLLY BY WAITERS IS DEADLOCKED, and the waiter holding the fewest slots ends it. Two
// runs that each hold slots and each want more wait on each other; a wait marks the waiter's slots,
// so when no slot is free and every held one is marked, the smallest holder (the higher process id
// among equals) refuses at once instead of at the end of its wait. The same judgement twice, a nap
// apart, is what it acts on, so a holder leaving between two reads is never taken for a deadlock.
#include <dirent.h>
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
#include "avra_door.h"
#include "avra_settings.h"
#include "avra_platform.h"
#include "avra_runtime.h"

#if AVRA_MEASURES_MEMORY && !defined(__wasm32__)

#if defined(__APPLE__)
#include <libproc.h>
#endif

enum { SLOT_BYTES = AVRA_POOL_SLOT_BYTES, MOST_SLOTS = AVRA_POOL_MOST_SLOTS, PATH_BYTES = 4096 };

// What a process may use before it holds any slot.
static const int64_t FREE_BYTES = (int64_t)SLOT_BYTES;

// How long a process holding slots waits for one more before it refuses.
static const int64_t GROWTH_WAIT_MS = 120000;

static int g_slot_count = -1;
static int64_t g_wait_ms = GROWTH_WAIT_MS;
static int g_held[MOST_SLOTS];
static int g_held_count = 0;
static char g_dir[PATH_BYTES];

// THE FLOOR: what this process holds the pool for whatever its allocator counts — the peak its
// compile was measured at, LLVM's memory and its forks' among it. 0 for a process never admitted.
static int64_t g_floor = 0;
// The floor this process was admitted at, kept while it rests between compiles; 0 for none.
static int64_t g_admitted_floor = 0;
// How many holders this process's admission has now: each admission that holds the pool counts one,
// each release one less, and the last release rests the process.
static int64_t g_holders = 0;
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
// The cores a held grant gives every compile under it (`AVRA_COMPILE_SLOT=held:<n>`); 0 outside one.
static int64_t g_held_cores = 0;
// The command word and the package (its manifest's name; empty where none stands) a compile's key
// names, and the directory the compiler stands in.
static char g_word[64];
static char g_package[256];
static char g_self_dir[PATH_BYTES];

#if !defined(__APPLE__)
// The bytes the process whose `/proc` entry is `dir` owns now, read off its `statm`: resident pages
// past the ones it shares with a file; 0 where they can't be read.
static int64_t statm_owned(const char* dir) {
    char path[64];
    snprintf(path, sizeof path, "/proc/%s/statm", dir);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    char text[96] = {0};
    // the clock: the kernel answers a statm at once
    ssize_t got = read(fd, text, sizeof text - 1);
    close(fd);
    if (got <= 0) return 0;
    long long pages = 0, resident = 0, shared = 0;
    if (sscanf(text, "%lld %lld %lld", &pages, &resident, &shared) != 3 || resident < shared) return 0;
    return (int64_t)(resident - shared) * sysconf(_SC_PAGESIZE);
}
#endif

// The bytes this process owns now — its anonymous memory, never the clean file pages it maps,
// which the system takes back at will; 0 where they can't be read.
static int64_t owned_now(void) {
#if defined(__APPLE__)
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS) return 0;
    return (int64_t)info.phys_footprint;
#else
    return statm_owned("self");
#endif
}

// The most processes below one child a tree sample reads, and the deepest it goes.
enum { TREE_MOST = 256, TREE_DEEPEST = 8 };

// What the process `pid` and every process under it own now, `depth` levels below the child
// sampled, `left` the processes still to be read: each as `owned_now` counts its own.
static int64_t tree_owned(pid_t pid, int depth, int* left) {
    if (*left <= 0) return 0;
    (*left)--;
#if defined(__APPLE__)
    struct rusage_info_v2 info;
    int64_t own = proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t*)&info) == 0 ? (int64_t)info.ri_phys_footprint : 0;
    if (depth >= TREE_DEEPEST) return own;
    pid_t kids[64];
    int bytes = proc_listchildpids(pid, kids, (int)sizeof kids);
    int count = bytes > 0 ? bytes / (int)sizeof(pid_t) : 0;
    if (count > 64) count = 64;
    for (int i = 0; i < count; i++) own += tree_owned(kids[i], depth + 1, left);
    return own;
#else
    char dir[32];
    snprintf(dir, sizeof dir, "%d", (int)pid);
    int64_t own = statm_owned(dir);
    if (depth >= TREE_DEEPEST) return own;
    char path[64];
    snprintf(path, sizeof path, "/proc/%d/task/%d/children", (int)pid, (int)pid);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return own;
    char text[1024] = {0};
    // the clock: the kernel answers a children list at once
    ssize_t got = read(fd, text, sizeof text - 1);
    close(fd);
    if (got <= 0) return own;
    for (char* at = text; *at;) {
        char* end;
        long kid = strtol(at, &end, 10);
        if (end == at) break;
        if (kid > 0) own += tree_owned((pid_t)kid, depth + 1, left);
        at = end;
    }
    return own;
#endif
}

// The most this process has owned at any moment it was asked.
static int64_t g_owned_peak = 0;

// The most a child this process waited for owned, with every process under it, at any moment it
// was sampled.
static int64_t g_children_peak = 0;

// What this process owns now, kept as its peak where it is the most yet.
static int64_t owned_sampled(void) {
    int64_t now = owned_now();
    if (now > g_owned_peak) g_owned_peak = now;
    return now;
}

// A forked child holds none of its parent's slots: its memory is its own, and the parent's copy
// of each descriptor keeps the parent's lock. The child asks this itself, first, while the
// numbers are still the slots'.
static void pool_forked(void) {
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
// nothing, or its directory can't be made.
static void pool_settled(void) {
    if (g_slot_count >= 0) return;
    g_slot_count = 0;
    int64_t slots = avra_pool_slots_sized();
    const char* waits = getenv(AVRA_SET_MEM_POOL_WAIT_MS);
    if (waits && *waits) g_wait_ms = atoll(waits);
    if (slots <= 0) return;
    const char* placed = getenv(AVRA_SET_MEM_POOL_DIR);
    if (placed && *placed) {
        snprintf(g_dir, sizeof g_dir, "%s", placed);
    } else {
        char base[PATH_BYTES];
        avra_user_dir(base, sizeof base);
        mkdir(base, 0700);
        snprintf(g_dir, sizeof g_dir, "%s/avra-pool", base);
    }
    if (mkdir(g_dir, 0700) != 0 && errno != EEXIST) return;
    g_slot_count = (int)slots;
}

// One free slot taken, its file naming this process, or -1 when every slot is held.
static int slot_taken(void) {
    for (int i = 0; i < g_slot_count; i++) {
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
        close(fd);
    }
    return -1;
}

// Each slot this process holds marked as waiting, or as not.
static void held_marked(int waiting) {
    char text[32];
    int n = snprintf(text, sizeof text, waiting ? "%d w\n" : "%d\n", (int)getpid());
    for (int i = 0; i < g_held_count; i++) {
        if (ftruncate(g_held[i], 0) == 0) { ssize_t w = pwrite(g_held[i], text, (size_t)n, 0); (void)w; }
    }
}

// Whether the pool is held wholly by waiters and this process holds the fewest of its slots, the
// higher process id among equals: the one that ends the deadlock.
static int deadlock_ends_here(void) {
    int pids[MOST_SLOTS], counts[MOST_SLOTS], distinct = 0;
    for (int i = 0; i < g_slot_count; i++) {
        char path[PATH_BYTES];
        snprintf(path, sizeof path, "%s/slot-%d", g_dir, i);
        int fd = open(path, O_RDONLY | O_CLOEXEC);
        if (fd < 0) return 0;
        // the clock: LOCK_NB answers at once, taken or not
        int free_now = flock(fd, LOCK_SH | LOCK_NB) == 0;
        char text[32] = {0};
        ssize_t got = free_now ? 0 : pread(fd, text, sizeof text - 1, 0);
        close(fd);
        if (free_now || got <= 0 || !strchr(text, 'w')) return 0;
        int pid = atoi(text), at = 0;
        while (at < distinct && pids[at] != pid) at++;
        if (at == distinct) { pids[distinct] = pid; counts[distinct++] = 0; }
        counts[at]++;
    }
    for (int at = 0; at < distinct; at++) {
        if (pids[at] == (int)getpid()) continue;
        if (counts[at] < g_held_count || (counts[at] == g_held_count && pids[at] > (int)getpid())) return 0;
    }
    return 1;
}

// `need` slots taken together, or none: what was taken goes back when not all of them could be.
static int whole_claim_taken(int need) {
    int taken = 0;
    while (taken < need) {
        int fd = slot_taken();
        if (fd < 0) {
            while (taken > 0) close(g_held[g_held_count + --taken]);
            return 0;
        }
        g_held[g_held_count + taken++] = fd;
    }
    g_held_count += need;
    return 1;
}

// Who holds the pool's slots besides this process: each holder's process id and its count,
// written into `out`.
static void holders_said(char* out, size_t room) {
    int pids[MOST_SLOTS], counts[MOST_SLOTS], distinct = 0;
    for (int i = 0; i < g_slot_count; i++) {
        char path[PATH_BYTES];
        snprintf(path, sizeof path, "%s/slot-%d", g_dir, i);
        int fd = open(path, O_RDONLY | O_CLOEXEC);
        if (fd < 0) continue;
        // the clock: LOCK_NB answers at once, taken or not
        int free_now = flock(fd, LOCK_SH | LOCK_NB) == 0;
        char text[24] = {0};
        ssize_t got = free_now ? 0 : pread(fd, text, sizeof text - 1, 0);
        close(fd);
        int pid = got > 0 ? atoi(text) : 0;
        if (free_now || pid == (int)getpid()) continue;
        int at = 0;
        while (at < distinct && pids[at] != pid) at++;
        if (at == distinct) { pids[distinct] = pid; counts[distinct++] = 0; }
        counts[at]++;
    }
    size_t used = 0;
    out[0] = 0;
    for (int at = 0; at < distinct && used + 32 < room; at++) {
        used += (size_t)snprintf(out + used, room - used, "%s%d slot(s) by pid %d", at ? ", " : "", counts[at], pids[at]);
    }
    if (distinct == 0) snprintf(out, room, "no holder named");
}

static void napped(int64_t ms) {
    struct timespec t = { (time_t)(ms / 1000), (long)(ms % 1000) * 1000000L };
    // A HOLD WOULD BE WRONG HERE: it would move a virtual clock by however long another process kept
    // its memory, and give every growth a path to the clock's own traps.
    // the clock: a wait for another process's memory, timed by its own naps
    nanosleep(&t, NULL);
}

// What this process may use before it asks again, having reserved slots to cover `in_use`: -1 when
// it needs more than the whole pool, -2 when others held what it needed past its wait, -3 when it
// ends a deadlock. With no pool, everything.
int64_t avra_pool_allowed(int64_t in_use) {
    pool_settled();
    owned_sampled();
    if (g_slot_count <= 0 || g_inside) return INT64_MAX;
    if (in_use < g_floor) in_use = g_floor;
    int64_t covered = FREE_BYTES + (int64_t)g_held_count * SLOT_BYTES;
    int64_t short_by = in_use + SLOT_BYTES / 2 - covered;
    if (short_by <= 0) return covered;
    int need = (int)((short_by + SLOT_BYTES - 1) / SLOT_BYTES);
    if (g_held_count + need > g_slot_count) return -1;
    int64_t waited = 0, nap = 200;
    int said = 0, deadlocked = 0;
    while (!whole_claim_taken(need)) {
        if (g_held_count > 0 && waited >= g_wait_ms) return -2;
        if (g_held_count > 0) {
            if (!said) held_marked(1);
            deadlocked = deadlock_ends_here() ? deadlocked + 1 : 0;
            if (deadlocked == 2) return -3;
        }
        // a wait is the compiler's own chatter, never a build's words: said only to a terminal
        if (!said && isatty(STDERR_FILENO)) {
            char who[512];
            holders_said(who, sizeof who);
            fprintf(stderr, "avra: waiting for memory: this run holds %d slot(s) and needs %d more of the pool's %d; held: %s\n",
                    g_held_count, need, g_slot_count, who);
        }
        said = 1;
        // a nap that grows, and differs by process, so two waiters do not retry in step
        napped(nap + (int64_t)(getpid() % 97));
        waited += nap;
        if (nap < 2000) nap *= 2;
    }
    if (said) held_marked(0);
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
    if (in_use < g_floor) in_use = g_floor;
    while (in_use <= avra_pool_spare_at()) close(g_held[--g_held_count]);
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
    int64_t cores = g_cores > 0 ? g_cores : 1;
    char text[PATH_BYTES];
    int n = snprintf(text, sizeof text, "%lld %lld %s %s\n", (long long)bytes, (long long)cores, g_word[0] ? g_word : "-", g_package[0] ? g_package : "-");
    int whole = write(fd, text, (size_t)n) == n;
    close(fd);
    if (!whole || rename(staged, path) != 0) unlink(staged);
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
// heaviest group, whichever is heavier, and where it forked no group, its own beside the heaviest
// tool tree it ran, as its waits sampled it.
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
    int64_t tools = g_cores > 0 ? 0 : own + g_children_peak;
    peak_kept(path, tree > tools ? tree : tools);
}

int64_t avra_selfhost_argc(void);
const char* avra_selfhost_get_arg_cstr(int64_t i);

// The name the manifest of the package whose store is at `where` declares — the root above its
// `.avra-cache` — written to `out`; empty where no manifest names one.
static void package_named(const char* where, char* out, size_t room) {
    out[0] = 0;
    char path[PATH_BYTES];
    snprintf(path, sizeof path, "%s", where);
    char* cache = strstr(path, "/.avra-cache");
    if (!cache) return;
    snprintf(cache, sizeof path - (size_t)(cache - path), "/avra.toml");
    FILE* f = fopen(path, "r");
    if (!f) return;
    char line[512];
    int in_package = 0;
    while (fgets(line, sizeof line, f)) {
        char* at = line;
        while (*at == ' ' || *at == '\t') at++;
        if (*at == '[') { in_package = strncmp(at, "[package]", 9) == 0; continue; }
        if (!in_package || strncmp(at, "name", 4) != 0) continue;
        char* open_quote = strchr(at, '"');
        char* close_quote = open_quote ? strchr(open_quote + 1, '"') : NULL;
        if (!close_quote) continue;
        snprintf(out, room, "%.*s", (int)(close_quote - open_quote - 1), open_quote + 1);
        break;
    }
    fclose(f);
}

// THE DEMAND TABLE, read: the bytes its row `run <word> <package> <cores> <MB>` names for this
// compile, in `tools/gate/demand` beside the compiler's own directory; 0 where no row names it.
static int64_t demand_read(void) {
    if (!g_package[0] || !g_self_dir[0]) return 0;
    char path[PATH_BYTES + 32];
    snprintf(path, sizeof path, "%s/../tools/gate/demand", g_self_dir);
    FILE* f = fopen(path, "r");
    if (!f) return 0;
    char line[512], word[64], package[256];
    long long cores = 0, mb = 0, found = 0;
    while (fgets(line, sizeof line, f)) {
        if (sscanf(line, "run %63s %255s %lld %lld", word, package, &cores, &mb) != 4) continue;
        if (strcmp(word, g_word) == 0 && strcmp(package, g_package) == 0 && mb > found) found = mb;
    }
    fclose(f);
    return (int64_t)found * 1048576;
}

// This process keyed as the compile its command word and `where` name, by this compiler, its peak
// recorded under that key as it exits. Whether it was.
static int pool_keyed(const char* where) {
    const char* word = avra_selfhost_argc() > 1 ? avra_selfhost_get_arg_cstr(1) : "";
    char exe[PATH_BYTES] = "/proc/self/exe";
#if defined(__APPLE__)
    uint32_t room = sizeof exe;
    if (_NSGetExecutablePath(exe, &room) != 0) exe[0] = 0;
#endif
    struct stat self;
    long long size = 0, at = 0;
    if (exe[0] && stat(exe, &self) == 0) { size = (long long)self.st_size; at = (long long)self.st_mtime; }
    char resolved[PATH_BYTES];
    if (exe[0] && realpath(exe, resolved)) {
        char* slash = strrchr(resolved, '/');
        if (slash) *slash = 0;
        snprintf(g_self_dir, sizeof g_self_dir, "%s", resolved);
    }
    snprintf(g_word, sizeof g_word, "%s", word ? word : "");
    package_named(where, g_package, sizeof g_package);
    char key[PATH_BYTES];
    snprintf(key, sizeof key, "%s %s %lld-%lld", word ? word : "", where, size, at);
    char dir[PATH_BYTES + 8];
    snprintf(dir, sizeof dir, "%s/peaks", g_dir);
    if (mkdir(dir, 0700) != 0 && errno != EEXIST) return 0;
    snprintf(g_key, sizeof g_key, "%s", key);
    atexit(peak_recorded);
    void* tree = mmap(NULL, sizeof(Tree), PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    if (tree != MAP_FAILED) g_tree = (Tree*)tree;
    return 1;
}

// Admitted as the compile its command word and `where` name, by this compiler: the floor set at its
// measured tree peak — or, never measured, at half the pool — never past the pool, and the slots
// that cover it taken, waiting in turn while the pool cannot give them. What it holds. A compiler is
// named by its own binary's size and time, so a new one measures afresh.
static int64_t pool_admit(const char* where) {
    pool_settled();
    if (g_slot_count <= 0 || !where || !*where) return 0;
    if (g_inside) {
        if (g_held_cores > 0 && !g_key[0]) (void)pool_keyed(where);
        return 0;
    }
    if (g_key[0] && g_floor == 0 && g_admitted_floor > 0) {
        g_floor = g_admitted_floor;
        int64_t again = avra_pool_allowed(0);
        return again < 0 ? 0 : again;
    }
    if (g_key[0]) return FREE_BYTES + (int64_t)g_held_count * SLOT_BYTES;
    if (!pool_keyed(where)) return 0;
    char path[PATH_BYTES + 64];
    peak_name(path, sizeof path, g_key, "");
    int64_t pool_bytes = (int64_t)g_slot_count * SLOT_BYTES;
    int64_t peak = demand_read();
    if (peak <= 0) peak = peak_read(path);
    if (peak <= 0) peak = pool_bytes / 2;
    g_floor = peak < pool_bytes ? peak : pool_bytes - SLOT_BYTES;
    g_admitted_floor = g_floor;
    int64_t held = avra_pool_allowed(0);
    const char* slot = getenv(AVRA_SET_COMPILE_SLOT);
    if (!slot || !*slot) setenv(AVRA_SET_COMPILE_SLOT, "admitted", 1);
    return held < 0 ? 0 : held;
}

// The pool admitted, as `pool_admit` admits it, the admission counted as one more holder of it where
// it holds anything: the bytes held, 0 where nothing is.
static int64_t pool_admitted(const char* where) {
    int64_t held = pool_admit(where);
    if (held > 0) g_holders++;
    return held;
}

// AN ADMITTED PROCESS AT REST, between compiles — a warm compiler waiting for its next build: the
// floor it was admitted at set aside and every slot its own memory no longer fills given back, so
// a process that waits holds nothing it isn't using. The next admission takes the floor again, in
// turn. Its key and the peak it records at exit stand.
static void pool_rested(void) {
    pool_settled();
    if (!g_key[0] || g_inside || g_slot_count <= 0 || g_floor == 0) return;
    g_floor = 0;
    (void)avra_pool_let_go(owned_sampled());
}

// The child `pid`'s tree sampled while this process waits for it, where a compile is admitted: its
// heaviest kept. Whether it was.
static int64_t pool_child_sampled(int64_t pid) {
    if (!g_key[0] || g_child || pid <= 0) return 0;
    int left = TREE_MOST;
    int64_t tree = tree_owned((pid_t)pid, 0, &left);
    if (tree > g_children_peak) g_children_peak = tree;
    return 1;
}

// THE POOL HELD FOR A RUN: `bytes` of it taken for every compile under this process, waiting in turn,
// as an admission takes its floor; the compiles under it take none themselves (`held:<cores>`).
// What it holds, or `avra_pool_allowed`'s refusal; 0 with no pool, or inside a grant already.
static int64_t pool_hold(int64_t bytes) {
    pool_settled();
    if (g_slot_count <= 0 || g_inside) return 0;
    g_floor = bytes;
    return avra_pool_allowed(0);
}

// One row of the demand table: a compile by its command word and package, the cores it worked
// across and the most it was measured at.
typedef struct { char word[64]; char package[256]; int64_t cores; int64_t bytes; } DemandRow;

// Rows in the order `run <word> <package> <cores>` sorts them.
static int row_order(const void* a, const void* b) {
    const DemandRow* x = (const DemandRow*)a;
    const DemandRow* y = (const DemandRow*)b;
    int by_word = strcmp(x->word, y->word);
    if (by_word != 0) return by_word;
    int by_package = strcmp(x->package, y->package);
    if (by_package != 0) return by_package;
    return x->cores < y->cores ? -1 : x->cores > y->cores;
}

// The most rows a listing holds.
enum { ROWS_MOST = 1024 };

// THE PEAKS THIS MACHINE MEASURED, AS DEMAND ROWS on stdout: one `run <word> <package> <cores> <MB>`
// for each command word and package a compile was keyed by, its heaviest kept, the cores of that
// one, the megabytes rounded up. A peak naming no package (a compile outside one, or kept by an older
// compiler) is no row. How many rows, or -1 with no pool.
static int64_t pool_peaks_said(void) {
    pool_settled();
    if (g_slot_count <= 0) return -1;
    char dir[PATH_BYTES + 8];
    snprintf(dir, sizeof dir, "%s/peaks", g_dir);
    DIR* listing = opendir(dir);
    if (!listing) return 0;
    static DemandRow rows[ROWS_MOST];
    int count = 0;
    struct dirent* entry;
    while ((entry = readdir(listing)) != NULL) {
        if (entry->d_name[0] == '.' || strchr(entry->d_name, '.')) continue;
        char path[PATH_BYTES + 300];
        snprintf(path, sizeof path, "%s/%s", dir, entry->d_name);
        FILE* f = fopen(path, "r");
        if (!f) continue;
        DemandRow row;
        long long bytes = 0, cores = 0;
        int read = fscanf(f, "%lld %lld %63s %255s", &bytes, &cores, row.word, row.package);
        fclose(f);
        if (read != 4 || strcmp(row.package, "-") == 0 || strcmp(row.word, "-") == 0) continue;
        row.bytes = bytes;
        row.cores = cores;
        int at = 0;
        while (at < count && (strcmp(rows[at].word, row.word) != 0 || strcmp(rows[at].package, row.package) != 0)) at++;
        if (at == count) {
            if (count == ROWS_MOST) continue;
            rows[count++] = row;
        } else if (row.bytes > rows[at].bytes) {
            rows[at] = row;
        }
    }
    closedir(listing);
    qsort(rows, (size_t)count, sizeof(DemandRow), row_order);
    for (int i = 0; i < count; i++)
        printf("run %s %s %lld %lld\n", rows[i].word, rows[i].package, (long long)rows[i].cores,
               (long long)((rows[i].bytes + 1048575) / 1048576));
    fflush(stdout);
    return count;
}

// The cores the grant this process runs under gives it; 0 outside one.
static int64_t pool_held_cores(void) { return g_held_cores; }

// One holder of the admission gone; the last one gone rests the process, so a process holding no
// admission — no store open, nothing compiling — holds none of the pool.
static void pool_released(void) {
    if (g_holders <= 0) return;
    if (--g_holders == 0) pool_rested();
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
    if (code == -2) return "other runs held the machine's memory pool past this run's wait: %lld MB in use (AVRA_MEM_POOL_WAIT_MS)";
    return "the machine's memory pool is held wholly by runs waiting for more, and this run holds the least of it: %lld MB in use";
}

static const AvraPool pool = {
    .allowed = avra_pool_allowed,
    .let_go = avra_pool_let_go,
    .spare_at = avra_pool_spare_at,
    .held = avra_pool_held,
    .free_bytes = avra_pool_free_bytes,
    .forked = pool_forked,
    .admitted = pool_admitted,
    .released = pool_released,
    .cores = pool_cores,
    .child_sampled = pool_child_sampled,
    .hold = pool_hold,
    .held_cores = pool_held_cores,
    .peaks_said = pool_peaks_said,
    .refused = pool_refused,
};

__attribute__((constructor))
static void pool_installed(void) {
    const char* slot = getenv(AVRA_SET_COMPILE_SLOT);
    g_inside = slot && *slot;
    if (g_inside && strncmp(slot, "held:", 5) == 0) g_held_cores = atoll(slot + 5) > 0 ? atoll(slot + 5) : 1;
    avra_pool_install(&pool);
}

#endif

// What a build names (`-u avra_pool_linked`) to link the pool: nothing in the runtime reaches this
// member, so a build that does not name it carries no pool.
const int avra_pool_linked = 1;
