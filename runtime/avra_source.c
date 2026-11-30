// ── The runtime's source, as one digest ─────────────────────────
//
// The digest of the runtime's own sources (runtime/*.c and *.h), named by
// the build that compiled them, as two words. Compile-time evaluation runs
// this C, so what the runtime does is part of what a compiler's answers
// are; the build's flavour (a census, the instruments) is not, and never
// moves it. A build that names none answers zero for both words.
#include <stdint.h>

#ifndef AVRA_RUNTIME_SOURCE_HIGH
#define AVRA_RUNTIME_SOURCE_HIGH 0
#define AVRA_RUNTIME_SOURCE_LOW 0
#endif

int64_t avra_runtime_source(int64_t word) {
    return word == 0 ? (int64_t)AVRA_RUNTIME_SOURCE_HIGH : (int64_t)AVRA_RUNTIME_SOURCE_LOW;
}
