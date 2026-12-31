#include "h.h"
static int p1[2], p2[2];  // p1: creator made its file; p2: opener let its test lock go
static int role, state;
static void race_hook(int fd, int how, int before) {
  char c = 0;
  if (role == 1 && before && how == LOCK_EX && !state) { state = 1; write(p1[1], "x", 1); read(p2[0], &c, 1); }
  if (role == 2 && !before && how == LOCK_UN && !state) { state = 1; write(p2[1], "x", 1); usleep(100000); }
}
static void race(void) {
  printf("R1 an open between a writer's open() and flock()\n");
  char dir[600];
  strcpy(dir, fresh_dir("race"));
  pipe(p1); pipe(p2);
  int fin[2], go[2];
  pipe(fin); pipe(go);
  pid_t w = fork();
  if (!w) {
    char c;
    void* s = avra_engine_store_open(dir);
    role = 1; flock_hook = race_hook;
    name(s, 1, 100); put(s, 0);
    read(go[0], &c, 1);
    for (int k = 1; k < 1000; k++) put(s, k);
    name(s, 1, 200);
    write(fin[1], "x", 1);
    read(go[0], &c, 1);
    _exit(0);
  }
  char c;
  read(p1[0], &c, 1);
  role = 2; state = 0; flock_hook = race_hook;
  Store* a = avra_engine_store_open(dir);
  flock_hook = NULL;
  if (!state) { printf("  the opener met no segment\n"); write(p2[1], "x", 1); } else
  printf("  the writer lives; the opener holds its segment settled=%d scanned=%lld\n", a->segments[0].settled, (long long)a->segments[0].scanned);
  avra_engine_store_merged(a);  // what an open does itself over 32 settled segments or 512 records
  write(go[1], "x", 1);
  read(fin[0], &c, 1);
  avra_engine_store_refreshed(a);
  int f = 0, seen = 0;
  for (int k = 0; k < 1000; k++) f += has(a, k) == 1;
  printf("  refreshed, the opener finds %d of 1000, the name is %lld (200 written)\n", f, (long long)named(a, 1));
  avra_engine_store_close(a);
  write(go[1], "x", 1);
  waitpid(w, 0, 0);
  void* b = avra_engine_store_open(dir);
  for (int k = 0; k < 1000; k++) seen += has(b, k) == 1;
  printf("  every later open finds %d of 1000, the name is %lld\n", seen, (long long)named(b, 1));
  avra_engine_store_close(b);
}
static void zero_len(void) {
  printf("R2 300 empty segments, 256 files open at most\n");
  char dir[600], f[900];
  strcpy(dir, fresh_dir("zero"));
  Store* s = avra_engine_store_open(dir);
  for (int k = 0; k < 100; k++) put(s, k);
  avra_engine_store_close(s);
  for (int i = 0; i < 300; i++) {  // each a writer whose first write the disk refused
    pid_t c = fork();
    if (!c) { s = avra_engine_store_open(dir); armed = 1; fail_at = 1; fail_len = 1 << 20; uint8_t b = 1; appended(s, 9, 9 + i, &b, 1, IN_SEGMENT); armed = 0; avra_engine_store_close(s); _exit(0); }
    waitpid(c, 0, 0);
  }
  printf("  %ld segments stand\n", dirn(dir, "segments", 0, 0));
  fflush(stdout);
  pid_t c = fork();
  if (!c) {
    struct rlimit r = { 256, 256 };
    setrlimit(RLIMIT_NOFILE, &r);
    Store* a = avra_engine_store_open(dir);
    int n = 0;
    for (int k = 0; k < 100; k++) n += has(a, k) == 1;
    int w = put(a, 5000), d = open("/dev/null", O_RDONLY);
    printf("  found %d of 100, put=%d, /dev/null opens=%d\n", n, w, d >= 0);
    _exit(0);
  }
  waitpid(c, 0, 0);
}
static void leak(void) {
  printf("R3 killed as it writes a big blob's file, 5 times\n");
  char dir[600];
  strcpy(dir, fresh_dir("leak"));
  for (int i = 0; i < 5; i++) {
    pid_t c = fork();
    if (!c) { void* s = avra_engine_store_open(dir); armed = 1; kill_at = 2; put(s, 97 * i + 5); _exit(0); }
    waitpid(c, 0, 0);
  }
  Store* s = avra_engine_store_open(dir);
  avra_engine_store_sweeping(s);
  int r = swept_whole(s);
  int64_t o;
  long n = dirn(dir, "blobs", &o, 1);
  printf("  after a whole sweep (%d) that keeps nothing: %ld files, %lld octets; stray told %lld\n", r, n, (long long)o, (long long)avra_engine_store_files_stray(s));
  avra_engine_store_close(s);
}
static void empty_placed(void) {
  printf("R4 a blob placed while its segment cannot be opened, after an empty blob was read\n");
  char dir[600], f[900], g[900];
  strcpy(dir, fresh_dir("placed"));
  Store* s = avra_engine_store_open(dir);
  put(s, 1);
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  avra_engine_store_put(s, 7, 7, buf, 0, 65536);  // in its own segment, so it reads on
  avra_engine_store_got(s, 7, 7);
  snprintf(f, sizeof f, "%s/segments/%s", dir, s->segments[0].name);
  chmod(f, 0);
  int64_t r = avra_engine_store_placed(s, H(1), L(1));
  struct stat st;
  blob_path(s, H(1), L(1), g, sizeof g);
  int there = stat(g, &st) == 0;
  chmod(f, 0644);
  int64_t again = avra_engine_store_placed(s, H(1), L(1));
  stat(g, &st);
  printf("  placed=%lld file=%d; readable again, placed=%lld, the file holds %lld octets of %lld\n", (long long)r, there, (long long)again, (long long)st.st_size, (long long)size_of(1));
  avra_engine_store_close(s);
}
static void kept_lost(void) {
  printf("R5 a kept record whose segment could not be opened for a moment\n");
  char dir[600];
  strcpy(dir, fresh_dir("kept"));
  Store* s = avra_engine_store_open(dir);
  for (int k = 0; k < 50; k++) put(s, k);
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  avra_engine_store_sweeping(s);
  struct rlimit was, r;
  getrlimit(RLIMIT_NOFILE, &was);
  int top = open("/dev/null", O_RDONLY);
  close(top);
  r = was;
  r.rlim_cur = top;
  setrlimit(RLIMIT_NOFILE, &r);
  int bad = 0, bad2 = 0;
  for (int k = 0; k < 25; k++) bad += keep(s, k) != 0;
  setrlimit(RLIMIT_NOFILE, &was);
  for (int k = 25; k < 50; k++) bad2 += keep(s, k) != 0;
  int x = swept_whole(s);
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  int n = 0;
  for (int k = 0; k < 50; k++) n += has(s, k) == 1;
  printf("  kept_anew said -1 for %d then %d; the sweep said %d; %d of 50 kept stand\n", bad, bad2, x, n);
  avra_engine_store_close(s);
}
static void shrink(void) {
  printf("R6 the tier after sweeps that keep 100 of 200,000\n");
  char dir[600];
  strcpy(dir, fresh_dir("shrink"));
  Store* s = avra_engine_store_open(dir);
  for (int64_t k = 0; k < 200000; k++) avra_engine_store_put(s, H(k), L(k), buf, 8, 65536);
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  avra_engine_store_close(s);
  for (int round = 0; round < 3; round++) {
    int64_t o, o2, sg;
    dirn(dir, "tiers", &o, 0);
    s = avra_engine_store_open(dir);
    avra_engine_store_sweeping(s);
    for (int k = 0; k < 100; k++) keep(s, k);
    int x = swept_whole(s);
    avra_engine_store_close(s);
    dirn(dir, "tiers", &o2, 0);
    dirn(dir, "segments", &sg, 0);
    printf("  sweep %d (%d): tiers %lld -> %lld octets, segments %lld, told octets hold no tier\n", round, x, (long long)o, (long long)o2, (long long)sg);
  }
}
static void same_name(void) {
  printf("R7 one pid, one second, twice (clock stepped back)\n");
  char dir[600];
  strcpy(dir, fresh_dir("again"));
  for (int i = 0; i < 2; i++) {
    fflush(stdout);
    pid_t c = fork();
    if (!c) {
      fake_pid = 4242; fake_time = 1700000000;
      Store* s = avra_engine_store_open(dir);
      for (int k = i * 100; k < i * 100 + 100; k++) put(s, k);
      avra_engine_store_close(s);
      if (!i) { s = avra_engine_store_open(dir); avra_engine_store_merged(s); avra_engine_store_close(s); }
      _exit(0);
    }
    waitpid(c, 0, 0);
  }
  Store* s = avra_engine_store_open(dir);
  int n = 0;
  for (int k = 0; k < 200; k++) n += has(s, k) == 1;
  printf("  %d of 200 found, %ld segments\n", n, dirn(dir, "segments", 0, 0));
  avra_engine_store_close(s);
}
static void zeroed(void) {
  printf("R8 a tier with a page of zeros (the machine died before its octets reached the disk)\n");
  char dir[600], f[900];
  strcpy(dir, fresh_dir("zeroed"));
  Store* s = avra_engine_store_open(dir);
  for (int k = 0; k < 600; k++) put(s, k);
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  avra_engine_store_close(s);
  s = avra_engine_store_open(dir);
  snprintf(f, sizeof f, "%s/tiers/%s", dir, s->tiers[0].name);
  long len = s->tiers[0].length;
  avra_engine_store_close(s);
  int fd = open(f, O_RDWR);
  static char z[16384];
  pwrite(fd, z, 16384, len - 16384);
  close(fd);
  for (int i = 0; i < 2; i++) {
    s = avra_engine_store_open(dir);
    int n = 0;
    for (int k = 0; k < 600; k++) n += has(s, k) == 1;
    printf("  open %d finds %d of 600\n", i, n);
    avra_engine_store_close(s);
  }
}
int main(void) {
  setvbuf(stdout, 0, _IONBF, 0);
  race(); zero_len(); leak(); empty_placed(); kept_lost(); shrink(); same_name(); zeroed();
  return 0;
}
