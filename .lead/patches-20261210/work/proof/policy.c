// The same modules under one leaf file and one rule of where a leaf is inlined: instructions spent, and the objects where asked.
#include "bench.c"
static char* leaf_bytes; static long leaf_len;
static int nb; static LLVMBasicBlockRef bl[200000]; static int idx[200000], low[200000], stk[200000], on[200000], cyc[200000], top, clock_;
static int at_of(LLVMBasicBlockRef b, LLVMValueRef* slot) { (void)slot; for (int i = 0; i < nb; i++) if (bl[i] == b) return i; return -1; }
// which blocks stand in a cycle: each strongly joined set of more than one, or a block that follows itself
typedef struct { LLVMBasicBlockRef k; int v; } Ent; static Ent* tab; static int cap;
static int find(LLVMBasicBlockRef b) { unsigned long h = ((unsigned long)b >> 4) * 11400714819323198485ul; for (int i = h % cap;; i = (i + 1) % cap) if (tab[i].k == b) return tab[i].v; else if (!tab[i].k) return -1; }
static void visit(int v) {
  idx[v] = low[v] = ++clock_; stk[top++] = v; on[v] = 1; LLVMValueRef t = LLVMGetBasicBlockTerminator(bl[v]); int n = LLVMGetNumSuccessors(t);
  for (int i = 0; i < n; i++) { int w = find(LLVMGetSuccessor(t, i)); if (w == v) cyc[v] = 1; if (!idx[w]) { visit(w); if (low[w] < low[v]) low[v] = low[w]; } else if (on[w] && idx[w] < low[v]) low[v] = idx[w]; }
  if (low[v] == idx[v]) { int s = top; while (stk[--top] != v) on[stk[top]] = 0; on[v] = 0; if (s - top > 1) for (int i = top; i < s; i++) cyc[stk[i]] = 1; }
}
static void cycles(LLVMValueRef f) { nb = 0; top = clock_ = 0; int n = LLVMCountBasicBlocks(f); cap = n * 2 + 1; tab = calloc(cap, sizeof *tab);
  for (LLVMBasicBlockRef b = LLVMGetFirstBasicBlock(f); b; b = LLVMGetNextBasicBlock(b)) { int i = nb++; bl[i] = b; idx[i] = cyc[i] = on[i] = 0; unsigned long h = ((unsigned long)b >> 4) * 11400714819323198485ul; int p = h % cap; while (tab[p].k) p = (p + 1) % cap; tab[p].k = b; tab[p].v = i; }
  for (int i = 0; i < nb; i++) if (!idx[i]) visit(i); free(tab); }
static long asked_in, asked_all;
// each call of a leaf outside a cycle, in a fn over `small` instructions, kept a call
static void marked(LLVMModuleRef m, int small) {
  LLVMContextRef c = LLVMGetModuleContext(m); unsigned no = LLVMGetEnumAttributeKindForName("noinline", 8); LLVMAttributeRef a = LLVMCreateEnumAttribute(c, no, 0);
  for (LLVMValueRef f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f)) { if (LLVMIsDeclaration(f)) continue; int n = 0;
    for (LLVMBasicBlockRef b = LLVMGetFirstBasicBlock(f); b; b = LLVMGetNextBasicBlock(b)) for (LLVMValueRef i = LLVMGetFirstInstruction(b); i; i = LLVMGetNextInstruction(i)) n++;
    cycles(f); int at = 0;
    for (LLVMBasicBlockRef b = LLVMGetFirstBasicBlock(f); b; b = LLVMGetNextBasicBlock(b), at++) for (LLVMValueRef i = LLVMGetFirstInstruction(b); i; i = LLVMGetNextInstruction(i)) {
      if (!LLVMIsACallInst(i)) continue; LLVMValueRef g = LLVMGetCalledValue(i); if (!LLVMIsAFunction(g) || !hot_keep(LLVMGetValueName(g))) continue;
      asked_all++; if (n <= small || cyc[at]) { asked_in++; continue; } LLVMAddCallSiteAttribute(i, LLVMAttributeFunctionIndex, a); } }
}
static int any_open(LLVMModuleRef m) { // whether any leaf's call may be inlined
  unsigned no = LLVMGetEnumAttributeKindForName("noinline", 8);
  for (int k = 0; k < (int)(sizeof hot_kept / sizeof *hot_kept); k++) { LLVMValueRef f = LLVMGetNamedFunction(m, hot_kept[k]); if (!f) continue;
    for (LLVMUseRef u = LLVMGetFirstUse(f); u; u = LLVMGetNextUse(u)) { LLVMValueRef i = LLVMGetUser(u); if (LLVMIsACallInst(i) && !LLVMGetCallSiteEnumAttribute(i, LLVMAttributeFunctionIndex, no)) return 1; } }
  return 0;
}
static void leaves_in(LLVMModuleRef m) { // `hot_linked`, of the leaf file given
  if (!hot_wanted(m) || !any_open(m)) return; LLVMContextRef ctx = LLVMGetModuleContext(m);
  LLVMMemoryBufferRef buf = LLVMCreateMemoryBufferWithMemoryRange(leaf_bytes, leaf_len, "avra_hot", 0); LLVMModuleRef hot; LLVMParseBitcodeInContext2(ctx, buf, &hot); LLVMDisposeMemoryBuffer(buf);
  for (LLVMValueRef f = LLVMGetFirstFunction(hot), x; f; f = x) { x = LLVMGetNextFunction(f); if (LLVMIsDeclaration(f)) continue; LLVMLinkage l = LLVMGetLinkage(f);
    if (l != LLVMInternalLinkage && l != LLVMPrivateLinkage && !hot_keep(LLVMGetValueName(f))) { LLVMDeleteFunction(f); continue; }
    for (int k = 0; k < (int)(sizeof hot_machine_keys / sizeof *hot_machine_keys); k++) LLVMRemoveStringAttributeAtIndex(f, LLVMAttributeFunctionIndex, hot_machine_keys[k], strlen(hot_machine_keys[k]));
    if (l == LLVMExternalLinkage) LLVMSetLinkage(f, LLVMAvailableExternallyLinkage); }
  if (!hot_pruned(hot, m)) { LLVMDisposeModule(hot); return; }
  LLVMSetTarget(hot, LLVMGetTarget(m)); LLVMSetDataLayout(hot, LLVMGetDataLayoutStr(m)); LLVMLinkModules2(m, hot);
}
// policy <dir> <most> <leaves.bc | none> <small: -1 everywhere> <level> <shard> <shards> [objects to]
int policy(int argc, char** argv) {
  LLVMInitializeNativeTarget(); LLVMInitializeNativeAsmPrinter();
  static char* at[20000]; int n = 0; DIR* d = opendir(argv[1]); struct dirent* e; char p[2048];
  while ((e = readdir(d))) { int l = strlen(e->d_name); if (l > 3 && !strcmp(e->d_name + l - 3, ".bc")) { snprintf(p, sizeof p, "%s/%s", argv[1], e->d_name); at[n++] = strdup(p); } }
  qsort(at, n, sizeof *at, cmp); int most = atoi(argv[2]); int step = n > most ? n / most : 1; int small = atoi(argv[4]), level = atoi(argv[5]), shard = atoi(argv[6]), of = atoi(argv[7]);
  if (strcmp(argv[3], "none")) { FILE* f = fopen(argv[3], "r"); fseek(f, 0, SEEK_END); leaf_len = ftell(f); rewind(f); leaf_bytes = malloc(leaf_len); fread(leaf_bytes, 1, leaf_len, f); fclose(f); }
  Cost k = {0}; double began = clock_seconds(CLOCK_THREAD_CPUTIME_ID);
  for (int f = shard * step; f < n; f += step * of) {
    LLVMContextRef c = LLVMContextCreate(); double t = cpu(); LLVMModuleRef m = parsed(c, at[f]); double u = cpu(); k.parse += u - t;
    LLVMSetTarget(m, LLVMGetDefaultTargetTriple());
    if (leaf_bytes) { if (small >= 0) marked(m, small); leaves_in(m); } double v = cpu(); k.hot += v - u;
    if (argc > 8) { snprintf(p, sizeof p, "%s%s.o", argv[8], strrchr(at[f], 0x2f)); object_to = p; }
    compiled(m, level, 0, 0, &k, NULL, v); LLVMDisposeModule(m); LLVMContextDispose(c); if (getenv("EACH")) printf("EACH %.1f %s\n", (cpu() - t) * 1e3, at[f]); }
  snprintf(p, sizeof p, "%s small %d O%d", strrchr(argv[3], '/') ? strrchr(argv[3], '/') + 1 : argv[3], small, level);
  printf("[%.1f s CPU, leaf calls open %ld of %ld] ", clock_seconds(CLOCK_THREAD_CPUTIME_ID) - began, asked_in, asked_all); said(p, k); return 0;
}
