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
        g_shard_mine = !g_shard_walking && shard_claimed(g_shard_unit);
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
        if (first < 0 || !shard_claimed(u)) continue;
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
    fprintf(f, "%c%d\n%lld\n%s\n%lld\n", kind, passed ? 1 : 0, ns, label ? label : "", unit);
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
