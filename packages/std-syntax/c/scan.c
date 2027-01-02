// One token scanned from `at`, begun at `state`, by the automaton laid out in `dfa`: 256 bytes of byte classes; per
// state, its accepted kind plus one (0 accepts nothing) and its skip row plus one (0 skips nothing), each a 32-bit word;
// the transitions, `states * width` words; then the skip rows, 256 bytes each, a byte set where it keeps a run. Answers
// the end of the longest token, its kind plus one at bit 32, and bit 62 where the scan read past that end.
#include <stdint.h>
#include <string.h>

int64_t avra_bytes_len(const char* b);

int64_t avra_syntax_scan(const char* text, int64_t at, int64_t state, const char* dfa, int64_t states, int64_t width) {
    const unsigned char* p = (const unsigned char*)text;
    const unsigned char* classes = (const unsigned char*)dfa;
    const char* accepts = dfa + 256;
    const char* skips = accepts + 4 * states;
    const char* next = skips + 4 * states;
    const unsigned char* rows = (const unsigned char*)(next + 4 * states * width);
    int64_t n = avra_bytes_len(text);
    int64_t kind = 0, end = at + 1, i = at;
    while (i < n) {
        int32_t s;
        memcpy(&s, next + 4 * (state * width + classes[p[i]]), 4);
        state = s;
        if (state == 0) break;
        i++;
        int32_t a, r;
        memcpy(&a, accepts + 4 * state, 4);
        if (a) { kind = a; end = i; }
        memcpy(&r, skips + 4 * state, 4);
        if (r) {
            const unsigned char* keep = rows + 256 * (r - 1);
            while (i < n && keep[p[i]]) i++;
            if (a) end = i;
        }
    }
    return end | (kind << 32) | ((int64_t)(i > end) << 62);
}
