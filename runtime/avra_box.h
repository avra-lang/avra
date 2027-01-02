// The box layouts the runtime reads and the backend LAYS OUT. Every
// pointer a program holds carries the Header; a list, a record and
// an enum's box are an AvraArray; a map is an AvraMap. The runtime
// mints these at run time and the backend mints them as static data
// (a string constant, a settled aggregate), so the shapes are ONE
// definition shared by both — a field added here reaches the layout
// the backend emits only by hand, which the static asserts in
// packages/std-avrac/src/c/llvm_wrapper.c pin.
#ifndef AVRA_BOX_H
#define AVRA_BOX_H

#include <stdint.h>

// A box's KIND decides how it reclaims and clones: 0 a plain
// allocation, 1 an array, 2 a map, 3 a string, 4 octets, 5 a box of cells that ENDS:
// its last cell holds the address of the unit its last release runs over it,
// once, before what it holds is let go; no place clones one; 6 a box of cells. Below
// zero it is not counted: STATIC is immortal, DEAD is the guard's mark on a
// reclaimed box.
enum { KIND_DEAD = -2, KIND_STATIC = -1, KIND_PLAIN = 0, KIND_ARRAY = 1, KIND_MAP = 2, KIND_STR = 3, KIND_BYTES = 4, KIND_ENDS = 5, KIND_CELLS = 6 };

// AN IMMORTAL BOX KEEPS ITS SHAPE. A `once` answer and a static
// aggregate live for the process, so retain and release must no-op
// on them — which the `kind < 0` test already gives free — but
// `box_clone` still has to know whether one is a MAP, because a
// write through a shared value CLONES it, and a map cloned as an
// array is memory corruption. Overwriting the kind with KIND_STATIC
// loses exactly that. So immortality is a REFLECTION of the kind and
// never a replacement: negative for every shape, and it decodes back.
#define KIND_IMMORTAL(k) (-((k) + 4))
enum { IMMORTAL_PAST = 4 };
_Static_assert(KIND_IMMORTAL(KIND_PLAIN) == -IMMORTAL_PAST, "the past is the reflection's");
#define IS_IMMORTAL(k)   ((k) <= -4)
#define KIND_SHAPE(k)    (IS_IMMORTAL(k) ? -(k) - 4 : (k))

// A cell's mark bits (AvraArray.marks).
enum { MARK_OWNED = 1, MARK_ABSENT = 2, MARK_FRAME = 4 };

// "AVRA" — the bytes that say a header is this runtime's.
#define AVRA_TAG 0x41565241u

// Sixteen bytes before every payload: the tag, the kind, the count,
// and a LENGTH — a string's text length, a record's payload bytes.
typedef struct {
    uint32_t tag;
    int32_t kind_word;
    int32_t rc;
    uint32_t len;
} Header;

// THE KIND WORD holds three fields in its four bytes, low byte first: the
// kind (-10..6, signed), the flags, and a 16-bit STAMP. Every reader asks for
// exactly its field. A box a site has read is OBSERVED (flag bit 0): the
// first write to it in a turn stamps it with the turn's number and logs it
// once, and later writes that turn only compare. A static box carries
// 0xFF in its flags byte, which is not the observed value, so it never logs.
static inline int32_t avra_kind(const Header* h) { return (int8_t)h->kind_word; }
static inline void avra_set_kind(Header* h, int32_t kind) {
    h->kind_word = (int32_t)(((uint32_t)h->kind_word & 0xFFFFFF00u) | ((uint32_t)kind & 0xFFu));
}

#define AVRA_FLAGS_MASK     0x0000FF00u
#define AVRA_OBSERVED       0x00000100u
#define AVRA_STAMP_MASK     0xFFFF0000u
#define AVRA_STAMP_ONE      0x00010000u

// The current turn's stamp, already in place (the stamp field's bits).
extern uint32_t avra_turn_word;
// Out of line: stamp the box and file it in the turn's change log.
void avra_box_changed(void* payload);

// A write to a box: for a box no site has read, a byte compared in place.
// The flags are their own byte, so the test loads and masks nothing and
// clobbers no register; the stamp is read only for an observed box.
#if !defined(__BYTE_ORDER__) || __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "the kind word's fields are read by byte position, which assumes a little-endian target"
#endif
#define AVRA_FLAGS_AT 5
#define AVRA_STAMP_AT 6
// Whether a write to the box is the first of its turn to an observed
// box — the write that must stamp and log it.
static inline int avra_box_unlogged(const void* payload) {
    const uint8_t* at = (const uint8_t*)((const Header*)payload - 1);
    if (__builtin_expect(at[AVRA_FLAGS_AT] != (AVRA_OBSERVED >> 8), 1)) return 0;
    uint16_t stamp;
    __builtin_memcpy(&stamp, at + AVRA_STAMP_AT, sizeof stamp);
    return stamp != (uint16_t)(avra_turn_word >> 16);
}

static inline void avra_box_touch(void* payload) {
    if (__builtin_expect(avra_box_unlogged(payload), 0)) avra_box_changed(payload);
}

// A slot array: `cap` cells at `data`, `len` of them written, and
// one MARK byte per cell after the cells: `MARK_OWNED` when the cell
// holds a managed value the reclaim releases, `MARK_ABSENT` when it
// holds a nullable scalar that is not there — so a nullable int lives
// in one word and one bit, with no box — and `MARK_FRAME` when the cell
// is the frame of contexts the box was made or placed under, the one
// cell a reframe may replace.
typedef struct {
    int64_t cap;
    int64_t len;
    int64_t* data;
    uint8_t* marks;
    // where it was made — the accounting's return address, else NULL
    void* site;
} AvraArray;

// A PACKED LIST holds its cells and no marks: `marks` is NULL. Only a
// list of plain scalars is made packed (an int, a float, a bool, a word
// enum), so none of its cells is ever owned or absent, and a reader
// asking a packed list for a mark is answered zero.
static inline int avra_packed(const AvraArray* a) { return a->marks == 0; }

// Cell `i`'s mark: zero in a packed list.
static inline uint8_t avra_mark_at(const AvraArray* a, int64_t i) {
    return a->marks == 0 ? 0 : a->marks[i];
}

// A BOX OF CELLS, made at its count and never grown: its cells stand at once after the header, a mark each after the last,
// so a cell is one load at a place known when it is compiled. The header's length is nine octets a cell, and two more where
// the storage is a frame's (a box of none holds one octet).
enum { CELLS_FRAMED = 2 };
enum { CELL_OCTETS = 9 };

// A framed box's `site`: its storage is its maker's frame, so its death frees none. Never an address, so no ledger files it.
#define FRAMED_SITE ((void*)1)

// The box of cells at `p`, as a reader of a list walks it.
static inline AvraArray avra_cells_seen(const void* p) {
    int64_t len = ((const Header*)p - 1)->len, n = len / CELL_OCTETS;
    return (AvraArray){ n, n, (int64_t*)p, (uint8_t*)p + n * 8, len % CELL_OCTETS == CELLS_FRAMED ? FRAMED_SITE : 0 };
}

// The list or the box of cells at `p`, seen alike.
static inline AvraArray avra_cells_of(const void* p) {
    int32_t shape = KIND_SHAPE(avra_kind((const Header*)p - 1));
    return shape == KIND_CELLS || shape == KIND_ENDS ? avra_cells_seen(p) : *(const AvraArray*)p;
}

// An insertion-ordered map keyed by text, by machine words or by a composite
// key type: keys and values as two arrays, and an index over key hashes. An index of ZERO capacity is
// UNBUILT — static data arrives so, and the first lookup builds it.
// A built index is a SMALL map's tags at capacity -1, else a table's
// chunks, a head before either (runtime/avra_runtime.c, "The index").
typedef struct {
    AvraArray* keys;
    AvraArray* vals;  // the values in key order; absent for a set, which keeps none
    int64_t* index;   // the block past its head: a table's words, or a small map's tags
    int64_t icap;     // 0 unbuilt, -1 small, else the table's size
    int64_t key_class; // AVRA_KEYS_TEXT, AVRA_KEYS_WORDS, a key's cells past AVRA_KEYS_CELLS, or a descriptor's address
} AvraMap;

// A map's index, as the runtime builds it and the code a compiler lays in line reads it.
enum { INDEX_SMALL = 8, CHUNK_SLOTS = 7, CHUNK_BYTES = 64 };

typedef struct {
    uint8_t tag[CHUNK_SLOTS];
    uint8_t overflow;  // the probes that passed this chunk full; 255 is past counting, and never falls
    int64_t word[CHUNK_SLOTS];
} Chunk;
_Static_assert(sizeof(Chunk) == CHUNK_BYTES, "a chunk is one cache line");

typedef struct {
    uint64_t meta;  // the generation << 1 | which hash filed it (set: the keyed fallback)
    int64_t filed;  // the words a table holds
    int64_t holes;  // entries a remove emptied, not yet closed up
} IndexHead;

// The head sits in its own cache line before a table's chunks, so the
// chunks are aligned; a SMALL index is the head, its tags and its hash
// bits, 64 bytes.
enum { HEAD_BYTES = CHUNK_BYTES };
_Static_assert(sizeof(IndexHead) <= HEAD_BYTES, "the index head fits its line");
typedef struct { uint8_t tag[INDEX_SMALL]; uint32_t h32[INDEX_SMALL]; } SmallIndex;
enum { SMALL_BYTES = sizeof(IndexHead) + sizeof(SmallIndex) };
_Static_assert(SMALL_BYTES <= CHUNK_BYTES, "a small index fits one cache line");

// Where in a key's hash its tag begins, in a chunk and in a small index, and the bit that says an entry stands there.
enum { CHUNK_TAG_FROM = 25, SMALL_TAG_FROM = 57, TAG_STANDS = 128 };

// A map's key class: how its keys hash and compare. Text and words are the
// runtime's own; so is a key laid INLINE as `k` cells of the keys array — a
// record, a value enum or a nullable held in registers — its class `k` past
// AVRA_KEYS_CELLS, hashed and compared cell by cell by their marks — or, a key
// of whole words alone, `k` past AVRA_KEYS_PLAIN, word by word. Any other
// class is the address of its key type's descriptor — a list of two code
// cells, laid out once per key type: its hash, then its equality, each taking
// a key as a list's cell holds it.
enum { AVRA_KEYS_TEXT = 0, AVRA_KEYS_WORDS = 1, AVRA_KEYS_CELLS = 2, AVRA_KEYS_PLAIN = 2048, AVRA_KEYS_CELLS_END = 4096 };
typedef uint64_t (*AvraKeyHash)(int64_t key, uint64_t s0, uint64_t s1);
typedef int64_t (*AvraKeySame)(int64_t a, int64_t b);

_Static_assert(AVRA_KEYS_CELLS_END <= 4096,
               "a descriptor's address lies past the null page, so it is never a class the runtime keeps for itself");

// A TASK BODY'S SITE is a row of the program's site table: the body's
// entry and where it was written, `file:line` as C text. The backend
// files one row for each task body in the section named here; the
// scheduler names a task by the row whose entry is its body's, and code
// no row names — C's own — by its address. Nothing reads code's bytes.
typedef struct { const void* code; const char* site; } AvraSiteRow;
#define AVRA_SITES_MACHO_SEGMENT "__DATA"
#define AVRA_SITES_MACHO_SECTION "__avra_sites"
#define AVRA_SITES_ELF_SECTION "avra_sites"

// A CENSUS SITE'S RECORD: a census build's backend files one for each site it counts in the section
// named here, and the code standing there bumps it in place (packages/std-avrac/src/c/llvm_wrapper.c
// `census_counted`). `made` is how often the site ran, `bytes` what it was charged, `kind` what it
// counts, `label` its words and `fn` the fn it stands in. The census reads the section at exit.
typedef struct { int64_t made; int64_t bytes; int64_t kind; const char* label; const void* fn; } AvraCensusRow;
enum { AVRA_CENSUS_ROWCALL = 1, AVRA_CENSUS_BOX = 2 };
#define AVRA_CENSUS_MACHO_SEGMENT "__DATA"
#define AVRA_CENSUS_MACHO_SECTION "__avra_census"
#define AVRA_CENSUS_ELF_SECTION "avra_census"

#endif
