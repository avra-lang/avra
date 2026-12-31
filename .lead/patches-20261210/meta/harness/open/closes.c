/* Small builds one after another: what a close and the open after it take, and how many files are left. */
#include SRC
static int64_t clk(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000000 + t.tv_nsec / 1000; }
static int64_t mix(int64_t x) { uint64_t z = (uint64_t)x + 0x9e3779b97f4a7c15u; z = (z ^ z >> 30) * 0xbf58476d1ce4e5b9u; z = (z ^ z >> 27) * 0x94d049bb133111ebu; return (int64_t)(z ^ z >> 31); }
static int by(const void* a, const void* b) { int64_t x = *(const int64_t*)a, y = *(const int64_t*)b; return x < y ? -1 : x > y; }
static int64_t files(const char* dir) { DIR* d = opendir(dir); int64_t n = 0; struct dirent* e; while (d && (e = readdir(d))) n += e->d_name[0] != '.'; if (d) closedir(d); return n; }
static void told(const char* what, int64_t* t, int64_t n) {
    int64_t sum = 0;
    for (int64_t i = 0; i < n; i++) sum += t[i];
    qsort(t, (size_t)n, sizeof *t, by);
    printf("%s: mean %lld, median %lld, 99th %lld, most %lld us\n", what, (long long)(sum / n), (long long)t[n / 2], (long long)t[n * 99 / 100], (long long)t[n - 1]);
}
int main(int c, char** v) {
    (void)c;
    int64_t builds = atoll(v[2]), records = atoll(v[3]), base = atoll(v[4]), *opens = malloc((size_t)builds * 8), *closes = malloc((size_t)builds * 8), lost = 0;
    uint8_t b[200] = { 7 };
    Store* s = avra_engine_store_open(v[1]);
    for (int64_t k = 0; k < base; k++) avra_engine_store_put(s, mix(-k - 1), mix(-k - 2), b, 200, 65536);
    avra_engine_store_close(s);
    int64_t most = 0;
    char tiers[1100];
    for (int64_t i = 0; i < builds; i++) {
        int64_t a = clk();
        s = avra_engine_store_open(v[1]);
        opens[i] = clk() - a;
        if (i) for (int64_t k = 0; k < records; k += 7) lost += avra_engine_store_contains(s, mix((i - 1) * records + k), mix((i - 1) * records + k + 1)) != 0;
        for (int64_t k = 0; k < records; k++) avra_engine_store_put(s, mix(i * records + k), mix(i * records + k + 1), b, 200, 65536);
        snprintf(tiers, sizeof tiers, "%s", s->tiers_dir);
        a = clk();
        avra_engine_store_close(s);
        closes[i] = clk() - a;
        int64_t n = i % 10 ? 0 : files(tiers);
        if (n > most) most = n;
    }
    told("  open ", opens, builds);
    told("  close", closes, builds);
    printf("  %lld tiers at the end, %lld at most; not found %lld\n", (long long)files(tiers), (long long)most, (long long)lost);
    return 0;
}
