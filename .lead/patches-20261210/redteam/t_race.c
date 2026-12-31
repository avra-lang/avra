// No hook: writers that make a segment and stay a while, beside stores that open. Counts a living writer's segment held settled.
#include "h.h"
int main(int argc, char** argv) {
  setvbuf(stdout, 0, _IONBF, 0);
  int secs_ = argc > 1 ? atoi(argv[1]) : 20, W = 4, O = 4;
  char dir[600];
  strcpy(dir, fresh_dir("natural"));
  avra_engine_store_close(avra_engine_store_open(dir));
  long* n = mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
  double end = micros() + secs_ * 1e6;
  for (int p = 0; p < W + O; p++) {
    if (fork()) continue;
    if (p < W) {
      for (int64_t i = 0; micros() < end && i < 2500; i++) {
        int64_t id = (int64_t)(p + 1) << 24 | i;
        Store* s = avra_engine_store_open(dir);
        fill(id);
        avra_engine_store_put(s, H(id), L(id), buf, 9000, 65536 * 4 );
        usleep(3000);
        name(s, id, 1);
        __sync_fetch_and_add(&n[0], 1);
        Store* b = avra_engine_store_open(dir);
        if (named(b, id) != 1) { __sync_fetch_and_add(&n[3], 1); }
        avra_engine_store_close(b);
        avra_engine_store_close(s);
      }
    } else {
      Store* s = avra_engine_store_open(dir);
      while (micros() < end) {
        avra_engine_store_refreshed(s);
        __sync_fetch_and_add(&n[1], 1);
        static int64_t at = 0;
        for (; at < s->count; at++) {
          Segment* g = &s->segments[at];
          if (!g->settled) continue;
          char f[1200];
          segment_path(g, f, sizeof f);
          int fd = open(f, O_RDWR), held = 0;
          struct stat st;
          fstat(fd, &st);
          for (int t = 0; t < 3; t++) { held += flock(fd, LOCK_SH | LOCK_NB) != 0; if (!held) break; usleep(200); }
          if (held == 3) { __sync_fetch_and_add(&n[2], 1); }
          close(fd);
        }
      }
    }
    _exit(0);
  }
  while (wait(0) > 0);
  printf("%ld segments made, %ld refreshes: %ld living writers held settled, %ld names unseen by an open\n", n[0], n[1], n[2], n[3]);
}
