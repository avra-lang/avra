/* THE VALUE WRITER AND THE WORD READS of @std/engine. A value is written children first, in eight-octet
   little-endian words: a pending slot is a word inline, a node written earlier, or absence, and a node takes
   its slots off the pending stack in the order they were pushed. A NODE IS WRITTEN ONCE PER VALUE: one equal to
   a node already written — the same octets, or the same header over the same slots — is that node, and every
   slot naming it points back at the one copy. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

enum { INLINE = 0, NODE = 1, ABSENT = 2 };

/* What a node is: octets, a packed list of words, or one of `n` slots, headed or not (SLOTS(n, headed)). */
enum { OCTETS = -1, PACKED = -2 };
#define SLOTS(n, headed) ((n) * 2 + ((headed) ? 1 : 0) + 1)

/* A packed list's header: its length below PACKED_AT, and above it the octets each item takes — one of
   PACKED_WIDTHS. A header with nothing above PACKED_AT heads a list of one word each. The one definition: the
   reader asks it (avra_engine_packed_width, avra_engine_packed_count). */
#define PACKED_AT 56
enum { PACKED_WIDEST = 4 };
static const int64_t PACKED_WIDTHS[] = {1, 2, PACKED_WIDEST};
_Static_assert(((int64_t)PACKED_WIDEST << PACKED_AT) >> PACKED_AT == PACKED_WIDEST, "the widest packed width fits above PACKED_AT");

/* A node written: its hash, where it starts, what it is — 0 where the table holds none — and where the kinds of its
   slots lie among the kinds. */
typedef struct {
    uint64_t hash;
    int64_t at, what, kinds;
} Written;

typedef struct {
    uint8_t* buf;
    int64_t len, cap;
    int64_t* word;
    uint8_t* kind;
    int64_t sp, scap;
    /* Each node written, open-addressed by hash. A node is its own key, read where it lies in `buf`: all it takes
       beside is the kind of each of its slots. */
    Written* nodes;
    int64_t ncount, ncap;
    /* Which of its slots are taken, so letting go of a few nodes costs those few and not the table. */
    int64_t* taken;
    uint8_t* kinds;
    int64_t klen, kcap;
} Writer;

static void room(Writer* w, int64_t more) {
    if (w->len + more <= w->cap) return;
    int64_t cap = w->cap ? w->cap : 256;
    while (cap < w->len + more) cap *= 2;
    w->buf = realloc(w->buf, (size_t)cap);
    w->cap = cap;
}

static void put(Writer* w, int64_t v) {
    room(w, 8);
    memcpy(w->buf + w->len, &v, 8);
    w->len += 8;
}

static void pushed(Writer* w, uint8_t kind, int64_t v) {
    if (w->sp == w->scap) {
        w->scap = w->scap ? w->scap * 2 : 64;
        w->word = realloc(w->word, (size_t)w->scap * sizeof(int64_t));
        w->kind = realloc(w->kind, (size_t)w->scap);
    }
    w->word[w->sp] = v;
    w->kind[w->sp] = kind;
    w->sp++;
}

/* The slot for pending entry `i`, written at the writer's end. */
static void slot(Writer* w, int64_t i) {
    int64_t at = w->len;
    switch (w->kind[i]) {
        case NODE: put(w, at - w->word[i]); break;
        case ABSENT: put(w, 0); break;
        default: put(w, w->word[i]);
    }
}

static uint64_t mixed(uint64_t h, uint64_t v) {
    h ^= v + 0x9e3779b97f4a7c15ull + (h << 6) + (h >> 2);
    return h * 0xff51afd7ed558ccdull;
}

/* The kinds of the top `n` pending entries put after those filed: where they start. */
static int64_t kinds_filed(Writer* w, int64_t n) {
    int64_t from = w->klen;
    if (from + n >= w->kcap) {
        while (w->kcap <= from + n) w->kcap = w->kcap ? w->kcap * 2 : 256;
        w->kinds = realloc(w->kinds, (size_t)w->kcap);
    }
    memcpy(w->kinds + from, w->kind + (w->sp - n), (size_t)n);
    w->klen += n;
    return from;
}

int64_t avra_engine_word_at(const uint8_t* b, int64_t at);

/* What the slot written at `at` holds: a child by where it starts, so equal wherever the slot lies. */
static int64_t slot_held(const Writer* w, int64_t at, uint8_t kind) {
    int64_t v = avra_engine_word_at(w->buf, at);
    return kind == NODE ? at - v : v;
}

/* The hash of the node written from `at` on, its last words the slots of the top `n` pending entries. */
static uint64_t hashed(const Writer* w, int64_t at, int64_t what, int64_t n) {
    uint64_t h = mixed(0, (uint64_t)what);
    int64_t slots = w->len - 8 * n;
    for (; at < slots; at += 8) h = mixed(h, (uint64_t)avra_engine_word_at(w->buf, at));
    for (const uint8_t* kind = w->kind + (w->sp - n); at < w->len; at += 8, kind++) {
        h = mixed(h, *kind);
        h = mixed(h, (uint64_t)slot_held(w, at, *kind));
    }
    return h;
}

/* The table slot a hash starts probing at: its high bits, which every bit of what was hashed reaches. */
static int64_t first_slot(uint64_t h, int64_t cap) { return (int64_t)((h ^ (h >> 32)) & (uint64_t)(cap - 1)); }

static void grown(Writer* w) {
    int64_t cap = w->ncap ? w->ncap * 2 : 64;
    Written* nodes = calloc((size_t)cap, sizeof(Written));
    for (int64_t i = 0; i < w->ncap; i++) {
        if (w->nodes[i].what == 0) continue;
        int64_t j = first_slot(w->nodes[i].hash, cap);
        while (nodes[j].what) j = (j + 1) & (cap - 1);
        nodes[j] = w->nodes[i];
    }
    w->taken = realloc(w->taken, (size_t)(cap / 2) * sizeof(int64_t));
    w->ncount = 0;
    for (int64_t j = 0; j < cap; j++) if (nodes[j].what) w->taken[w->ncount++] = j;
    free(w->nodes);
    w->nodes = nodes;
    w->ncap = cap;
}

/* Whether the node `s` is the one written from `at` on, hashed `h`, its last words the slots of the top `n` pending
   entries. */
static int alike(const Writer* w, const Written* s, uint64_t h, int64_t at, int64_t what, int64_t n) {
    if (s->hash != h || s->what != what) return 0;
    int64_t lead = w->len - 8 * n - at;
    if (memcmp(w->buf + s->at, w->buf + at, (size_t)lead) != 0) return 0;
    for (int64_t i = 0; i < n; i++) {
        uint8_t kind = w->kind[w->sp - n + i];
        if (w->kinds[s->kinds + i] != kind) return 0;
        if (slot_held(w, s->at + lead + 8 * i, kind) != slot_held(w, at + lead + 8 * i, kind)) return 0;
    }
    return 1;
}

/* The node written from `at` on, its last words the slots of the top `n` pending entries, pending in their place: the
   one equal to it where one was written before, and then it is written no more. */
static void node_pushed(Writer* w, int64_t at, int64_t what, int64_t n) {
    if ((w->ncount + 1) * 2 > w->ncap) grown(w);
    uint64_t h = hashed(w, at, what, n);
    int64_t j = first_slot(h, w->ncap);
    while (w->nodes[j].what && !alike(w, &w->nodes[j], h, at, what, n)) j = (j + 1) & (w->ncap - 1);
    if (w->nodes[j].what) {
        w->len = at;
    } else {
        w->nodes[j] = (Written){ h, at, what, kinds_filed(w, n) };
        w->taken[w->ncount++] = j;
    }
    w->sp -= n;
    pushed(w, NODE, w->nodes[j].at);
}

/* All but the value itself let go. */
static void tables_gone(Writer* w) {
    free(w->word);
    free(w->kind);
    free(w->nodes);
    free(w->kinds);
    free(w->taken);
    *w = (Writer){ .buf = w->buf, .len = w->len, .cap = w->cap };
}

static void writer_gone(Writer* w) {
    tables_gone(w);
    free(w->buf);
    free(w);
}

/* What a thread's last writer grew to is the next one's, up to SPARE_OCTETS of value and SPARE_NODES of table: most
   values are a few words, and each would otherwise pay for every table anew. */
enum { SPARE_OCTETS = 1 << 16, SPARE_NODES = 1 << 10 };
static _Thread_local Writer* spare = NULL;

void* avra_engine_writer(void) {
    Writer* w = spare;
    if (w == NULL) return calloc(1, sizeof(Writer));
    spare = NULL;
    return w;
}

void avra_engine_writer_free(void* p) {
    Writer* w = p;
    if (spare != NULL || w->cap > SPARE_OCTETS || w->kcap > SPARE_OCTETS || w->scap > SPARE_OCTETS / 8 || w->ncap > SPARE_NODES) {
        writer_gone(w);
        return;
    }
    for (int64_t i = 0; i < w->ncount; i++) w->nodes[w->taken[i]].what = 0;
    w->len = w->sp = w->ncount = w->klen = 0;
    spare = w;
}

void avra_engine_word_pushed(void* w, int64_t v) { pushed(w, INLINE, v); }

void avra_engine_float_pushed(void* w, double f) {
    int64_t v;
    memcpy(&v, &f, 8);
    pushed(w, INLINE, v);
}

void avra_engine_absent_pushed(void* w) { pushed(w, ABSENT, 0); }

/* A node of `n` octets: its length, then the octets, padded to a word — or the one already written. */
void avra_engine_octets_pushed(void* p, const uint8_t* b, int64_t n) {
    Writer* w = p;
    int64_t at = w->len;
    put(w, n);
    int64_t padded = (n + 7) & ~(int64_t)7;
    room(w, padded);
    if (n > 0) memcpy(w->buf + w->len, b, (size_t)n);
    memset(w->buf + w->len + n, 0, (size_t)(padded - n));
    w->len += padded;
    node_pushed(w, at, OCTETS, 0);
}

/* A node of the top `n` pending slots, after a header word when `headed` — or the one already written. Answers -1
   when fewer are pending. */
int64_t avra_engine_node(void* p, int64_t headed, int64_t header, int64_t n) {
    Writer* w = p;
    if (n < 0 || n > w->sp) return -1;
    int64_t at = w->len;
    if (headed) put(w, header);
    /* A node of nothing still takes a word: a pointer to a node is never 0, which is absence, nor its own slot. */
    if (!headed && n == 0) put(w, 0);
    for (int64_t i = w->sp - n; i < w->sp; i++) slot(w, i);
    node_pushed(w, at, SLOTS(n, headed), n);
    return 0;
}

/* The octets each of `n` words takes at the narrowest width all of them fit, read back sign-extended. */
static int64_t width_of(const int64_t* v, int64_t n) {
    int64_t width = 1;
    for (int64_t i = 0; i < n; i++) {
        int64_t x = v[i];
        if (x < -2147483648LL || x > 2147483647LL) return 8;
        if ((x < -32768 || x > 32767) && width < 4) width = 4;
        else if ((x < -128 || x > 127) && width < 2) width = 2;
    }
    return width;
}

/* A list of the top `n` pending slots, each a word: packed at the narrowest width every item fits — its header the
   length, the width above PACKED_AT — or a list of one word each where none narrower fits. Answers -1 when fewer
   are pending or one of them is no word. */
int64_t avra_engine_packed(void* p, int64_t n) {
    Writer* w = p;
    if (n < 0 || n > w->sp) return -1;
    for (int64_t i = w->sp - n; i < w->sp; i++) {
        if (w->kind[i] != INLINE) return -1;
    }
    const int64_t* v = w->word + (w->sp - n);
    int64_t width = n == 0 ? 8 : width_of(v, n);
    if (width == 8) return avra_engine_node(p, 1, n, n);
    int64_t header = n | (width << PACKED_AT);
    int64_t at = w->len;
    put(w, header);
    int64_t octets = n * width;
    int64_t padded = (octets + 7) & ~(int64_t)7;
    room(w, padded);
    uint8_t* out = w->buf + w->len;
    memset(out, 0, (size_t)padded);
    for (int64_t i = 0; i < n; i++) memcpy(out + i * width, &v[i], (size_t)width);
    w->len += padded;
    w->sp -= n;
    node_pushed(w, at, PACKED, 0);
    return 0;
}

/* The octets each item of the list the header `head` heads takes: 0 for one word each, -1 for a width no packed list
   is written at. */
int64_t avra_engine_packed_width(int64_t head) {
    int64_t width = head >> PACKED_AT;
    if (width == 0) return 0;
    for (size_t i = 0; i < sizeof PACKED_WIDTHS / sizeof *PACKED_WIDTHS; i++) {
        if (PACKED_WIDTHS[i] == width) return width;
    }
    return -1;
}

/* How many items the list the header `head` heads holds. */
int64_t avra_engine_packed_count(int64_t head) { return head & (((int64_t)1 << PACKED_AT) - 1); }

/* The item at `at` of `b`, `width` octets little-endian, sign-extended; the caller has checked it lies inside. */
int64_t avra_engine_packed_at(const uint8_t* b, int64_t at, int64_t width) {
    switch (width) {
        case 1: return (int8_t)b[at];
        case 2: { int16_t v; memcpy(&v, b + at, 2); return v; }
        case 4: { int32_t v; memcpy(&v, b + at, 4); return v; }
        default: { int64_t v; memcpy(&v, b + at, 8); return v; }
    }
}

/* The value closed: its root slot last. Answers its length, or -1 unless exactly one entry is pending. */
int64_t avra_engine_finished(void* p) {
    Writer* w = p;
    if (w->sp != 1) return -1;
    if (w->kind[0] != NODE) avra_engine_node(w, 0, 0, 1);
    slot(w, 0);
    w->sp = 0;
    if (w->cap > SPARE_OCTETS) tables_gone(w);
    return w->len;
}

const void* avra_engine_written(void* p) { return ((Writer*)p)->buf; }

/* The little-endian word at `at` of `b`; the caller has checked it lies inside. */
int64_t avra_engine_word_at(const uint8_t* b, int64_t at) {
    int64_t v;
    memcpy(&v, b + at, 8);
    return v;
}

double avra_engine_float_of(int64_t bits) {
    double f;
    memcpy(&f, &bits, 8);
    return f;
}

/* The top pending slot made present: a word is boxed in a node of its own, a node stays as it is. */
void avra_engine_present(void* p) {
    Writer* w = p;
    if (w->sp > 0 && w->kind[w->sp - 1] == INLINE) avra_engine_node(w, 0, 0, 1);
}

/* Where the octets of `b` start: a view's base, read while the view holds `b`. */
const void* avra_engine_base(const void* b) { return b; }

/* The address `at` octets past `base`. */
const void* avra_engine_past(const uint8_t* base, int64_t at) { return base + at; }

/* The little-endian word `at` octets past `base`; the caller has checked it lies inside. */
int64_t avra_engine_word_of(const uint8_t* base, int64_t at) { return avra_engine_word_at(base, at); }
