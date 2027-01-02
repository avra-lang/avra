// A PROGRAM RUN IN MEMORY: its objects, each a line, linked by LLVM's JIT over this process's own symbols and the static
// archives, each a line, it links beside them; its entry called with its words, each a line. No binary is made.
#include <llvm-c/Core.h>
#include <llvm-c/LLJIT.h>
#include <llvm-c/Orc.h>
#include <llvm-c/Target.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Whether the process running a program may answer `sym` for it: its runtime and its C, never Avra code. The process is
// another program — avra2, built from other source — so an Avra name it defines is its own, and a program that took one
// would run the host's body over its own values. Avra's symbols are `av_…`, a code hash `avra.code_hash.…`, and a
// static or a generated name carries its module's path, which no C name does.
static int lent_by_process(void* unused, LLVMOrcSymbolStringPoolEntryRef sym) {
    (void)unused;
    const char* s = LLVMOrcSymbolStringPoolEntryStr(sym);
    if (*s == '_') s++;
    return strncmp(s, "av_", 3) != 0 && strncmp(s, "avra.code_hash.", 15) != 0 && !strchr(s, '/');
}

static int64_t refused(LLVMErrorRef e, const char* what) {
    char* said = LLVMGetErrorMessage(e);
    fprintf(stderr, "avra: %s: %s\n", what, said);
    LLVMDisposeErrorMessage(said);
    return 1;
}

void avra_test_tells(int64_t fd);
// The runtime's own, made fit for a child: its pool, its accounting and its poller, none of which a fork carries over.
void avra_pool_forked(void);
void avra_mem_forked(void);
void avra_fiber_forked(void);
void avra_once_forked(void);
// The contexts set where the child was forked: a program run here is a program of its own, so it starts with none.
extern void* avra_ctx_now;
void avra_ctx_back(void);

static void contexts_forgotten(void) {
    while (avra_ctx_now) avra_ctx_back();
}

static int64_t ran_telling(const char* objects, const char* archives, const char* words, int64_t tells);

// Each is called in a process forked for it, so the runtime is made fit for it first.
// The same, told: the program's cases say what they came to on the descriptor `tells`. The program carries its own C,
// so the descriptor is handed to ITS `avra_test_tells`, where it has one, and to this process's otherwise.
int64_t std_build_told(const char* objects, const char* archives, const char* words, int64_t tells) {
    avra_test_tells(tells);
    return ran_telling(objects, archives, words, tells);
}

static int64_t ran_telling(const char* objects, const char* archives, const char* words, int64_t tells) {
    avra_pool_forked();
    avra_mem_forked();
    avra_fiber_forked();
    avra_once_forked();
    contexts_forgotten();
    LLVMInitializeNativeTarget();
    LLVMInitializeNativeAsmPrinter();
    LLVMOrcLLJITRef jit;
    LLVMErrorRef e = LLVMOrcCreateLLJIT(&jit, NULL);
    if (e) return refused(e, "no linker in memory");
    LLVMOrcJITDylibRef into = LLVMOrcLLJITGetMainJITDylib(jit);
    LLVMOrcDefinitionGeneratorRef own;
    if ((e = LLVMOrcCreateDynamicLibrarySearchGeneratorForProcess(&own, LLVMOrcLLJITGetGlobalPrefix(jit), lent_by_process, NULL))) return refused(e, "this process");
    LLVMOrcJITDylibAddGenerator(into, own);
    char* rest = strdup(archives);
    for (char* at; (at = strsep(&rest, "\n"));) {
        LLVMOrcDefinitionGeneratorRef found;
        if (!*at) continue;
        if ((e = LLVMOrcCreateStaticLibrarySearchGeneratorForPath(&found, LLVMOrcLLJITGetObjLinkingLayer(jit), at))) return refused(e, at);
        LLVMOrcJITDylibAddGenerator(into, found);
    }
    rest = strdup(objects);
    for (char* at; (at = strsep(&rest, "\n"));) {
        LLVMMemoryBufferRef held;
        char* why;
        if (!*at) continue;
        if (LLVMCreateMemoryBufferWithContentsOfFile(at, &held, &why)) return fprintf(stderr, "avra: %s: %s\n", at, why), 1;
        if ((e = LLVMOrcLLJITAddObjectFile(jit, into, held))) return refused(e, at);
    }
    LLVMOrcExecutorAddress entry;
    if ((e = LLVMOrcLLJITLookup(jit, &entry, "main"))) return refused(e, "the program's entry");
    LLVMOrcExecutorAddress told_at;
    if (tells >= 0) {
        if ((e = LLVMOrcLLJITLookup(jit, &told_at, "avra_test_tells"))) LLVMConsumeError(e);
        else ((void (*)(int64_t))told_at)(tells);
    }
    char* argv[1024] = {"program"};
    int argc = 1;
    rest = strdup(words);
    for (char* at; argc < 1023 && (at = strsep(&rest, "\n"));) if (*at) argv[argc++] = at;
    return ((int (*)(int, char**))entry)(argc, argv);
}
