// The deadest go first, and no step writes again more than a copy holds: read after each step of a sweep.
#include "h8.h"
enum { SEGS = 12, PER = 400 };
int main(void) {
  char dir[700]; snprintf(dir, sizeof dir, "%s", fresh_dir("order")); mkdir(dir, 0755);
  for (int g = 0; g < SEGS; g++) { void* s = avra_engine_store_open(dir); for (int k = 0; k < PER; k++) if ((g * PER + k) % 97 != 5) put(s, g * PER + k); avra_engine_store_close(s); }
  // segment g keeps this many of its 400: every one over a quarter dead, in no order
  int keeps[SEGS]; for (int g = 0; g < SEGS; g++) keeps[g] = 10 + (g * 7 % SEGS) * 24;
  Store* s = avra_engine_store_open(dir); avra_engine_store_sweeping(s, 0);
  for (int g = 0; g < SEGS; g++) for (int k = 0; k < keeps[g]; k++) if ((g * PER + k) % 97 != 5) keep(s, g * PER + k);
  int64_t before = 0, most = 0; int steps = 0, last = -1, bad = 0, listed[SEGS] = { 0 }, r;
  while ((r = (int)avra_engine_store_swept(s)) == MORE) {
    steps++;
    int64_t wrote = avra_engine_store_sweep_told(s, 1) - before; before += wrote; if (wrote > most) most = wrote;
    int high = last;
    for (int g = 0; g < SEGS; g++) { Slot at; if (listed[g] || !found(s, H(g * PER), L(g * PER), &at)) continue; 
      int64_t i = -1; for (int64_t q = 0; q < s->count; q++) if (s->segments[q].left) { Slot v; char* list; (void)v; (void)list; i = q; }
      if (s->segments[slot_segment(at)].left || strstr(s->segments[slot_segment(at)].name, "-kept")) { listed[g] = 1; if (keeps[g] < last) { bad++; printf("segment keeping %d after one keeping %d\n", keeps[g], last); } if (keeps[g] > high) high = keeps[g]; } }
    last = high;
  }
  int all = 0; for (int g = 0; g < SEGS; g++) all += listed[g];
  printf("%d steps, then %d; %d of %d segments, %d out of order; most written in a step %lld of %d\n", steps, r, all, SEGS, bad, (long long)most, 60000);
  return bad || most > 60000 * 2;
}
