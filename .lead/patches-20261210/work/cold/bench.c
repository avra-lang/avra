// What making an object costs, part by part, over a directory of modules: each a unit's bitcode, carried bodies among it.
#include "llvm_wrapper.c"
#include <dirent.h>
#include <sys/resource.h>
#include <libproc.h>
// instructions of this one thread's process, in billions of them: what other work on the machine does not move
static double cpu(void) { struct rusage_info_v4 r; proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t*)&r); return r.ri_instructions / 1e9; }
typedef struct { double parse, tm, hot, pass, gen, n, in, out, objs; } Cost;
static int count(LLVMModuleRef m, int carried) {
  int n = 0;
  for (LLVMValueRef f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f)) {
    if (LLVMIsDeclaration(f) || (carried >= 0 && (LLVMGetLinkage(f) == LLVMAvailableExternallyLinkage) != carried)) continue;
    for (LLVMBasicBlockRef b = LLVMGetFirstBasicBlock(f); b; b = LLVMGetNextBasicBlock(b)) for (LLVMValueRef i = LLVMGetFirstInstruction(b); i; i = LLVMGetNextInstruction(i)) n++;
  }
  return n;
}
static void bare(LLVMValueRef f) { // a body let go, its name kept
  for (LLVMBasicBlockRef b = LLVMGetFirstBasicBlock(f); b; b = LLVMGetNextBasicBlock(b)) {
    LLVMValueRef i; while ((i = LLVMGetLastInstruction(b))) { if (LLVMGetFirstUse(i)) LLVMReplaceAllUsesWith(i, LLVMGetUndef(LLVMTypeOf(i))); LLVMInstructionEraseFromParent(i); }
  }
  LLVMBasicBlockRef b; while ((b = LLVMGetFirstBasicBlock(f))) LLVMDeleteBasicBlock(b);
  LLVMSetLinkage(f, LLVMExternalLinkage); LLVMSetPersonalityFn(f, NULL);
}
static void bared(LLVMModuleRef m, int all) { for (LLVMValueRef f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f)) if (!LLVMIsDeclaration(f) && (all || LLVMGetLinkage(f) == LLVMAvailableExternallyLinkage)) bare(f); }
static LLVMModuleRef parsed(LLVMContextRef c, const char* at) {
  LLVMMemoryBufferRef b; char* e = NULL; LLVMModuleRef m;
  if (LLVMCreateMemoryBufferWithContentsOfFile(at, &b, &e)) { fprintf(stderr, "%s\n", e); exit(1); }
  if (LLVMParseBitcodeInContext2(c, b, &m)) exit(1);
  LLVMDisposeMemoryBuffer(b); return m;
}
static LLVMTargetMachineRef machine(const char* triple, int level) {
  LLVMTargetRef t; char* e; LLVMGetTargetFromTriple(triple, &t, &e);
  return LLVMCreateTargetMachine(t, triple, baseline_cpu(triple), "", level == 0 ? LLVMCodeGenLevelNone : level == 1 ? LLVMCodeGenLevelLess : LLVMCodeGenLevelDefault, LLVMRelocPIC, LLVMCodeModelDefault);
}
static LLVMTargetMachineRef held[4];
static const char* object_to;
static void compiled(LLVMModuleRef m, int level, int hot, int one_tm, Cost* k, const char* keep, double t) {
  const char* triple = LLVMGetTarget(m); if (!*triple) triple = LLVMGetDefaultTargetTriple();
  LLVMTargetMachineRef tm = one_tm && held[level] ? held[level] : machine(triple, level); if (one_tm) held[level] = tm;
  LLVMSetTarget(m, triple); sites_placed(m, triple);
  LLVMTargetDataRef l = LLVMCreateTargetDataLayout(tm); LLVMSetModuleDataLayout(m, l); LLVMDisposeTargetData(l);
  double a = cpu(); k->tm += a - t; k->in += count(m, -1);
  a = cpu(); if (hot) hot_linked(m); double b = cpu(); k->hot += b - a;
  if (level > 0) {
    LLVMPassBuilderOptionsRef o = LLVMCreatePassBuilderOptions(); LLVMPassBuilderOptionsSetMergeFunctions(o, 1);
    LLVMErrorRef r = LLVMRunPasses(m, "cgscc(function-attrs),function(simplifycfg<sink-common-insts>)", tm, o);
    if (!r) r = LLVMRunPasses(m, level == 1 ? "default<O1>" : "default<O2>", tm, o);
    if (r) { fprintf(stderr, "%s\n", LLVMGetErrorMessage(r)); exit(1); } LLVMDisposePassBuilderOptions(o);
  } else { LLVMPassBuilderOptionsRef o = LLVMCreatePassBuilderOptions(); LLVMRunPasses(m, "lower-switch", tm, o); LLVMDisposePassBuilderOptions(o); }
  a = cpu(); k->pass += a - b;
  if (keep) LLVMWriteBitcodeToFile(m, keep);
  k->out += count(m, 0);
  a = cpu(); LLVMMemoryBufferRef ob; char* e;
  if (LLVMTargetMachineEmitToMemoryBuffer(tm, m, LLVMObjectFile, &e, &ob)) { fprintf(stderr, "%s\n", e); exit(1); }
  k->objs += LLVMGetBufferSize(ob); if (object_to) { FILE* f = fopen(object_to, "w"); fwrite(LLVMGetBufferStart(ob), 1, LLVMGetBufferSize(ob), f); fclose(f); } LLVMDisposeMemoryBuffer(ob); if (!one_tm) LLVMDisposeTargetMachine(tm);
  k->gen += cpu() - a; k->n++;
}
static void said(const char* name, Cost k) { double all = k.parse + k.tm + k.hot + k.pass + k.gen; printf("%-34s %5.0f mod %7.2f G %7.3f M each | parse %5.2f set-up %5.2f leaves %5.2f passes %6.2f codegen %6.2f | IR in %7.0f own out %7.0f obj %6.0f KB\n", name, k.n, all, all / k.n * 1e3, k.parse, k.tm, k.hot, k.pass, k.gen, k.in, k.out, k.objs / 1024); fflush(stdout); }
static int cmp(const void* a, const void* b) { return strcmp(*(char**)a, *(char**)b); }
#ifdef POLICY
int policy(int, char**);
int main(int argc, char** argv) { return policy(argc, argv); }
int whole(int argc, char** argv) {
#else
int main(int argc, char** argv) {
#endif
  LLVMInitializeNativeTarget(); LLVMInitializeNativeAsmPrinter();
  static char* at[20000]; int n = 0; DIR* d = opendir(argv[1]); struct dirent* e; char p[2048];
  while ((e = readdir(d))) if (strlen(e->d_name) > 3 && !strcmp(e->d_name + strlen(e->d_name) - 3, ".bc")) { snprintf(p, sizeof p, "%s/%s", argv[1], e->d_name); at[n++] = strdup(p); }
  qsort(at, n, sizeof *at, cmp); int most = argc > 2 ? atoi(argv[2]) : n; int step = n > most ? n / most : 1;
  struct { const char* name; int level, hot, strip, one; } v[] = {
    {"O2 as it is", 2, 1, 0, 0}, {"O2, no leaves", 2, 0, 0, 0}, {"O2, nothing carried", 2, 1, 1, 0}, {"O2, nothing carried, no leaves", 2, 0, 1, 0},
    {"O1 as it is", 1, 1, 0, 0}, {"O1, nothing carried", 1, 1, 1, 0}, {"O0, nothing carried, no leaves", 0, 0, 1, 0}, {"O2, every body gone (fixed cost)", 2, 0, 2, 0}, {"O1, nothing carried, no leaves", 1, 0, 1, 0}};
  if (argc > 3) { // each leaf gone from the set alone, then each the only one
    int nl = sizeof hot_kept / sizeof *hot_kept; const char* all[64]; for (int i = 0; i < nl; i++) all[i] = hot_kept[i];
    for (int r = -2; r < 2 * nl; r++) { Cost k = {0}; for (int i = 0; i < nl; i++) hot_kept[i] = r < 0 ? all[i] : r < nl ? (i == r ? "" : all[i]) : (i == r - nl ? all[i] : "");
      for (int f = 0; f < n; f += step) { LLVMContextRef c = LLVMContextCreate(); double t = cpu(); LLVMModuleRef m = parsed(c, at[f]); double u = cpu(); k.parse += u - t; compiled(m, 2, 1, 0, &k, NULL, u); LLVMDisposeModule(m); LLVMContextDispose(c); }
      if (r == -2) continue; snprintf(p, sizeof p, r < 0 ? "every leaf" : r < nl ? "without %s" : "only %s", r < 0 ? "" : all[r % nl]); said(p, k); }
    return 0; }
  long own = 0, carried = 0; 
  for (int q = 0; q < 10; q++) { // the first round warms the process and is not counted
    int i = q == 0 ? 0 : q - 1; Cost k = {0};
    for (int f = 0; f < n; f += step) {
      LLVMContextRef c = LLVMContextCreate(); double t = cpu(); LLVMModuleRef m = parsed(c, at[f]); double u = cpu(); k.parse += u - t;
      if (q == 1) { own += count(m, 0); carried += count(m, 1); }
      if (v[i].strip) bared(m, v[i].strip == 2); u = cpu();
      snprintf(p, sizeof p, "%s.opt", at[f]);
      compiled(m, v[i].level, v[i].hot, v[i].one, &k, q == 3 ? p : NULL, u);
      LLVMDisposeModule(m); LLVMContextDispose(c);
    }
    if (q) said(v[i].name, k); if (q == 1) printf("  IR of their own %ld, carried %ld\n", own, carried);
  }
  // each carried body as its own module optimized it, in place of the one written
  static struct { char* fn; char* at; } by[20000]; int nb = 0;
  for (int f = 0; f < n; f += step) { LLVMContextRef c = LLVMContextCreate(); snprintf(p, sizeof p, "%s.opt", at[f]); LLVMModuleRef m = parsed(c, p);
    for (LLVMValueRef g = LLVMGetFirstFunction(m); g; g = LLVMGetNextFunction(g)) if (!LLVMIsDeclaration(g) && LLVMGetLinkage(g) != LLVMInternalLinkage && LLVMGetLinkage(g) != LLVMPrivateLinkage && LLVMGetLinkage(g) != LLVMAvailableExternallyLinkage) { by[nb].fn = strdup(LLVMGetValueName(g)); by[nb++].at = strdup(p); }
    LLVMDisposeModule(m); LLVMContextDispose(c); }
  Cost k = {0}; int given = 0, missing = 0; double link = 0;
  for (int f = 0; f < n; f += step) {
    LLVMContextRef c = LLVMContextCreate(); double t = cpu(); LLVMModuleRef m = parsed(c, at[f]);
    static char* want[4000]; int w = 0;
    for (LLVMValueRef g = LLVMGetFirstFunction(m); g; g = LLVMGetNextFunction(g)) if (!LLVMIsDeclaration(g) && LLVMGetLinkage(g) == LLVMAvailableExternallyLinkage) want[w++] = strdup(LLVMGetValueName(g));
    bared(m, 0); double s = cpu(); k.parse += s - t;
    for (int x = 0; x < w; x++) { int j = 0; while (j < nb && strcmp(by[j].fn, want[x])) j++; if (j == nb) { missing++; continue; }
      double z = cpu(); LLVMModuleRef o = parsed(c, by[j].at);
      for (LLVMValueRef g = LLVMGetFirstFunction(o); g; g = LLVMGetNextFunction(g)) if (!LLVMIsDeclaration(g) && LLVMGetLinkage(g) != LLVMInternalLinkage && LLVMGetLinkage(g) != LLVMPrivateLinkage) { if (strcmp(LLVMGetValueName(g), want[x])) bare(g); else LLVMSetLinkage(g, LLVMAvailableExternallyLinkage); }
      LLVMLinkModules2(m, o); given++; link += cpu() - z; free(want[x]); }
    compiled(m, 2, 1, 0, &k, NULL, cpu()); LLVMDisposeModule(m); LLVMContextDispose(c);
  }
  said("O2, carried ones already optimized", k); printf("  handed over %d (%d not found), parse and link %.2f s more\n", given, missing, link);
  // many units in one module, each body once
  for (int g = 8; g <= n * 8; g *= 8) { Cost k2 = {0}; double join = 0;
    for (int f = 0; f < n; f += g * step) { LLVMContextRef c = LLVMContextCreate(); LLVMModuleRef m = NULL; double t = cpu();
      for (int x = f; x < n && x < f + g * step; x += step) { LLVMModuleRef o = parsed(c, at[x]); if (!m) m = o; else LLVMLinkModules2(m, o); }
      join += cpu() - t; compiled(m, 2, 1, 0, &k2, NULL, cpu()); LLVMDisposeModule(m); LLVMContextDispose(c); }
    k2.parse = join; snprintf(p, sizeof p, "O2, %d units a module", g); said(p, k2); if (g >= n) break; }
}
