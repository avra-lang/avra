// A PROGRAM RUN WITH NO LINK: the library of what it reaches opened, its own objects linked beside it in memory,
// and its entry called. No new program is made, so nothing looks one over before it starts.
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <llvm-c/Core.h>
#include <llvm-c/LLJIT.h>
#include <llvm-c/Orc.h>
#include <llvm-c/Target.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int64_t refused(LLVMErrorRef e, const char* what) {
    char* said = LLVMGetErrorMessage(e);
    fprintf(stderr, "avra: %s: %s\n", what, said);
    LLVMDisposeErrorMessage(said);
    return 1;
}

static LLVMErrorRef searched(LLVMOrcLLJITRef jit, LLVMOrcJITDylibRef into, const char* library) {
    LLVMOrcDefinitionGeneratorRef found;
    char prefix = LLVMOrcLLJITGetGlobalPrefix(jit);
    LLVMErrorRef e = library ? LLVMOrcCreateDynamicLibrarySearchGeneratorForPath(&found, library, prefix, NULL, NULL)
                             : LLVMOrcCreateDynamicLibrarySearchGeneratorForProcess(&found, prefix, NULL, NULL);
    if (!e) LLVMOrcJITDylibAddGenerator(into, found);
    return e;
}

static int handed[2] = {-1, -1};  // what is run: its length, then its text

// Whether a process made from here on can be handed a program.
int64_t avra2_waits(void) {
    if (pipe(handed)) return 0;
    fcntl(handed[0], F_SETFD, FD_CLOEXEC), fcntl(handed[1], F_SETFD, FD_CLOEXEC);
    return 1;
}

// Hands the process that waits a program, or, as no text, lets it go; once.
void avra2_handed(const char* program) {
    size_t n = strlen(program);
    if (handed[1] < 0) return;
    signal(SIGPIPE, SIG_IGN);
    for (ssize_t w = write(handed[1], &n, sizeof n); n && w > 0; program += w, n -= (size_t)w) w = write(handed[1], program, n);
    close(handed[1]);
    handed[1] = -1;
}

static int read_whole(void* into, size_t n) {
    for (ssize_t r; n; into = (char*)into + r, n -= (size_t)r) if ((r = read(handed[0], into, n)) <= 0) return 0;
    return 1;
}

// Waits to be handed a program: its library, its own objects, each a line, and its words, each a line; a tab parts
// them. It is run over its library, told by `tells`, standing in `root`: what its cases read by a relative path is read
// from there, whoever asked from wherever. Answers only where nothing is handed or it couldn't be started.
int64_t avra2_linked(int64_t tells, const char* root) {
    size_t n = 0;
    close(handed[1]);
    if (!read_whole(&n, sizeof n) || !n) return 0;
    // what its cases compile is within what the run that made it was admitted at
    setenv("AVRA_COMPILE_SLOT", "admitted", 0);
    char* program = calloc(1, n + 1);
    if (!read_whole(program, n)) return 0;
    program[n] = 0;
    LLVMInitializeNativeTarget();
    LLVMInitializeNativeAsmPrinter();
    const char* world = strsep(&program, "\t");
    char* pieces = strsep(&program, "\t");
    char* words = program;
    void* open = dlopen(world, RTLD_NOW | RTLD_LOCAL);
    if (!open) return fprintf(stderr, "avra: %s\n", dlerror()), 1;
    void (*told)(int64_t) = (void (*)(int64_t))dlsym(open, "avra_test_tells");
    if (told) told(tells);
    LLVMOrcLLJITRef jit;
    LLVMErrorRef e = LLVMOrcCreateLLJIT(&jit, NULL);
    if (e) return refused(e, "no linker in memory");
    LLVMOrcJITDylibRef into = LLVMOrcLLJITGetMainJITDylib(jit);
    if ((e = searched(jit, into, world)) || (e = searched(jit, into, NULL))) return refused(e, world);
    for (char *rest = pieces, *at; (at = strsep(&rest, "\n"));) {
        LLVMMemoryBufferRef held;
        char* why;
        if (!*at) continue;
        if (LLVMCreateMemoryBufferWithContentsOfFile(at, &held, &why)) return fprintf(stderr, "avra: %s: %s\n", at, why), 1;
        if ((e = LLVMOrcLLJITAddObjectFile(jit, into, held))) return refused(e, at);
    }
    LLVMOrcExecutorAddress entry;
    if ((e = LLVMOrcLLJITLookup(jit, &entry, "main"))) return refused(e, "the program's entry");
    if (chdir(root)) return fprintf(stderr, "avra: the specs stand in their package's root, %s, which cannot be entered: %s\n", root, strerror(errno)), 1;
    setenv("PWD", root, 1);
    char* argv[1024] = {"specs"};
    int argc = 1;
    for (char *rest = words, *at; argc < 1023 && (at = strsep(&rest, "\n"));) if (*at) argv[argc++] = at;
    int status = ((int (*)(int, char**))entry)(argc, argv);
    fflush(NULL);
    _exit(status);
}

