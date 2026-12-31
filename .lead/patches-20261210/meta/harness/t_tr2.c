// Builds and a job interleaved in one process, each a store of its own, a step of one at a time, from a seed.
#include "h8.h"
#define FRONT(f) ((f) + (1LL << 42))
#define TAKEN_KEY(f) ((f) + (1LL << 43))
enum { ITEMS = 400, BUILDS = 4 };
static int step; static uint64_t seed; static uint64_t roll(uint64_t n) { seed = mix(seed); return seed % n; }
typedef struct { void* s; int64_t f; int64_t has[ITEMS]; int n; } Build;
static char dir[700]; static int64_t next_item = 1, next_front = 1, wrong, missing, absent_read, refused_put;
static int front_put(void* s, int64_t f, const int64_t* items, int n) {
  int64_t w[ITEMS + 1]; w[0] = n; memcpy(w + 1, items, n * 8);
  return avra_engine_store_put(s, H(FRONT(f)), L(FRONT(f)), (uint8_t*)w, (n + 1) * 8, 65536) == 0;
}
static int front_got(void* s, int64_t f, int64_t* items) {
  const uint8_t* g = avra_engine_store_got(s, H(FRONT(f)), L(FRONT(f)));
  if (!g) return -1;
  int n = (int)word(g); memcpy(items, g + 8, n * 8); return n;
}
static void build_opened(Build* b) {
  b->s = avra_engine_store_open(dir); b->n = 0; b->f = -1;
  for (int k = 0; k < 8; k++) {
    int64_t f = named(b->s, 0);
    if (f < 0) return;
    if (named(b->s, TAKEN_KEY(f)) != f) name(b->s, TAKEN_KEY(f), f);
#ifndef NO_LEASE
    avra_engine_store_begun_from(b->s, H(NK(TAKEN_KEY(f))), L(NK(TAKEN_KEY(f))));
#endif
    avra_engine_store_refreshed(b->s);
    if (named(b->s, 0) == f) { b->f = f; break; }
  }
  if (b->f >= 0) { b->n = front_got(b->s, b->f, b->has); if (b->n < 0) { missing++; b->n = 0; } }
}
static void build_step(Build* b) {
  int what = roll(10);
  if (what < 4 && b->n < ITEMS - 4) { int64_t k = next_item++; if (put(b->s, k)) b->has[b->n++] = k; else refused_put++; }
  else if (what < 6 && b->n) { b->has[roll(b->n)] = b->has[b->n - 1]; b->n--; }
  else if (what < 8 && b->n < ITEMS - 4) { // something kept before that nothing may name: found, it is its own
    int64_t k = 1 + roll(next_item), known = 0; for (int i = 0; i < b->n; i++) known |= b->has[i] == k;
    if (k < next_item && !known && avra_engine_store_contains(b->s, H(k), L(k)) == 0) b->has[b->n++] = k;
  } else if (what < 9 && b->n) { int64_t k = b->has[roll(b->n)]; int r = has(b->s, k); if (r < 0) wrong++; if (!r) absent_read++; }
  else if (b->n > 30) b->n /= 2;
}
static void build_closed(Build* b, int keeps) {
  if (keeps) {
    int64_t f = next_front++;
    if (front_put(b->s, f, b->has, b->n)) {
      avra_engine_store_refreshed(b->s);
      int64_t was = named(b->s, 0);
      if (was >= 0) name(b->s, 1, was);
      name(b->s, 0, f);
    }
  }
  avra_engine_store_close(b->s); b->s = NULL;
}
static int64_t checked;
static void checked_whole(int last) {
  void* s = avra_engine_store_open(dir); int64_t items[ITEMS];
  for (int k = 0; k < 2; k++) {
    int64_t f = named(s, k); if (f < 0) continue;
    int n = front_got(s, f, items); if (n < 0) { missing++; if (missing < 5) printf("  front %lld (%d) gone\n", (long long)f, k); continue; }
    for (int i = 0; i < n; i++) { int r = has(s, items[i]); checked++; if (r < 0) wrong++; if (!r) { missing++; if (missing < 5) printf("  item %lld of front %lld gone\n", (long long)items[i], (long long)f); } }
  }
  avra_engine_store_close(s);
}
typedef struct { void* s; int phase; int64_t roots[200]; int n; int last; } Job;
static int64_t came[8];
static void root_kept(void* s, int64_t f) {
  int64_t items[ITEMS]; int n = front_got(s, f, items);
  if (n < 0) return;
  avra_engine_store_kept_anew(s, H(FRONT(f)), L(FRONT(f)));
  for (int i = 0; i < n; i++) if (keep(s, items[i]) != 0) { void* o = avra_engine_store_open(dir); ((Store*)o)->sweeping = 1; Store* S = s; printf("STEP %d: item %lld of front %lld unkept; job number %lld segs %d; fresh contains %d has %d; job contains %d\n", step, (long long)items[i], (long long)f, S->number, (int)S->count, (int)avra_engine_store_contains(o, H(items[i]), L(items[i])), has(o, items[i]), (int)avra_engine_store_contains(s, H(items[i]), L(items[i]))); avra_engine_store_close(o); }
}
static void job_step(Job* j) {
  if (!j->s) { j->s = avra_engine_store_open(dir); avra_engine_store_sweeping(j->s, 0); j->phase = 0; return; }
  if (j->phase == 0) { j->n = 0; for (int k = 0; k < 2; k++) { int64_t f = named(j->s, k); if (f >= 0) { keep_name(j->s, k); j->roots[j->n++] = f; } } j->phase = 1; return; }
  if (j->phase == 1) {
    int64_t n = avra_engine_store_leases(j->s);
    for (int64_t i = 0; i < n && j->n < 200; i++) {
      const uint8_t* g = avra_engine_store_got(j->s, avra_engine_store_lease_high(j->s, i), avra_engine_store_lease_low(j->s, i));
      if (g) { int64_t f = word(g); j->roots[j->n++] = f; keep_name(j->s, TAKEN_KEY(f)); }
    }
    j->phase = 2; return;
  }
  if (j->phase == 2) { for (int i = 0; i < j->n; i++) root_kept(j->s, j->roots[i]); j->phase = 3; return; }
  Store* S = j->s; int r = (int)avra_engine_store_swept(j->s); if (step > atoi(getenv("FROM"))) printf("%d swept %d number %lld\n", step, r, (long long)S->number); came[r + 1]++;
  if (r == MOVED) j->phase = 0;
  else if (r == SWEPT || r == UNKEPT || r == REFUSED || (r == STANDS && roll(4) == 0)) { avra_engine_store_close(j->s); j->s = NULL; }
}
int main(int c, char** v) {
  uint64_t from = atoi(v[1]), to = atoi(v[2]); int steps = c > 3 ? atoi(v[3]) : 1500;
  for (uint64_t n = from; n < to; n++) {
    seed = n * 7919 + 1; next_item = next_front = 1;
    snprintf(dir, sizeof dir, "%s/b%llu", fresh_dir("beside"), (unsigned long long)n); mkdir(fresh_dir("beside"), 0755);
    Build b[BUILDS] = { 0 }; Job j = { 0 }; int64_t was = missing + wrong;
    for (int k = 0; k < steps; k++) {
      step = k; int who = roll(BUILDS + 3);
      if (who < BUILDS) { if (!b[who].s) { if (roll(3) == 0) build_opened(&b[who]); } else if (roll(12) == 0) build_closed(&b[who], roll(5) != 0); else build_step(&b[who]); }
      else if (who < BUILDS + 2) { if (j.s && roll(60) == 0) { avra_engine_store_close(j.s); j.s = NULL; } else job_step(&j); }
      else if (roll(20) == 0) checked_whole(0);
      { static int was = -2; int64_t it = atoi(getenv("IT")); if (it < next_item) { void* o = avra_engine_store_open(dir); ((Store*)o)->sweeping = 1; Slot sl; Store* O = o; int h = found(O, H(it), L(it), &sl); char se[200] = "-"; if (h) sprintf(se, "%s left %lld", O->segments[slot_segment(sl)].name, (long long)O->segments[slot_segment(sl)].left); char nu[99] = ""; for (int q = 0; q < BUILDS; q++) sprintf(nu + strlen(nu), " %lld", b[q].s ? (long long)((Store*)b[q].s)->number : 0); char hold[99] = {0}; for (int q = 0; q < BUILDS; q++) { hold[q] = b[q].s ? '0' : '.'; for (int z = 0; b[q].s && z < b[q].n; z++) if (b[q].has[z] == it) hold[q] = 'H'; } int fr = 0; int64_t its[ITEMS]; for (int q = 0; q < 2; q++) { int64_t f = named(o, q); int n = f < 0 ? 0 : front_got(o, f, its); for (int z = 0; z < n; z++) if (its[z] == it) fr |= 1 << q; } avra_engine_store_close(o); static char last[400]; char now[400]; sprintf(now, "%d %s fronts %d seg %s nums%s jobnum %lld drained %lld", h, hold, fr, se, nu, j.s ? (long long)((Store*)j.s)->number : 0, j.s ? (long long)((Store*)j.s)->drained : 0); if (strcmp(now, last)) printf("%d who %d: contains %s | job %s phase %d\n", k, who, now, j.s ? "on" : "-", j.phase); strcpy(last, now); } }
    }
    for (int i = 0; i < BUILDS; i++) if (b[i].s) build_closed(&b[i], 1);
    if (j.s) { avra_engine_store_close(j.s); j.s = NULL; }
    checked_whole(1);
    for (int k = 0; k < 400 && (k < 1 || j.s); k++) job_step(&j);
    checked_whole(1);
    void* s = avra_engine_store_open(dir);
    if (avra_engine_store_files_lost(s) || avra_engine_store_files_stray(s)) { printf("  seed %llu lost %lld stray %lld\n", (unsigned long long)n, (long long)avra_engine_store_files_lost(s), (long long)avra_engine_store_files_stray(s)); wrong++; }
    avra_engine_store_close(s);
    if (missing + wrong != was) printf("seed %llu BAD\n", (unsigned long long)n);
    char cmd[900]; snprintf(cmd, sizeof cmd, "find '%s' -delete", dir); system(cmd);
  }
  printf("%lld checked: %lld missing, %lld wrong, %lld not read by the build that holds them; steps refused %lld done %lld more %lld stands %lld moved %lld unkept %lld short %lld\n", (long long)checked, (long long)missing, (long long)wrong, (long long)absent_read, (long long)came[0], (long long)came[1], (long long)came[2], (long long)came[3], (long long)came[4], (long long)came[5], (long long)came[6]);
  return missing || wrong;
}
