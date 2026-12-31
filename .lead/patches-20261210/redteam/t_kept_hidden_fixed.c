// A kept record lost with ordinary opens, builds and one compaction that stops before its last step. No fork, no hook on time.
#include "h_fixed.h"
static int count(const char* dir) { Store* s = avra_engine_store_open(dir); int n = 0; for (int k = 0; k < 600; k++) n += has(s, k) == 1; avra_engine_store_close(s); return n; }
static void small(Store* s, int64_t k) { int64_t b = k; avra_engine_store_put(s, H(k), L(k), (uint8_t*)&b, 8, 65536); }
int main(void) {
  setvbuf(stdout, 0, _IONBF, 0);
  int lost_runs = 0, gone_runs = 0, runs = 12;
  for (int i = 0; i < runs; i++) {
    char dir[600]; snprintf(dir, sizeof dir, "%s-%d", fresh_dir("hidden"), i);
    fake_pid = 1000 + (int)(mix(i) % 80000);
    Store* s = avra_engine_store_open(dir);                       // a build: 600 records to be kept, 14,000 not
    for (int k = 0; k < 600; k++) put(s, k);
    for (int64_t k = 10000; k < 24000; k++) small(s, k);
    avra_engine_store_close(s);
    fake_pid = 1000 + (int)(mix(i + 100) % 80000);
    avra_engine_store_close(avra_engine_store_open(dir));         // an open keeps them as a tier
    fake_pid = 1000 + (int)(mix(i + 200) % 80000);
    Store* c = avra_engine_store_open(dir);                       // the compaction: keeps 600, its copy placed
    avra_engine_store_sweeping(c);
    for (int k = 0; k < 600; k++) if (keep(c, k) != 0) printf("not kept\n");
    avra_engine_store_swept(c);
    pid_t job = fake_pid;
    fake_pid = 1000 + (int)(mix(i + 300) % 80000);
    s = avra_engine_store_open(dir);                              // a build between two holds
    for (int64_t k = 30000; k < 45000; k++) small(s, k);
    avra_engine_store_close(s);
    fake_pid = 1000 + (int)(mix(i + 400) % 80000);
    int before = count(dir);                                      // the next open merges what it read with both tiers
    fake_pid = job;
    int x, steps = 0;
    while (doomed_after(c, 0) >= 0 && steps++ < 50) { x = (int)avra_engine_store_swept(c); if (x == MOVED) for (int k = 0; k < 600; k++) keep(c, k); }
    avra_engine_store_close(c);                                   // it stops here: killed, or another build stood for its 60 looks
    int after = count(dir);
    c = avra_engine_store_open(dir);                              // the next compaction keeps the same 600, and ends
    avra_engine_store_sweeping(c);
    int refused = 0; for (int k = 0; k < 600; k++) refused += keep(c, k) != 0;
    x = swept_whole(c);
    avra_engine_store_close(c);
    int last = count(dir); int64_t o; dirn(dir, "segments", &o, 0);
    printf("run %2d: %d found, then %d after the doomed went; the next compaction (%d) could not keep %d: %d stand in %lld octets\n", i, before, after, x, refused, last, (long long)o);
    lost_runs += after < 600; gone_runs += last < 600;
  }
  printf("%d of %d runs hide kept records, %d of %d delete them\n", lost_runs, runs, gone_runs, runs);
}
