// A COPY OF A LIST HOLDS WHAT THE LIST HELD: every cell and its mark, a reference of its own to each owned
// one, and nothing of the list it came from — whichever row copies it, from an empty list, from the
// binary's own data and from the very list it is added to. Every copy, released, leaves the live count
// where it began.
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "../avra_box.h"
#include "../avra_runtime.h"

void* avra_array_new(void);
void* avra_array_sized(int64_t n);
void* avra_array_sized_words(int64_t n);
void* avra_array_empty_words(void);
void avra_array_push(void* arr, int64_t v);
void avra_array_push_owned(void* arr, void* v);
void* avra_array_concat(void* a, void* b);
void* avra_array_slice(void* arr, int64_t lo, int64_t hi);
void* avra_array_opened(void* a, int64_t n);
void* avra_array_opened_reusing(void* a, int64_t n);
void avra_array_extend(void* dst, void* src);
void* avra_cell_unique(void* slot);
int64_t avra_array_len(void* arr);
int64_t avra_array_get(void* arr, int64_t i);

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, what) do { g_checks++; if (!(cond)) { g_fails++; fprintf(stderr, "list_copied_test: FAILED %s (%s:%d)\n", what, __FILE__, __LINE__); } } while (0)

enum { WORD = 7, TEXTS = 40 };

static int64_t held(void* p) { return ((Header*)p - 1)->rc; }

// A word, an absent cell and `text`, over and over: `n` cells.
static void* mixed(void* text, int64_t n) {
    void* xs = avra_array_new();
    for (int64_t i = 0; i < n; i++) {
        if (i % 3 == 2) avra_array_push_owned(xs, text);
        else avra_array_push(xs, i % 3 == 0 ? WORD : 0);
        if (i % 3 == 1) ((AvraArray*)xs)->marks[i] = MARK_ABSENT;
    }
    return xs;
}

// Whether `copy` holds `n` cells as `mixed` lays them from its cell `from` on.
static int as_mixed(void* copy, void* text, int64_t from, int64_t at, int64_t n) {
    AvraArray* a = (AvraArray*)copy;
    for (int64_t i = 0; i < n; i++) {
        int64_t kind = (from + i) % 3, v = a->data[at + i];
        uint8_t mark = avra_mark_at(a, at + i);
        if (kind == 0 && (v != WORD || mark != 0)) return 0;
        if (kind == 1 && mark != MARK_ABSENT) return 0;
        if (kind == 2 && (v != (int64_t)(uintptr_t)text || mark != MARK_OWNED)) return 0;
    }
    return 1;
}

static void whole(void) {
    void* text = avra_array_new();
    void* xs = mixed(text, 3 * TEXTS);
    CHECK(held(text) == 1 + TEXTS, "a list holds each owned cell once");
    void* opened = avra_array_opened(xs, 5);
    CHECK(avra_array_len(opened) == 3 * TEXTS && as_mixed(opened, text, 0, 0, 3 * TEXTS), "an opened list holds every cell and its mark");
    CHECK(held(text) == 1 + 2 * TEXTS, "and a reference of its own to each owned one");
    void* part = avra_array_slice(xs, 1, 6);
    CHECK(avra_array_len(part) == 5 && as_mixed(part, text, 1, 0, 5), "a slice holds its part alone");
    void* both = avra_array_concat(xs, part);
    CHECK(avra_array_len(both) == 3 * TEXTS + 5 && as_mixed(both, text, 0, 0, 3 * TEXTS) && as_mixed(both, text, 1, 3 * TEXTS, 5), "two joined hold one after the other");
    void* cell = xs;
    avra_rc_retain(xs);
    void* own = avra_cell_unique(&cell);
    CHECK(own != xs && as_mixed(own, text, 0, 0, 3 * TEXTS), "a shared list opened for a write is copied whole");
    avra_array_push(own, WORD);
    CHECK(avra_array_len(xs) == 3 * TEXTS, "and written apart");
    avra_array_extend(part, part);
    CHECK(avra_array_len(part) == 10 && as_mixed(part, text, 1, 0, 5) && as_mixed(part, text, 1, 5, 5), "a list added to itself holds itself twice");
    avra_rc_release(xs);
    CHECK(as_mixed(opened, text, 0, 0, 3 * TEXTS), "a copy stands once the list is gone");
    avra_rc_release(opened);
    avra_rc_release(part);
    avra_rc_release(both);
    avra_rc_release(own);
    CHECK(held(text) == 1, "and every reference goes with its list");
    avra_rc_release(text);
}

// A list still laid in the box it was made in, with room to spare, and one of words alone.
static void in_its_box(void) {
    void* text = avra_array_new();
    void* xs = avra_array_sized(4);
    avra_array_push(xs, WORD);
    avra_array_push_owned(xs, text);
    void* same = avra_array_opened(xs, 0);
    void* more = avra_array_opened(xs, 9);
    CHECK(held(text) == 4, "each copy holds the owned cell once more");
    avra_array_push(same, 1);
    avra_array_push(xs, 2);
    ((AvraArray*)same)->data[0] = 0;
    CHECK(avra_array_get(xs, 0) == WORD && avra_array_get(xs, 2) == 2 && avra_array_get(same, 2) == 1, "a copy's cells are its own");
    CHECK(avra_mark_at((AvraArray*)same, 1) == MARK_OWNED && avra_mark_at((AvraArray*)same, 2) == 0, "and its marks");
    CHECK(((AvraArray*)more)->cap >= 11 && avra_array_len(more) == 2, "one with room for more has it");
    void* words = avra_array_sized_words(2);
    avra_array_push(words, WORD);
    void* packed = avra_array_opened(words, 0);
    avra_array_push(packed, 1);
    CHECK(avra_packed((AvraArray*)packed) && avra_array_get(packed, 0) == WORD && avra_array_len(words) == 1, "a list of words is copied as one");
    avra_rc_release(xs);
    avra_rc_release(same);
    avra_rc_release(more);
    avra_rc_release(words);
    avra_rc_release(packed);
    CHECK(held(text) == 1, "and every reference goes with its copy");
    avra_rc_release(text);
}

static void empty(void) {
    void* none = avra_array_new();
    void* opened = avra_array_opened(none, 0);
    CHECK(opened != none && avra_array_len(opened) == 0, "an empty list opened is a list of its own");
    avra_array_push(opened, WORD);
    CHECK(avra_array_len(none) == 0 && avra_array_get(opened, 0) == WORD, "which is written apart");
    avra_array_extend(opened, avra_array_empty_words());
    avra_array_extend(opened, none);
    CHECK(avra_array_len(opened) == 1, "an empty list adds nothing");
    void* cell = avra_array_empty_words();
    void* own = avra_cell_unique(&cell);
    avra_array_push(own, WORD);
    CHECK(avra_array_len(own) == 1 && avra_array_len(avra_array_empty_words()) == 0, "the one empty list is copied for a write, never written");
    avra_rc_release(own);
    avra_rc_release(opened);
    avra_rc_release(none);
}

// A list of two cells as the back end lays one out in the binary: a word, then a static list.
typedef struct { Header h; AvraArray a; int64_t cells[2]; uint8_t marks[2]; } __attribute__((aligned(16))) StaticList;
static StaticList g_inner, g_outer;

static void laid_out(StaticList* s, int64_t second, uint8_t mark) {
    s->h = (Header){ AVRA_TAG, KIND_IMMORTAL(KIND_ARRAY), 0, (uint32_t)sizeof(AvraArray) };
    s->a = (AvraArray){ 2, 2, s->cells, s->marks, NULL };
    s->cells[0] = WORD;
    s->cells[1] = second;
    s->marks[1] = mark;
}

static void from_the_binary(void) {
    laid_out(&g_inner, WORD, 0);
    laid_out(&g_outer, (int64_t)(uintptr_t)&g_inner.a, MARK_OWNED);
    void* opened = avra_array_opened_reusing(&g_outer.a, 1);
    CHECK(opened != (void*)&g_outer.a && avra_array_len(opened) == 2, "the binary's own list is copied, even where it may be written in place");
    avra_array_push(opened, WORD);
    ((AvraArray*)opened)->data[0] = 0;
    CHECK(g_outer.cells[0] == WORD && g_outer.a.len == 2, "and stands as it was laid");
    CHECK(avra_mark_at((AvraArray*)opened, 1) == MARK_OWNED && avra_array_get(opened, 1) == g_outer.cells[1], "what it holds is held by the copy");
    avra_rc_release(opened);
    CHECK(g_inner.a.len == 2 && g_inner.cells[0] == WORD, "and outlives it");
}

int main(void) {
    int64_t live = avra_mem_live();
    whole();
    in_its_box();
    empty();
    from_the_binary();
    CHECK(avra_mem_live() == live, "every copy, released, leaves the live count where it began");
    printf("list_copied_test: %d checks, %d failed\n", g_checks, g_fails);
    return g_fails ? 1 : 0;
}
