// Builders that open, check what they kept, write and close, beside one that sweeps and one that merges whole. argv: seconds,
// microseconds a builder rests between rounds. Says what was lost or wrong, how often a sweep ended, and the store's size.
#include "h.h"
enum { B = 4, BACK = 30 };
typedef struct { volatile int64_t round[B]; long lost, wrong, stale, sweeps, stands, merges; } Told;
int main(int argc, char** argv) {
  int secs_ = atoi(argv[1]), rest = atoi(argv[2]);
  char dir[600];
  strcpy(dir, fresh_dir("sweep"));
  avra_engine_store_close(avra_engine_store_open(dir));
  Told* t = mmap(0, sizeof *t, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
  int64_t end = micros() + secs_ * 1000000LL;
  for (int p = 0; p < B + 2; p++) {
    if (fork()) continue;
    if (p < B) {
      for (int64_t r = 1; micros() < end && r < 2500; r++) {
        int64_t base = (int64_t)(p + 1) << 24;
        Store* s = avra_engine_store_open(dir);
        for (int64_t k = r > BACK ? r - BACK : 1; k < r; k++) {
          int h = has(s, base + k);
          if (!h) { __sync_fetch_and_add(&t->lost, 1); }
          if (h < 0) { __sync_fetch_and_add(&t->wrong, 1); }
        }
        if (r > 1 && named(s, p) != r - 1) { __sync_fetch_and_add(&t->stale, 1); }
        put(s, base + r);
        name(s, p, r);
        t->round[p] = r;
        avra_engine_store_close(s);
        if (rest) usleep(rest);
      }
    } else if (p == B) {
      while (micros() < end) {
        Store* s = avra_engine_store_open(dir);
        avra_engine_store_sweeping(s);
        int x = MOVED;
        while (micros() < end && x != SWEPT && x != REFUSED) {
          if (x == MOVED) for (int q = 0; q < B; q++) { keep_name(s, q); for (int64_t k = t->round[q], n = 0; k > 0 && n <= BACK * 2; k--, n++) keep(s, ((int64_t)(q + 1) << 24) + k); }
          x = (int)avra_engine_store_swept(s);
          if (x == STANDS) { t->stands++; usleep(200); }
        }
        t->sweeps += x == SWEPT;
        avra_engine_store_close(s);
      }
    } else while (micros() < end) {
      Store* s = avra_engine_store_open(dir);
      avra_engine_store_merged(s);
      avra_engine_store_close(s);
      t->merges++;
      usleep(20000);
    }
    _exit(0);
  }
  int st, sig = 0;
  while (wait(&st) > 0) sig += WIFSIGNALED(st);
  int64_t sg, ti, bl, rounds = 0;
  for (int p = 0; p < B; p++) rounds += t->round[p];
  dirn(dir, "segments", &sg, 0); dirn(dir, "tiers", &ti, 0); dirn(dir, "blobs", &bl, 0);
  printf("rest %d us: %lld rounds, %ld merges, %ld sweeps ended, %ld times refused as another stood; lost %ld wrong %ld stale %ld crashed %d; segments %lld tiers %lld blobs %lld\n",
    rest, (long long)rounds, t->merges, t->sweeps, t->stands, t->lost, t->wrong, t->stale, sig, (long long)sg, (long long)ti, (long long)bl);
}
