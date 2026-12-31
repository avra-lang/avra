// What a module's objects cost, one a unit and in groups: the same bitcode joined before it is optimized.
#include "bench.c"
typedef struct { double join, setup, leaves, passes, gen, rest, cpu; long mods, in, out, octets; } Sum;
static double thread_cpu(void) { return clock_seconds(CLOCK_THREAD_CPUTIME_ID); }
static char* at[20000]; static int grp[20000]; static int n;
// group <list: path and group a line> <objects to | -> then each reading: <name> <each|group> <level> <leaves 0/1> <strip 0/1/2> <hold the target machine 0/1>
int policy(int argc, char** argv) {
  LLVMInitializeNativeTarget(); LLVMInitializeNativeAsmPrinter();
  FILE* f = fopen(argv[1], "r"); char p[2048]; int g; while (fscanf(f, "%2000s %d", p, &g) == 2) { at[n] = strdup(p); grp[n++] = g; } fclose(f);
  printf("%-30s %5s %7s %7s | %6s %6s %6s %6s %6s | %7s %7s %9s\n", "reading", "mods", "CPU s", "G ins", "join", "set-up", "leaves", "passes", "codegen", "IR in", "IR out", "octets");
  for (int round = 0, a = 3; a + 5 < argc; a += round++ ? 6 : 0) {
    int each = !strcmp(argv[a + 1], "each"), level = atoi(argv[a + 2]), hot = atoi(argv[a + 3]), strip = atoi(argv[a + 4]), hold = atoi(argv[a + 5]);
    Cost k = {0}; double join = 0, rest = 0, spent = 0, all = cpu();
    for (int i = 0; i < n;) {
      int j = i + 1; if (!each) while (j < n && grp[j] == grp[i]) j++;
      double t = cpu(), s0 = thread_cpu(); LLVMContextRef c = LLVMContextCreate(); LLVMModuleRef m = NULL;
      double s1 = thread_cpu(); for (int x = i; x < j; x++) { LLVMModuleRef o = parsed(c, at[x]); if (!m) m = o; else if (LLVMLinkModules2(m, o)) { fprintf(stderr, "join %s\n", at[x]); exit(1); } }
      if (strip) bared(m, strip == 2); double u = cpu(); join += u - t; double s2 = thread_cpu();
      if (strcmp(argv[2], "-")) { snprintf(p, sizeof p, "%s/%s.%d.o", argv[2], argv[a], i); object_to = p; } else object_to = NULL;
      compiled(m, level, hot, hold, &k, NULL, u); double v = cpu(); LLVMDisposeModule(m); LLVMContextDispose(c); rest += cpu() - v; spent += thread_cpu() - s2 + (s1 - s0); i = j;
    }
    if (round) printf("%-30s %5.0f %7.2f %7.2f | %6.2f %6.2f %6.2f %6.2f %6.2f | %7.0f %7.0f %9.0f\n", argv[a], k.n, spent, k.tm + k.hot + k.pass + k.gen + rest, join, k.tm + rest, k.hot, k.pass, k.gen, k.in, k.out, k.objs), fflush(stdout);
  }
  return 0;
}
