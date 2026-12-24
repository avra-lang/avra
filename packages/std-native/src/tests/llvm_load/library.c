// A library standing in for LLVM: it answers as the version it is told, holds every name asked of it, and gives back what
// it was called with.
#define NAMED(fn) void fn(void) {}
#include "names.h"

void LLVMGetVersion(unsigned* major, unsigned* minor, unsigned* patch) {
    *major = MAJOR;
    *minor = MINOR;
    *patch = PATCH;
}

// Each place's value times its place, so one lost, moved or taken for another changes the sum.
double LLVMAddGlobal(long a, long b, long c, long d, long e, long f, long g, long h, long i, long j,
                     double k, double l, double m, double n, double o, double p, double q, double r, double s, double t) {
    return a + 2 * b + 3 * c + 4 * d + 5 * e + 6 * f + 7 * g + 8 * h + 9 * i + 10 * j
        + 11 * k + 12 * l + 13 * m + 14 * n + 15 * o + 16 * p + 17 * q + 18 * r + 19 * s + 20 * t;
}

typedef struct { long at[6]; } Wide;

Wide LLVMAddFunction(long a, long b) { return (Wide){ { a, b, a + b, a - b, a * b, 7 } }; }
