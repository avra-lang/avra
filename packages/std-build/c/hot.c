// A PROGRAM RUN HOT: its groups linked in memory, each in a library of its own, every call between groups made through
// a slot, so a group compiled again is loaded beside the old one and its slots rewritten while the program runs. Calls
// already running finish on the old code. Group 0 holds the entry and the program's data, and is never swapped.
//
// The main library holds group 0, the runtime and the archives, and a STUB for every function of the other groups: a few
// instructions that jump through that function's slot. A group's own library is given, before its object is added,
// every symbol the object needs and does not define: a stub for a function of another group, anything else from the
// main library. Its own functions are looked up there once it is linked, and their slots set.
#include <fcntl.h>
#include <llvm-c/Core.h>
#include <llvm-c/LLJIT.h>
#include <llvm-c/Object.h>
#include <llvm-c/Orc.h>
#include <llvm-c/Target.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#ifdef __APPLE__
#include <libkern/OSCacheControl.h>
#endif

enum { STUB = 16, MOST_STUBS = 65536, MOST_NAMES = 8192 };

static LLVMOrcLLJITRef jit;
static LLVMOrcExecutionSessionRef session;
static LLVMOrcJITDylibRef main_lib;
static uint8_t* stub_code;
static uint64_t* slots;
static char** stub_names;
static int64_t stubs;
static int swaps[2] = {-1, -1};
static int64_t generation;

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

static int64_t hot_refused(LLVMErrorRef e, const char* what) {
    char* message = LLVMGetErrorMessage(e);
    fprintf(stderr, "avra hot: %s: %s\n", what, message);
    LLVMDisposeErrorMessage(message);
    return -1;
}

// Where the stub of the mangled `name` stands, or -1.
static int64_t stub_of(const char* name) {
    for (int64_t i = 0; i < stubs; i++) if (strcmp(stub_names[i], name) == 0) return i;
    return -1;
}

// Writes stub `i`: jump through slot `i`.
static void stub_written(int64_t i) {
    uint8_t* at = stub_code + i * STUB;
    uint64_t* slot = &slots[i];
#if defined(__aarch64__)
    int64_t pages = ((int64_t)(uintptr_t)slot >> 12) - ((int64_t)(uintptr_t)at >> 12);
    uint32_t code[4] = {
        0x90000010u | ((uint32_t)(pages & 3) << 29) | ((uint32_t)((pages >> 2) & 0x7FFFF) << 5),
        0xF9400210u | (uint32_t)((((uintptr_t)slot & 0xFFF) / 8) << 10),
        0xD61F0200u,
        0xD503201Fu,
    };
    memcpy(at, code, sizeof code);
#else
    int32_t rel = (int32_t)((intptr_t)slot - (intptr_t)(at + 6));
    at[0] = 0xFF, at[1] = 0x25;
    memcpy(at + 2, &rel, 4);
    memset(at + 6, 0x90, STUB - 6);
#endif
}

// A stub for the mangled `name`, made where it has none; its index.
static int64_t stub_made(const char* name) {
    int64_t at = stub_of(name);
    if (at >= 0 || stubs >= MOST_STUBS) return at;
    at = stubs++;
    stub_names[at] = strdup(name);
#ifdef __APPLE__
    pthread_jit_write_protect_np(0);
#endif
    stub_written(at);
#ifdef __APPLE__
    pthread_jit_write_protect_np(1);
    sys_icache_invalidate(stub_code + at * STUB, STUB);
#endif
    LLVMOrcCSymbolMapPair pair = {LLVMOrcExecutionSessionIntern(session, name), {(uint64_t)(uintptr_t)(stub_code + at * STUB), {LLVMJITSymbolGenericFlagsExported | LLVMJITSymbolGenericFlagsCallable, 0}}};
    LLVMErrorRef e = LLVMOrcJITDylibDefine(main_lib, LLVMOrcAbsoluteSymbols(&pair, 1));
    if (e) hot_refused(e, name);
    return at;
}

// Whether the mangled `name` is an Avra body's, which a stub can stand for.
static int body_named(const char* name) {
    char prefix = LLVMOrcLLJITGetGlobalPrefix(jit);
    if (prefix) return name[0] == prefix && strncmp(name + 1, "av_", 3) == 0;
    return strncmp(name, "av_", 3) == 0;
}

typedef struct { char* defined[MOST_NAMES]; int ndefined; char* needed[MOST_NAMES]; int nneeded; } Names;

// The bodies the object at `path` defines and the symbols it needs.
static int names_of(const char* path, Names* n) {
    LLVMMemoryBufferRef buffer;
    char* why;
    if (LLVMCreateMemoryBufferWithContentsOfFile(path, &buffer, &why)) return fprintf(stderr, "avra hot: %s: %s\n", path, why), 0;
    LLVMBinaryRef binary = LLVMCreateBinary(buffer, NULL, &why);
    if (!binary) return fprintf(stderr, "avra hot: %s: %s\n", path, why), 0;
    LLVMSymbolIteratorRef sym = LLVMObjectFileCopySymbolIterator(binary);
    LLVMSectionIteratorRef sect = LLVMObjectFileCopySectionIterator(binary);
    n->ndefined = n->nneeded = 0;
    for (; !LLVMObjectFileIsSymbolIteratorAtEnd(binary, sym); LLVMMoveToNextSymbol(sym)) {
        const char* name = LLVMGetSymbolName(sym);
        if (!name || !*name) continue;
        LLVMMoveToContainingSection(sect, sym);
        int undefined = LLVMObjectFileIsSectionIteratorAtEnd(binary, sect);
        if (undefined && n->nneeded < MOST_NAMES) n->needed[n->nneeded++] = strdup(name);
        else if (!undefined && body_named(name) && n->ndefined < MOST_NAMES) n->defined[n->ndefined++] = strdup(name);
    }
    LLVMDisposeSymbolIterator(sym);
    LLVMDisposeSectionIterator(sect);
    LLVMDisposeBinary(binary);
    LLVMDisposeMemoryBuffer(buffer);
    return 1;
}

typedef struct { int done; LLVMErrorRef error; uint64_t address; } Found;

static void found_in(LLVMErrorRef e, LLVMOrcCSymbolMapPairs result, size_t n, void* ctx) {
    Found* f = ctx;
    f->error = e;
    if (!e && n > 0) f->address = result[0].Sym.Address;
    f->done = 1;
}

// The address of the mangled `name` in `lib`; 0 where it isn't there.
static uint64_t looked_up(LLVMOrcJITDylibRef lib, const char* name) {
    Found f = {0, NULL, 0};
    LLVMOrcCJITDylibSearchOrderElement order = {lib, LLVMOrcJITDylibLookupFlagsMatchAllSymbols};
    LLVMOrcCLookupSetElement wanted = {LLVMOrcExecutionSessionIntern(session, name), LLVMOrcSymbolLookupFlagsRequiredSymbol};
    LLVMOrcExecutionSessionLookup(session, LLVMOrcLookupKindStatic, &order, 1, &wanted, 1, found_in, &f);
    while (!f.done) usleep(100);
    if (f.error) return hot_refused(f.error, name), 0;
    return f.address;
}

// The object at `path` linked as a group in a library of its own, and its bodies' slots set. 1 where it was.
static int group_linked(const char* path) {
    static Names n;
    if (!names_of(path, &n)) return 0;
    for (int i = 0; i < n.ndefined; i++) stub_made(n.defined[i]);
    char named[64];
    snprintf(named, sizeof named, "group %lld", (long long)++generation);
    LLVMOrcJITDylibRef lib = LLVMOrcExecutionSessionCreateBareJITDylib(session, named);
    LLVMOrcCSymbolMapPair given[MOST_NAMES];
    int ngiven = 0;
    for (int i = 0; i < n.nneeded; i++) {
        int64_t stub = stub_of(n.needed[i]);
        uint64_t at = stub >= 0 ? (uint64_t)(uintptr_t)(stub_code + stub * STUB) : looked_up(main_lib, n.needed[i]);
        if (!at) continue;
        given[ngiven++] = (LLVMOrcCSymbolMapPair){LLVMOrcExecutionSessionIntern(session, n.needed[i]), {at, {LLVMJITSymbolGenericFlagsExported, 0}}};
    }
    LLVMErrorRef e = ngiven ? LLVMOrcJITDylibDefine(lib, LLVMOrcAbsoluteSymbols(given, (size_t)ngiven)) : NULL;
    if (e) return hot_refused(e, path), 0;
    LLVMMemoryBufferRef held;
    char* why;
    if (LLVMCreateMemoryBufferWithContentsOfFile(path, &held, &why)) return fprintf(stderr, "avra hot: %s: %s\n", path, why), 0;
    if ((e = LLVMOrcLLJITAddObjectFile(jit, lib, held))) return hot_refused(e, path), 0;
    for (int i = 0; i < n.ndefined; i++) {
        uint64_t at = looked_up(lib, n.defined[i]);
        if (at) __atomic_store_n(&slots[stub_of(n.defined[i])], at, __ATOMIC_RELEASE);
    }
    return 1;
}

// Swaps read from the pipe while the program runs: each line a group's object, linked and its slots rewritten.
static void* swapping(void* unused) {
    (void)unused;
    FILE* in = fdopen(swaps[0], "r");
    char line[2048];
    while (in && fgets(line, sizeof line, in)) {
        line[strcspn(line, "\n")] = 0;
        if (*line && group_linked(line)) fprintf(stderr, "avra hot: swapped %s\n", strrchr(line, '/') ? strrchr(line, '/') + 1 : line);
    }
    return NULL;
}

// The program run hot in a child: group 0's object `root`, the others each a line of `groups`, the static archives each
// a line of `archives`. Answers the child's pid, or -1; the parent keeps the end swaps are written to.
int64_t std_build_hot_started(const char* root, const char* groups, const char* archives) {
    if (pipe(swaps)) return -1;
    fflush(NULL);
    pid_t pid = fork();
    if (pid != 0) {
        close(swaps[0]);
        signal(SIGPIPE, SIG_IGN);
        return pid;
    }
    close(swaps[1]);
    avra_pool_forked();
    avra_mem_forked();
    avra_fiber_forked();
    avra_once_forked();
    contexts_forgotten();
    LLVMInitializeNativeTarget();
    LLVMInitializeNativeAsmPrinter();
    LLVMErrorRef e = LLVMOrcCreateLLJIT(&jit, NULL);
    if (e) exit((int)hot_refused(e, "no linker in memory"));
    session = LLVMOrcLLJITGetExecutionSession(jit);
    main_lib = LLVMOrcLLJITGetMainJITDylib(jit);
    LLVMOrcDefinitionGeneratorRef found;
    if ((e = LLVMOrcCreateDynamicLibrarySearchGeneratorForProcess(&found, LLVMOrcLLJITGetGlobalPrefix(jit), NULL, NULL))) exit((int)hot_refused(e, "this process"));
    LLVMOrcJITDylibAddGenerator(main_lib, found);
    char* rest = strdup(archives);
    for (char* at; (at = strsep(&rest, "\n"));) {
        if (!*at) continue;
        if ((e = LLVMOrcCreateStaticLibrarySearchGeneratorForPath(&found, LLVMOrcLLJITGetObjLinkingLayer(jit), at))) exit((int)hot_refused(e, at));
        LLVMOrcJITDylibAddGenerator(main_lib, found);
    }
    int flags = MAP_PRIVATE | MAP_ANON;
#ifdef __APPLE__
    flags |= MAP_JIT;
#endif
    stub_code = mmap(NULL, (size_t)MOST_STUBS * STUB, PROT_READ | PROT_WRITE | PROT_EXEC, flags, -1, 0);
    slots = mmap(NULL, (size_t)MOST_STUBS * 8, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
    stub_names = calloc(MOST_STUBS, sizeof(char*));
    if (stub_code == MAP_FAILED || slots == MAP_FAILED) exit(1);
    static Names n;
    rest = strdup(groups);
    for (char* at; (at = strsep(&rest, "\n"));) if (*at && names_of(at, &n)) for (int i = 0; i < n.ndefined; i++) stub_made(n.defined[i]);
    LLVMMemoryBufferRef held;
    char* why;
    if (LLVMCreateMemoryBufferWithContentsOfFile(root, &held, &why)) exit(fprintf(stderr, "avra hot: %s: %s\n", root, why) ? 1 : 1);
    if ((e = LLVMOrcLLJITAddObjectFile(jit, main_lib, held))) exit((int)hot_refused(e, root));
    rest = strdup(groups);
    for (char* at; (at = strsep(&rest, "\n"));) if (*at && !group_linked(at)) exit(1);
    LLVMOrcExecutorAddress entry;
    if ((e = LLVMOrcLLJITLookup(jit, &entry, "main"))) exit((int)hot_refused(e, "the program's entry"));
    pthread_t agent;
    pthread_create(&agent, NULL, swapping, NULL);
    char* argv[2] = {"program", NULL};
    exit(((int (*)(int, char**))entry)(1, argv));
}

// Hands the running program a group's object to swap in.
void std_build_hot_swapped(const char* path) {
    if (swaps[1] < 0) return;
    dprintf(swaps[1], "%s\n", path);
}

// Whether the child `pid` still runs; its status once it has ended, as -1 - status.
int64_t std_build_hot_running(int64_t pid) {
    int status = 0;
    pid_t r = waitpid((pid_t)pid, &status, WNOHANG);
    if (r == 0) return 1;
    return -1 - (WIFEXITED(status) ? WEXITSTATUS(status) : 128);
}

// The child `pid` stopped.
void std_build_hot_stopped(int64_t pid) { kill((pid_t)pid, SIGTERM); }
