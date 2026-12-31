// The compiler's modules made plain, counting (what an instrumented build counts), or by what one run counted.
#include "bench.c"
#include <llvm-c/Support.h>
static void passed(LLVMModuleRef m, const char* p, LLVMTargetMachineRef tm) { LLVMPassBuilderOptionsRef o = LLVMCreatePassBuilderOptions(); LLVMPassBuilderOptionsSetMergeFunctions(o, 1); LLVMErrorRef r = LLVMRunPasses(m, p, tm, o); if (r) { fprintf(stderr, "%s: %s\n", p, LLVMGetErrorMessage(r)); exit(1); } LLVMDisposePassBuilderOptions(o); }
// pgo <dir> <plain|count|use> <profile | -> <shard> <shards> <objects to>
int policy(int argc, char** argv) {
  LLVMInitializeNativeTarget(); LLVMInitializeNativeAsmPrinter(); int count = !strcmp(argv[2], "count"), use = !strcmp(argv[2], "use"); char p[2048];
  if (count) { const char* a[] = {"pgo", "-pgo-temporal-instrumentation"}; LLVMParseCommandLineOptions(2, a, ""); }
  if (use) { snprintf(p, sizeof p, "-pgo-test-profile-file=%s", argv[3]); const char* a[] = {"pgo", strdup(p), "-no-pgo-warn-mismatch"}; LLVMParseCommandLineOptions(3, a, ""); }
  static char* at[20000]; int n = 0; DIR* d = opendir(argv[1]); struct dirent* e; while ((e = readdir(d))) { int l = strlen(e->d_name); if (l > 3 && !strcmp(e->d_name + l - 3, ".bc")) { snprintf(p, sizeof p, "%s/%s", argv[1], e->d_name); at[n++] = strdup(p); } }
  qsort(at, n, sizeof *at, cmp); double s = clock_seconds(CLOCK_THREAD_CPUTIME_ID); int made = 0;
  for (int f = atoi(argv[4]); f < n; f += atoi(argv[5])) { LLVMContextRef c = LLVMContextCreate(); LLVMModuleRef m = parsed(c, at[f]); const char* t = LLVMGetDefaultTargetTriple(); LLVMTargetMachineRef tm = machine(t, 2);
    LLVMSetTarget(m, t); sites_placed(m, t); LLVMTargetDataRef l = LLVMCreateTargetDataLayout(tm); LLVMSetModuleDataLayout(m, l); LLVMDisposeTargetData(l); hot_linked(m);
    passed(m, "cgscc(function-attrs),function(simplifycfg<sink-common-insts>)", tm); if (count) passed(m, "pgo-instr-gen,instrprof", tm); if (use) passed(m, "pgo-instr-use", tm); passed(m, "default<O2>", tm);
    LLVMMemoryBufferRef b; char* w; if (LLVMTargetMachineEmitToMemoryBuffer(tm, m, LLVMObjectFile, &w, &b)) { fprintf(stderr, "%s\n", w); exit(1); }
    snprintf(p, sizeof p, "%s%s.o", argv[6], strrchr(at[f], '/')); FILE* o = fopen(p, "w"); fwrite(LLVMGetBufferStart(b), 1, LLVMGetBufferSize(b), o); fclose(o); LLVMDisposeMemoryBuffer(b); LLVMDisposeTargetMachine(tm); LLVMDisposeModule(m); LLVMContextDispose(c); made++; }
  printf("%s: %d modules, %.1f s CPU\n", argv[2], made, clock_seconds(CLOCK_THREAD_CPUTIME_ID) - s); return 0;
}
