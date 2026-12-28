// A SETTING IS A WHOLE NUMBER ABOVE ZERO, or a trap names it.
#include <errno.h>
#include <stdlib.h>
#include "avra_runtime.h"
#include "avra_fiber.h"

int64_t avra_whole_above_zero(const char* name, const char* value) {
    char* end = NULL;
    errno = 0;
    long long n = *value >= '0' && *value <= '9' ? strtoll(value, &end, 10) : 0;
    if (!end || *end != 0 || errno != 0 || n <= 0) {
        char words[200];
        avra_fmt(words, sizeof words, "%s is `%s` — it is a whole number above zero", name, value);
        avra_trap(words);
    }
    return (int64_t)n;
}

// The setting `name`, a whole number of `least` or more; `fallback` where it is unset.
int64_t avra_whole_setting(const char* name, int64_t least, int64_t fallback) {
    const char* said = getenv(name);
    if (!said || !*said) return fallback;
    char* end = NULL;
    long long n = strtoll(said, &end, 10);
    if (*end != 0 || n < least) {
        char words[160];
        avra_fmt(words, sizeof words, "%s takes a whole number%s", name, least > 0 ? " above zero" : "");
        avra_trap(words);
    }
    return n;
}
