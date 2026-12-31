// Every change of the disk in an open, writes, a merge and a sweep: the process killed at each, or refused at each.
#include "h8.h"
enum { OLD = 60, NEW = 30, KEEP = 20 };
typedef struct { int acked[OLD + NEW]; int64_t name[8]; int swept; long calls; } Told;
static Told* told;
static void prep(const char* dir) {
  for (int part = 0; part < 3; part++) {  // three writers, a tier a writer, names written over in each, one record in all
    Store* s = avra_engine_store_open(dir);
    for (int k = part * 20; k < part * 20 + 20; k++) put(s, k);
    for (int k = 0; k < 8; k++) name(s, k, part * 10 + k);
    avra_engine_store_close(s);
    if (part < 2) { s = avra_engine_store_open(dir); tier_merged(s, 0); tier_kept(s); avra_engine_store_close(s); }
  }
  for (int k = 0; k < OLD; k++) told->acked[k] = 1;
  for (int k = 0; k < 8; k++) told->name[k] = 20 + k;
}
static void kept_told(Store* s) {
  for (int k = 0; k < OLD + NEW; k++) if (k % 3 == 0 && avra_engine_store_contains(s, H(k), L(k)) == 0) keep(s, k);
  for (int k = 0; k < 8; k++) keep_name(s, k);
}
static int swept_of(Store* s) {
  avra_engine_store_sweeping(s, 0, 400);
  told->swept = 1;
  kept_told(s);
  int x, looks = 0;
  while ((x = (int)avra_engine_store_swept(s)) == MORE || x == MOVED) { if (x == MOVED) kept_told(s); if (looks++ > 500) return -9; }
  return x;
}
static void work(const char* dir) {
  Store* s = avra_engine_store_open(dir);
  for (int k = OLD; k < OLD + NEW; k++) { int ok = put(s, k); if (ok) told->acked[k] = 1; }
  for (int k = 0; k < 8; k++) if (name(s, k, 100 + k)) told->name[k] = 100 + k;
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  avra_engine_store_merged(s);
  int x = swept_of(s);

  told->swept = x == SWEPT ? 2 : 3;
  avra_engine_store_close(s);
}
static int verify(const char* dir, const char* what, long n) {
  int bad = 0;
  for (int round = 0; round < 2; round++) {
    Store* s = avra_engine_store_open(dir);
    for (int k = 0; k < OLD + NEW; k++) {
      int h = has(s, k);
      if (h < 0 || (!h && told->acked[k] && (!told->swept || k % 3 == 0))) { if (bad++ < 3) printf("  %s at %ld, open %d: record %d %s (swept=%d)\n", what, n, round, k, h < 0 ? "WRONG" : "LOST", told->swept); }
    }
    for (int k = 0; k < 8; k++) {
      int64_t v = named(s, k);
      if (v != told->name[k] && v != 100 + k) { if (bad++ < 3) printf("  %s at %ld, open %d: name %d is %lld, not %lld (swept=%d)\n", what, n, round, k, (long long)v, (long long)told->name[k], told->swept); }
    }
    if (!round) { int x = swept_of(s); if (x != SWEPT) { bad++; printf("  %s at %ld: the next sweep came to %d\n", what, n, x); } }
    else if (avra_engine_store_files_lost(s) || avra_engine_store_files_stray(s) || dirn(dir, "leaving", 0, 0) > 2) { bad++; printf("  %s at %ld: lost %lld stray %lld numbers %ld\n", what, n, (long long)avra_engine_store_files_lost(s), (long long)avra_engine_store_files_stray(s), dirn(dir, "leaving", 0, 0)); }
    avra_engine_store_close(s);
  }
  return bad;
}
int main(void) {
  setvbuf(stdout, 0, _IONBF, 0);
  told = mmap(0, sizeof *told, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
  const char* modes[] = { "killed", "refused once", "refused from", "killed after a refusal" };
  for (int m = 0; m < 4; m++) {
    long bad = 0, n = 1, died = 0;
    for (;; n++) {
      char dir[600];
      snprintf(dir, sizeof dir, "%s-%d-%ld", fresh_dir("fuzz"), m, n);
      memset(told, 0, sizeof *told);
      fflush(stdout);
      pid_t c = fork();
      if (!c) {
        prep(dir);
        freopen("/dev/null", "w", stderr);
        if (m == 0) kill_at = n;
        if (m == 1 || m == 2) fail_at = n, fail_len = m == 1 ? 1 : 1 << 20;
        if (m == 3) fail_at = n, kill_at = n + 1;
        armed = 1;
        work(dir);
        armed = 0;
        told->calls = n_calls;
        _exit(0);
      }
      int st;
      waitpid(c, &st, 0);
      if (WIFSIGNALED(st)) { printf("  %s at %ld: the process died by signal %d\n", modes[m], n, WTERMSIG(st)); bad++; }
      died += WIFEXITED(st) && WEXITSTATUS(st) == 99;
      bad += verify(dir, modes[m], n);
      { char cmd[900]; snprintf(cmd, sizeof cmd, "find '%s' -delete", dir); system(cmd); }
      if (told->calls && n > told->calls) break;
      if (n > 900) break;
    }
    printf("%s: %ld points, %ld deaths, %ld bad\n", modes[m], n, died, bad);
  }
}
