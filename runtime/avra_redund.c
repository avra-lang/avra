// THE REDUNDANCY PROFILE (a build with AVRA_PROFILE=redundancy): every direct call that answers something is timed, what it
// was handed and what it answered folded to one key each, and a call made again at its site with equal arguments to an equal
// answer is REDUNDANT, its time with all it called the waste. Of redundant calls one inside another the OUTERMOST alone
// counts, so the waste of a process is a sum no call is in twice, and each row stands where the one fix is.
//
// THE KEYS ARE BY CONTENT: a box is walked breadth first, texts by their ends and their length, lists, records, enums, cells
// and closures by their cells, maps by their keys and values, up to WALKED cells, so two equal values made apart are one; a
// key that stopped short is counted as cut. (Cachetor's abstraction, Nguyen & Xu, FSE 2013, with the value whole where it is
// small.) Reading a value costs what it holds, so a fn that writes no cell (`enter_still`) is keyed by address and judged at
// every call; any other call is judged by content once it took LONG_NS, and only counted below it. What the profile itself
// spends is taken out of every time.
//
// Sites are indexed by their label's address; each keeps an open-addressing table of keys that doubles from 16 to 4096, and
// a full table counts what it cannot keep as unseen, never as redundant. A site is billed to the QUESTION its calls ran
// for: the nearest call under way of a question's written body. At exit each process, a forked core among them, appends its
// section to AVRA_REDUND_OUT, one tab-separated row a site, never to a stream the program writes. A call a trap unwound is
// let go by the next that begins above it on the stack. Nothing here runs in a build that is not profiled.
#include "avra_box.h"
#include "avra_cores.h"
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define MOST_SLOTS 4096
#define FIRST_SLOTS 16
#define DEPTH 65536
#define TEXT_READ 256
#define WALKED 4096
#define LONG_NS 20000
#define BILLED 8

// One key a site has seen: its arguments' key, the answer's, and whether the slot is taken.
typedef struct { uint64_t args, answer; int taken; } Seen;
typedef struct Site Site;
// What a site wasted for one question.
typedef struct { const Site* question; int64_t ns; } Billed;
struct Site {
    const char* label;
    // whether it is a question's written body it calls
    int body;
    int64_t calls, redundant, again, unseen, cut, wasted_ns, spent_ns, own_ns;
    uint64_t last_args;
    // the keys seen, a power of two of them, doubled at half full up to MOST_SLOTS
    Seen* seen;
    int64_t room, kept;
    Billed billed[BILLED];
};
// A call under way: its site; where its caller stands on the stack; its key so far, its arguments' then its answer's; when it
// began and was over, how long it took, what its calls took, and what the profile had spent by then; the first waste found inside it; and
// whether it is read (`judged`) by content.
typedef struct {
    Site* site;
    const char* stands;
    uint64_t key, args;
    int64_t began, over, took, inner, spent_before;
    int64_t first_waste;
    int still, judged, cut;
} Frame;
// Waste found inside a call still under way: whose, and for which question.
typedef struct { Site* site; const Site* question; int64_t ns; } Waste;

static Site** g_sites = NULL;
static int64_t g_site_count = 0, g_site_room = 0;
static Site** g_index = NULL;
static int64_t g_index_room = 0;
static Frame* g_frames = NULL;
static int64_t g_depth = 0;
static Waste* g_waste = NULL;
static int64_t g_waste_count = 0, g_waste_room = 0;
static int64_t g_began = 0;
// What the profile itself spent so far, and what one bracketed call costs that no clock read sees.
static int64_t g_spent_ns = 0, g_probe_ns = 0, g_spent_first = 0;

static int64_t now_ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

static uint64_t mixed(uint64_t h, uint64_t v) {
    h ^= v + 0x9e3779b97f4a7c15ull + (h << 6) + (h >> 2);
    h *= 0xff51afd7ed558ccdull;
    return h ^ (h >> 32);
}

static uint64_t octets_key(uint64_t k, const unsigned char* p, uint64_t n) {
    for (uint64_t i = 0; i < n; i++) k = (k ^ p[i]) * 1099511628211ull;
    return k;
}

// The key of a text or octets: its length, its first octets and its last, so two sources of one beginning are two.
static uint64_t text_key(const Header* h, const void* p) {
    uint64_t n = h->len;
    uint64_t k = octets_key(1469598103934665603ull, p, n < TEXT_READ ? n : TEXT_READ);
    if (n > TEXT_READ) k = octets_key(k, (const unsigned char*)p + (n - TEXT_READ < TEXT_READ ? TEXT_READ : n - TEXT_READ),
                                      n - TEXT_READ < TEXT_READ ? n - TEXT_READ : TEXT_READ);
    return mixed(k, n);
}

static const Header* header_of(const void* p) {
    if ((uintptr_t)p < 4096 || ((uintptr_t)p & 7)) return NULL;
    const Header* h = (const Header*)((const char*)p - sizeof(Header));
    return h->tag == AVRA_TAG ? h : NULL;
}

static int is_text(const Header* h) {
    int32_t k = avra_kind(h);
    return k == KIND_STATIC || KIND_SHAPE(k) == KIND_STR || KIND_SHAPE(k) == KIND_BYTES;
}

// The key of the box at `p` by content, walked breadth first over at most WALKED cells; `*cut` counts one that stopped short.
static uint64_t content_key(const void* p, int* cut) {
    static const void* queue[WALKED];
    int64_t from = 0, to = 0, left = WALKED;
    uint64_t k = 0x84222325cbf29ce4ull;
    queue[to++] = p;
    while (from < to) {
        const void* at = queue[from++];
        const Header* h = header_of(at);
        if (!h) { k = mixed(k, (uint64_t)(uintptr_t)at); continue; }
        if (is_text(h)) { k = mixed(k, text_key(h, at)); continue; }
        int32_t shape = KIND_SHAPE(avra_kind(h));
        k = mixed(k, (uint64_t)shape);
        if (shape == KIND_MAP) {
            const AvraMap* m = at;
            if (to + 2 > WALKED) { *cut = 1; continue; }
            queue[to++] = m->keys;
            queue[to++] = m->vals;
            continue;
        }
        if (shape != KIND_ARRAY && shape != KIND_ENDS && shape != KIND_CELLS) { k = mixed(k, (uint64_t)(uintptr_t)at); continue; }
        const AvraArray seen = avra_cells_of(at), *a = &seen;
        k = mixed(k, (uint64_t)a->len);
        int64_t n = a->len;
        if (n > left) { n = left; *cut = 1; }
        left -= n;
        for (int64_t i = 0; i < n; i++) {
            uint8_t mark = avra_mark_at(a, i);
            if (!(mark & MARK_OWNED)) k = mixed(k, (uint64_t)a->data[i] ^ mark);
            else if (to < WALKED) queue[to++] = (const void*)a->data[i];
            else *cut = 1;
        }
    }
    return k;
}

// A box's key for a call judged at every turn: a text's own octets, any other box its address.
static uint64_t place_key(const void* p) {
    const Header* h = header_of(p);
    return h && is_text(h) ? text_key(h, p) : (uint64_t)(uintptr_t)p;
}

static int by_waste(const void* a, const void* b) {
    int64_t x = (*(Site* const*)a)->wasted_ns, y = (*(Site* const*)b)->wasted_ns;
    return x < y ? 1 : x > y ? -1 : 0;
}

// The waste found from the `from`th on settled: each its site's, none under a call that may yet be found redundant whole.
static void waste_settled(int64_t from) {
    for (int64_t i = from; i < g_waste_count; i++) {
        Waste w = g_waste[i];
        w.site->wasted_ns += w.ns;
        int least = 0;
        for (int b = 0; b < BILLED; b++) {
            if (w.site->billed[b].question == w.question || !w.site->billed[b].question) { least = b; break; }
            if (w.site->billed[b].ns < w.site->billed[least].ns) least = b;
        }
        if (w.site->billed[least].question != w.question) w.site->billed[least] = (Billed){ w.question, 0 };
        w.site->billed[least].ns += w.ns;
    }
    g_waste_count = from;
}

static void reported(void) {
    if (!g_site_count) return;
    const char* to = getenv("AVRA_REDUND_OUT");
    if (!to || !*to) return;
    FILE* out = fopen(to, "a");
    if (!out) return;
    waste_settled(0);
    int64_t n = g_site_count, whole = 0;
    qsort(g_sites, (size_t)n, sizeof(Site*), by_waste);
    for (int64_t i = 0; i < n; i++) whole += g_sites[i]->wasted_ns;
    fprintf(out, "process\t%lld\t%lld\t%lld\t%lld\n", (long long)getpid(), (long long)n, (long long)(whole / 1000),
            (long long)((now_ns() - g_began - (g_spent_ns - g_spent_first)) / 1000));
    for (int64_t i = 0; i < n; i++) {
        Site* s = g_sites[i];
        if (s->redundant == 0) continue;
        Billed most = s->billed[0];
        for (int b = 1; b < BILLED; b++) if (s->billed[b].ns > most.ns) most = s->billed[b];
        fprintf(out, "site\t%lld\t%lld\t%lld\t%lld\t%lld\t%lld\t%lld\t%lld\t%s\t%s\n", (long long)(s->wasted_ns / 1000),
                (long long)s->redundant, (long long)s->calls, (long long)s->again, (long long)(s->spent_ns / 1000),
                (long long)(s->own_ns / 1000), (long long)s->unseen, (long long)s->cut, s->label,
                most.ns && most.question ? most.question->label : "");
    }
    fclose(out);
}

// A forked process counts its own calls from none: what the process it came from did is that one's to tell.
static void forked(void) {
    for (int64_t i = 0; i < g_site_count; i++) {
        Site* s = g_sites[i];
        s->calls = s->redundant = s->again = s->unseen = s->cut = s->wasted_ns = s->spent_ns = s->own_ns = 0;
        memset(s->billed, 0, sizeof s->billed);
    }
    g_waste_count = 0;
    for (int64_t i = 0; i < g_depth; i++) g_frames[i].first_waste = 0;
    g_spent_first = g_spent_ns;
    g_began = now_ns();
}

static void indexed(Site* s) {
    uint64_t h = (uint64_t)(uintptr_t)s->label * 0x9e3779b97f4a7c15ull;
    for (int64_t i = 0;; i++) {
        Site** at = &g_index[(h + (uint64_t)i) & (uint64_t)(g_index_room - 1)];
        if (!*at) { *at = s; return; }
    }
}

// The probes' cost no clock read sees: the clock itself, timed over a thousand reads.
static void begun(void) {
    int64_t began = now_ns();
    for (int i = 0; i < 1000; i++) (void)now_ns();
    g_probe_ns = (now_ns() - began) / 1000;
    g_began = now_ns();
    g_frames = calloc(DEPTH, sizeof(Frame));
    atexit(reported);
    avra_cores_leave_hook(reported);
    pthread_atfork(NULL, NULL, forked);
}

static Site* site_of(const char* label) {
    if (g_index_room) {
        uint64_t h = (uint64_t)(uintptr_t)label * 0x9e3779b97f4a7c15ull;
        for (int64_t i = 0;; i++) {
            Site* s = g_index[(h + (uint64_t)i) & (uint64_t)(g_index_room - 1)];
            if (!s) break;
            if (s->label == label) return s;
        }
    }
    if (g_site_count == g_site_room) {
        int64_t room = g_site_room ? g_site_room * 2 : 256;
        Site** more = realloc(g_sites, (size_t)room * sizeof(Site*));
        if (!more) return NULL;
        g_sites = more;
        g_site_room = room;
    }
    if ((g_site_count + 1) * 2 > g_index_room) {
        int64_t room = g_index_room ? g_index_room * 2 : 512;
        Site** fresh = calloc((size_t)room, sizeof(Site*));
        if (!fresh) return NULL;
        free(g_index);
        g_index = fresh;
        g_index_room = room;
        for (int64_t i = 0; i < g_site_count; i++) indexed(g_sites[i]);
    }
    Site* s = calloc(1, sizeof(Site));
    if (!s) return NULL;
    s->label = label;
    s->body = strstr(label, "$body called by ") != NULL;
    g_sites[g_site_count++] = s;
    indexed(s);
    return s;
}

// `s`'s keys in twice the room, where it may grow; whether there is room for one more.
static int roomy(Site* s) {
    if ((s->kept + 1) * 2 <= s->room) return 1;
    if (s->room >= MOST_SLOTS) return 0;
    int64_t room = s->room ? s->room * 2 : FIRST_SLOTS;
    Seen* fresh = calloc((size_t)room, sizeof(Seen));
    if (!fresh) return 0;
    for (int64_t i = 0; i < s->room; i++) {
        if (!s->seen[i].taken) continue;
        for (uint64_t j = 0;; j++) {
            Seen* e = &fresh[(s->seen[i].args + j) & (uint64_t)(room - 1)];
            if (!e->taken) { *e = s->seen[i]; break; }
        }
    }
    free(s->seen);
    s->seen = fresh;
    s->room = room;
    return 1;
}

static Frame* top(void) { return g_depth > 0 && g_depth <= DEPTH ? &g_frames[g_depth - 1] : NULL; }

static void entered(const char* label, const char* stands, int still) {
    int64_t now = now_ns();
    if (!g_began) { begun(); now = now_ns(); }
    // a call a trap unwound: it stood where its caller's callees do, and nothing above it is under way
    while (g_depth > 0 && g_depth <= DEPTH && g_frames[g_depth - 1].stands <= stands &&
           stands - g_frames[g_depth - 1].stands < (1 << 23)) g_depth--;
    if (g_depth >= DEPTH) { g_depth++; return; }
    g_frames[g_depth++] = (Frame){ .site = site_of(label), .stands = stands, .key = 0x84222325cbf29ce4ull,
                                   .spent_before = g_spent_ns, .first_waste = g_waste_count, .still = still };
    int64_t begins = now_ns();
    g_spent_ns += begins - now + g_probe_ns;
    g_frames[g_depth - 1].spent_before = g_spent_ns;
    g_frames[g_depth - 1].began = begins;
}

// The caller's place on the stack: a call made in the frame of one under way stands lower.
#define STANDS ((const char*)__builtin_frame_address(0))

__attribute__((noinline)) void avra_redund_enter(const char* label) { entered(label, STANDS, 0); }
__attribute__((noinline)) void avra_redund_enter_still(const char* label) { entered(label, STANDS, 1); }

void avra_redund_ended(void) {
    Frame* f = top();
    if (!f) return;
    f->over = now_ns();
    f->took = f->over - f->began - (g_spent_ns - f->spent_before);
    if (f->took < 0) f->took = 0;
    f->judged = f->still || f->took >= LONG_NS;
}

static void keyed(uint64_t v) {
    Frame* f = top();
    if (f && f->judged) f->key = mixed(f->key, v);
}

void avra_redund_word(int64_t w) { keyed((uint64_t)w); }
void avra_redund_real(double d) { uint64_t w; memcpy(&w, &d, sizeof w); keyed(w); }
// An address C handed out says nothing of what stands there: a call given one is judged only where it writes nothing.
void avra_redund_place(const void* p) {
    Frame* f = top();
    if (f && p && !f->still) f->judged = 0;
    keyed((uint64_t)(uintptr_t)p);
}

void avra_redund_box(const void* p) {
    Frame* f = top();
    if (f && f->judged) f->key = mixed(f->key, f->still ? place_key(p) : content_key(p, &f->cut));
}

// A value of a tag and a word, `counted` naming the tags whose word is a box.
void avra_redund_tagged(int64_t tag, int64_t word, int64_t counted) {
    keyed((uint64_t)tag);
    if ((counted >> (tag & 63)) & 1) avra_redund_box((const void*)word); else keyed((uint64_t)word);
}

void avra_redund_answered(void) {
    Frame* f = top();
    if (!f) return;
    f->args = f->key;
    f->key = 0x84222325cbf29ce4ull;
}

// Whether the call of arguments `args` to `answer` was made at `s` before, kept where it was not.
static int made_before(Site* s, uint64_t args, uint64_t answer) {
    int growing = roomy(s);
    for (int64_t i = 0; i < s->room; i++) {
        Seen* e = &s->seen[(args + (uint64_t)i) & (uint64_t)(s->room - 1)];
        if (!e->taken) {
            if (!growing) break;
            *e = (Seen){ args, answer, 1 };
            s->kept++;
            return 0;
        }
        if (e->args == args) {
            int same = e->answer == answer;
            e->answer = answer;
            return same;
        }
    }
    s->unseen++;
    return 0;
}

static const Site* question_under(void) {
    for (int64_t i = g_depth - 1; i >= 0; i--) if (g_frames[i].site && g_frames[i].site->body) return g_frames[i].site;
    return NULL;
}

void avra_redund_leave(void) {
    if (g_depth <= 0) return;
    if (g_depth-- > DEPTH) return;
    Frame f = g_frames[g_depth];
    Site* s = f.site;
    if (!s) return;
    int64_t own = f.took - f.inner;
    if (g_depth > 0) g_frames[g_depth - 1].inner += f.took;
    s->calls++;
    s->spent_ns += f.took;
    s->own_ns += own < 0 ? 0 : own;
    if (f.judged) {
        s->cut += f.cut;
        if (s->calls > 1 && s->last_args == f.args) s->again++;
        s->last_args = f.args;
        if (made_before(s, f.args, f.key)) {
            s->redundant++;
            // the whole call was made again: what was found inside it is part of it
            g_waste_count = f.first_waste;
            if (g_waste_count == g_waste_room) {
                int64_t room = g_waste_room ? g_waste_room * 2 : 4096;
                Waste* more = realloc(g_waste, (size_t)room * sizeof(Waste));
                if (more) { g_waste = more; g_waste_room = room; }
            }
            if (g_waste_count < g_waste_room) g_waste[g_waste_count++] = (Waste){ s, question_under(), f.took };
        }
    }
    if (g_depth == 0) waste_settled(0);
    // what followed the call's end is the profile's
    g_spent_ns += now_ns() - f.over + g_probe_ns;
}
