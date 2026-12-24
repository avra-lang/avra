// WHERE A TRAP STANDS: an image's table of the reads its units force, `unit\tfile\tline:column line:column …` a line,
// read only as one of them traps: no code holds a place, so a line written above it moves none.
#include "avra_hot.h"
#include <stdio.h>
#include <string.h>

// The table of every place an image's units may trap at: none in an image no compiler wrote it into.
__attribute__((weak)) const char* avra_place_table(void) { return 0; }

// The place `which` of the reads of `unit` is written at, into the `room` bytes of `out`; 0 where no table says it.
static int place_said(const char* unit, int64_t which, char* out, size_t room) {
    const char* line = avra_place_table();
    size_t n = strlen(unit);
    while (line && *line) {
        const char* end = strchr(line, '\n');
        if (!end) return 0;
        if ((size_t)(end - line) > n && line[n] == '\t' && memcmp(line, unit, n) == 0) {
            const char* file = line + n + 1;
            const char* site = memchr(file, '\t', (size_t)(end - file));
            if (!site) return 0;
            int named = (int)(site - file);
            for (site++; which > 0; which--) {
                site = memchr(site, ' ', (size_t)(end - site));
                if (!site) return 0;
                site++;
            }
            snprintf(out, room, "%.*s:%.*s: ", named, file, (int)strcspn(site, " \n"), site);
            return 1;
        }
        line = end + 1;
    }
    return 0;
}

// A trap at the read `which` of `unit`: its place, its words, and what the numbers there were.
__attribute__((noinline, cold, noreturn))
static void trapped(const char* unit, int64_t which, const char* words, const char* numbers) {
    char said[1024];
    size_t at = place_said(unit, which, said, sizeof said / 2) ? strlen(said) : 0;
    snprintf(said + at, sizeof said - at, "%s%s", words, numbers);
    avra_trap(said);
    __builtin_unreachable();
}

__attribute__((noinline, cold, noreturn))
void avra_trap_at(const char* unit, int64_t which, const char* words) { trapped(unit, which, words, ""); }

// The index `i` past the `n` there.
__attribute__((noinline, cold, noreturn))
void avra_trap_index_at(const char* unit, int64_t which, const char* words, int64_t i, int64_t n) {
    char numbers[96];
    snprintf(numbers, sizeof numbers, ": index %lld is out of bounds (length %lld)", (long long)i, (long long)n);
    trapped(unit, which, words, numbers);
}

// The slice from `lo` up to `hi` past the `n` there.
__attribute__((noinline, cold, noreturn))
void avra_trap_slice_at(const char* unit, int64_t which, const char* words, int64_t lo, int64_t hi, int64_t n) {
    char numbers[112];
    snprintf(numbers, sizeof numbers, ": slice %lld..%lld is out of bounds (length %lld)", (long long)lo, (long long)hi, (long long)n);
    trapped(unit, which, words, numbers);
}
