// One process, no fork: builders (each a store opened and closed), a sweeper and a merger, their steps interleaved by a seed.
#include "h.h"
enum { B = 4, BACK = 30 };
int main(int ac, char** av) {
  setvbuf(stdout, 0, _IONBF, 0);
  long rounds = 0, lost = 0, wrong = 0, stale = 0, sweeps = 0, stands = 0, moved = 0, merges = 0, steps = 0, unk = 0;
  int64_t end = micros() + 60000000LL;
  for (int seed = atoi(av[1]); seed < atoi(av[1]) + 4 && micros() < end; seed++) {
    char dir[600]; snprintf(dir, sizeof dir, "%s-%d", fresh_dir("mix"), seed);
    Store* b[B] = { 0 }; int64_t r[B] = { 0 }, done[B] = { 0 }; Store* sw = 0; int x = MOVED; uint64_t rnd = seed;
    for (int step = 0; step < 3000; step++, steps++) {
      rnd = mix(rnd); int who = rnd % 12, p = rnd / 16 % B; int64_t base = (int64_t)(p + 1) << 24;
      if (who < 5 && !b[p] && rnd / 64 % 4 == 0) b[p] = avra_engine_store_open(dir);
      else if (who < 8 && b[p]) {
        Store* s = b[p];
        if (rnd / 64 % 2) avra_engine_store_refreshed(s);
        for (int64_t k = r[p] > BACK ? r[p] - BACK : 1; k <= r[p]; k++) { int h = has(s, base + k); lost += !h; wrong += h < 0; }
        if (r[p]) stale += named(s, p) != r[p];
        r[p]++; put(s, base + r[p]); name(s, p, r[p]); rounds++;
        if (rnd / 128 % 3) { avra_engine_store_close(s); b[p] = 0; }
      } else if (who < 11) {
        if (!sw) { sw = avra_engine_store_open(dir); avra_engine_store_sweeping(sw); x = MOVED; }
        if (x == MOVED) for (int q = 0; q < B; q++) { if (r[q]) keep_name(sw, q); for (int64_t k = r[q], n = 0; k > 0 && n <= BACK * 2; k--, n++) { int64_t kk = ((int64_t)(q + 1) << 24) + k; Slot z; if (n < BACK || found(sw, H(kk), L(kk), &z)) keep(sw, kk); }; }
        x = (int)avra_engine_store_swept(sw); stands += x == STANDS; unk += x == UNKEPT; moved += x == MOVED;
        if (x == UNKEPT) printf("UNKEPT\n");
        if (x == SWEPT || x == REFUSED || x == UNKEPT) { sweeps++; avra_engine_store_close(sw); sw = 0; }
      } else { Store* m = avra_engine_store_open(dir); avra_engine_store_merged(m); avra_engine_store_close(m); merges++; }
    }
    for (int p = 0; p < B; p++) if (b[p]) avra_engine_store_close(b[p]);
    if (sw) avra_engine_store_close(sw);
  }
  printf("%ld steps: %ld rounds, %ld merges, %ld sweeps ended, %ld stands, %ld moved; unkept %ld lost %ld wrong %ld stale %ld\n", steps, rounds, merges, sweeps, stands, moved, unk, lost, wrong, stale);
}
