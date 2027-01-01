// A fn of the first one's name that only this file calls.
static long twice_c(long n) { return n + 1; }
long other_c(long n) { return twice_c(n); }
