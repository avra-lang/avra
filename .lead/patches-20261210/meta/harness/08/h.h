// Harness: includes the store's C with each syscall that changes the disk hooked.
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
static long n_calls, kill_at = -1, fail_at = -1, fail_len = 1;
static int armed;
// Counts a change of the disk: the process dies at `kill_at`, half of a write made; calls from `fail_at` are refused.
static int hit(void) {
  if (!armed) return 0;
  n_calls++;
  return fail_at > 0 && n_calls >= fail_at && n_calls < fail_at + fail_len;
}
static ssize_t h_write(int fd, const void* b, size_t n) {
  int bad = hit();
  if (armed && n_calls == kill_at) { write(fd, b, n / 2); _exit(99); }
  if (bad) { errno = ENOSPC; return n > 64 ? write(fd, b, n / 2 + 3) : -1; }
  return write(fd, b, n);
}
static int h_rename(const char* a, const char* b) {
  int bad = hit();
  if (armed && n_calls == kill_at) _exit(99);
  if (bad) { errno = ENOSPC; return -1; }
  return rename(a, b);
}
static int h_unlink(const char* a) {
  hit();
  if (armed && n_calls == kill_at) _exit(99);
  return unlink(a);
}
static size_t h_fwrite(const void* b, size_t z, size_t n, FILE* f) {
  int bad = hit();
  if (armed && n_calls == kill_at) { fwrite(b, 1, z * n / 2, f); fflush(f); _exit(99); }
  if (bad) { errno = ENOSPC; return 0; }
  return fwrite(b, z, n, f);
}
static int h_ftruncate(int fd, off_t n) {
  hit();
  if (armed && n_calls == kill_at) _exit(99);
  return ftruncate(fd, n);
}
static void (*flock_hook)(int fd, int how, int before);
static int h_flock(int fd, int how) {
  if (flock_hook) flock_hook(fd, how, 1);
  int r = flock(fd, how), e = errno;
  if (flock_hook) flock_hook(fd, how, 0);
  errno = e;
  return r;
}
static time_t fake_time;
static pid_t fake_pid;
static time_t h_time(time_t* t) { return fake_time ? fake_time : time(t); }
static pid_t h_getpid(void) { return fake_pid ? fake_pid : getpid(); }
#define write h_write
#define rename h_rename
#define unlink h_unlink
#define fwrite h_fwrite
#define ftruncate h_ftruncate
#define flock(a, b) h_flock(a, b)
#define time(x) h_time(x)
#define getpid h_getpid
#include "/Users/tristan/.avra/meta-lane/wt7a/packages/std-engine/src/c/std_engine_store.c"
#undef write
#undef rename
#undef unlink
#undef fwrite
#undef ftruncate
#undef flock
#undef time
#undef getpid
static uint64_t mix(uint64_t x) {
  x += 0x9e3779b97f4a7c15u;
  x = (x ^ x >> 30) * 0xbf58476d1ce4e5b9u;
  x = (x ^ x >> 27) * 0x94d049bb133111ebu;
  return x ^ x >> 31;
}
static int64_t H(int64_t k) { return (int64_t)mix(k * 2 + 1); }
static int64_t L(int64_t k) { return (int64_t)mix(k * 2 + 2); }
#define NK(k) ((k) + (1LL << 40))
static int64_t size_of(int64_t k) { return 8 + mix(k) % 300 + (k % 97 == 5 ? 70000 : 0); }
static uint8_t buf[200000];
static int64_t fill(int64_t k) {
  int64_t n = size_of(k);
  for (int64_t i = 0; i < n; i++) buf[i] = (uint8_t)mix(k * 131 + i / 8);
  memcpy(buf, &k, 8);
  return n;
}
static int put(void* s, int64_t k) { int64_t n = fill(k); return avra_engine_store_put(s, H(k), L(k), buf, n, 65536) == 0; }
// 1 right, 0 absent, -1 WRONG
static int has(void* s, int64_t k) {
  const uint8_t* g = avra_engine_store_got(s, H(k), L(k));
  if (!g) return 0;
  int64_t n = fill(k);
  int ok = got_length == n && !memcmp(g, buf, n);
  if (n >= 65536) munmap((void*)g, got_length);
  return ok ? 1 : -1;
}
static int64_t named(void* s, int64_t k) { const uint8_t* g = avra_engine_store_got(s, H(NK(k)), L(NK(k))); return g ? word(g) : -1; }
static int name(void* s, int64_t k, int64_t v) { return avra_engine_store_name(s, H(NK(k)), L(NK(k)), v, 0) == 0; }
static int keep(void* s, int64_t k) { return avra_engine_store_kept_anew(s, H(k), L(k)); }
static int keep_name(void* s, int64_t k) { return avra_engine_store_kept_anew(s, H(NK(k)), L(NK(k))); }
static long dirn(const char* base, const char* sub, int64_t* octets, int show) {
  char p[1200], q[1400];
  snprintf(p, sizeof p, "%s/%s", base, sub);
  DIR* d = opendir(p);
  long n = 0;
  struct dirent* e;
  struct stat st;
  if (octets) *octets = 0;
  while (d && (e = readdir(d))) {
    if (e->d_name[0] == '.') continue;
    n++;
    snprintf(q, sizeof q, "%s/%s", p, e->d_name);
    if (stat(q, &st) == 0 && octets) *octets += st.st_size;
    if (show) printf("    %s/%s %lld\n", sub, e->d_name, (long long)st.st_size);
  }
  if (d) closedir(d);
  return n;
}
static const char* fresh_dir(const char* tag) {
  static char d[600];
  snprintf(d, sizeof d, "%s/.avra/meta-lane/rt/s/%s-%d", getenv("HOME"), tag, getpid());
  return d;
}
static int swept_whole(void* s) {
  int x;
  while ((x = (int)avra_engine_store_swept(s)) == MORE || x == MOVED);
  return x;
}
