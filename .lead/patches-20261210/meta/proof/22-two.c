// two.c: a store written by the new C read by the old and the other way round, and what each guard of `contains` is for
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <unistd.h>
#include <dirent.h>
#include <sys/wait.h>
#include <sys/stat.h>
typedef struct { void* d; } Lib; static Lib O, N;
#define F(l, n, r, ...) ((r(*)(__VA_ARGS__))dlsym((l).d, "avra_engine_store_" n))
static void* opn(Lib l, const char* d) { return F(l, "open", void*, const char*)(d); }
static int64_t has(Lib l, void* s, int64_t k) { return F(l, "contains", int64_t, void*, int64_t, int64_t)(s, k, k * 7919) == 0; }
static int64_t got(Lib l, void* s, int64_t k) { const int64_t* p = F(l, "got", const void*, void*, int64_t, int64_t)(s, k, k * 7919); return p ? *p : -1; }
static void put(Lib l, void* s, int64_t k, int64_t n) { int64_t b[64] = { k }; F(l, "put", int64_t, void*, int64_t, int64_t, const void*, int64_t, int64_t)(s, k, k * 7919, b, n, 256); }
static void cls(Lib l, void* s) { F(l, "close", void, void*)(s); }
static int64_t asked(void* s) { return F(N, "asked", int64_t, void*)(s); }
static void merge(Lib l, const char* d) { void* s = opn(l, d); F(l, "merged", int64_t, void*)(s); cls(l, s); }
static void in_child(void (*f)(Lib, const char*, int64_t), Lib l, const char* d, int64_t a) { fflush(0); pid_t p = fork(); if (!p) { f(l, d, a); exit(0); } int st; waitpid(p, &st, 0); if (st) printf("CHILD ENDED %d\n", st); }
// 100 blobs from `a`: each tenth of 400 octets, a file of its own; the rest 8 to 72
static void made(Lib l, const char* d, int64_t a) { void* s = opn(l, d); for (int64_t k = a; k < a + 100; k++) put(l, s, k, k % 10 ? 8 + k % 9 * 8 : 400); cls(l, s); }
static void merged(Lib l, const char* d, int64_t a) { merge(l, d); }
static void swept(Lib l, const char* d, int64_t n) { void* s = opn(l, d); F(l, "sweeping", void, void*, int64_t, int64_t)(s, 0, 1 << 26); int64_t r; int turns = 0; do { for (int64_t k = 1000; k < 1000 + n; k++) F(l, "kept_anew", int64_t, void*, int64_t, int64_t)(s, k, k * 7919); while ((r = F(l, "swept", int64_t, void*)(s)) == 1); } while (r == 3 && turns++ < 20); printf("    a sweep ended %lld\n", (long long)r); cls(l, s); }
static int bad; static void is(const char* what, int64_t v, int64_t w) { printf("%s %s: %lld", v == w ? "ok " : "BAD", what, (long long)v); if (v != w) printf(", wanted %lld", (long long)w), bad++; puts(""); }
static int64_t all(Lib l, void* s, int64_t a, int64_t b, int how) { int64_t n = 0; for (int64_t k = a; k < b; k++) n += how ? got(l, s, k) == k : has(l, s, k); return n; }
static char dir[200]; static const char* fresh(const char* n) { char t[300]; snprintf(dir, 200, "%s/%s", getenv("SCRATCH"), n); mkdir(dir, 0755); return dir; }
static void each(const char* sub, const char* end, void (*f)(const char*)) { char p[400]; snprintf(p, 400, "%s/%s", dir, sub); DIR* D = opendir(p); struct dirent* e; while ((e = readdir(D))) if (strstr(e->d_name, end)) { char q[900]; snprintf(q, 900, "%s/%s", p, e->d_name); f(q); } closedir(D); }
static void gone(const char* p) { unlink(p); } static int64_t cutby; static void cut(const char* p) { struct stat st; stat(p, &st); truncate(p, st.st_size - cutby); }
static void file_of(int64_t k, char* p) { snprintf(p, 400, "%s/blobs/%016llx%016llx", dir, (unsigned long long)k, (unsigned long long)k * 7919); }
int main(void) { O.d = dlopen("./old.dylib", RTLD_NOW | RTLD_LOCAL); N.d = dlopen("./new.dylib", RTLD_NOW | RTLD_LOCAL); char p[400]; void* s; const char* d; if (!O.d || !N.d) { puts(dlerror()); return 9; }
  for (int w = 0; w < 4; w++) { Lib a = w & 1 ? O : N, b = w & 2 ? O : N; char n[40]; snprintf(n, 40, "mix%d", w); d = fresh(n); printf("-- written by %s, merged by %s\n", w & 1 ? "old" : "new", w & 2 ? "old" : "new"); in_child(made, a, d, 1000); in_child(merged, b, d, 0); in_child(made, w & 1 ? N : O, d, 1100); in_child(merged, w & 2 ? N : O, d, 0);
    for (int r = 0; r < 2; r++) { Lib l = r ? O : N; s = opn(l, d); is(r ? "old contains" : "new contains", all(l, s, 1000, 1200, 0), 200); is(r ? "old reads" : "new reads", all(l, s, 1000, 1200, 1), 200); is("a blob never kept", has(l, s, 5), 0); if (!r) printf("    records asked %lld of 201\n", (long long)asked(s)); cls(l, s); }
    file_of(1010, p); unlink(p); for (int r = 0; r < 2; r++) { Lib l = r ? O : N; s = opn(l, d); is(r ? "old: a file of its own gone" : "new: a file of its own gone", has(l, s, 1010), 0); cls(l, s); } }
  d = fresh("told"); in_child(made, N, d, 1000); in_child(merged, N, d, 0); s = opn(N, d); is("all there", all(N, s, 1000, 1100, 0), 100); is("records asked: the ten of a file of their own", asked(s), 10); cls(N, s);
  d = fresh("open"); s = opn(N, d); for (int64_t k = 1000; k < 1100; k++) put(N, s, k, k % 10 ? 40 : 400); int64_t was = asked(s); is("in its own segment", all(N, s, 1000, 1100, 0), 100); printf("    records asked %lld\n", (long long)(asked(s) - was)); cls(N, s);
  // the last record cut: the seal and half of the last record go
  d = fresh("cut"); in_child(made, N, d, 1000); in_child(merged, N, d, 0); cutby = 32 + 32 + 100 * 32 + 8; each("segments", ".seg", cut); s = opn(N, d); is("the last record, cut", has(N, s, 1099), 0); is("the ones before it", all(N, s, 1000, 1099, 0), 99); cls(N, s);
  d = fresh("torn"); in_child(made, N, d, 1000); cutby = 32 + 32 + 100 * 32 + 8; each("segments", ".seg", cut); s = opn(N, d); is("a dead writer's last record, torn", has(N, s, 1099), 0); is("the ones before it", all(N, s, 1000, 1099, 0), 99); cls(N, s);
  d = fresh("swept"); in_child(made, N, d, 1000); in_child(merged, N, d, 0); s = opn(N, d); each("segments", ".seg", gone); is("its segment gone", all(N, s, 1000, 1100, 0), 0); cls(N, s);
  d = fresh("twice"); s = opn(N, d); cls(N, s); in_child(made, N, d, 1000); s = opn(N, d); cls(N, s); s = opn(N, d); is("sealed, read by its slots", all(N, s, 1000, 1100, 0), 100); is("records asked", asked(s), 10); file_of(1000, p); unlink(p); is("and one whose file is gone", has(N, s, 1000), 0); cls(N, s);
  d = fresh("mixed"); in_child(made, O, d, 1000); s = opn(N, d); is("sealed by the old, read by the new", all(N, s, 1000, 1100, 0), 100); is("records asked", asked(s), 10); file_of(1000, p); unlink(p); is("and one whose file is gone", has(N, s, 1000), 0); cls(N, s);
  d = fresh("beside"); s = opn(N, d); for (int64_t k = 1000; k < 1010; k++) put(N, s, k, k % 10 ? 40 : 400); { void* q = opn(N, d); file_of(1000, p); unlink(p); is("another's still written, one whose file is gone", has(N, q, 1000), 0); is("and the rest", all(N, q, 1001, 1010, 0), 9); cls(N, q); } cls(N, s);
  d = fresh("told by a sweep"); in_child(made, O, d, 1000); in_child(merged, O, d, 0); s = opn(N, d); all(N, s, 1000, 1100, 0); is("under an old tier, every record asked", asked(s), 100); cls(N, s); in_child(swept, N, d, 100); s = opn(N, d); is("after a sweep all there", all(N, s, 1000, 1100, 0), 100); is("records asked", asked(s), 10); file_of(1000, p); unlink(p); is("and one whose file is gone", has(N, s, 1000), 0); cls(N, s);
  d = fresh("leaving"); in_child(made, N, d, 1000); in_child(made, N, d, 1100); { void* q = opn(N, d); in_child(swept, N, d, 5); s = opn(N, d); is("what leaves, found by one opened since", all(N, s, 1000, 1200, 0), 200); cls(N, q); in_child(swept, N, d, 5); in_child(swept, N, d, 5); { void* z = opn(N, d); is("and by the next once it left", all(N, z, 1000, 1200, 1), 200); cls(N, z); } cls(N, s); }
  printf(bad ? "TWO_BAD %d\n" : "TWO_OK\n", bad); return bad != 0; }
