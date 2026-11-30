// THE CASE RUNNER'S ROWS: the item in flight begun, and a suite run as shards. Only a suite binary
// reaches them, so no other program links this object.
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <errno.h>
#include <sys/stat.h>
#ifndef __wasm__
#include <sys/resource.h>
#endif
#include "avra_settings.h"

// The case in flight, the trap contract's (avra_runtime.c).
extern const char* avra_case_label;

// A SHARD OF A SUITE (AVRA_CASE_SHARD=<k>/<n>:<dir>): each of n runs walks every unit — what an empty
// label begins: a file's cases, a program, or the report's own words — and works the ones it claims
// first (<dir>/unit-<u>.claim, made by one run alone), so a run held by a long unit claims nothing
// while the others take the rest. The cases are walked first without running, each one's body kept,
// and then worked unit by unit in the order <dir>/order names (the units it leaves out after, in
// theirs), so the longest start first; the programs after them are worked as the walk meets them.
// Each item a run works keeps its words at <dir>/<i>.out and its verdict, time, label and unit at
// <dir>/<i>.v, and every other unit's words go nowhere; the runner that dealt the shards puts them
// back in the items' order and says the report.
static int g_shard_n = 0;
static int g_shard_k = 0;
static char g_shard_dir[1024];
static long long g_shard_item = -1;
static long long g_shard_unit = -1;
static int g_shard_mine = 1;
static struct timespec g_shard_began;
// Whether the walk is still among the cases, keeping each one's body for later.
static int g_shard_walking = 1;
// A case the walk kept: its item, its unit, its label and its body.
typedef struct { long long item, unit; const char* label; int64_t code; } ShardCase;
static ShardCase* g_shard_cases = NULL;
static long long g_shard_kept = 0, g_shard_room = 0;

__attribute__((constructor)) static void shard_settled(void) {
#ifndef __wasm__
    const char* s = getenv(AVRA_SET_CASE_SHARD);
    int k = 0, n = 0, at = 0;
    if (!s || sscanf(s, "%d/%d:%n", &k, &n, &at) != 2 || at == 0 || n < 1 || k < 0 || k >= n) return;
    snprintf(g_shard_dir, sizeof g_shard_dir, "%s", s + at);
    g_shard_k = k;
    g_shard_n = n;
#endif
}

// Whether this run is the first to claim unit `u`.
static int shard_claimed(long long u) {
#ifndef __wasm__
    char path[1100];
    snprintf(path, sizeof path, "%s/unit-%lld.claim", g_shard_dir, u);
    int fd = open(path, O_WRONLY | O_CREAT | O_EXCL, 0644);
    if (fd < 0) return 0;
    close(fd);
    return 1;
#else
    (void)u;
    return 1;
#endif
}

// ITEM `item`'S OWN SCRATCH: a shard's items run beside other shards' in one tree, so a temporary
// directory shared by name, or by a stamp two shards read alike on the virtual clock, crosses
// between them. Each item a shard works has `<dir>/case-<item>`, made empty, as its TMPDIR, and the
// children it spawns inherit it.
static void shard_scratch_for(long long item) {
#ifndef __wasm__
    char path[1100];
    snprintf(path, sizeof path, "%s/case-%lld", g_shard_dir, item);
    if (mkdir(path, 0755) != 0 && errno != EEXIST) return;
    setenv("TMPDIR", path, 1);
#else
    (void)item;
#endif
}

// SHARDS ADMIT BY MEMORY AS WELL AS CORES. The runner that dealt them writes the run's budget at
// <dir>/budget and, a line each, the megabytes each unit grew a shard by when it last ran at
// <dir>/peaks. Each shard says at <dir>/rss.<k> what it holds and whether it works or waits, and
// opens a unit only while what every shard holds, with what that unit is owed, fits the budget.
// One that does not fit waits while any other works; where none works, the lowest waiting shard
// opens its unit alone — so the waits always end, and a unit that fits no budget still runs, alone.
static long long g_budget_mb = -1;
static long long* g_peaks = NULL;
static long long g_peaks_len = 0;
static long long g_base_kb = -1;

// A number a file holds; -1 where it holds none.
static long long number_at(const char* path) {
    FILE* f = fopen(path, "r");
    long long v = -1;
    if (f) {
        if (fscanf(f, "%lld", &v) != 1) v = -1;
        fclose(f);
    }
    return v;
}

// What this process holds resident now, in kilobytes.
static long long resident_kb(void) {
#ifdef __linux__
    long long pages = 0, held = 0;
    FILE* f = fopen("/proc/self/statm", "r");
    if (f) {
        if (fscanf(f, "%lld %lld", &pages, &held) != 2) held = 0;
        fclose(f);
    }
    return held * (sysconf(_SC_PAGESIZE) / 1024);
#else
    return 0;
#endif
}

// The most this process has held resident since `high_reset`, in kilobytes: Linux's `VmHWM`, which
// a reset starts again; elsewhere the process's whole-life most, which no reset moves.
static long long high_kb(void) {
#ifdef __linux__
    FILE* f = fopen("/proc/self/status", "r");
    char line[256];
    long long kb = 0;
    while (f && fgets(line, sizeof line, f)) {
        if (sscanf(line, "VmHWM: %lld kB", &kb) == 1) break;
    }
    if (f) fclose(f);
    return kb;
#elif !defined(__wasm__)
    struct rusage u;
    if (getrusage(RUSAGE_SELF, &u) != 0) return 0;
#ifdef __APPLE__
    return (long long)u.ru_maxrss / 1024;
#else
    return (long long)u.ru_maxrss;
#endif
#else
    return 0;
#endif
}

// The high-water mark started again from what is held now, where the system can.
static void high_reset(void) {
#ifdef __linux__
    FILE* f = fopen("/proc/self/clear_refs", "w");
    if (f) {
        fputs("5", f);
        fclose(f);
    }
#endif
}

// This shard's holding, said where the others read it: the megabytes it holds or reserves, and
// whether it works (1) or waits (0); `0 0` once it works no more.
static void rss_said(long long mb, int working) {
    char path[1100], tmp[1110];
    snprintf(path, sizeof path, "%s/rss.%d", g_shard_dir, g_shard_k);
    snprintf(tmp, sizeof tmp, "%s.tmp", path);
    FILE* f = fopen(tmp, "w");
    if (!f) return;
    fprintf(f, "%lld %d\n", mb, working);
    fclose(f);
    rename(tmp, path);
}

// What the budget and the units' peaks say, read once.
static void admission_read(void) {
    if (g_budget_mb >= 0) return;
    char path[1100];
    snprintf(path, sizeof path, "%s/budget", g_shard_dir);
    long long b = number_at(path);
    g_budget_mb = b > 0 ? b : 0;
    snprintf(path, sizeof path, "%s/peaks", g_shard_dir);
    FILE* f = fopen(path, "r");
    long long u, mb;
    while (f && fscanf(f, "%lld %lld", &u, &mb) == 2) {
        if (u < 0 || mb < 0) continue;
        if (u >= g_peaks_len) {
            long long room = u + 64;
            g_peaks = realloc(g_peaks, (size_t)room * sizeof *g_peaks);
            if (!g_peaks) abort();
            for (long long i = g_peaks_len; i < room; i++) g_peaks[i] = 0;
            g_peaks_len = room;
        }
        g_peaks[u] = mb;
    }
    if (f) fclose(f);
}

// What the other shards say: what they hold and reserve together, whether any works, and whether a
// lower one works or waits.
typedef struct { long long mb; int working, lower_working, lower_waiting; } ShardsSaid;

static ShardsSaid others_said(void) {
    ShardsSaid s = { 0, 0, 0, 0 };
    char path[1100];
    for (int j = 0; j < g_shard_n; j++) {
        if (j == g_shard_k) continue;
        snprintf(path, sizeof path, "%s/rss.%d", g_shard_dir, j);
        FILE* f = fopen(path, "r");
        long long mb = 0;
        int working = 0;
        if (!f) continue;
        if (fscanf(f, "%lld %d", &mb, &working) != 2) mb = 0;
        fclose(f);
        if (mb <= 0) continue;
        s.mb += mb;
        if (working) s.working = 1;
        if (j < g_shard_k && working) s.lower_working = 1;
        if (j < g_shard_k && !working) s.lower_waiting = 1;
    }
    return s;
}

// Waits until unit `u` may open. A shard that opens one says what it RESERVES — the more of what it
// holds now and its floor with what the unit is owed — so one whose unit has not grown yet is
// counted at its unit's peak, and it looks again once it has said so: where a lower shard reserved
// at the same time and the two do not fit, the lower one keeps its unit and this one steps back.
static void shard_admitted(long long u) {
    admission_read();
    if (g_base_kb < 0) g_base_kb = resident_kb();
    long long owed = u < g_peaks_len ? g_peaks[u] : 0;
    for (;;) {
        long long mine = resident_kb() / 1024;
        if (mine < 1) mine = 1;
        long long reserved = g_base_kb / 1024 + owed;
        if (reserved < mine) reserved = mine;
        if (g_budget_mb <= 0) {
            rss_said(reserved, 1);
            return;
        }
        ShardsSaid seen = others_said();
        if (seen.mb + reserved <= g_budget_mb || (!seen.working && !seen.lower_waiting)) {
            rss_said(reserved, 1);
            ShardsSaid after = others_said();
            if (after.mb + reserved <= g_budget_mb || !after.lower_working) return;
        }
        rss_said(mine, 0);
        struct timespec nap = { 0, 20000000 };
        // A shard waits here between units, before any case of the next runs, so no task of this process
        // is parked on a timer the wait could jump.
        // the clock: each shard's clock is its own process's, and no case of it runs while it waits
        nanosleep(&nap, NULL);
    }
}

// Whether this run opens unit `u`: nobody has claimed it, it fits the budget, and this run claims
// it first. What it holds as the unit begins is what the unit's growth is counted from.
static int shard_opened(long long u) {
#ifndef __wasm__
    char path[1100];
    snprintf(path, sizeof path, "%s/unit-%lld.claim", g_shard_dir, u);
    if (access(path, F_OK) == 0) return 0;
    shard_admitted(u);
#endif
    if (!shard_claimed(u)) return 0;
    high_reset();
    return 1;
}

// The megabytes the unit in flight needs above the shard's own floor: the most the shard held
// while the unit ran, less what it held before it opened any unit. A unit that reuses memory an
// earlier one left resident is still owed it, since a fresh shard has none to reuse.
static long long shard_grown_mb(void) {
    long long grown = (high_kb() - g_base_kb) / 1024;
    return grown > 0 ? grown : 0;
}

// A shard that works no more holds nothing the others must count.
__attribute__((destructor)) static void shard_left(void) {
    if (g_shard_n) rss_said(0, 0);
}

// The process's words from here on: kept at `path`, or gone where it is null.
static void shard_words_to(const char* path) {
#ifndef __wasm__
    fflush(stdout);
    int fd = path ? open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644) : open("/dev/null", O_WRONLY);
    if (fd < 0) return;
    dup2(fd, 1);
    close(fd);
#else
    (void)path;
#endif
}

void avra_case_begin(const char* label) {
    if (label && !*label) label = NULL;
    avra_case_label = label;
    if (label) setenv("AVRA_CASE", label, 1);
    else unsetenv("AVRA_CASE");
    if (!g_shard_n) return;
    if (!label) {
        g_shard_unit++;
        g_shard_mine = !g_shard_walking && shard_opened(g_shard_unit);
        shard_words_to(NULL);
        return;
    }
    g_shard_item++;
    if (g_shard_walking) {
        if (g_shard_kept == g_shard_room) {
            g_shard_room = g_shard_room ? g_shard_room * 2 : 256;
            g_shard_cases = realloc(g_shard_cases, (size_t)g_shard_room * sizeof *g_shard_cases);
            if (!g_shard_cases) abort();
        }
        g_shard_cases[g_shard_kept++] = (ShardCase){ g_shard_item, g_shard_unit, label, 0 };
        g_shard_mine = 0;
        shard_words_to(NULL);
        return;
    }
    if (!g_shard_mine) {
        shard_words_to(NULL);
        return;
    }
    char path[1100];
    snprintf(path, sizeof path, "%s/%lld.out", g_shard_dir, g_shard_item);
    shard_words_to(path);
    shard_scratch_for(g_shard_item);
    clock_gettime(CLOCK_MONOTONIC, &g_shard_began);
}

// Whether the walk keeps the case in flight's body for later, keeping it where it does.
int avra_case_shard_kept(int64_t code) {
    if (!g_shard_n || !g_shard_walking || g_shard_kept == 0) return 0;
    g_shard_cases[g_shard_kept - 1].code = code;
    return 1;
}

static void shard_verdict_kept(long long item, long long unit, const char* label, char kind, int64_t passed);

// The units the cases the walk kept stand in, in the order <dir>/order names, then the rest in theirs.
static long long* shard_units_ordered(long long* count) {
    long long units = g_shard_kept ? g_shard_cases[g_shard_kept - 1].unit + 1 : 0;
    long long* order = calloc((size_t)(units ? units : 1), sizeof *order);
    char* placed = calloc((size_t)(units ? units : 1), 1);
    if (!order || !placed) abort();
    long long n = 0;
    char path[1100];
    snprintf(path, sizeof path, "%s/order", g_shard_dir);
    FILE* f = fopen(path, "r");
    long long u;
    while (f && fscanf(f, "%lld", &u) == 1) {
        if (u >= 0 && u < units && !placed[u]) {
            placed[u] = 1;
            order[n++] = u;
        }
    }
    if (f) fclose(f);
    for (u = 0; u < units; u++) {
        if (!placed[u]) order[n++] = u;
    }
    free(placed);
    *count = n;
    return order;
}

// Every case the walk kept, worked unit by unit in order where this run claims the unit first: each
// one's words and verdict kept as the walk would have kept them, and the walk goes on among the
// programs.
void avra_case_shard_cases_run(int64_t (*run)(int64_t code, const char* label)) {
    if (!g_shard_n || !g_shard_walking) return;
    g_shard_walking = 0;
    long long count = 0;
    long long* order = shard_units_ordered(&count);
    char path[1100];
    for (long long o = 0; o < count; o++) {
        long long u = order[o];
        long long first = -1;
        for (long long c = 0; c < g_shard_kept; c++) {
            if (g_shard_cases[c].unit == u) {
                first = c;
                break;
            }
        }
        if (first < 0 || !shard_opened(u)) continue;
        for (long long c = first; c < g_shard_kept && g_shard_cases[c].unit == u; c++) {
            ShardCase* k = &g_shard_cases[c];
            avra_case_label = k->label;
            setenv("AVRA_CASE", k->label, 1);
            snprintf(path, sizeof path, "%s/%lld.out", g_shard_dir, k->item);
            shard_words_to(path);
            shard_scratch_for(k->item);
            clock_gettime(CLOCK_MONOTONIC, &g_shard_began);
            shard_verdict_kept(k->item, u, k->label, 'c', run(k->code, k->label));
        }
    }
    free(order);
    avra_case_label = NULL;
    unsetenv("AVRA_CASE");
    g_shard_mine = 0;
    shard_words_to(NULL);
}

// Whether the item in flight is another shard's, so this run works none of it.
int avra_case_shard_skips(void) { return g_shard_n && !g_shard_mine; }

// The verdict on this shard's item in flight, kept beside its words: its kind (`c` a case, `p` a
// program) and whether it passed, then how long it ran in nanoseconds, then its label.
void avra_case_shard_verdict(char kind, int64_t passed) {
    if (!g_shard_n || !g_shard_mine) return;
    shard_verdict_kept(g_shard_item, g_shard_unit, avra_case_label, kind, passed);
}

// The verdict on `item` of `unit`, labelled `label`, kept beside its words.
static void shard_verdict_kept(long long item, long long unit, const char* label, char kind, int64_t passed) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    long long ns = (long long)(now.tv_sec - g_shard_began.tv_sec) * 1000000000LL + (now.tv_nsec - g_shard_began.tv_nsec);
    char path[1100];
    snprintf(path, sizeof path, "%s/%lld.v", g_shard_dir, item);
    FILE* f = fopen(path, "w");
    if (!f) return;
    fprintf(f, "%c%d\n%lld\n%s\n%lld\n%lld\n", kind, passed ? 1 : 0, ns, label ? label : "", unit, shard_grown_mb());
    fclose(f);
}

// Where a shard keeps one of the notes a run says once at its end, `kind` naming which; null in a
// run of the whole suite, which says it on stderr.
FILE* avra_case_shard_note(const char* kind) {
    if (!g_shard_n) return NULL;
    char path[1100];
    snprintf(path, sizeof path, "%s/%s.%d", g_shard_dir, kind, g_shard_k);
    return fopen(path, "w");
}
