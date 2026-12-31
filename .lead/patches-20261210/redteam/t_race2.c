// No hook: one process makes a segment, writes a record in it and stays its writer, again and again; others refresh. How
// often is a segment whose writer lives taken for a dead one's?
#include "h.h"
int main(int argc, char** argv) {
  int secs_ = argc > 1 ? atoi(argv[1]) : 20, O = argc > 2 ? atoi(argv[2]) : 8;
  char dir[600];
  strcpy(dir, fresh_dir("natural"));
  avra_engine_store_close(avra_engine_store_open(dir));
  long* n = mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
  int64_t end = micros() + secs_ * 1000000LL;
  for (int p = 0; p <= O; p++) {
    if (fork()) continue;
    Store* s = avra_engine_store_open(dir);
    if (!p) {
      for (int64_t i = 0; micros() < end && i < 12000; i++) {
        s->writer = -1;
        avra_engine_store_put(s, H(i), L(i), buf, 100, 65536);
        n[0]++;
        usleep(500);
      }
      n[4] = 1;
      sleep(2);
    } else {
      while (micros() < end && !n[4]) { avra_engine_store_refreshed(s); __sync_fetch_and_add(&n[1], 1); }
      for (int64_t k = 0; k < s->count; k++) if (s->segments[k].settled) __sync_fetch_and_add(&n[2], 1);
    }
    _exit(0);
  }
  while (wait(0) > 0);
  printf("%ld segments made by a writer that lives, %ld refreshes: %ld times held as a dead writer's\n", n[0], n[1], n[2]);
}
