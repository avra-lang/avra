// How many descriptors one open store holds, by what the segments are. One process, no fork: each build is a store of its own.
#include "h.h"
static int fds(void) { int n = 0; for (int i = 0; i < 512; i++) n += fcntl(i, F_GETFD) != -1; return n; }
static Store* told_open(const char* dir, const char* what) {
  int was = fds(), tiers = 0;
  Store* s = avra_engine_store_open(dir);
  for (int64_t k = 0; k < s->tier_count; k++) tiers += s->tiers[k].stands;
  printf("%-55s %4lld segments, %d tiers: %d descriptors\n", what, (long long)s->count, tiers, fds() - was);
  return s;
}
int main(void) {
  setvbuf(stdout, 0, _IONBF, 0);
  char dir[600]; strcpy(dir, fresh_dir("fds"));
  for (int i = 0; i < 200; i++) { Store* s = avra_engine_store_open(dir); put(s, i * 97 + 1); avra_engine_store_close(s); }
  Store* s = told_open(dir, "each writer gone");
  int was = fds();
  for (int i = 0; i < 200; i++) has(s, i * 97 + 1);
  printf("%-55s %d more\n", "  one record read in every segment", fds() - was);
  was = fds();
  for (int i = 0; i < 100; i++) {
    Store* w = avra_engine_store_open(dir); put(w, 100000 + i * 97);
    avra_engine_store_refreshed(s); avra_engine_store_close(w);
  }
  avra_engine_store_refreshed(s);
  printf("%-55s %d more, all 100 gone\n", "open and refreshing beside 100 builds in turn", fds() - was);
  avra_engine_store_close(s);
  for (int i = 0; i < 100; i++) { char f[900]; snprintf(f, sizeof f, "%s/segments/%d-1-1.seg", dir, 100000 + i); close(open(f, O_CREAT | O_RDWR, 0644)); }
  avra_engine_store_close(told_open(dir, "with 100 empty segments of writers gone"));
}
